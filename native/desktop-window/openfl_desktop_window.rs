use std::cell::RefCell;
use std::collections::VecDeque;
use std::ffi::{CStr, CString, c_char, c_void};
use std::sync::{Arc, Mutex};
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};

use flight_sdk::{AppLifecycleState, AppUnsubscribe, AppWindow, HostInputDropFileCapability, HostInputFocusCapability, HostLifecycleCapability,
    HostWindowCapabilities, InputTargetHandle, InputTextCandidateRectangle, Ref, ScreenInfo, ScreenMode, WindowBounds};
use flight_sdk::{WgpuNativeDevice, WgpuRenderState, connect_signal, disconnect_signal, emit_signal,
    enable_wgpu_device_signals, get_wgpu_native_device_lost};
use futures::FutureExt;

use super::openfl_desktop_input::{set_winit_window_metrics, winit_pointer_grab, with_sdl_host_mut, with_window_host};
use super::openfl_desktop_display::x11;

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_request_sdl_stencil(
    options: *mut flight_host_sdl::SdlHostOptions,
) {
    let Some(options) = (unsafe { options.as_mut() }) else { return };
    let context = options.gl_context_options.get_or_insert_default();
    let attributes = context.context_attributes.get_or_insert_default();
    attributes.stencil.get_or_insert(true);
}

unsafe extern "C" {
    fn SDL_OpenURL(url: *const c_char) -> bool;
    fn SDL_CreateSystemCursor(id: i32) -> *mut c_void;
    fn SDL_SetCursor(cursor: *mut c_void) -> bool;
    fn SDL_DestroyCursor(cursor: *mut c_void);
    fn SDL_CreateSurfaceFrom(width: i32, height: i32, format: u32, pixels: *mut c_void, pitch: i32) -> *mut c_void;
    fn SDL_DestroySurface(surface: *mut c_void);
    fn SDL_SetWindowIcon(window: *mut c_void, icon: *mut c_void) -> bool;
    fn SDL_GetWindowRelativeMouseMode(window: *mut c_void) -> bool;
    fn SDL_SetWindowRelativeMouseMode(window: *mut c_void, enabled: bool) -> bool;
    fn SDL_ShowCursor() -> bool;
    fn SDL_HideCursor() -> bool;
    fn SDL_GetWindowOpacity(window: *mut c_void) -> f32;
    fn SDL_SetWindowOpacity(window: *mut c_void, opacity: f32) -> bool;
    fn SDL_WarpMouseInWindow(window: *mut c_void, x: f32, y: f32);
    fn SDL_SetTextInputArea(window: *mut c_void, rect: *const TextInputBounds, cursor: i32) -> bool;
    fn SDL_ShowSimpleMessageBox(flags: u32, title: *const c_char, message: *const c_char, window: *mut c_void) -> bool;
}

// Returns the native X11 window ID when this Winit host uses X11.
pub(super) fn winit_x11_window_id(host: &flight_host_winit::WinitHost) -> Option<u64> {
    use raw_window_handle::{HasWindowHandle, RawWindowHandle};
    match host.window_handle().ok()?.as_raw() {
        RawWindowHandle::Xlib(handle) => Some(handle.window as u64),
        RawWindowHandle::Xcb(handle) => Some(u64::from(handle.window.get())),
        _ => None,
    }
}

// Finds the SDL window behind the native handle Flight lends, by SDL's per-window platform
// properties. Flight keeps the SDL_Window itself private.
fn sdl_window_from_handle(handle: raw_window_handle::RawWindowHandle) -> Option<*mut c_void> {
    use raw_window_handle::RawWindowHandle;
    unsafe extern "C" {
        fn SDL_GetWindows(count: *mut i32) -> *mut *mut c_void;
        fn SDL_GetWindowProperties(window: *mut c_void) -> u32;
        fn SDL_GetNumberProperty(props: u32, name: *const c_char, default: i64) -> i64;
        fn SDL_GetPointerProperty(props: u32, name: *const c_char, default: *mut c_void) -> *mut c_void;
        fn SDL_free(memory: *mut c_void);
    }
    let matches = |window: *mut c_void| -> bool {
        let props = unsafe { SDL_GetWindowProperties(window) };
        let pointer = |name: &CStr| unsafe { SDL_GetPointerProperty(props, name.as_ptr(), std::ptr::null_mut()) };
        let x11_window = || unsafe { SDL_GetNumberProperty(props, c"SDL.window.x11.window".as_ptr(), 0) } as u64;
        match handle {
            RawWindowHandle::Xlib(xlib) => x11_window() == xlib.window as u64,
            RawWindowHandle::Xcb(xcb) => x11_window() == u64::from(xcb.window.get()),
            RawWindowHandle::Wayland(wayland) => pointer(c"SDL.window.wayland.surface") == wayland.surface.as_ptr(),
            RawWindowHandle::Win32(win32) => pointer(c"SDL.window.win32.hwnd") as isize == win32.hwnd.get(),
            #[cfg(target_os = "macos")]
            RawWindowHandle::AppKit(appkit) => {
                unsafe extern "C" {
                    fn sel_registerName(name: *const c_char) -> *mut c_void;
                    fn objc_msgSend();
                }
                let send: unsafe extern "C" fn(*mut c_void, *mut c_void) -> *mut c_void =
                    unsafe { std::mem::transmute(objc_msgSend as unsafe extern "C" fn()) };
                let ns_window = unsafe { send(appkit.ns_view.as_ptr(), sel_registerName(c"window".as_ptr())) };
                !ns_window.is_null() && pointer(c"SDL.window.cocoa.window") == ns_window
            }
            _ => false,
        }
    };
    let mut count = 0;
    let windows = unsafe { SDL_GetWindows(&mut count) };
    if windows.is_null() { return None; }
    let found = unsafe { std::slice::from_raw_parts(windows, count.max(0) as usize) }
        .iter().copied().find(|&window| matches(window));
    unsafe { SDL_free(windows.cast()) };
    found
}

