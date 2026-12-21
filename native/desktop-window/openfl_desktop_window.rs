use std::cell::RefCell;
use std::collections::VecDeque;
use std::ffi::{CStr, CString, c_char, c_void};
use std::sync::{Arc, Mutex};
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};

use flight_sdk::{AppLifecycleState, AppUnsubscribe, AppWindow, HostInputFocusCapability, HostLifecycleCapability,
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

/// Makes the SDL window transparent where the platform composites windows, with an alpha channel in its GL
/// framebuffer (Lime's `transparent` window attribute).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_request_sdl_transparent(
    options: *mut flight_host_sdl::SdlHostOptions,
) {
    let Some(options) = (unsafe { options.as_mut() }) else { return };
    options.transparent = true;
    let context = options.gl_context_options.get_or_insert_default();
    let attributes = context.context_attributes.get_or_insert_default();
    attributes.alpha = Some(true);
}

unsafe extern "C" {
    fn SDL_OpenURL(url: *const c_char) -> bool;
    fn SDL_CreateSystemCursor(id: i32) -> *mut c_void;
    fn SDL_SetCursor(cursor: *mut c_void) -> bool;
    fn SDL_DestroyCursor(cursor: *mut c_void);
    fn SDL_CreateSurfaceFrom(width: i32, height: i32, format: u32, pixels: *mut c_void, pitch: i32) -> *mut c_void;
    fn SDL_DestroySurface(surface: *mut c_void);
    fn SDL_SetWindowIcon(window: *mut c_void, icon: *mut c_void) -> bool;
    fn SDL_ShowCursor() -> bool;
    fn SDL_HideCursor() -> bool;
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
    drops: DesktopDrops,
    notifications: DesktopWindowNotifications,
    context_lost: Arc<AtomicBool>,
    // Winit mouse lock as requested by the app. It survives focus loss; the grab follows focus.
    mouse_lock_requested: Arc<AtomicBool>,
    render_loss_subscription: RefCell<Option<AppUnsubscribe>>,
    // A fullscreen change SDL did not apply before SDL_SyncWindow gave up, as on X11 without a window manager. It is
    // reported as applied, as SDL 2 reported a request, until SDL's own flags agree with it.
    pending_fullscreen: std::cell::Cell<Option<bool>>,
    // The last cursor made from an image, which cursor style 12 shows again, owned here
    custom_cursor: std::cell::Cell<*mut c_void>,
    // Whether the window keeps out of minimizing when it loses focus in exclusive fullscreen
    keep_on_focus_loss: std::cell::Cell<bool>,
}

struct DesktopCloseRequests {
    pending: Arc<AtomicU32>,
    unsubscribe: AppUnsubscribe,
}

// The parts of drops on the window in order, as Lime's drop event types: 0 a file, 1 text, 2 the start and 3 the end.
struct DesktopDrops {
    pending: Arc<Mutex<VecDeque<(u8, String)>>>,
    // Winit reports only files, so the files it reports between two reads are one drop, which a read closes.
    open: Arc<AtomicBool>,
    unsubscribe: AppUnsubscribe,
}

