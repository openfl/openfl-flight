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
use flight_host_platform_native::desktop::{DesktopTheme, DesktopWindow, DropPart, NativeWakeHandle, PointerRectangle, ResizeEdge,
    StackPosition};

// Flight's desktop window operations on the window's SDL or Winit host. Reads borrow the host shared, so they also
// work while Flight's pump holds it so; changes borrow it alone.
fn with_desktop<T>(geometry: &DesktopWindowGeometry, call: impl FnOnce(&dyn DesktopWindow) -> T) -> Option<T> {
    // One of the two runs, so the call moves into whichever does.
    let call = std::cell::Cell::new(Some(call));
    with_window_host(geometry.native_window, geometry.winit,
        |host| call.take().map(|call| call(host)), |host| call.take().map(|call| call(host))).flatten()
}

fn with_desktop_mut<T>(geometry: &DesktopWindowGeometry, call: impl FnOnce(&mut dyn DesktopWindow) -> T) -> Option<T> {
    if geometry.winit {
        let entry = crate::ffi_find_winit_host(geometry.native_window.addr())?;
        return crate::ffi_with_winit_host_mut(entry, |host| Some(call(host)));
    }
    with_sdl_host_mut(geometry.native_window, |host| call(host))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_request_sdl_stencil(
    options: *mut flight_host_sdl::SdlHostOptions,
) {
    let Some(options) = (unsafe { options.as_mut() }) else { return };
    let context = options.gl_context_options.get_or_insert_default();
    let attributes = context.context_attributes.get_or_insert_default();
    attributes.stencil.get_or_insert(true);
}

/// Asks for a multisampled framebuffer (4 samples), or none, as Lime's `antialiasing` window attribute asks: the pixel
/// format Lime tries first, before its basic one without samples.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_request_sdl_antialias(
    options: *mut flight_host_sdl::SdlHostOptions, antialias: bool,
) {
    let Some(options) = (unsafe { options.as_mut() }) else { return };
    options.gl_context_options.get_or_insert_default().antialias = Some(antialias);
}

/// Makes the SDL window transparent where the platform composites windows (Lime's `transparent` window attribute),
/// through Flight's host option, which also gives its GL framebuffer an alpha channel.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_request_sdl_transparent(
    options: *mut flight_host_sdl::SdlHostOptions,
) {
    unsafe { crate::flight_set_sdl_host_options_transparent(options, true) };
}

/// Asks for an SDL window with no GL context and no WGPU surface, for a caller that draws to it through its own
/// graphics API (a Vulkan one), through the host's caller-presents backend.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_request_sdl_without_renderer(
    options: *mut flight_host_sdl::SdlHostOptions,
) {
    let Some(options) = (unsafe { options.as_mut() }) else { return };
    options.render_backend = flight_host_sdl::SdlHostRenderBackend::None;
    options.gl_context_options = None;
}

/// The window's platform handles, as raw-window-handle gives them, for a caller that makes its own surface on the
/// window (a Vulkan one). 32 bytes, little-endian: kind (1 Xlib, 2 XCB, 3 Wayland) at 0, screen at 4, display (the
/// Xlib Display, xcb_connection_t or wl_display) at 8, window (the X window or wl_surface) at 16 and visual id at 24.
/// False on any other platform, or when the window has none now.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_native_handles(geometry: *const DesktopWindowGeometry, output: *mut u8) -> bool {
    use raw_window_handle::{RawDisplayHandle, RawWindowHandle};
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if output.is_null() { return false; }
    let handles = with_window_host(geometry.native_window, geometry.winit,
        |host| Some((flight_host_sdl::get_sdl_host_display_handle(host).ok()?.as_raw(),
            flight_host_sdl::get_sdl_host_window_handle(host).ok()?.as_raw())),
        |host| Some((flight_host_winit::get_winit_host_display_handle(host).ok()?.as_raw(),
            flight_host_winit::get_winit_host_window_handle(host).ok()?.as_raw()))).flatten();
    let Some((display, window)) = handles else { return false };
    let fields: (u32, i32, u64, u64, u32) = match (display, window) {
        (RawDisplayHandle::Xlib(display), RawWindowHandle::Xlib(window)) => (1, display.screen,
            display.display.map_or(0, |pointer| pointer.as_ptr().addr() as u64), window.window as u64, window.visual_id as u32),
        (RawDisplayHandle::Xcb(display), RawWindowHandle::Xcb(window)) => (2, display.screen,
            display.connection.map_or(0, |pointer| pointer.as_ptr().addr() as u64), window.window.get() as u64,
            window.visual_id.map_or(0, |visual| visual.get())),
        (RawDisplayHandle::Wayland(display), RawWindowHandle::Wayland(window)) => (3, 0,
            display.display.as_ptr().addr() as u64, window.surface.as_ptr().addr() as u64, 0),
        _ => return false,
    };
    let output = unsafe { std::slice::from_raw_parts_mut(output, 32) };
    output[0..4].copy_from_slice(&fields.0.to_le_bytes());
    output[4..8].copy_from_slice(&fields.1.to_le_bytes());
    output[8..16].copy_from_slice(&fields.2.to_le_bytes());
    output[16..24].copy_from_slice(&fields.3.to_le_bytes());
    output[24..28].copy_from_slice(&fields.4.to_le_bytes());
    output[28..32].copy_from_slice(&0u32.to_le_bytes());
    true
}

unsafe extern "C" {
    fn SDL_OpenURL(url: *const c_char) -> bool;
    fn SDL_CreateSystemCursor(id: i32) -> *mut c_void;
    fn SDL_SetCursor(cursor: *mut c_void) -> bool;
    fn SDL_DestroyCursor(cursor: *mut c_void);
    fn SDL_CreateSurfaceFrom(width: i32, height: i32, format: u32, pixels: *mut c_void, pitch: i32) -> *mut c_void;
    fn SDL_DestroySurface(surface: *mut c_void);
    fn SDL_SetWindowIcon(window: *mut c_void, icon: *mut c_void) -> bool;
    fn SDL_GetWindowSurface(window: *mut c_void) -> *mut c_void;
    fn SDL_BlitSurface(source: *mut c_void, source_rect: *const c_void, destination: *mut c_void, destination_rect: *const c_void) -> bool;
    fn SDL_UpdateWindowSurface(window: *mut c_void) -> bool;
    fn SDL_ShowCursor() -> bool;
    fn SDL_HideCursor() -> bool;
    fn SDL_WarpMouseInWindow(window: *mut c_void, x: f32, y: f32);
    fn SDL_SetTextInputArea(window: *mut c_void, rect: *const TextInputBounds, cursor: i32) -> bool;
    fn SDL_ShowSimpleMessageBox(flags: u32, title: *const c_char, message: *const c_char, window: *mut c_void) -> bool;
}