#[repr(C)]
struct TextInputBounds {
    x: i32,
    y: i32,
    width: i32,
    height: i32,
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_open_url(url: *const u8, length: u32) -> bool {
    if url.is_null() || length == 0 {
        return false;
    }
    let bytes = unsafe { std::slice::from_raw_parts(url, length as usize) };
    let Ok(url) = CString::new(bytes) else { return false };
    unsafe { SDL_OpenURL(url.as_ptr()) }
}

pub struct DesktopWindowGeometry {
    host: HostWindowCapabilities,
    pub(super) window: Ref<AppWindow>,
    pub(super) native_window: *const c_void,
    pub(super) winit: bool,
    pub(super) display_mode: std::cell::Cell<Option<super::openfl_desktop_display::DisplayMode>>,
    pub(super) winit_display_mode: RefCell<Option<(f64, ScreenMode)>>,
    sdl_cursors: RefCell<[*mut c_void; 12]>,
    close_requests: RefCell<Option<DesktopCloseRequests>>,
    file_drops: DesktopFileDrops,
    notifications: DesktopWindowNotifications,
    context_lost: Arc<AtomicBool>,
    // Winit mouse lock as requested by the app. It survives focus loss; the grab follows focus.
    mouse_lock_requested: Arc<AtomicBool>,
    render_loss_subscription: RefCell<Option<AppUnsubscribe>>,
}

struct DesktopCloseRequests {
    pending: Arc<AtomicU32>,
    unsubscribe: AppUnsubscribe,
}

struct DesktopFileDrops {
    pending: Arc<Mutex<VecDeque<String>>>,
    unsubscribe: AppUnsubscribe,
}

struct DesktopWindowNotifications {
    pending: Arc<Mutex<VecDeque<u8>>>,
    unsubscribe: AppUnsubscribe,
}

impl DesktopWindowGeometry {
    fn report_context_loss(&self) {
        let signal = self.window.read().unwrap().on_render_context_lost.clone();
        emit_signal(&signal, &());
    }

    fn wgpu_device(&self) -> Option<WgpuNativeDevice> {
        with_window_host(self.native_window, self.winit, |_| None, |host| {
            flight_host_winit::get_winit_host_wgpu_device(host)
                .handle.downcast_ref::<WgpuNativeDevice>().cloned()
        }).flatten()
    }

    pub(super) fn host_capabilities(&self) -> &HostWindowCapabilities {
        &self.host
    }

    fn winit_x11_window(&self) -> Option<u64> {
        with_window_host(self.native_window, true, |_| None, winit_x11_window_id).flatten()
    }

    fn winit_mouse_lock(&self) -> bool {
        self.mouse_lock_requested.load(Ordering::Acquire)
    }

    // Requests while the window is unfocused are kept and applied when focus returns.
    fn set_winit_mouse_lock(&self, enabled: bool) -> bool {
        let focused = self.host.focus.as_ref()
            .and_then(|focus| flight_sdk::get_window_focus_state(focus, &self.window));
        with_window_host(self.native_window, true, |_| false, |host| {
            let Some(focused) = focused else { return false };
            if self.mouse_lock_requested.load(Ordering::Acquire) == enabled { return true; }
            if (!enabled || focused)
                && !apply_winit_pointer_lock(host, &winit_pointer_grab(self.native_window), enabled) { return false; }
            self.mouse_lock_requested.store(enabled, Ordering::Release);
            true
        }).unwrap_or(false)
    }

    pub(super) fn sdl_window(&self) -> Option<*mut c_void> {
        if self.winit { return None; }
        with_window_host(self.native_window, false, |host| {
            use raw_window_handle::HasWindowHandle;
            sdl_window_from_handle(host.window_handle().ok()?.as_raw())
        }, |_| None).flatten()
    }

    fn warp_mouse(&self, x: i32, y: i32) -> bool {
        if self.winit {
            return with_window_host(self.native_window, true, |_| false, |host| {
                let cursor = flight_host_winit::get_winit_host_input_cursor_position_capability(host);
                (cursor.set_position)(flight_host_winit::get_winit_host_input_source(host), f64::from(x), f64::from(y))
            }).unwrap_or(false);
        }
        let Some(window) = self.sdl_window() else { return false };
        unsafe { SDL_WarpMouseInWindow(window, x as f32, y as f32) };
        true
    }

    fn set_icon(&self, pixels: &[u8], width: i32, height: i32, pitch: i32) -> bool {
        if self.winit {
            let Some(icon) = self.host.appearance.as_ref().and_then(|appearance| appearance.set_icon_pixels.as_ref())
                else { return false };
            icon(&self.window, width as u32, height as u32, pixels);
            return true;
        }
        let Some(window) = self.sdl_window() else { return false };
        // SDL_PIXELFORMAT_RGBA32 is the format with R, G, B, A bytes in memory.
        let format = if cfg!(target_endian = "little") { 0x16762004 } else { 0x16462004 };
        let surface = unsafe { SDL_CreateSurfaceFrom(width, height, format, pixels.as_ptr().cast_mut().cast(), pitch) };
        if surface.is_null() { return false; }
        let applied = unsafe { SDL_SetWindowIcon(window, surface) };
        unsafe { SDL_DestroySurface(surface) };
        applied
    }

    fn screens(&self) -> Option<Vec<ScreenInfo>> {
        with_window_host(self.native_window, self.winit, |host| {
            let mut screens = Vec::new();
            flight_sdk::get_screens(&mut screens, flight_host_sdl::get_sdl_host_screen_query_capability(host)?);
            Some(screens)
        }, |host| {
            let mut screens = Vec::new();
            flight_sdk::get_screens(&mut screens, flight_host_winit::get_winit_host_screen_query_capability(host)?);
            Some(screens)
        }).flatten()
    }