const DROP_FILE: u8 = 0;
const DROP_TEXT: u8 = 1;
const DROP_BEGIN: u8 = 2;
const DROP_COMPLETE: u8 = 3;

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
                10 => "not-allowed",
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
        // The last cursor made from an image
        if style == 12 {
            let custom = self.custom_cursor.get();
            return !custom.is_null() && unsafe { SDL_SetCursor(custom) && SDL_ShowCursor() };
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
    geometry.mouse_lock_requested.load(Ordering::Acquire)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_set_mouse_lock(
    geometry: *const DesktopWindowGeometry, enabled: bool,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if geometry.winit {
        return geometry.set_winit_mouse_lock(enabled);
    }
    // On the creator thread Flight's SDL pointer lock applies relative mouse mode in the call (902aa13c).
    let applied = with_window_host(geometry.native_window, false, |host| {
        let lock = flight_host_sdl::get_sdl_host_input_pointer_lock_capability(host);
        if enabled {
            let target = flight_host_sdl::get_sdl_host_pointer_lock_target(host).read().unwrap();
            (lock.request)(&target).now_or_never()
                .is_some_and(|outcome| outcome.reason == flight_sdk::InputPointerLockRequestReason::Ok)
        } else {
            (lock.exit)().now_or_never()
                .is_some_and(|outcome| outcome.reason == flight_sdk::InputPointerLockExitReason::Ok)
        }
    }, |_| false).unwrap_or(false);
    if applied { geometry.mouse_lock_requested.store(enabled, Ordering::Release); }
    applied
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
        (self.drops.unsubscribe)();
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
        let custom = self.custom_cursor.replace(std::ptr::null_mut());
        if !custom.is_null() { unsafe { SDL_DestroyCursor(custom) }; }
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
    drops: AppUnsubscribe,
    focus: &HostInputFocusCapability,
    target: &Ref<InputTargetHandle>,
    notification: Arc<dyn Fn(&'static str) + Send + Sync>,
    app_notices: AppUnsubscribe,
    native_placement: bool,
) -> [AppUnsubscribe; 2] {
    let target = target.read().unwrap();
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
    [drops, Arc::new(move || { for release in &releases { release(); } })]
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
    dropped: Arc<dyn Fn(u8, &str) + Send + Sync>,
    drop_open: &Arc<AtomicBool>,
    notification: Arc<dyn Fn(&'static str) + Send + Sync>,
    mouse_lock_requested: &Arc<AtomicBool>,
) -> Option<(HostWindowCapabilities, [AppUnsubscribe; 2])> {
    with_window_host(window, winit,
        |host| {
            let capabilities = flight_host_sdl::get_sdl_host_window_capabilities(host);
            let dropped = Arc::clone(&dropped);
            let drops = host.on_drop(Arc::new(move |kind, text| {
                dropped(match kind {
                    flight_host_sdl::contract::SdlHostDropKind::File => DROP_FILE,
                    flight_host_sdl::contract::SdlHostDropKind::Text => DROP_TEXT,
                    flight_host_sdl::contract::SdlHostDropKind::Begin => DROP_BEGIN,
                    flight_host_sdl::contract::SdlHostDropKind::Complete => DROP_COMPLETE,
                }, text);
            }));
            let releases = subscribe_window(capabilities, drops,
                flight_host_sdl::get_sdl_host_input_focus_capability(host),
                flight_host_sdl::get_sdl_host_pointer_lock_target(host),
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
            let drops = {
                let dropped = Arc::clone(&dropped);
                let open = Arc::clone(drop_open);
                let target = flight_host_winit::get_winit_host_input_target(host).read().unwrap();
                (flight_host_winit::get_winit_host_input_drop_file_capability(host).subscribe)(&target, Arc::new(move |path| {
                    if !open.swap(true, Ordering::AcqRel) { dropped(DROP_BEGIN, ""); }
                    dropped(DROP_FILE, path);
                }))
            };
            let [drop_file, notices] = subscribe_window(capabilities, drops,
                flight_host_winit::get_winit_host_input_focus_capability(host),
                flight_host_winit::get_winit_host_input_target(host),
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
        let dropped = Arc::new(move |kind: u8, text: &str| {
            // A file without a path is not reported, as before; the start and the end carry no text
            if (kind == DROP_FILE && text.is_empty()) || text.len() >= i32::MAX as usize { return; }
            if let Some(queue) = queue.upgrade() && let Ok(mut parts) = queue.lock() {
                parts.push_back((kind, text.to_owned()));
            }
        });
        let drop_open = Arc::new(AtomicBool::new(false));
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
            find_window(window, winit, dropped, &drop_open, notification, &mouse_lock_requested)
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
            drops: DesktopDrops { pending, open: drop_open, unsubscribe },
            notifications: DesktopWindowNotifications { pending: notifications, unsubscribe: unsubscribe_notifications },
            context_lost,
            mouse_lock_requested,
            render_loss_subscription: RefCell::new(render_loss_subscription),
            pending_fullscreen: std::cell::Cell::new(None),
            custom_cursor: std::cell::Cell::new(std::ptr::null_mut()),
            keep_on_focus_loss: std::cell::Cell::new(false),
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

/// Takes the next part of a drop on the window: its type (0 a file, 1 text, 2 the start, 3 the end) in the first byte,
/// then the file's path or the text. Returns the length it needs, 0 when nothing is pending, and copies nothing while
/// `capacity` is short of it.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_take_drop(
    geometry: *const DesktopWindowGeometry, destination: *mut u8, capacity: i32,
) -> i32 {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return 0 };
    let Ok(mut parts) = geometry.drops.pending.lock() else { return 0 };
    if parts.is_empty() && geometry.drops.open.swap(false, Ordering::AcqRel) {
        parts.push_back((DROP_COMPLETE, String::new()));
    }
    let Some((kind, text)) = parts.front() else { return 0 };
    let length = text.len() as i32 + 1;
    if destination.is_null() || capacity < length { return length; }
    unsafe {
        *destination = *kind;
        std::ptr::copy_nonoverlapping(text.as_ptr(), destination.add(1), text.len());
    }
    parts.pop_front();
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
        // An SDL window says what SDL has applied, as Lime reads SDL_GetWindowFlags; Flight's own state follows only
        // once the window's events have been pumped
        if let Some(window) = geometry.sdl_window() {
            unsafe extern "C" { fn SDL_GetWindowFlags(window: *mut c_void) -> u64; }
            const SDL_WINDOW_FULLSCREEN: u64 = 0x1;
            let applied = unsafe { SDL_GetWindowFlags(window) } & SDL_WINDOW_FULLSCREEN != 0;
            return match geometry.pending_fullscreen.get() {
                Some(requested) if requested != applied => requested,
                _ => { geometry.pending_fullscreen.set(None); applied }
            };
        }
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
                // An SDL window given a display mode enters exclusive fullscreen at it. Flight's fullscreen command
                // clears the window's mode first, which is desktop fullscreen, so that window is set fullscreen
                // directly and Flight follows SDL's enter-fullscreen event.
                let sdl_mode = first != 0 && !geometry.winit && geometry.display_mode.get().is_some();
                if !exclusive && !sdl_mode { (fullscreen.set_fullscreen)(window, first != 0); }
                // Flight queues the change for its next pump, and SDL 3 applies it asynchronously on X11. An SDL
                // window is given it now and waited for, so it reads back the state it was given at once, as SDL 2
                // did. Flight's queued command then finds it applied.
                if let Some(sdl) = geometry.sdl_window() {
                    unsafe extern "C" {
                        fn SDL_SetWindowFullscreenMode(window: *mut c_void, mode: *const c_void) -> bool;
                        fn SDL_SetWindowFullscreen(window: *mut c_void, fullscreen: bool) -> bool;
                        fn SDL_SyncWindow(window: *mut c_void) -> bool;
                    }
                    let requested = exclusive
                        || (sdl_mode && unsafe { SDL_SetWindowFullscreen(sdl, true) })
                        || (!sdl_mode && unsafe { SDL_SetWindowFullscreenMode(sdl, std::ptr::null()) }
                            && unsafe { SDL_SetWindowFullscreen(sdl, first != 0) });
                    let applied = !requested || unsafe { SDL_SyncWindow(sdl) };
                    geometry.pending_fullscreen.set(if applied { None } else { Some(first != 0) });
                }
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

// Window stacking, moving and resizing on X11, through the window manager's EWMH messages, as native-desktop 1.2.2
// does them (MIT): libX11 is loaded at run time, as an X11 host already has it.
#[cfg(target_os = "linux")]
mod x11_window_control {
    use std::ffi::{CStr, c_char, c_long, c_ulong, c_void};
    use std::sync::OnceLock;

    unsafe extern "C" {
        fn SDL_LoadObject(path: *const c_char) -> *mut c_void;
        fn SDL_LoadFunction(library: *mut c_void, name: *const c_char) -> Option<unsafe extern "C" fn()>;
    }

    #[repr(C)]
    #[derive(Clone, Copy)]
    struct ClientMessage {
        kind: i32,
        serial: c_ulong,
        send_event: i32,
        display: *mut c_void,
        window: c_ulong,
        message_type: c_ulong,
        format: i32,
        data: [c_long; 5],
    }

    #[repr(C)]
    union Event {
        client_message: ClientMessage,
        padding: [c_long; 24],
    }

    struct Library {
        intern_atom: unsafe extern "C" fn(*mut c_void, *const c_char, i32) -> c_ulong,
        default_root_window: unsafe extern "C" fn(*mut c_void) -> c_ulong,
        send_event: unsafe extern "C" fn(*mut c_void, c_ulong, i32, c_long, *mut Event) -> i32,
        flush: unsafe extern "C" fn(*mut c_void) -> i32,
        ungrab_pointer: unsafe extern "C" fn(*mut c_void, c_ulong) -> i32,
        lower_window: unsafe extern "C" fn(*mut c_void, c_ulong) -> i32,
        query_pointer: unsafe extern "C" fn(*mut c_void, c_ulong, *mut c_ulong, *mut c_ulong, *mut i32, *mut i32, *mut i32, *mut i32, *mut u32) -> i32,
        change_property: unsafe extern "C" fn(*mut c_void, c_ulong, c_ulong, c_ulong, i32, i32, *const u8, i32) -> i32,
        delete_property: unsafe extern "C" fn(*mut c_void, c_ulong, c_ulong) -> i32,
        get_window_property: unsafe extern "C" fn(*mut c_void, c_ulong, c_ulong, c_long, c_long, i32, c_ulong, *mut c_ulong, *mut i32,
            *mut c_ulong, *mut c_ulong, *mut *mut u8) -> i32,
        free: unsafe extern "C" fn(*mut c_void) -> i32,
    }

    unsafe impl Send for Library {}
    unsafe impl Sync for Library {}

    fn library() -> Option<&'static Library> {
        static LIBRARY: OnceLock<Option<Library>> = OnceLock::new();
        LIBRARY.get_or_init(|| unsafe {
            let handle = SDL_LoadObject(c"libX11.so.6".as_ptr());
            if handle.is_null() { return None; }
            let symbol = |name: &CStr| SDL_LoadFunction(handle, name.as_ptr());
            Some(Library {
                intern_atom: std::mem::transmute(symbol(c"XInternAtom")?),
                default_root_window: std::mem::transmute(symbol(c"XDefaultRootWindow")?),
                send_event: std::mem::transmute(symbol(c"XSendEvent")?),
                flush: std::mem::transmute(symbol(c"XFlush")?),
                ungrab_pointer: std::mem::transmute(symbol(c"XUngrabPointer")?),
                lower_window: std::mem::transmute(symbol(c"XLowerWindow")?),
                query_pointer: std::mem::transmute(symbol(c"XQueryPointer")?),
                change_property: std::mem::transmute(symbol(c"XChangeProperty")?),
                delete_property: std::mem::transmute(symbol(c"XDeleteProperty")?),
                get_window_property: std::mem::transmute(symbol(c"XGetWindowProperty")?),
                free: std::mem::transmute(symbol(c"XFree")?),
            })
        }).as_ref()
    }

    const CLIENT_MESSAGE: i32 = 33;
    const SUBSTRUCTURE_REDIRECT_MASK: c_long = 1 << 20;
    const SUBSTRUCTURE_NOTIFY_MASK: c_long = 1 << 19;
    const BUTTON1_MASK: u32 = 1 << 8;

    // A message to the window manager about the window, sent to the root window as EWMH asks
    fn send(display: *mut c_void, window: u64, atom: &CStr, data: [c_long; 5]) -> bool {
        let Some(x11) = library() else { return false };
        unsafe {
            let root = (x11.default_root_window)(display);
            let mut event = Event { padding: [0; 24] };
            event.client_message = ClientMessage {
                kind: CLIENT_MESSAGE, serial: 0, send_event: 0, display, window: window as c_ulong,
                message_type: (x11.intern_atom)(display, atom.as_ptr(), 0), format: 32, data,
            };
            let sent = (x11.send_event)(display, root, 0, SUBSTRUCTURE_REDIRECT_MASK | SUBSTRUCTURE_NOTIFY_MASK, &mut event) != 0;
            (x11.flush)(display);
            sent
        }
    }

    // _NET_RESTACK_WINDOW: the source (2 for an application acting for the user), the sibling, Above (0) or Below (1)
    pub fn restack(display: *mut c_void, window: u64, sibling: u64, below: bool) -> bool {
        sibling != 0 && sibling != window && send(display, window, c"_NET_RESTACK_WINDOW", [2, sibling as c_long, below as c_long, 0, 0])
    }

    // The decoration hint GTK window managers read for a light or dark frame, as Lime 8.4's WindowAppearance.cpp
    // sets it (MIT): _GTK_THEME_VARIANT, removed for the system's own (0), "light" (1) or "dark" (2)
    pub fn set_appearance(display: *mut c_void, window: u64, appearance: i32) -> bool {
        let Some(x11) = library() else { return false };
        unsafe {
            let property = (x11.intern_atom)(display, c"_GTK_THEME_VARIANT".as_ptr(), 0);
            if appearance == 0 {
                (x11.delete_property)(display, window as c_ulong, property);
            } else {
                let theme: &[u8] = if appearance == 2 { b"dark" } else { b"light" };
                let utf8 = (x11.intern_atom)(display, c"UTF8_STRING".as_ptr(), 0);
                (x11.change_property)(display, window as c_ulong, property, utf8, 8, 0, theme.as_ptr(), theme.len() as i32);
            }
            (x11.flush)(display);
        }
        true
    }

    pub fn appearance(display: *mut c_void, window: u64) -> i32 {
        let Some(x11) = library() else { return 0 };
        unsafe {
            let property = (x11.intern_atom)(display, c"_GTK_THEME_VARIANT".as_ptr(), 0);
            let (mut kind, mut format, mut count, mut remaining, mut value) = (0, 0, 0, 0, std::ptr::null_mut());
            let mut result = 0;
            // AnyPropertyType is 0
            if (x11.get_window_property)(display, window as c_ulong, property, 0, 16, 0, 0, &mut kind, &mut format, &mut count,
                &mut remaining, &mut value) == 0 && !value.is_null() && format == 8 {
                let text = std::slice::from_raw_parts(value, count as usize);
                if text == b"dark" { result = 2; }
                if text == b"light" { result = 1; }
            }
            if !value.is_null() { (x11.free)(value.cast()); }
            result
        }
    }

    pub fn lower(display: *mut c_void, window: u64) -> bool {
        let Some(x11) = library() else { return false };
        unsafe {
            (x11.lower_window)(display, window as c_ulong);
            (x11.flush)(display);
        }
        true
    }

    // _NET_WM_MOVERESIZE: where the pointer is, the direction (0 to 7 for the edges and corners from the top left,
    // clockwise, and 8 to move), the button and the source. The window manager then follows the pointer, which
    // needs the first button down.
    pub fn move_resize(display: *mut c_void, window: u64, direction: c_long) -> bool {
        let Some(x11) = library() else { return false };
        let (root_x, root_y) = unsafe {
            let mut root = (x11.default_root_window)(display);
            let (mut child, mut root_x, mut root_y, mut window_x, mut window_y, mut mask) = (0, 0, 0, 0, 0, 0u32);
            if (x11.query_pointer)(display, root, &mut root, &mut child, &mut root_x, &mut root_y, &mut window_x, &mut window_y, &mut mask) == 0
                || mask & BUTTON1_MASK == 0 { return false; }
            // SDL holds the pointer while a button is down, which would keep it from the window manager
            (x11.ungrab_pointer)(display, 0);
            (root_x, root_y)
        };
        send(display, window, c"_NET_WM_MOVERESIZE", [root_x as c_long, root_y as c_long, direction, 1, 1])
    }
}

// The window's native handle, its display, and the kind of handle, numbered as Lime's WindowHandleType numbers them
// (0 none, 1 Windows, 2 Cocoa, 3 X11, 4 Wayland), for SDL and Winit hosts alike
fn native_handles(geometry: &DesktopWindowGeometry) -> Option<(u64, u64, i32)> {
    use raw_window_handle::{HasDisplayHandle, HasWindowHandle, RawDisplayHandle, RawWindowHandle};
    fn read(window: RawWindowHandle, display: Option<RawDisplayHandle>) -> Option<(u64, u64, i32)> {
        let display_pointer = |display: Option<RawDisplayHandle>| -> u64 {
            match display {
                Some(RawDisplayHandle::Xlib(xlib)) => xlib.display.map_or(0, |pointer| pointer.as_ptr() as u64),
                Some(RawDisplayHandle::Wayland(wayland)) => wayland.display.as_ptr() as u64,
                _ => 0,
            }
        };
        match window {
            RawWindowHandle::Xlib(xlib) => Some((xlib.window as u64, display_pointer(display), 3)),
            RawWindowHandle::Xcb(xcb) => Some((u64::from(xcb.window.get()), display_pointer(display), 3)),
            RawWindowHandle::Wayland(wayland) => Some((wayland.surface.as_ptr() as u64, display_pointer(display), 4)),
            RawWindowHandle::Win32(win32) => Some((win32.hwnd.get() as u64, 0, 1)),
            RawWindowHandle::AppKit(appkit) => Some((appkit.ns_view.as_ptr() as u64, 0, 2)),
            _ => None,
        }
    }
    with_window_host(geometry.native_window, geometry.winit,
        |host| read(host.window_handle().ok()?.as_raw(), host.display_handle().ok().map(|handle| handle.as_raw())),
        |host| read(host.window_handle().ok()?.as_raw(), host.display_handle().ok().map(|handle| handle.as_raw())),
    ).flatten()
}

#[cfg(target_os = "linux")]
fn x11_window(geometry: &DesktopWindowGeometry) -> Option<(*mut c_void, u64)> {
    let (window, display, kind) = native_handles(geometry)?;
    (kind == 3 && display != 0 && window != 0).then_some((display as *mut c_void, window))
}

/// Puts the window just above (`above`) or below `other`, or at the back of all windows with no `other`, without
/// activating it. False where the window system has no way to, or did not take the request.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_order(
    geometry: *const DesktopWindowGeometry,
    other: *const DesktopWindowGeometry,
    above: bool,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    let other = unsafe { other.as_ref() };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        #[cfg(target_os = "linux")]
        {
            let Some((display, window)) = x11_window(geometry) else { return false };
            return match other {
                None => x11_window_control::lower(display, window),
                Some(other) => x11_window(other).is_some_and(|(_, sibling)| {
                    x11_window_control::restack(display, window, sibling, !above)
                }),
            };
        }
        #[allow(unreachable_code)]
        { let _ = (geometry, other, above); false }
    })).unwrap_or(false)
}

/// Hands moving (`edges` 0) or resizing from the given edges (1 top, 2 bottom, 4 left, 8 right, combined for the
/// corners) to the window manager, which follows the pointer while its first button is down
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_move_resize(geometry: *const DesktopWindowGeometry, edges: i32) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        #[cfg(target_os = "linux")]
        {
            let (top, bottom, left, right) = (edges & 1 != 0, edges & 2 != 0, edges & 4 != 0, edges & 8 != 0);
            let direction = match (top, bottom, left, right) {
                _ if edges == 0 => 8,
                (true, _, true, _) => 0,
                (true, _, _, true) => 2,
                (_, true, _, true) => 4,
                (_, true, true, _) => 6,
                (true, _, _, _) => 1,
                (_, _, _, true) => 3,
                (_, true, _, _) => 5,
                (_, _, true, _) => 7,
                _ => return false,
            };
            let Some((display, window)) = x11_window(geometry) else { return false };
            return x11_window_control::move_resize(display, window, direction);
        }
        #[allow(unreachable_code)]
        { let _ = (geometry, edges); false }
    })).unwrap_or(false)
}