// Returns the native X11 window ID when this Winit host uses X11.
pub(super) fn winit_x11_window_id(host: &flight_host_winit::WinitHost) -> Option<u64> {
    use raw_window_handle::HasWindowHandle;
    x11_window_id(host.window_handle().ok()?.as_raw())
}

// Whether SDL runs on the video driver `name`. The sdl3 crate's window_handle panics for a driver other than X11
// and Wayland, such as offscreen, so SDL is asked first
#[cfg(target_os = "linux")]
fn sdl_video_driver_is(name: &CStr) -> bool {
    unsafe extern "C" {
        fn SDL_GetCurrentVideoDriver() -> *const c_char;
    }
    let driver = unsafe { SDL_GetCurrentVideoDriver() };
    !driver.is_null() && unsafe { CStr::from_ptr(driver) } == name
}

// The X11 window behind a native handle, on Xlib or XCB, for either host
fn x11_window_id(handle: raw_window_handle::RawWindowHandle) -> Option<u64> {
    use raw_window_handle::RawWindowHandle;
    match handle {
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
    // Whether the Winit window entered exclusive fullscreen at that mode, which SDL 2's flags would report
    pub(super) winit_exclusive: std::cell::Cell<bool>,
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
    // The last cursor made from an image, which cursor style 12 shows again
    custom_cursor: RefCell<Option<CustomCursor>>,
    // Whether the window keeps out of minimizing when it loses focus in exclusive fullscreen
    keep_on_focus_loss: std::cell::Cell<bool>,
    // A cursor area set while the window could not take it (an X11 window that is not viewable cannot grab the
    // pointer). SDL 2 kept the area and applied it once it could, so it is applied when the window is next polled
    // viewable.
    pending_mouse_rect: std::cell::Cell<Option<PointerRectangle>>,
}

struct CustomCursor {
    rgba: Vec<u8>,
    width: u16,
    height: u16,
    hot_x: u16,
    hot_y: u16,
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
            // A window with no WGPU device (Flight's caller-presents backend) has none to watch
            flight_host_winit::get_winit_host_wgpu_device(host)?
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

    // A window opened without a renderer shows a software image through SDL's window surface, as Lime's window does
    // where no OpenGL window can be made. The pixels are R, G, B, A bytes, top row first.
    fn present_pixels(&self, pixels: &[u8], width: i32, height: i32, pitch: i32) -> bool {
        if self.winit { return false; }
        let Some(window) = self.sdl_window() else { return false };
        let target = unsafe { SDL_GetWindowSurface(window) };
        if target.is_null() { return false; }
        // SDL_PIXELFORMAT_RGBA32 is the format with R, G, B, A bytes in memory.
        let format = if cfg!(target_endian = "little") { 0x16762004 } else { 0x16462004 };
        let source = unsafe { SDL_CreateSurfaceFrom(width, height, format, pixels.as_ptr().cast_mut().cast(), pitch) };
        if source.is_null() { return false; }
        let copied = unsafe { SDL_BlitSurface(source, std::ptr::null(), target, std::ptr::null()) };
        unsafe { SDL_DestroySurface(source) };
        copied && unsafe { SDL_UpdateWindowSurface(window) }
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

    fn show_custom_cursor(&self, cursor: &CustomCursor) -> bool {
        with_desktop_mut(self, |host| host.set_pixel_cursor(&cursor.rgba, cursor.width, cursor.height, cursor.hot_x, cursor.hot_y))
            .unwrap_or(false)
    }

    fn set_cursor(&self, style: i32) -> bool {
        // The last cursor made from an image
        if style == 12 {
            let custom = self.custom_cursor.borrow();
            return custom.as_ref().is_some_and(|cursor| self.show_custom_cursor(cursor));
        }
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
pub unsafe extern "C" fn openfl_desktop_window_present_pixels(
    geometry: *const DesktopWindowGeometry, pixels: *const u8, length: i32, width: i32, height: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if pixels.is_null() || length <= 0 || width <= 0 || height <= 0 { return false; }
    let Some(pitch) = width.checked_mul(4) else { return false };
    if pitch.checked_mul(height) != Some(length) { return false; }
    let pixels = unsafe { std::slice::from_raw_parts(pixels, length as usize) };
    geometry.present_pixels(pixels, width, height, pitch)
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
    // SDL gives every part of a drop, in its order, to the window's one drop listener, which is set through a mutable
    // borrow of the host before the shared borrow below. Releasing stops it reporting.
    let sdl_drops: AppUnsubscribe = if winit { Arc::new(|| {}) } else {
        let active = Arc::new(AtomicBool::new(true));
        let listening = Arc::clone(&active);
        let dropped = Arc::clone(&dropped);
        with_sdl_host_mut(window, move |host| host.set_drop_listener(Some(Box::new(move |_, part| {
            if !listening.load(Ordering::Acquire) { return; }
            match part {
                DropPart::Begin => dropped(DROP_BEGIN, ""),
                DropPart::File(path) => dropped(DROP_FILE, path),
                DropPart::Text(text) => dropped(DROP_TEXT, text),
                DropPart::Complete => dropped(DROP_COMPLETE, ""),
            }
        }))));
        Arc::new(move || active.store(false, Ordering::Release))
    };
    with_window_host(window, winit,
        |host| {
            let capabilities = flight_host_sdl::get_sdl_host_window_capabilities(host);
            let drops = sdl_drops;
            // On X11 the overlay's notice source reports exposure, visibility and placement in Lime's (SDL 2's)
            // order. SDL 3 takes an unmap it did not ask for as minimizing alone, with no hide, and so drops the
            // show of the map that follows.
            #[cfg(target_os = "linux")]
            let native = if sdl_video_driver_is(c"x11") {
                use raw_window_handle::HasWindowHandle;
                host.window_handle().ok().and_then(|handle| x11_window_id(handle.as_raw()))
                    .and_then(|id| x11_window_control::watch_notices(window.addr(), id, Arc::clone(&notification)))
            } else {
                None
            };
            #[cfg(not(target_os = "linux"))]
            let native: Option<AppUnsubscribe> = None;
            let x11 = native.is_some();
            let app = subscribe_app_notices(capabilities, flight_host_sdl::get_sdl_host_lifecycle_capability(host),
                !x11, Arc::clone(&notification));
            let releases = subscribe_window(capabilities, drops,
                flight_host_sdl::get_sdl_host_input_focus_capability(host),
                flight_host_sdl::get_sdl_host_pointer_lock_target(host),
                Arc::clone(&notification),
                Arc::new(move || { app(); if let Some(native) = &native { native(); } }),
                x11);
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
            // On X11 the overlay's notice source reports exposure, visibility and placement in Lime's order, which
            // Flight's X11 window state observer does not match.
            #[cfg(target_os = "linux")]
            let native = winit_x11_window_id(host)
                .and_then(|id| x11_window_control::watch_notices(window.addr(), id, Arc::clone(&notification)));
            #[cfg(not(target_os = "linux"))]
            let native: Option<AppUnsubscribe> = None;
            let x11 = native.is_some();
            let app = subscribe_app_notices(capabilities, flight_host_winit::get_winit_host_lifecycle_capability(host),
                !x11, Arc::clone(&notification));
            let [drop_file, notices] = subscribe_window(capabilities, drops,
                flight_host_winit::get_winit_host_input_focus_capability(host),
                flight_host_winit::get_winit_host_input_target(host),
                Arc::clone(&notification),
                Arc::new(move || { app(); if let Some(native) = &native { native(); } }),
                x11);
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
            winit_exclusive: std::cell::Cell::new(false),
            sdl_cursors: RefCell::new([std::ptr::null_mut(); 12]),
            close_requests: RefCell::new(None),
            drops: DesktopDrops { pending, open: drop_open, unsubscribe },
            notifications: DesktopWindowNotifications { pending: notifications, unsubscribe: unsubscribe_notifications },
            context_lost,
            mouse_lock_requested,
            render_loss_subscription: RefCell::new(render_loss_subscription),
            pending_fullscreen: std::cell::Cell::new(None),
            custom_cursor: RefCell::new(None),
            keep_on_focus_loss: std::cell::Cell::new(false),
            pending_mouse_rect: std::cell::Cell::new(None),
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
    #[cfg(target_os = "linux")]
    if let Some(rect) = geometry.pending_mouse_rect.get() {
        let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
            if x11_window(geometry).is_some_and(|(display, window)| x11_window_control::viewable(display, window))
                && with_desktop_mut(geometry, |host| host.set_pointer_rectangle(Some(rect))).unwrap_or(false) {
                geometry.pending_mouse_rect.set(None);
            }
        }));
    }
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
    let take = || geometry.notifications.pending.lock().ok().and_then(|mut pending| pending.pop_front());
    if let Some(notification) = take() { return i32::from(notification); }
    // An SDL window's X11 notices are read as its notifications are drained, after SDL's pump; a Winit host's
    // are read before each of its pumps
    #[cfg(target_os = "linux")]
    if !geometry.winit { x11_window_control::poll_notices(geometry.native_window.addr()); }
    i32::from(take().unwrap_or(0))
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
        // Flight queues the change for its next pump, and SDL 3 applies it asynchronously on X11. An SDL window is
        // given it now and waited for, as SDL 2 did for Lime, so the window system's resize reaches the next pump
        // rather than a later one. Flight's queued change then finds it applied.
        if let Some(sdl) = geometry.sdl_window() {
            unsafe extern "C" {
                fn SDL_SetWindowSize(window: *mut c_void, w: i32, h: i32) -> bool;
                fn SDL_SyncWindow(window: *mut c_void) -> bool;
            }
            if unsafe { SDL_SetWindowSize(sdl, width, height) } {
                let _ = unsafe { SDL_SyncWindow(sdl) };
            }
        }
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
        // Flight reads back what the window system has applied, as Lime reads SDL_GetWindowFlags, before its own
        // state follows the window's pumped events
        if let Some(applied) = with_desktop(geometry, |host| host.desktop_fullscreen()).flatten() {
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
                if geometry.winit { geometry.winit_exclusive.set(exclusive); }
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
                #[cfg(target_os = "linux")]
                x11_window_control::request_visible(geometry.native_window.addr(), first != 0);
                if first != 0 { (visible.show)(window); } else { (visible.hide)(window); }
            }
            4 => (host.state.as_ref()?.minimize)(window),
            5 => {
                (host.state.as_ref()?.maximize)(window);
                #[cfg(target_os = "linux")]
                x11_window_control::request_maximized(geometry.native_window.addr(), true);
            }
            6 => {
                (host.state.as_ref()?.restore)(window);
                #[cfg(target_os = "linux")]
                x11_window_control::request_maximized(geometry.native_window.addr(), false);
            }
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
    transparent: bool,
    power_preference: u32,
) -> *mut crate::FfiWinitHostHandle {
    unsafe { create_winit_host(title, width, height, visible, transparent, power_preference, true) }
}

/// Creates a Winit host as `openfl_desktop_create_winit_host` does, with no WGPU device or presentation surface on the
/// window, for a caller that draws to it through its own graphics API (a Vulkan one).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_create_winit_host_without_surface(
    title: *const std::ffi::c_char,
    width: u32,
    height: u32,
    visible: bool,
    transparent: bool,
    power_preference: u32,
) -> *mut crate::FfiWinitHostHandle {
    unsafe { create_winit_host(title, width, height, visible, transparent, power_preference, false) }
}

unsafe fn create_winit_host(
    title: *const std::ffi::c_char,
    width: u32,
    height: u32,
    visible: bool,
    transparent: bool,
    power_preference: u32,
    presentation_surface: bool,
) -> *mut crate::FfiWinitHostHandle {
    let mut event_loop = WINIT_EVENT_LOOP.with(|cell| cell.get());
    if event_loop.is_null() {
        event_loop = unsafe { crate::flight_create_winit_native_event_loop() };
        if event_loop.is_null() {
            return std::ptr::null_mut();
        }
        WINIT_EVENT_LOOP.with(|cell| cell.set(event_loop));
    }
    let window = if presentation_surface {
        unsafe {
            crate::flight_create_winit_native_window_with_transparency(event_loop, title, width, height, visible, transparent,
                power_preference, std::ptr::null_mut())
        }
    } else {
        unsafe { create_winit_window_without_surface(event_loop, title, width, height, visible, transparent, power_preference) }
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

// `flight_create_winit_native_window_with_transparency`, with Flight's caller-presents render backend.
unsafe fn create_winit_window_without_surface(
    event_loop: *mut crate::FfiNativeEventLoopHandle,
    title: *const std::ffi::c_char,
    width: u32,
    height: u32,
    visible: bool,
    transparent: bool,
    power_preference: u32,
) -> *mut crate::FfiNativeWindowHandle {
    let preference = match power_preference {
        0 => flight_host_winit::WinitHostPowerPreference::None,
        1 => flight_host_winit::WinitHostPowerPreference::LowPower,
        2 => flight_host_winit::WinitHostPowerPreference::HighPerformance,
        _ => return std::ptr::null_mut(),
    };
    if width == 0 || height == 0 {
        return std::ptr::null_mut();
    }
    let title = if title.is_null() {
        "Flight"
    } else {
        match unsafe { std::ffi::CStr::from_ptr(title) }.to_str() {
            Ok(title) => title,
            Err(_) => return std::ptr::null_mut(),
        }
    };
    let options = flight_host_winit::WinitHostOptions {
        transparent,
        power_preference: preference,
        render_backend: flight_host_winit::WinitHostRenderBackend::None,
        ..flight_host_winit::create_winit_host_options(title, f64::from(width), f64::from(height), visible)
    };
    unsafe { crate::flight_create_winit_native_window_from_options(event_loop, &options, std::ptr::null_mut()) }
}

/// Pumps one Winit host made by `openfl_desktop_create_winit_host` without pumping or ending its
/// sibling windows. Returns 0 to continue, 1 once the window has exited, and 2 for an invalid host,
/// a reentrant call or a backend failure, as `flight_pump_winit_host` does.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_pump_winit_host(host: *mut crate::FfiWinitHostHandle) -> u32 {
    let Some(entry) = crate::ffi_find_winit_host(host.addr()) else { return 2 };
    #[cfg(target_os = "linux")]
    x11_window_control::poll_notices(host.addr());
    if !entry.event_loop.get().is_null() {
        return unsafe { crate::flight_pump_winit_host(host, std::ptr::null_mut()) };
    }
    crate::ffi_pump_one_native_window(entry.window.get(), 0).map_or(2, |(status, _)| status)
}

// What Flight does not give on X11, with libX11 loaded at run time, as an X11 host already has it: the decoration
// hint GTK window managers read for a light or dark frame, and window notices in Lime's order.
#[cfg(target_os = "linux")]
mod x11_window_control {
    use std::ffi::{CStr, c_char, c_int, c_long, c_ulong, c_void};
    use std::sync::OnceLock;

    unsafe extern "C" {
        fn SDL_LoadObject(path: *const c_char) -> *mut c_void;
        fn SDL_LoadFunction(library: *mut c_void, name: *const c_char) -> Option<unsafe extern "C" fn()>;
    }

    struct Library {
        intern_atom: unsafe extern "C" fn(*mut c_void, *const c_char, i32) -> c_ulong,
        flush: unsafe extern "C" fn(*mut c_void) -> i32,
        change_property: unsafe extern "C" fn(*mut c_void, c_ulong, c_ulong, c_ulong, i32, i32, *const u8, i32) -> i32,
        delete_property: unsafe extern "C" fn(*mut c_void, c_ulong, c_ulong) -> i32,
        get_window_property: unsafe extern "C" fn(*mut c_void, c_ulong, c_ulong, c_long, c_long, i32, c_ulong, *mut c_ulong, *mut i32,
            *mut c_ulong, *mut c_ulong, *mut *mut u8) -> i32,
        free: unsafe extern "C" fn(*mut c_void) -> i32,
        open_display: unsafe extern "C" fn(*const c_char) -> *mut c_void,
        close_display: unsafe extern "C" fn(*mut c_void) -> i32,
        select_input: unsafe extern "C" fn(*mut c_void, c_ulong, c_long) -> i32,
        get_window_attributes: unsafe extern "C" fn(*mut c_void, c_ulong, *mut XWindowAttributes) -> i32,
        pending: unsafe extern "C" fn(*mut c_void) -> i32,
        next_event: unsafe extern "C" fn(*mut c_void, *mut XEvent) -> i32,
        check_typed_window_event: unsafe extern "C" fn(*mut c_void, c_ulong, i32, *mut XEvent) -> i32,
    }

    // Xlib's structures as Xlib.h declares them, so the compiler lays out their fields for the target. Only the
    // fields read here are named past the ones before them
    #[allow(dead_code)]
    #[repr(C)]
    struct XWindowAttributes {
        x: c_int, y: c_int, width: c_int, height: c_int, border_width: c_int, depth: c_int,
        visual: *mut c_void,
        root: c_ulong,
        class: c_int, bit_gravity: c_int, win_gravity: c_int, backing_store: c_int,
        backing_planes: c_ulong, backing_pixel: c_ulong,
        save_under: c_int,
        colormap: c_ulong,
        map_installed: c_int,
        map_state: c_int,
        all_event_masks: c_long, your_event_mask: c_long, do_not_propagate_mask: c_long,
        override_redirect: c_int,
        screen: *mut c_void,
    }

    #[allow(dead_code)]
    #[repr(C)]
    #[derive(Clone, Copy)]
    struct XPropertyEvent {
        kind: c_int, serial: c_ulong, send_event: c_int, display: *mut c_void, window: c_ulong,
        atom: c_ulong, time: c_ulong, state: c_int,
    }

    #[allow(dead_code)]
    #[repr(C)]
    #[derive(Clone, Copy)]
    struct XExposeEvent {
        kind: c_int, serial: c_ulong, send_event: c_int, display: *mut c_void, window: c_ulong,
        x: c_int, y: c_int, width: c_int, height: c_int, count: c_int,
    }

    // Xlib's XEvent union, whose padding of 24 longs holds every event
    #[allow(dead_code)]
    #[repr(C)]
    union XEvent {
        kind: c_int,
        property: XPropertyEvent,
        expose: XExposeEvent,
        pad: [c_long; 24],
    }

    impl XEvent {
        fn new() -> Self { XEvent { pad: [0; 24] } }
        fn kind(&self) -> c_int { unsafe { self.kind } }
    }

    // IsUnmapped and IsViewable, XWindowAttributes.map_state
    const IS_UNMAPPED: c_int = 0;
    const IS_VIEWABLE: c_int = 2;

    // The window's attributes, or None when Xlib could not read them
    unsafe fn window_attributes(library: &Library, display: *mut c_void, window: c_ulong) -> Option<XWindowAttributes> {
        let mut attributes = std::mem::MaybeUninit::<XWindowAttributes>::zeroed();
        (unsafe { (library.get_window_attributes)(display, window, attributes.as_mut_ptr()) } != 0)
            .then(|| unsafe { attributes.assume_init() })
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
                flush: std::mem::transmute(symbol(c"XFlush")?),
                change_property: std::mem::transmute(symbol(c"XChangeProperty")?),
                delete_property: std::mem::transmute(symbol(c"XDeleteProperty")?),
                get_window_property: std::mem::transmute(symbol(c"XGetWindowProperty")?),
                free: std::mem::transmute(symbol(c"XFree")?),
                open_display: std::mem::transmute(symbol(c"XOpenDisplay")?),
                close_display: std::mem::transmute(symbol(c"XCloseDisplay")?),
                select_input: std::mem::transmute(symbol(c"XSelectInput")?),
                get_window_attributes: std::mem::transmute(symbol(c"XGetWindowAttributes")?),
                pending: std::mem::transmute(symbol(c"XPending")?),
                next_event: std::mem::transmute(symbol(c"XNextEvent")?),
                check_typed_window_event: std::mem::transmute(symbol(c"XCheckTypedWindowEvent")?),
            })
        }).as_ref()
    }

    // _NET_WM_BYPASS_COMPOSITOR, which SDL sets to 1 on each window it makes unless told not to: 1 asks the compositor
    // to stop compositing while the window is open, and no property leaves it to the compositor
    pub fn set_bypass_compositor(display: *mut c_void, window: u64, bypass: bool) -> bool {
        let Some(x11) = library() else { return false };
        unsafe {
            let property = (x11.intern_atom)(display, c"_NET_WM_BYPASS_COMPOSITOR".as_ptr(), 0);
            if bypass {
                let cardinal = (x11.intern_atom)(display, c"CARDINAL".as_ptr(), 0);
                let value: c_long = 1;
                (x11.change_property)(display, window as c_ulong, property, cardinal, 32, 0,
                    (&value as *const c_long).cast(), 1);
            } else {
                (x11.delete_property)(display, window as c_ulong, property);
            }
            (x11.flush)(display);
        }
        true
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

    // Whether the window and all its ancestors are mapped, which a pointer grab on it needs
    pub fn viewable(display: *mut c_void, window: u64) -> bool {
        let Some(x11) = library() else { return false };
        unsafe { window_attributes(x11, display, window as c_ulong) }.is_some_and(|attributes| attributes.map_state == IS_VIEWABLE)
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

    // Exposure, visibility and placement notices for an SDL or Winit window on X11, in Lime's (SDL 2's) order:
    // "show", "hide", "minimize", "maximize", "restore" and "expose". A transient reparent reports nothing. Flight's
    // X11 window state observer and SDL 3 order and name these differently, so they are read here from a private X
    // connection, whose event masks leave the host's own selection intact.
    struct Notices {
        library: &'static Library,
        display: *mut c_void,
        window: c_ulong,
        state: c_ulong,
        hidden: c_ulong,
        maximized_horizontal: c_ulong,
        maximized_vertical: c_ulong,
        requested_visible: bool,
        pending_visibility: std::collections::VecDeque<bool>,
        // A maximize or restore asked of the window, taken as its placement until the window manager next says,
        // as SDL 2's X11 driver marks the window when it asks; with no window manager none ever does
        requested_maximized: Option<bool>,
        // Notices from a request, given with the next poll as Lime queues them
        queued: Vec<&'static str>,
        mapped: bool,
        wm_hidden: bool,
        wm_maximized: bool,
        shown: bool,
        minimized: bool,
        maximized: bool,
        // Everyone watching the window: OpenFL and Lime may both watch one borrowed window
        listeners: Vec<(u64, std::sync::Arc<dyn Fn(&'static str) + Send + Sync>)>,
        // The process that opened the display; see the Drop below
        owner: u32,
    }

    const EXPOSE: i32 = 12;
    const UNMAP_NOTIFY: i32 = 18;
    const MAP_NOTIFY: i32 = 19;
    const REPARENT_NOTIFY: i32 = 21;
    const PROPERTY_NOTIFY: i32 = 28;
    const XA_ATOM: c_ulong = 4;

    impl Notices {
        fn new(window: c_ulong) -> Option<Self> {
            let library = library()?;
            let display = unsafe { (library.open_display)(std::ptr::null()) };
            if display.is_null() { return None; }
            let atom = |name: &CStr| unsafe { (library.intern_atom)(display, name.as_ptr(), 0) };
            let mut source = Notices {
                library, display, window,
                state: atom(c"_NET_WM_STATE"),
                hidden: atom(c"_NET_WM_STATE_HIDDEN"),
                maximized_horizontal: atom(c"_NET_WM_STATE_MAXIMIZED_HORZ"),
                maximized_vertical: atom(c"_NET_WM_STATE_MAXIMIZED_VERT"),
                requested_visible: true,
                pending_visibility: std::collections::VecDeque::new(),
                requested_maximized: None,
                queued: Vec::new(),
                mapped: false, wm_hidden: false, wm_maximized: false,
                shown: false, minimized: false, maximized: false,
                listeners: Vec::new(),
                owner: std::process::id(),
            };
            // ExposureMask, StructureNotifyMask and PropertyChangeMask
            unsafe { (library.select_input)(display, window, (1 << 15) | (1 << 17) | (1 << 22)) };
            // An SDL window is mapped before its source attaches, so no MapNotify comes to say so
            let attributes = unsafe { window_attributes(library, display, window) }?;
            source.mapped = attributes.map_state != IS_UNMAPPED;
            source.read_placement();
            source.shown = source.mapped && !source.wm_hidden;
            source.minimized = source.wm_hidden;
            source.maximized = source.wm_maximized && !source.minimized;
            source.requested_visible = source.mapped || source.wm_hidden;
            Some(source)
        }

        fn request_visible(&mut self, visible: bool) {
            if self.pending_visibility.back().copied().unwrap_or(self.mapped) == visible {
                if self.pending_visibility.is_empty() { self.requested_visible = visible; }
            } else {
                self.pending_visibility.push_back(visible);
            }
        }

        // Lime 8.4 queues a maximize or restore for the change itself on X11 (SDLWindow::SetMaximized), since SDL's
        // X11 driver marks the window as it asks the window manager, so the window manager's change is nothing new
        fn request_maximized(&mut self, maximized: bool) {
            self.requested_maximized = Some(maximized);
            let mut notices = std::mem::take(&mut self.queued);
            self.update_state(&mut notices);
            // Only the placement changes, as Lime queues nothing else
            notices.retain(|notice| *notice == "maximize" || *notice == "restore");
            self.queued = notices;
        }

        fn observe_map(&mut self, mapped: bool) {
            if self.pending_visibility.front() == Some(&mapped) {
                self.pending_visibility.pop_front();
                self.requested_visible = mapped;
            } else if mapped {
                self.requested_visible = true;
            }
            self.mapped = mapped;
        }

        fn read_placement(&mut self) {
            let (mut kind, mut format, mut count, mut remaining) = (0, 0, 0, 0);
            let mut data = std::ptr::null_mut();
            unsafe {
                let status = (self.library.get_window_property)(self.display, self.window, self.state, 0, 64, 0, XA_ATOM,
                    &mut kind, &mut format, &mut count, &mut remaining, &mut data);
                if status == 0 {
                    // Format 32 properties are returned as native longs
                    let atoms = if kind == XA_ATOM && format == 32 && !data.is_null() {
                        std::slice::from_raw_parts(data.cast::<c_ulong>(), count as usize)
                    } else {
                        &[]
                    };
                    self.wm_hidden = atoms.contains(&self.hidden);
                    self.wm_maximized = atoms.contains(&self.maximized_horizontal) && atoms.contains(&self.maximized_vertical);
                }
                if !data.is_null() { (self.library.free)(data.cast()); }
            }
        }

        fn update_state(&mut self, notices: &mut Vec<&'static str>) {
            let shown = self.mapped && !self.wm_hidden;
            let minimized = !shown && self.requested_visible;
            let maximized = self.requested_maximized.unwrap_or(self.wm_maximized) && !minimized;
            if self.shown && !shown { notices.push("hide"); }
            if minimized && !self.minimized {
                notices.push("minimize");
            } else if !minimized {
                if self.minimized || (self.maximized && !maximized) { notices.push("restore"); }
                if !self.maximized && maximized { notices.push("maximize"); }
            }
            if !self.shown && shown { notices.push("show"); }
            self.shown = shown;
            self.minimized = minimized;
            self.maximized = maximized;
        }

        fn poll(&mut self) -> Vec<&'static str> {
            let mut notices = std::mem::take(&mut self.queued);
            unsafe {
                while (self.library.pending)(self.display) > 0 {
                    let mut event = XEvent::new();
                    (self.library.next_event)(self.display, &mut event);
                    match event.kind() {
                        MAP_NOTIFY => self.observe_map(true),
                        UNMAP_NOTIFY => {
                            // Reparenting transiently unmaps and maps the client, leaving visibility and placement
                            let mut paired = XEvent::new();
                            if (self.library.check_typed_window_event)(self.display, self.window, REPARENT_NOTIFY, &mut paired) != 0 {
                                (self.library.check_typed_window_event)(self.display, self.window, MAP_NOTIFY, &mut paired);
                                continue;
                            }
                            self.observe_map(false);
                        }
                        PROPERTY_NOTIFY if unsafe { event.property.atom } == self.state => {
                            // The window manager's answer replaces what was asked
                            self.read_placement();
                            self.requested_maximized = None;
                        }
                        // The last of a run of exposures
                        EXPOSE if unsafe { event.expose.count } == 0 => {
                            notices.push("expose");
                            continue;
                        }
                        _ => continue,
                    }
                    self.update_state(&mut notices);
                }
            }
            notices
        }
    }

    impl Drop for Notices {
        fn drop(&mut self) {
            // Only in the process that opened it. A forked child shares the connection's socket, and a child that
            // exits without exec (HashLink's process_run does when exec fails) runs this thread's destructors:
            // closing the display there wrote to the parent's connection and the server dropped it.
            if std::process::id() == self.owner {
                unsafe { (self.library.close_display)(self.display) };
            }
        }
    }

    thread_local! {
        static NOTICES: std::cell::RefCell<Vec<(usize, Notices)>> = const { std::cell::RefCell::new(Vec::new()) };
        static NEXT_LISTENER: std::cell::Cell<u64> = const { std::cell::Cell::new(0) };
    }

    // Watches the X11 window of the SDL or Winit host `host` until the returned call. One source serves every watcher of
    // the window, so each hears every notice.
    pub fn watch_notices(host: usize, window: u64, notify: std::sync::Arc<dyn Fn(&'static str) + Send + Sync>)
        -> Option<flight_sdk::AppUnsubscribe>
    {
        let id = NEXT_LISTENER.with(|next| { let id = next.get(); next.set(id + 1); id });
        NOTICES.with(|sources| {
            let mut sources = sources.borrow_mut();
            if let Some((_, source)) = sources.iter_mut().find(|(watched, _)| *watched == host) {
                source.listeners.push((id, notify));
                return Some(());
            }
            let mut source = Notices::new(window as c_ulong)?;
            source.listeners.push((id, notify));
            sources.push((host, source));
            Some(())
        })?;
        Some(std::sync::Arc::new(move || {
            let _ = NOTICES.try_with(|sources| {
                let mut sources = sources.borrow_mut();
                for (_, source) in sources.iter_mut().filter(|(watched, _)| *watched == host) {
                    source.listeners.retain(|(listener, _)| *listener != id);
                }
                sources.retain(|(_, source)| !source.listeners.is_empty());
            });
        }))
    }

    // Reports what the X server said since the last poll of the host `host`
    pub fn poll_notices(host: usize) {
        let polled = NOTICES.with(|sources| {
            let mut sources = sources.borrow_mut();
            let (_, source) = sources.iter_mut().find(|(watched, _)| *watched == host)?;
            let notices = source.poll();
            Some((notices, source.listeners.iter().map(|(_, notify)| notify.clone()).collect::<Vec<_>>()))
        });
        // Called outside the borrow, as a listener may watch or stop watching
        if let Some((notices, listeners)) = polled {
            for notice in notices {
                for notify in &listeners { notify(notice); }
            }
        }
    }

    // A maximize, or a restore, asked of the host `host`
    pub fn request_maximized(host: usize, maximized: bool) {
        NOTICES.with(|sources| {
            if let Some((_, source)) = sources.borrow_mut().iter_mut().find(|(watched, _)| *watched == host) {
                source.request_maximized(maximized);
            }
        });
    }

    // A show or hide asked of the host `host`, so the unmap it makes is not taken for minimizing
    pub fn request_visible(host: usize, visible: bool) {
        NOTICES.with(|sources| {
            if let Some((_, source)) = sources.borrow_mut().iter_mut().find(|(watched, _)| *watched == host) {
                source.request_visible(visible);
            }
        });
    }
}

// The window's native handle, its display, and the kind of handle, numbered as Lime's WindowHandleType numbers them
// (0 none, 1 Windows, 2 Cocoa, 3 X11, 4 Wayland), for SDL and Winit hosts alike
fn native_handles(geometry: &DesktopWindowGeometry) -> Option<(u64, u64, i32)> {
    use raw_window_handle::{RawDisplayHandle, RawWindowHandle};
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
    with_desktop(geometry, |host| {
        let handles = host.desktop_handles()?;
        read(handles.window.as_raw(), Some(handles.display.as_raw()))
    }).flatten()
}

#[cfg(target_os = "linux")]
fn x11_window(geometry: &DesktopWindowGeometry) -> Option<(*mut c_void, u64)> {
    let (window, display, kind) = native_handles(geometry)?;
    (kind == 3 && display != 0 && window != 0).then_some((display as *mut c_void, window))
}

/// Puts the window just above (`above`) or below `other`, or at the back of all windows with no `other`, without
/// activating it, through Flight's stacking (X11 only; verified upstream on Linux X11). False where the window system
/// has no way to, or did not take the request.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_order(
    geometry: *const DesktopWindowGeometry,
    other: *const DesktopWindowGeometry,
    above: bool,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    let other = unsafe { other.as_ref() };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        with_desktop(geometry, |host| match other {
            None => host.stack_window(StackPosition::Back),
            Some(other) => with_desktop(other, |peer| {
                host.stack_window(if above { StackPosition::Above(peer) } else { StackPosition::Below(peer) })
            }).unwrap_or(false),
        }).unwrap_or(false)
    })).unwrap_or(false)
}