    fn set_decorated(&self, decorated: bool) -> Option<()> {
        // Flight applies the frame change on the window's next pump.
        let appearance = self.host.appearance.as_ref().filter(|appearance| appearance.set_frame.is_some())?;
        flight_sdk::set_window_frame(appearance, &self.window, decorated);
        Some(())
    }

    fn set_cursor(&self, style: i32) -> bool {
        if self.winit {
            let cursor = match style {
                -1 => "none",
                0 => "default",
                1 => "text",
                2 => "wait",
                3 => "crosshair",
                4 => "progress",
                5 => "nwse-resize",
                6 => "nesw-resize",
                7 => "ew-resize",
                8 => "ns-resize",
                9 => "move",
                11 => "pointer",
                _ => return false,
            };
            return with_window_host(self.native_window, true, |_| false, |host| {
                flight_host_winit::get_winit_host_cursor_backend(host).set_cursor(Some(cursor));
                true
            }).unwrap_or(false);
        }
        if style == -1 {
            return unsafe { SDL_HideCursor() };
        }
        let mut cursors = self.sdl_cursors.borrow_mut();
        let Some(cursor) = cursors.get_mut(style as usize) else { return false };
        if cursor.is_null() {
            *cursor = unsafe { SDL_CreateSystemCursor(style) };
        }
        return !cursor.is_null() && unsafe { SDL_SetCursor(*cursor) && SDL_ShowCursor() };
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_enable_presentation_capture(geometry: *const DesktopWindowGeometry) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }).filter(|geometry| geometry.winit) else { return false };
    with_window_host(geometry.native_window, true, |_| false, |host| {
        flight_host_winit::enable_winit_host_presented_frame_capture(host);
        true
    }).unwrap_or(false)
}