/// Confines the pointer to the rectangle, in window coordinates, or frees it with a width or height of 0 or less.
/// SDL windows only.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_mouse_rect(
    geometry: *const DesktopWindowGeometry, x: i32, y: i32, width: i32, height: i32,
) -> bool {
    unsafe extern "C" {
        fn SDL_SetWindowMouseRect(window: *mut c_void, rect: *const TextInputBounds) -> bool;
    }
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let Some(window) = geometry.sdl_window() else { return false };
        let rect = TextInputBounds { x, y, width, height };
        unsafe { SDL_SetWindowMouseRect(window, if width > 0 && height > 0 { &rect } else { std::ptr::null() }) }
    })).unwrap_or(false)
}

/// Reads one value about the window or the system into `out`, as doubles in native byte order that need not be
/// aligned, and returns how many it wrote, or -1:
/// 0, the native handle, its display and its kind (see native_handles); 1, the system's theme (0 unknown,
/// 1 light, 2 dark); 2, the window's display scale; 3, the appearance the window's decorations were given (0 system,
/// 1 light, 2 dark); 4, whether SDL made the window transparent (1) or not (0); 5, the window's fullscreen as SDL 2
/// flagged it, which Lime's suite reads: 0x1 exclusive fullscreen at a display mode, 0x1001 fullscreen on the
/// desktop, 0 none; 6, whether Flight's host has the application in the background (1) or not (0), which it is
/// from the moment the background event is sent, so a frame begun then is not drawn.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_query(
    geometry: *const DesktopWindowGeometry, query: u32, out: *mut u8, capacity: i32,
) -> i32 {
    unsafe extern "C" {
        fn SDL_GetSystemTheme() -> i32;
        fn SDL_GetWindowDisplayScale(window: *mut c_void) -> f32;
    }
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return -1 };
    if out.is_null() || capacity < 3 { return -1; }
    // The values are made here and copied out unaligned: the caller's buffer may be bytes on any boundary, and a
    // slice over it would abort the process where it is not aligned for f64
    let mut values = [0.0f64; 3];
    let count = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let out = &mut values;
        match query {
            0 => {
                let (window, display, kind) = native_handles(geometry).unwrap_or((0, 0, 0));
                out[0] = window as f64;
                out[1] = display as f64;
                out[2] = f64::from(kind);
                3
            }
            1 => {
                out[0] = f64::from(unsafe { SDL_GetSystemTheme() });
                1
            }
            2 => {
                let Some(window) = geometry.sdl_window() else { return -1 };
                let scale = unsafe { SDL_GetWindowDisplayScale(window) };
                if scale <= 0.0 { return -1; }
                out[0] = f64::from(scale);
                1
            }
            4 => {
                let Some(window) = geometry.sdl_window() else { return -1 };
                unsafe extern "C" { fn SDL_GetWindowFlags(window: *mut c_void) -> u64; }
                const SDL_WINDOW_TRANSPARENT: u64 = 0x4000_0000;
                out[0] = if unsafe { SDL_GetWindowFlags(window) } & SDL_WINDOW_TRANSPARENT != 0 { 1.0 } else { 0.0 };
                1
            }
            5 => {
                let Some(window) = geometry.sdl_window() else { return -1 };
                unsafe extern "C" {
                    fn SDL_GetWindowFlags(window: *mut c_void) -> u64;
                    fn SDL_GetWindowFullscreenMode(window: *mut c_void) -> *const c_void;
                }
                const SDL_WINDOW_FULLSCREEN: u64 = 0x1;
                let fullscreen = unsafe { SDL_GetWindowFlags(window) } & SDL_WINDOW_FULLSCREEN != 0;
                // SDL 3 is in exclusive fullscreen where the window has a display mode of its own
                let exclusive = !unsafe { SDL_GetWindowFullscreenMode(window) }.is_null();
                out[0] = if !fullscreen { 0.0 } else if exclusive { f64::from(0x1) } else { f64::from(0x1001) };
                1
            }
            6 => {
                let background = with_window_host(geometry.native_window, geometry.winit,
                    |host| (flight_host_sdl::get_sdl_host_lifecycle_capability(host).get_state)() == AppLifecycleState::Background,
                    |host| (flight_host_winit::get_winit_host_lifecycle_capability(host).get_state)() == AppLifecycleState::Background,
                ).unwrap_or(false);
                out[0] = if background { 1.0 } else { 0.0 };
                1
            }
            3 => {
                #[cfg(target_os = "linux")]
                {
                    out[0] = x11_window(geometry).map_or(0.0, |(display, window)| f64::from(x11_window_control::appearance(display, window)));
                    return 1;
                }
                #[allow(unreachable_code)]
                { out[0] = 0.0; 1 }
            }
            _ => -1,
        }
    })).unwrap_or(-1);
    for (index, value) in values.iter().take(count.max(0) as usize).enumerate() {
        unsafe { std::ptr::write_unaligned(out.add(index * 8) as *mut f64, *value) };
    }
    count
}