/// Hands moving (`edges` 0) or resizing from the given edges (1 top, 2 bottom, 4 left, 8 right, combined for the
/// corners) to the window manager, which follows the pointer while its first button is down, through Flight's
/// interactive move and resize
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_move_resize(geometry: *const DesktopWindowGeometry, edges: i32) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    let (top, bottom, left, right) = (edges & 1 != 0, edges & 2 != 0, edges & 4 != 0, edges & 8 != 0);
    let edge = match (top, bottom, left, right) {
        _ if edges == 0 => None,
        (true, _, true, _) => Some(ResizeEdge::NorthWest),
        (true, _, _, true) => Some(ResizeEdge::NorthEast),
        (_, true, _, true) => Some(ResizeEdge::SouthEast),
        (_, true, true, _) => Some(ResizeEdge::SouthWest),
        (true, _, _, _) => Some(ResizeEdge::North),
        (_, _, _, true) => Some(ResizeEdge::East),
        (_, true, _, _) => Some(ResizeEdge::South),
        (_, _, true, _) => Some(ResizeEdge::West),
        _ => return false,
    };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        with_desktop(geometry, |host| host.begin_window_drag(edge)).unwrap_or(false)
    })).unwrap_or(false)
}

/// Confines the pointer to the rectangle, in window coordinates, or frees it with a width or height of 0 or less,
/// through Flight's pointer confinement
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_mouse_rect(
    geometry: *const DesktopWindowGeometry, x: i32, y: i32, width: i32, height: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    let rect = (width > 0 && height > 0).then(|| PointerRectangle { x, y, width: width as u32, height: height as u32 });
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        geometry.pending_mouse_rect.set(None);
        if with_desktop_mut(geometry, |host| host.set_pointer_rectangle(rect)).unwrap_or(false) { return true; }
        // Kept for when the window can take it, as SDL 2 kept it
        #[cfg(target_os = "linux")]
        if let (Some(rect), Some((display, window))) = (rect, x11_window(geometry)) {
            if !x11_window_control::viewable(display, window) {
                geometry.pending_mouse_rect.set(Some(rect));
                return true;
            }
        }
        false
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
                // Flight's system theme; live theme switching was not exercised upstream
                out[0] = match with_desktop(geometry, |host| host.desktop_theme()).flatten() {
                    Some(DesktopTheme::Light) => 1.0,
                    Some(DesktopTheme::Dark) => 2.0,
                    None => 0.0,
                };
                1
            }
            2 => {
                let Some(metrics) = with_desktop(geometry, |host| host.desktop_metrics()).flatten() else { return -1 };
                if !(metrics.display_scale > 0.0) { return -1; }
                out[0] = metrics.display_scale;
                1
            }
            4 => {
                let Some(transparent) = with_window_host(geometry.native_window, geometry.winit,
                    |host| flight_host_sdl::is_sdl_host_transparent(host),
                    |host| flight_host_winit::is_winit_host_transparent(host)) else { return -1 };
                out[0] = if transparent { 1.0 } else { 0.0 };
                1
            }
            5 => {
                let Some(fullscreen) = with_desktop(geometry, |host| host.desktop_fullscreen()).flatten() else { return -1 };
                // SDL 3 is in exclusive fullscreen where the window has a display mode of its own, which Flight does
                // not report
                unsafe extern "C" { fn SDL_GetWindowFullscreenMode(window: *mut c_void) -> *const c_void; }
                let exclusive = if geometry.winit { geometry.winit_exclusive.get() }
                    else { geometry.sdl_window().is_some_and(|window| !unsafe { SDL_GetWindowFullscreenMode(window) }.is_null()) };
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

// The SDL event type `openfl_desktop_wake_events` pushes, registered on first use; 0 until then
static WAKE_EVENT_TYPE: AtomicU32 = AtomicU32::new(0);
// Set while a wake is queued and not yet waited past, so many wakes queue one event
static WAKE_PENDING: AtomicBool = AtomicBool::new(false);

/// Waits up to `timeout_ms` for SDL's next event, which stays queued for the next pump, or for
/// `openfl_desktop_wake_events`. Returns whether one came. For an SDL loop on the thread that pumps it, after a pump,
/// so what is queued then has been taken and only something new ends the wait.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_wait_events(timeout_ms: i32) -> bool {
    unsafe extern "C" {
        fn SDL_WaitEventTimeout(event: *mut c_void, timeout_ms: i32) -> bool;
    }
    // A wake from now on queues an event of its own; one queued before was taken by the pump
    WAKE_PENDING.store(false, Ordering::Release);
    std::panic::catch_unwind(|| unsafe { SDL_WaitEventTimeout(std::ptr::null_mut(), timeout_ms.max(0)) }).unwrap_or(false)
}