// Lets the frame's own passes copy from the screen target, without copying each presented frame.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_enable_screen_copy(geometry: *const DesktopWindowGeometry) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }).filter(|geometry| geometry.winit) else { return false };
    with_window_host(geometry.native_window, true, |_| false, flight_host_winit::enable_winit_host_screen_copy)
        .unwrap_or(false)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_presentation_size(
    geometry: *const DesktopWindowGeometry, output: *mut u8,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }).filter(|geometry| geometry.winit) else { return false };
    if output.is_null() { return false; }
    let size = with_window_host(geometry.native_window, true, |_| None, |host| {
        flight_host_winit::read_winit_host_presented_frame(host, 1000).map(|bitmap| {
            let fields = flight_sdk::TextureSource::texture_source_fields(&bitmap);
            (fields.width, fields.height)
        })
    }).flatten();
    let Some((width, height)) = size else { return false; };
    let output = unsafe { std::slice::from_raw_parts_mut(output, 8) };
    output[..4].copy_from_slice(&width.to_le_bytes());
    output[4..].copy_from_slice(&height.to_le_bytes());
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_read_presentation_pixels(
    geometry: *const DesktopWindowGeometry, x: i32, y: i32, width: i32, height: i32, output: *mut u8, length: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }).filter(|geometry| geometry.winit) else { return false };
    if x < 0 || y < 0 || width <= 0 || height <= 0 || length <= 0 || output.is_null() { return false; }
    if width.checked_mul(height).and_then(|count| count.checked_mul(4)) != Some(length) { return false; }
    let output = unsafe { std::slice::from_raw_parts_mut(output, length as usize) };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        with_window_host(geometry.native_window, true, |_| false, |host| {
            let (x, y, width, height) = (x as usize, y as usize, width as usize, height as usize);
            let Some(bitmap) = flight_host_winit::read_winit_host_presented_frame(host, 1000)
                else { return false };
            let fields = flight_sdk::TextureSource::texture_source_fields(&bitmap);
            let (frame_width, frame_height) = (fields.width, fields.height);
            if x + width > frame_width as usize || y + height > frame_height as usize {
                return false;
            }
            let source_stride = frame_width as usize * 4;
            for (row, out) in output.chunks_exact_mut(width * 4).enumerate() {
                let offset = (y + row) * source_stride + x * 4;
                out.copy_from_slice(&bitmap.data[offset..offset + width * 4]);
            }
            true
        }).unwrap_or(false)
    })).unwrap_or(false)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_set_icon(
    geometry: *const DesktopWindowGeometry, pixels: *const u8, length: i32, width: i32, height: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if pixels.is_null() || length <= 0 || width <= 0 || height <= 0 { return false; }
    let Some(pitch) = width.checked_mul(4) else { return false };
    if pitch.checked_mul(height) != Some(length) { return false; }
    let pixels = unsafe { std::slice::from_raw_parts(pixels, length as usize) };
    geometry.set_icon(pixels, width, height, pitch)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_mouse_lock(geometry: *const DesktopWindowGeometry) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if geometry.winit {
        return geometry.winit_mouse_lock();
    }
    let Some(window) = geometry.sdl_window() else { return false };
    unsafe { SDL_GetWindowRelativeMouseMode(window) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_set_mouse_lock(
    geometry: *const DesktopWindowGeometry, enabled: bool,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if geometry.winit {
        return geometry.set_winit_mouse_lock(enabled);
    }
    let Some(window) = geometry.sdl_window() else { return false };
    unsafe { SDL_SetWindowRelativeMouseMode(window, enabled) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_opacity(geometry: *const DesktopWindowGeometry) -> f32 {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return 1.0 };
    if geometry.winit { return geometry.winit_x11_window().and_then(x11::window_opacity).unwrap_or(1.0); }
    let Some(window) = geometry.sdl_window() else { return 1.0 };
    unsafe { SDL_GetWindowOpacity(window) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_set_opacity(geometry: *const DesktopWindowGeometry, opacity: f32) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if geometry.winit { return geometry.winit_x11_window().and_then(|window| x11::set_window_opacity(window, opacity)).is_some(); }
    let Some(window) = geometry.sdl_window() else { return false };
    unsafe { SDL_SetWindowOpacity(window, opacity) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_text_input_area(
    geometry: *const DesktopWindowGeometry, x: i32, y: i32, width: i32, height: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if geometry.winit {
        let bounds = InputTextCandidateRectangle {
            x: x as f32, y: y as f32, width: width.max(0) as f32, height: height.max(0) as f32,
        };
        return with_window_host(geometry.native_window, true, |_| false, |host| {
            let input = flight_host_winit::get_winit_host_input_text_input_capability(host);
            (input.set_candidate_rectangle)(flight_host_winit::get_winit_host_input_source(host), &bounds)
        }).unwrap_or(false);
    }
    let Some(window) = geometry.sdl_window() else { return false };
    let bounds = TextInputBounds { x, y, width, height };
    let bounds = if width < 0 || height < 0 { std::ptr::null() } else { &bounds };
    unsafe { SDL_SetTextInputArea(window, bounds, 0) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_alert(
    geometry: *const DesktopWindowGeometry, text: *const u8, length: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if text.is_null() || length < 1 { return false; }
    let text = unsafe { std::slice::from_raw_parts(text, length as usize) };
    let Some(split) = text.iter().position(|&value| value == 0) else { return false };
    let Ok(title) = CString::new(&text[..split]) else { return false };
    let Ok(message) = CString::new(&text[split + 1..]) else { return false };
    let window = geometry.sdl_window().unwrap_or(std::ptr::null_mut());
    unsafe { SDL_ShowSimpleMessageBox(0x40, title.as_ptr(), message.as_ptr(), window) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_screens(
    geometry: *const DesktopWindowGeometry,
    destination: *mut u8,
    capacity: i32,
) -> i32 {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return 0 };
    let screens = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| geometry.screens()));
    let Ok(Some(screens)) = screens else { return 0 };
    let Ok(count) = i32::try_from(screens.len()) else { return 0 };
    if destination.is_null() || capacity < count || count == 0 {
        return count;
    }
    const RECORD_SIZE: usize = 32;
    let Some(size) = screens.len().checked_mul(RECORD_SIZE) else { return 0 };
    let bytes = unsafe { std::slice::from_raw_parts_mut(destination, size) };
    for (record, screen) in bytes.chunks_exact_mut(RECORD_SIZE).zip(screens) {
        let mode_width = if screen.physical_width > 0.0 { screen.physical_width } else { screen.width };
        let mode_height = if screen.physical_height > 0.0 { screen.physical_height } else { screen.height };
        let values = [screen.x, screen.y, screen.width, screen.height, mode_width, mode_height,
            screen.refresh_rate.max(0.0), f64::from(u8::from(screen.is_primary))];
        for (field, value) in record.chunks_exact_mut(4).zip(values) {
            field.copy_from_slice(&(value as i32).to_le_bytes());
        }
    }
    count
}

impl Drop for DesktopWindowGeometry {
    fn drop(&mut self) {
        if let Some(unsubscribe) = self.render_loss_subscription.get_mut().take() {
            unsubscribe();
        }
        (self.file_drops.unsubscribe)();
        (self.notifications.unsubscribe)();
        if let Some(requests) = self.close_requests.get_mut().take() {
            (requests.unsubscribe)();
        }
        if self.winit {
            set_winit_window_metrics(self.native_window, None);
            return;
        }
        // SDL resets the active cursor to its default when that cursor is destroyed.
        for cursor in self.sdl_cursors.get_mut().iter().copied().filter(|cursor| !cursor.is_null()) {
            unsafe { SDL_DestroyCursor(cursor) };
        }
        unsafe { SDL_ShowCursor() };
    }
}

// Reports exposure, and app activation as the app leaves or enters the background. Window focus is
// reported separately, so the lifecycle's focus-driven Active and Inactive states do not notify.
fn subscribe_app_notices(
    host: &HostWindowCapabilities,
    lifecycle: &HostLifecycleCapability,
    expose: bool,
    notification: Arc<dyn Fn(&'static str) + Send + Sync>,
) -> AppUnsubscribe {
    let mut releases = Vec::new();
    if expose && let Some(subscribe) = host.visibility.as_ref().and_then(|visibility| visibility.subscribe_expose.as_ref()) {
        let notify = Arc::clone(&notification);
        releases.push(subscribe(Arc::new(move || notify("expose"))));
    }
    let get_state = Arc::clone(&lifecycle.get_state);
    let background = AtomicBool::new(get_state() == AppLifecycleState::Background);
    releases.push((lifecycle.subscribe)(Arc::new(move || {
        let now = get_state() == AppLifecycleState::Background;
        if background.swap(now, Ordering::AcqRel) != now {
            notification(if now { "deactivate" } else { "activate" });
        }
    })));
    Arc::new(move || { for release in &releases { release(); } })
}

fn subscribe_window(
    host: &HostWindowCapabilities,
    drop_file: &HostInputDropFileCapability,
    focus: &HostInputFocusCapability,
    target: &Ref<InputTargetHandle>,
    file_dropped: Arc<dyn Fn(&str) + Send + Sync>,
    notification: Arc<dyn Fn(&'static str) + Send + Sync>,
    app_notices: AppUnsubscribe,
    native_placement: bool,
) -> [AppUnsubscribe; 2] {
    let target = target.read().unwrap();
    let drop_file = (drop_file.subscribe)(&target, file_dropped);
    let focused = Arc::clone(&notification);
    let blurred = Arc::clone(&notification);
    let mut releases = vec![app_notices, (focus.subscribe)(&target,
        Arc::new(move || focused("focusIn")), Arc::new(move || blurred("focusOut")),
    )];
    if !native_placement {
        if let Some(subscribe) = host.visibility.as_ref().and_then(|visibility| visibility.subscribe_visibility.as_ref()) {
            let notify = Arc::clone(&notification);
            releases.push(subscribe(Arc::new(move |visible| notify(if visible { "show" } else { "hide" }))));
        }
        if let Some(subscribe) = host.state.as_ref().and_then(|state| state.subscribe_state.as_ref()) {
            releases.push(subscribe(Arc::new(move |minimized, maximized| {
                notification(if minimized { "minimize" } else if maximized { "maximize" } else { "restore" });
            })));
        }
    }
    [drop_file, Arc::new(move || { for release in &releases { release(); } })]
}

// The pointer-lock capability completes synchronously on Winit, so its future is ready at once.
// `grab` tells the pointer adapter whether Flight holds the grab.
fn apply_winit_pointer_lock(host: &flight_host_winit::WinitHost, grab: &AtomicBool, locked: bool) -> bool {
    let lock = flight_host_winit::get_winit_host_input_pointer_lock_capability(host);
    let applied = if !locked {
        (lock.exit)().now_or_never()
            .is_some_and(|outcome| outcome.reason == flight_sdk::InputPointerLockExitReason::Ok)
    } else {
        let target = flight_host_winit::get_winit_host_input_target(host).read().unwrap();
        (lock.request)(&target).now_or_never()
            .is_some_and(|outcome| outcome.reason == flight_sdk::InputPointerLockRequestReason::Ok)
    };
    if applied { grab.store(locked, Ordering::Release); }
    applied
}

// Releases the grab on focus loss and takes it again on focus gain while a lock is requested.
fn subscribe_winit_mouse_relock(host: &flight_host_winit::WinitHost, requested: Arc<AtomicBool>, grab: Arc<AtomicBool>) -> AppUnsubscribe {
    let focus = flight_host_winit::get_winit_host_input_focus_capability(host);
    let lock = flight_host_winit::get_winit_host_input_pointer_lock_capability(host);
    let target = Arc::clone(flight_host_winit::get_winit_host_input_target(host));
    let (request, exit) = (Arc::clone(&lock.request), Arc::clone(&lock.exit));
    let lock_target = Arc::clone(&target);
    let focus_requested = Arc::clone(&requested);
    let focus_grab = Arc::clone(&grab);
    let release = (focus.subscribe)(&target.read().unwrap(),
        Arc::new(move || {
            if focus_requested.load(Ordering::Acquire)
                && request(&lock_target.read().unwrap()).now_or_never()
                    .is_some_and(|outcome| outcome.reason == flight_sdk::InputPointerLockRequestReason::Ok)
            {
                focus_grab.store(true, Ordering::Release);
            }
        }),
        Arc::new(move || {
            if requested.load(Ordering::Acquire)
                && exit().now_or_never()
                    .is_some_and(|outcome| outcome.reason == flight_sdk::InputPointerLockExitReason::Ok)
            {
                grab.store(false, Ordering::Release);
            }
        }),
    );
    Arc::new(move || release())
}

fn find_window(
    window: *const c_void,
    winit: bool,
    file_dropped: Arc<dyn Fn(&str) + Send + Sync>,
    notification: Arc<dyn Fn(&'static str) + Send + Sync>,
    mouse_lock_requested: &Arc<AtomicBool>,
) -> Option<(HostWindowCapabilities, [AppUnsubscribe; 2])> {
    with_window_host(window, winit,
        |host| {
            let capabilities = flight_host_sdl::get_sdl_host_window_capabilities(host);
            let releases = subscribe_window(capabilities,
                flight_host_sdl::get_sdl_host_input_drop_file_capability(host),
                flight_host_sdl::get_sdl_host_input_focus_capability(host),
                flight_host_sdl::get_sdl_host_pointer_lock_target(host), Arc::clone(&file_dropped),
                Arc::clone(&notification),
                subscribe_app_notices(capabilities, flight_host_sdl::get_sdl_host_lifecycle_capability(host), true,
                    Arc::clone(&notification)),
                false);
            (capabilities.clone(), releases)
        },
        |host| {
            let capabilities = flight_host_winit::get_winit_host_window_capabilities(host);
            let grab = winit_pointer_grab(window);
            grab.store(false, Ordering::Release);
            let relock = subscribe_winit_mouse_relock(host, Arc::clone(mouse_lock_requested), grab);
            let [drop_file, notices] = subscribe_window(capabilities,
                flight_host_winit::get_winit_host_input_drop_file_capability(host),
                flight_host_winit::get_winit_host_input_focus_capability(host),
                flight_host_winit::get_winit_host_input_target(host), Arc::clone(&file_dropped),
                Arc::clone(&notification),
                {
                    // On X11 the private notice source reports exposure, visibility and placement in
                    // Lime's order, which Flight's X11 window state observer does not yet match.
                    let x11 = winit_x11_window_id(host).is_some();
                    let app = subscribe_app_notices(capabilities, flight_host_winit::get_winit_host_lifecycle_capability(host),
                        !x11, Arc::clone(&notification));
                    let native = host.on_x11_window_notice(Arc::clone(&notification));
                    Arc::new(move || { app(); native(); })
                },
                winit_x11_window_id(host).is_some());
            (capabilities.clone(), [drop_file, Arc::new(move || { relock(); notices(); })])
        },
    )
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_window_geometry(
    window: *const c_void,
    winit: bool,
) -> *mut DesktopWindowGeometry {
    std::panic::catch_unwind(|| {
        let pending = Arc::new(Mutex::new(VecDeque::new()));
        let queue = Arc::downgrade(&pending);
        let file_dropped = Arc::new(move |path: &str| {
            if !path.is_empty() && path.len() <= i32::MAX as usize
                && let Some(queue) = queue.upgrade() && let Ok(mut paths) = queue.lock()
            {
                paths.push_back(path.to_owned());
            }
        });
        let notifications = Arc::new(Mutex::new(VecDeque::new()));
        let queue = Arc::downgrade(&notifications);
        let notification = Arc::new(move |event: &'static str| {
            let kind: u8 = match event {
                "activate" => 1,
                "deactivate" => 2,
                "show" => 3,
                "hide" => 4,
                "expose" => 5,
                "minimize" => 6,
                "maximize" => 7,
                "restore" => 8,
                "focusIn" => 9,
                "focusOut" => 10,
                _ => return,
            };
            if let Some(queue) = queue.upgrade() && let Ok(mut queue) = queue.lock() {
                queue.push_back(kind);
            }
        });
        let mouse_lock_requested = Arc::new(AtomicBool::new(false));
        let Some((host, [unsubscribe, unsubscribe_notifications])) =
            find_window(window, winit, file_dropped, notification, &mouse_lock_requested)
            else { return std::ptr::null_mut() };
        if host.geometry.is_none() {
            unsubscribe();
            unsubscribe_notifications();
            return std::ptr::null_mut();
        }
        let app_window = flight_sdk::create_app_window();
        let context_lost = Arc::new(AtomicBool::new(false));
        let context_loss_pending = Arc::clone(&context_lost);
        connect_signal(&app_window.read().unwrap().on_render_context_lost, Arc::new(move |_| {
            context_loss_pending.store(true, Ordering::Release);
        }), None);
        let render_loss_subscription = with_window_host(window, winit, |host| {
            let gl = flight_host_sdl::get_sdl_host_gl_capability(host)?;
            let surface = flight_host_sdl::create_sdl_host_surface(host);
            let window = Arc::downgrade(&app_window);
            Some((gl.subscribe)(&surface, Arc::new(move || {
                if let Some(window) = window.upgrade() {
                    let lost = window.read().unwrap().on_render_context_lost.clone();
                    emit_signal(&lost, &());
                }
            }), Arc::new(|| {})))
        }, |_| None).flatten();
        if winit {
            let screens = with_window_host(window, true, |_| None, |host| {
                flight_host_winit::get_winit_host_screen_query_capability(host).cloned()
            }).flatten();
            if let (Some(bounds), Some(screens)) = (host.geometry.clone(), screens) {
                let target = app_window.clone();
                set_winit_window_metrics(window, Some(Arc::new(move || {
                    let mut size = flight_sdk::WindowBounds::default();
                    (bounds.get_bounds)(&mut size, &target);
                    let id = (bounds.get_screen_id.as_ref()?)(&target)?;
                    let mut list = Vec::new();
                    (screens.get_screens)(&mut list);
                    let scale = list.iter().find(|screen| screen.id == id)?.scale_factor;
                    Some((scale, (f64::from(size.width) * scale).round() as u32, (f64::from(size.height) * scale).round() as u32))
                })));
            }
        }
        let geometry = DesktopWindowGeometry {
            host, window: app_window, native_window: window, winit,
            display_mode: std::cell::Cell::new(None),
            winit_display_mode: RefCell::new(None),
            sdl_cursors: RefCell::new([std::ptr::null_mut(); 12]),
            close_requests: RefCell::new(None),
            file_drops: DesktopFileDrops { pending, unsubscribe },
            notifications: DesktopWindowNotifications { pending: notifications, unsubscribe: unsubscribe_notifications },
            context_lost,
            mouse_lock_requested,
            render_loss_subscription: RefCell::new(render_loss_subscription),
        };
        return Box::into_raw(Box::new(geometry));
    })
    .unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_watch_wgpu_loss(
    geometry: *const DesktopWindowGeometry, state: *const WgpuRenderState,
) {
    let Some(geometry) = (unsafe { geometry.as_ref() }).filter(|geometry| geometry.winit) else { return };
    let Some(state) = (unsafe { state.as_ref() }) else { return };
    let signal = enable_wgpu_device_signals(state).on_device_lost;
    let window = Arc::downgrade(&geometry.window);
    let id = connect_signal(&signal, Arc::new(move |_| {
        if let Some(window) = window.upgrade() {
            let lost = window.read().unwrap().on_render_context_lost.clone();
            emit_signal(&lost, &());
        }
    }), None);
    let previous = geometry.render_loss_subscription.replace(Some(Arc::new(move || disconnect_signal(&signal, id))));
    if let Some(unsubscribe) = previous { unsubscribe(); }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_poll_context_loss(geometry: *const DesktopWindowGeometry) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if geometry.context_lost.swap(false, Ordering::AcqRel) { return true; }
    let lost = if geometry.winit {
        // The OS event pump does not drive wgpu callbacks. The promise covers Destroyed
        // and loss before the first render state, so poll the device without waiting for work.
        geometry.wgpu_device().is_some_and(|device| {
            let _ = device.device.poll(wgpu::PollType::Poll);
            get_wgpu_native_device_lost(&device).now_or_never().is_some()
        })
    } else {
        with_window_host(geometry.native_window, false, |host| {
            let _ = flight_host_sdl::make_sdl_host_gl_context_current(host);
        }, |_| ());
        false
    };
    if lost { geometry.report_context_loss(); }
    return geometry.context_lost.swap(false, Ordering::AcqRel);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_restore_gl(geometry: *const DesktopWindowGeometry) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }).filter(|geometry| !geometry.winit) else { return false };
    let restored = with_sdl_host_mut(geometry.native_window, |host| flight_host_sdl::restore_sdl_host_gl_context(host).is_ok())
        .unwrap_or(false);
    // Flight reports the loss it is restoring before it replaces the context. The adapter has already
    // handled that loss, so the report must not start a second one.
    if restored { geometry.context_lost.store(false, Ordering::Release); }
    restored
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_force_context_loss(geometry: *const DesktopWindowGeometry) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if geometry.winit {
        let Some(device) = geometry.wgpu_device() else { return false };
        device.device.destroy();
    } else {
        // GL provides no portable way to request a physical reset. Exercise the same notification seam.
        geometry.report_context_loss();
    }
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_take_drop_file(
    geometry: *const DesktopWindowGeometry, destination: *mut u8, capacity: i32,
) -> i32 {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return 0 };
    let Ok(mut paths) = geometry.file_drops.pending.lock() else { return 0 };
    let Some(path) = paths.front() else { return 0 };
    let length = path.len() as i32;
    if destination.is_null() || capacity < length { return length; }
    unsafe { std::ptr::copy_nonoverlapping(path.as_ptr(), destination, path.len()) };
    paths.pop_front();
    length
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_take_notification(geometry: *const DesktopWindowGeometry) -> i32 {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return 0 };
    let Ok(mut pending) = geometry.notifications.pending.lock() else { return 0 };
    i32::from(pending.pop_front().unwrap_or(0))
}

/// Copies the logical window bounds into a caller-owned 16-byte record.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_read(
    geometry: *const DesktopWindowGeometry,
    destination: *mut u8,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if destination.is_null() {
        return false;
    }

    let mut bounds = WindowBounds::default();
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        (geometry.host.geometry.as_ref().unwrap().get_bounds)(&mut bounds, &geometry.window);
    }));
    if result.is_err() {
        return false;
    }
    let bytes = unsafe { std::slice::from_raw_parts_mut(destination, 16) };
    for (output, value) in bytes.chunks_exact_mut(4).zip([bounds.x, bounds.y, bounds.width, bounds.height]) {
        output.copy_from_slice(&(value.round() as i32).to_le_bytes());
    }
    return true;
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_resize(
    geometry: *const DesktopWindowGeometry,
    width: i32,
    height: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        (geometry.host.geometry.as_ref().unwrap().set_size)(&geometry.window, width as f32, height as f32);
    }))
    .is_ok();
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_active(geometry: *const DesktopWindowGeometry) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        geometry.host.focus.as_ref()
            .and_then(|focus| flight_sdk::get_window_focus_state(focus, &geometry.window))
            .unwrap_or(false)
    })).unwrap_or(false);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_fullscreen(geometry: *const DesktopWindowGeometry) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        geometry.host.fullscreen.as_ref()
            .and_then(|fullscreen| flight_sdk::get_window_fullscreen_state(fullscreen, &geometry.window))
            .unwrap_or(false)
    })).unwrap_or(false);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_title(
    geometry: *const DesktopWindowGeometry,
    title: *const u8,
    length: u32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    let Some(appearance) = geometry.host.appearance.as_ref() else { return false };
    if title.is_null() && length != 0 { return false; }
    let bytes = if length == 0 { &[] } else { unsafe { std::slice::from_raw_parts(title, length as usize) } };
    let Ok(title) = std::str::from_utf8(bytes) else { return false; };
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        (appearance.set_title)(&geometry.window, title);
    })).is_ok();
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_text_input_rect(
    geometry: *const DesktopWindowGeometry,
    x: i32,
    y: i32,
    width: i32,
    height: i32,
) {
    let Some(window) = (unsafe { geometry.as_ref() }) else { return };
    if window.winit || (width >= 0 && height >= 0) {
        let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| unsafe {
            openfl_desktop_window_text_input_area(geometry, x, y, width, height)
        }));
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_command(
    geometry: *const DesktopWindowGeometry,
    command: u32,
    first: i32,
    second: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    let host = &geometry.host;
    let window = &geometry.window;
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        match command {
            0 => (host.geometry.as_ref()?.set_position)(window, first as f32, second as f32),
            1 => (host.focus.as_ref()?.focus)(window),
            2 => {
                let fullscreen = host.fullscreen.as_ref()?;
                let exclusive = first != 0 && geometry.winit && geometry.winit_display_mode.borrow().as_ref()
                    .is_some_and(|(screen, mode)| {
                        super::openfl_desktop_display::winit_current_screen(geometry) == Some(*screen)
                            && fullscreen.set_exclusive_fullscreen.as_ref()
                                .is_some_and(|apply| apply(window, *screen, mode))
                    });
                if !exclusive { (fullscreen.set_fullscreen)(window, first != 0); }
            }
            3 => {
                let visible = host.visibility.as_ref()?;
                if first != 0 { (visible.show)(window); } else { (visible.hide)(window); }
            }
            4 => (host.state.as_ref()?.minimize)(window),
            5 => (host.state.as_ref()?.maximize)(window),
            6 => (host.state.as_ref()?.restore)(window),
            7 => (host.size_constraints.as_ref()?.set_minimum_size)(window, first as f32, second as f32),
            8 => (host.size_constraints.as_ref()?.set_maximum_size)(window, first as f32, second as f32),
            9 => (host.size_constraints.as_ref()?.set_resizable.as_ref()?)(window, first != 0),
            10 => if !geometry.set_cursor(first) { return None; },
            11 => {
                let mut requests = geometry.close_requests.borrow_mut();
                if requests.is_none() {
                    let subscribe = host.lifecycle.as_ref()?.subscribe_close.as_ref()?;
                    let pending = Arc::new(AtomicU32::new(0));
                    let queued = pending.clone();
                    // Hold the native close until OpenFL can offer it to listeners outside the pump.
                    let unsubscribe = subscribe(Arc::new(move || {
                        let _ = queued.fetch_update(Ordering::Relaxed, Ordering::Relaxed,
                            |count| Some(count.saturating_add(1)));
                        true
                    }), Arc::new(|| {}));
                    *requests = Some(DesktopCloseRequests { pending, unsubscribe });
                }
            }
            12 => {
                let requests = geometry.close_requests.borrow();
                requests.as_ref()?.pending.fetch_update(Ordering::Relaxed, Ordering::Relaxed,
                    |count| count.checked_sub(1)).ok()?;
            }
            13 => geometry.set_decorated(first != 0)?,
            14 => if !geometry.warp_mouse(first, second) { return None; },
            _ => return None,
        }
        return Some(());
    })).ok().flatten().is_some();
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_geometry_free(geometry: *mut DesktopWindowGeometry) {
    if !geometry.is_null() {
        drop(unsafe { Box::from_raw(geometry) });
    }
}