/// Pushes an event as SDL would queue it, for Lime's suite (`lime_application_test_push_event`), which Flight's SDL
/// host then takes from the queue as it takes SDL's own: SDL 2's text editing (0x302, or 0x305 as SDL 2.0.22 gave
/// long text) to the window, with `start` and `length`, and the application's background and foreground events
/// (0x101 to 0x106, which SDL 3 numbers as SDL 2 did). Returns false for other events.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_push_event(
    geometry: *const DesktopWindowGeometry, event_type: i32, start: i32, length: i32, text: *const u8, text_length: i32,
) -> bool {
    unsafe extern "C" {
        fn SDL_PushEvent(event: *mut c_void) -> bool;
        fn SDL_GetWindowID(window: *mut c_void) -> u32;
    }
    // The text an event points to is SDL's caller's, so it lives until the next push
    static TEXT: std::sync::Mutex<Option<std::ffi::CString>> = std::sync::Mutex::new(None);
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let mut event = [0u8; 128];
        match event_type {
            0x101..=0x106 => {
                event[..4].copy_from_slice(&(event_type as u32).to_ne_bytes());
            }
            0x302 | 0x305 => {
                let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
                let Some(window) = geometry.sdl_window() else { return false };
                if text.is_null() && text_length != 0 { return false; }
                let bytes = if text_length <= 0 { &[][..] } else { unsafe { std::slice::from_raw_parts(text, text_length as usize) } };
                let Ok(owned) = std::ffi::CString::new(bytes.to_vec()) else { return false };
                let Ok(mut held) = TEXT.lock() else { return false };
                // SDL_TextEditingEvent: type, reserved, timestamp, windowID, text, start, length
                const SDL_EVENT_TEXT_EDITING: u32 = 0x302;
                event[..4].copy_from_slice(&SDL_EVENT_TEXT_EDITING.to_ne_bytes());
                event[16..20].copy_from_slice(&unsafe { SDL_GetWindowID(window) }.to_ne_bytes());
                event[24..32].copy_from_slice(&(owned.as_ptr() as usize as u64).to_ne_bytes());
                event[32..36].copy_from_slice(&start.to_ne_bytes());
                event[36..40].copy_from_slice(&length.to_ne_bytes());
                *held = Some(owned);
            }
            _ => return false,
        }
        unsafe { SDL_PushEvent(event.as_mut_ptr().cast()) }
    })).unwrap_or(false)
}