// The wake of the Winit loop a wait last waited on, for `openfl_desktop_wake_events`
static WINIT_WAKE: Mutex<Option<NativeWakeHandle>> = Mutex::new(None);

/// Waits up to `timeout_ms` for the next OS event of the Winit host `host`'s loop, or for `openfl_desktop_wake_events`,
/// and then pumps the host once, through Flight's timed pump. An exit seen here is reported again by the next pump, since
/// the host stays closed. Returns whether the loop could wait. For the thread that pumps it, after a pump.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_wait_winit_host(host: *mut crate::FfiWinitHostHandle, timeout_ms: i32) -> bool {
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let Some(entry) = crate::ffi_find_winit_host(host.addr()) else { return false };
        crate::ffi_with_winit_host_mut(entry, |host| {
            if let Ok(mut wake) = WINIT_WAKE.lock() {
                if wake.is_none() { *wake = host.wake_handle(); }
            }
            Some(flight_host_winit::pump_winit_host_timeout(host, timeout_ms.max(0) as u32).is_ok())
        }).unwrap_or(false)
    })).unwrap_or(false)
}

/// Ends a wait of `openfl_desktop_wait_events` or `openfl_desktop_wait_winit_host` early, from any thread: on SDL with
/// an event of SDL's user range that windows ignore, once SDL has started, and on Winit through its loop's proxy.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_wake_events() {
    if let Ok(wake) = WINIT_WAKE.lock() {
        if let Some(wake) = wake.as_ref() { wake.wake(); }
    }
    unsafe extern "C" {
        fn SDL_RegisterEvents(count: i32) -> u32;
        fn SDL_PushEvent(event: *mut c_void) -> bool;
        fn SDL_WasInit(flags: u32) -> u32;
    }
    const SDL_INIT_EVENTS: u32 = 0x4000;
    let _ = std::panic::catch_unwind(|| {
        if unsafe { SDL_WasInit(SDL_INIT_EVENTS) } == 0 { return; }
        if WAKE_PENDING.swap(true, Ordering::AcqRel) { return; }
        let mut event_type = WAKE_EVENT_TYPE.load(Ordering::Acquire);
        if event_type == 0 {
            let registered = unsafe { SDL_RegisterEvents(1) };
            if registered == 0 {
                WAKE_PENDING.store(false, Ordering::Release);
                return;
            }
            event_type = match WAKE_EVENT_TYPE.compare_exchange(0, registered, Ordering::AcqRel, Ordering::Acquire) {
                Ok(_) => registered,
                Err(current) => current,
            };
        }
        // SDL_UserEvent: type, reserved, timestamp, windowID (0, so no window's), code, data1, data2
        let mut event = [0u8; 128];
        event[..4].copy_from_slice(&event_type.to_ne_bytes());
        if !unsafe { SDL_PushEvent(event.as_mut_ptr().cast()) } {
            WAKE_PENDING.store(false, Ordering::Release);
        }
    });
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