// Flight shares one native event loop between the windows of a backend. SDL's loop lives while
// any SDL window does, so SDL shuts down with the last window as before. Winit refuses a second
// event loop for the life of the process, so its loop is kept until the process exits.
thread_local! {
    static SDL_EVENT_LOOP: std::cell::Cell<(*mut crate::FfiNativeEventLoopHandle, usize)> =
        const { std::cell::Cell::new((std::ptr::null_mut(), 0)) };
    static WINIT_EVENT_LOOP: std::cell::Cell<*mut crate::FfiNativeEventLoopHandle> =
        const { std::cell::Cell::new(std::ptr::null_mut()) };
}

/// Creates an SDL host as one window of the thread's shared SDL native event loop.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_create_sdl_host(
    options: *const flight_host_sdl::SdlHostOptions,
) -> *mut crate::FfiSdlGlHostHandle {
    let (mut event_loop, count) = SDL_EVENT_LOOP.with(|cell| cell.get());
    if event_loop.is_null() {
        event_loop = unsafe { crate::flight_create_sdl_native_event_loop() };
        if event_loop.is_null() {
            return std::ptr::null_mut();
        }
    }
    let host = unsafe { crate::flight_create_sdl_host_on_native_event_loop(event_loop, options) };
    let count = if host.is_null() { count } else { count + 1 };
    if count == 0 && unsafe { crate::flight_destroy_native_event_loop(event_loop) } {
        event_loop = std::ptr::null_mut();
    }
    SDL_EVENT_LOOP.with(|cell| cell.set((event_loop, count)));
    host
}