/// Asks for light (1) or dark (2) window decorations, or the system's own (0). On X11 a hint that window managers
/// may ignore. False where there is no way to ask.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_set_appearance(geometry: *const DesktopWindowGeometry, appearance: i32) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if !(0..=2).contains(&appearance) { return false; }
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        #[cfg(target_os = "linux")]
        {
            let Some((display, window)) = x11_window(geometry) else { return false };
            return x11_window_control::set_appearance(display, window, appearance);
        }
        #[allow(unreachable_code)]
        { let _ = (geometry, appearance); false }
    })).unwrap_or(false)
}

/// Grabs the keyboard for the window, so system shortcuts reach it, or lets it go. SDL windows only.
/// Makes a cursor of RGBA pixels with its hot spot and shows it, as `SDL_CreateColorCursor` does; cursor style 12
/// shows it again. SDL windows only: Winit reports it unsupported.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_custom_cursor(
    geometry: *const DesktopWindowGeometry, pixels: *const u8, width: i32, height: i32, stride: i32, hot_x: i32, hot_y: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if pixels.is_null() || width <= 0 || height <= 0 || stride < width * 4 { return false; }
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let Some(_) = geometry.sdl_window() else { return false };
        unsafe extern "C" {
            fn SDL_CreateSurfaceFrom(width: i32, height: i32, format: u32, pixels: *mut c_void, pitch: i32) -> *mut c_void;
            fn SDL_DestroySurface(surface: *mut c_void);
            fn SDL_CreateColorCursor(surface: *mut c_void, hot_x: i32, hot_y: i32) -> *mut c_void;
        }
        // SDL_PIXELFORMAT_RGBA32, bytes in R, G, B, A order; SDL premultiplies what X11 needs
        const SDL_PIXELFORMAT_RGBA32: u32 = if cfg!(target_endian = "little") { 0x16762004 } else { 0x16462004 };
        let surface = unsafe { SDL_CreateSurfaceFrom(width, height, SDL_PIXELFORMAT_RGBA32, pixels as *mut c_void, stride) };
        if surface.is_null() { return false; }
        let cursor = unsafe { SDL_CreateColorCursor(surface, hot_x, hot_y) };
        unsafe { SDL_DestroySurface(surface) };
        if cursor.is_null() { return false; }
        // The new cursor is shown before the last is freed, which SDL would otherwise replace with its default
        unsafe { SDL_SetCursor(cursor); SDL_ShowCursor(); }
        let previous = geometry.custom_cursor.replace(cursor);
        if !previous.is_null() { unsafe { SDL_DestroyCursor(previous) }; }
        true
    })).unwrap_or(false);
}