/// Asks an X11 compositor to bypass the window (1) or leaves it to the compositor (0), through
/// `_NET_WM_BYPASS_COMPOSITOR`. False where there is no X11 window.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_set_bypass_compositor(geometry: *const DesktopWindowGeometry, bypass: i32) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        #[cfg(target_os = "linux")]
        {
            let Some((display, window)) = x11_window(geometry) else { return false };
            return x11_window_control::set_bypass_compositor(display, window, bypass != 0);
        }
        #[allow(unreachable_code)]
        { let _ = (geometry, bypass); false }
    })).unwrap_or(false)
}

/// Makes a cursor of RGBA pixels with its hot spot and shows it, through Flight's pixel cursor; cursor style 12
/// shows it again
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_custom_cursor(
    geometry: *const DesktopWindowGeometry, pixels: *const u8, width: i32, height: i32, stride: i32, hot_x: i32, hot_y: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if pixels.is_null() || width <= 0 || height <= 0 || stride < width * 4 { return false; }
    let (Ok(width), Ok(height), Ok(hot_x), Ok(hot_y)) = (u16::try_from(width), u16::try_from(height), u16::try_from(hot_x), u16::try_from(hot_y))
        else { return false };
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        // Flight takes rows packed tightly
        let row = usize::from(width) * 4;
        let mut rgba = Vec::with_capacity(row * usize::from(height));
        for y in 0..usize::from(height) {
            rgba.extend_from_slice(unsafe { std::slice::from_raw_parts(pixels.add(y * stride as usize), row) });
        }
        let cursor = CustomCursor { rgba, width, height, hot_x, hot_y };
        if !geometry.show_custom_cursor(&cursor) { return false; }
        geometry.custom_cursor.replace(Some(cursor));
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

/// Grabs the keyboard for the window, so system shortcuts reach it, or lets it go, through Flight's keyboard grab.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_keyboard_grab(geometry: *const DesktopWindowGeometry, grab: bool) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        with_desktop_mut(geometry, |host| host.set_keyboard_grab(grab)).unwrap_or(false)
    })).unwrap_or(false)
}