/// Destroys an SDL host made by `openfl_desktop_create_sdl_host`, and the shared loop after its last window.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_destroy_sdl_host(host: *mut crate::FfiSdlGlHostHandle) {
    unsafe { crate::flight_destroy_sdl_host(host) };
    let (mut event_loop, count) = SDL_EVENT_LOOP.with(|cell| cell.get());
    let count = count.saturating_sub(1);
    if count == 0 && !event_loop.is_null() && unsafe { crate::flight_destroy_native_event_loop(event_loop) } {
        event_loop = std::ptr::null_mut();
    }
    SDL_EVENT_LOOP.with(|cell| cell.set((event_loop, count)));
}

/// Creates a Winit host as one window of the process's shared Winit native event loop. The host is
/// released with `flight_destroy_winit_host`, which leaves the shared loop alive.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_create_winit_host(
    title: *const std::ffi::c_char,
    width: u32,
    height: u32,
    visible: bool,
    power_preference: u32,
) -> *mut crate::FfiWinitHostHandle {
    let mut event_loop = WINIT_EVENT_LOOP.with(|cell| cell.get());
    if event_loop.is_null() {
        event_loop = unsafe { crate::flight_create_winit_native_event_loop() };
        if event_loop.is_null() {
            return std::ptr::null_mut();
        }
        WINIT_EVENT_LOOP.with(|cell| cell.set(event_loop));
    }
    let window = unsafe {
        crate::flight_create_winit_native_window(event_loop, title, width, height, visible, power_preference, std::ptr::null_mut())
    };
    if window.is_null() {
        return std::ptr::null_mut();
    }
    // The entry does not own the loop, so destroying the host keeps the loop for later windows.
    let pointer = Box::into_raw(Box::new(crate::FfiWinitHostEntry {
        magic: std::cell::Cell::new(crate::FFI_WINIT_LEGACY_MAGIC),
        created_thread: std::thread::current().id(),
        event_loop: std::cell::Cell::new(std::ptr::null_mut()),
        window: std::cell::Cell::new(window),
    }));
    let Some(token) = crate::ffi_tag_direct_handle(pointer, crate::FFI_WINIT_HOST_TOKEN_TAG) else {
        let _ = unsafe { crate::flight_destroy_native_window(window) };
        unsafe { drop(Box::from_raw(pointer)) };
        return std::ptr::null_mut();
    };
    std::ptr::without_provenance_mut(token)
}

/// Pumps one Winit host made by `openfl_desktop_create_winit_host` without pumping or ending its
/// sibling windows. Returns 0 to continue, 1 once the window has exited, and 2 for an invalid host,
/// a reentrant call or a backend failure, as `flight_pump_winit_host` does.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_pump_winit_host(host: *mut crate::FfiWinitHostHandle) -> u32 {
    let Some(entry) = crate::ffi_find_winit_host(host.addr()) else { return 2 };
    if !entry.event_loop.get().is_null() {
        return unsafe { crate::flight_pump_winit_host(host, std::ptr::null_mut()) };
    }
    crate::ffi_pump_one_native_window(entry.window.get()).map_or(2, |(status, _)| status)
}