/// Whether the window minimizes when it loses focus in exclusive fullscreen: `value` 0 or 1 sets it, and the window
/// that has focus applies it to SDL's hint, as every window does again when it gains focus (`value` -1). Returns
/// the setting.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_minimize_on_focus_loss(geometry: *const DesktopWindowGeometry, value: i32) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return true };
    if value >= 0 { geometry.keep_on_focus_loss.set(value == 0); }
    let minimize = !geometry.keep_on_focus_loss.get();
    let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let Some(window) = geometry.sdl_window() else { return };
        unsafe extern "C" {
            fn SDL_GetKeyboardFocus() -> *mut c_void;
            fn SDL_SetHint(name: *const c_char, value: *const c_char) -> bool;
        }
        if unsafe { SDL_GetKeyboardFocus() } == window {
            let hint = if minimize { c"auto" } else { c"0" };
            unsafe { SDL_SetHint(c"SDL_VIDEO_MINIMIZE_ON_FOCUS_LOSS".as_ptr(), hint.as_ptr()) };
        }
    }));
    minimize
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_keyboard_grab(geometry: *const DesktopWindowGeometry, grab: bool) -> bool {
    unsafe extern "C" {
        fn SDL_SetWindowKeyboardGrab(window: *mut c_void, grabbed: bool) -> bool;
    }
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let Some(window) = geometry.sdl_window() else { return false };
        unsafe { SDL_SetWindowKeyboardGrab(window, grab) }
    })).unwrap_or(false)
}
