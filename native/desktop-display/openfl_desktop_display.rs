use std::collections::VecDeque;
use std::ffi::{CStr, c_char, c_void};
use std::sync::Mutex;

use serde_json::{Value, json};
use flight_sdk::ScreenMode;

use super::openfl_desktop_input::with_window_host;
use super::openfl_desktop_window::DesktopWindowGeometry;

const SDL_INIT_VIDEO: u32 = 0x20;
const SDL_EVENT_DISPLAY_ORIENTATION: u32 = 0x151;

#[repr(C)]
struct SdlDisplayEvent {
    event_type: u32,
    reserved: u32,
    timestamp: u64,
    display: u32,
    data1: i32,
    data2: i32,
}

type SdlEventWatch = unsafe extern "C" fn(*mut c_void, *const u32) -> bool;

pub struct DisplayOrientationEvents(Mutex<VecDeque<(u32, i32)>>);

#[derive(Clone, Copy, Default, PartialEq)]
#[repr(C)]
struct Bounds {
    x: i32,
    y: i32,
    width: i32,
    height: i32,
}

impl Bounds {
    fn json(self) -> Value {
        json!({"x": self.x, "y": self.y, "width": self.width, "height": self.height})
    }
}

#[derive(Clone, Copy, Default)]
#[repr(C)]
struct SdlDisplayMode {
    display: u32,
    format: u32,
    width: i32,
    height: i32,
    pixel_density: f32,
    refresh_rate: f32,
    refresh_rate_numerator: i32,
    refresh_rate_denominator: i32,
    internal: *const c_void,
}

#[derive(Clone, Copy)]
pub(super) struct DisplayMode {
    width: i32,
    height: i32,
    refresh_rate: i32,
    pixel_format: i32,
}

impl From<SdlDisplayMode> for DisplayMode {
    fn from(mode: SdlDisplayMode) -> Self {
        let pixel_format = match mode.format {
            0x16362004 => 1, // SDL_PIXELFORMAT_ARGB8888
            0x16862004 => 2, // SDL_PIXELFORMAT_BGRA8888
            _ => 0,
        };
        Self { width: mode.width, height: mode.height, refresh_rate: mode.refresh_rate.round() as i32, pixel_format }
    }
}

impl DisplayMode {
    fn json(self) -> Value {
        json!({"width": self.width, "height": self.height, "refreshRate": self.refresh_rate, "pixelFormat": self.pixel_format})
    }

    fn from_winit(width: u32, height: u32, refresh_millihertz: u32) -> Self {
        Self { width: width as i32, height: height as i32, refresh_rate: (refresh_millihertz / 1000) as i32, pixel_format: 0 }
    }
}

struct DisplayDetails {
    bounds: Bounds,
    safe_area: Bounds,
    name: String,
    dpi: f64,
    orientation: i32,
}

impl DisplayDetails {
    fn json(self, index: i32, current_mode: DisplayMode, supported: Vec<DisplayMode>) -> Value {
        json!({
            "id": index,
            "bounds": self.bounds.json(),
            "safeArea": self.safe_area.json(),
            "name": self.name,
            "dpi": self.dpi,
            "orientation": self.orientation,
            "currentMode": current_mode.json(),
            "supportedModes": supported.into_iter().map(DisplayMode::json).collect::<Vec<_>>()
        })
    }
}

unsafe extern "C" {
    fn SDL_WasInit(flags: u32) -> u32;
    fn SDL_InitSubSystem(flags: u32) -> bool;
    fn SDL_QuitSubSystem(flags: u32);
    fn SDL_free(pointer: *mut c_void);
    fn SDL_GetCurrentVideoDriver() -> *const c_char;
    fn SDL_GetDisplays(count: *mut i32) -> *mut u32;
    fn SDL_GetDisplayForWindow(window: *mut c_void) -> u32;
    fn SDL_GetDisplayName(display: u32) -> *const c_char;
    fn SDL_GetDisplayBounds(display: u32, bounds: *mut Bounds) -> bool;
    fn SDL_GetDisplayUsableBounds(display: u32, bounds: *mut Bounds) -> bool;
    fn SDL_GetDisplayContentScale(display: u32) -> f32;
    fn SDL_GetCurrentDisplayOrientation(display: u32) -> i32;
    fn SDL_GetCurrentDisplayMode(display: u32) -> *const SdlDisplayMode;
    fn SDL_GetWindowFullscreenMode(window: *mut c_void) -> *const SdlDisplayMode;
    fn SDL_GetFullscreenDisplayModes(display: u32, count: *mut i32) -> *mut *const SdlDisplayMode;
    fn SDL_GetClosestFullscreenDisplayMode(
        display: u32, width: i32, height: i32, refresh_rate: f32, high_density: bool, output: *mut SdlDisplayMode,
    ) -> bool;
    fn SDL_SetWindowFullscreenMode(window: *mut c_void, mode: *const SdlDisplayMode) -> bool;
    fn SDL_AddEventWatch(watch: SdlEventWatch, data: *mut c_void) -> bool;
    fn SDL_RemoveEventWatch(watch: SdlEventWatch, data: *mut c_void);
}

unsafe extern "C" fn watch_orientation(data: *mut c_void, event: *const u32) -> bool {
    if unsafe { *event } == SDL_EVENT_DISPLAY_ORIENTATION {
        let event = unsafe { &*event.cast::<SdlDisplayEvent>() };
        let pending = unsafe { &*data.cast::<DisplayOrientationEvents>() };
        if let Ok(mut queue) = pending.0.lock() {
            queue.push_back((event.display, event.data1));
        }
    }
    true
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_display_watch_orientation() -> *mut DisplayOrientationEvents {
    if unsafe { SDL_WasInit(SDL_INIT_VIDEO) } == 0 {
        return std::ptr::null_mut();
    }
    let mut pending = Box::new(DisplayOrientationEvents(Mutex::new(VecDeque::new())));
    if unsafe { SDL_AddEventWatch(watch_orientation, std::ptr::from_mut(pending.as_mut()).cast()) } {
        Box::into_raw(pending)
    } else {
        std::ptr::null_mut()
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_display_take_orientation(
    pending: *const DisplayOrientationEvents, destination: *mut u8,
) -> bool {
    let Some(pending) = (unsafe { pending.as_ref() }) else { return false };
    if destination.is_null() { return false; }
    let Ok(mut queue) = pending.0.lock() else { return false };
    if queue.is_empty() { return false; }
    let displays = sdl_displays();
    while let Some((display, orientation)) = queue.pop_front() {
        // SDL3 uses stable IDs, while Lime dispatches the display's SDL2 index.
        let Some(index) = displays.iter().position(|&id| id == display) else { continue };
        let bytes = unsafe { std::slice::from_raw_parts_mut(destination, 8) };
        bytes[..4].copy_from_slice(&(index as i32).to_le_bytes());
        bytes[4..].copy_from_slice(&orientation.to_le_bytes());
        return true;
    }
    false
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_display_unwatch_orientation(pending: *mut DisplayOrientationEvents) {
    if !pending.is_null() {
        unsafe { SDL_RemoveEventWatch(watch_orientation, pending.cast()) };
        drop(unsafe { Box::from_raw(pending) });
    }
}

struct TemporaryVideo;

impl Drop for TemporaryVideo {
    fn drop(&mut self) {
        unsafe { SDL_QuitSubSystem(SDL_INIT_VIDEO) };
    }
}

fn service_keep_awake(host: *mut crate::FfiSdlServiceHostHandle) -> Option<flight_sdk::HostPowerKeepAwakeCapability> {
    if host.is_null() { return None; }
    crate::ffi_resolve_sdl_service_power_keep_awake(unsafe { crate::flight_get_sdl_service_host_power_keep_awake(host) })
}

/// Lime reports the screen timeout as allowed while no SDL owner holds the display awake.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_display_get_screen_timeout(host: *mut crate::FfiSdlServiceHostHandle) -> bool {
    service_keep_awake(host).is_none_or(|capability| !flight_sdk::is_power_keep_awake_active(&capability))
}

/// Holds or releases the service host's display keep-awake on its creator thread.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_display_set_screen_timeout(host: *mut crate::FfiSdlServiceHostHandle, allowed: bool) -> bool {
    service_keep_awake(host).is_some_and(|capability| crate::async_callback::set_ffi_native_display_keep_awake(&capability, !allowed))
}

fn with_sdl_video<T>(read: impl FnOnce() -> T) -> Option<T> {
    if unsafe { SDL_WasInit(SDL_INIT_VIDEO) } != 0 {
        return Some(read());
    }
    if !unsafe { SDL_InitSubSystem(SDL_INIT_VIDEO) } {
        return None;
    }
    let _video = TemporaryVideo;
    Some(read())
}

fn sdl_displays() -> Vec<u32> {
    let mut count = 0;
    let ids = unsafe { SDL_GetDisplays(&mut count) };
    if ids.is_null() { return Vec::new(); }
    let displays = unsafe { std::slice::from_raw_parts(ids, count.max(0) as usize) }.to_vec();
    unsafe { SDL_free(ids.cast()) };
    displays
}

fn sdl_current_mode(id: u32) -> Option<DisplayMode> {
    unsafe { SDL_GetCurrentDisplayMode(id).as_ref() }.copied().map(DisplayMode::from)
}

fn sdl_fullscreen_modes(id: u32) -> Vec<SdlDisplayMode> {
    let mut count = 0;
    let modes = unsafe { SDL_GetFullscreenDisplayModes(id, &mut count) };
    if modes.is_null() { return Vec::new(); }
    let list = unsafe { std::slice::from_raw_parts(modes, count.max(0) as usize) }
        .iter().filter_map(|mode| unsafe { mode.as_ref() }.copied()).collect();
    unsafe { SDL_free(modes.cast()) };
    list
}

fn sdl_details(id: u32, display_count: usize) -> Option<DisplayDetails> {
    let mut bounds = Bounds::default();
    if !unsafe { SDL_GetDisplayBounds(id, &mut bounds) } { return None; }
    let mut safe_area = bounds;
    if !unsafe { SDL_GetDisplayUsableBounds(id, &mut safe_area) } {
        safe_area = bounds;
    }
    let name = unsafe { SDL_GetDisplayName(id) };
    let mut name = if name.is_null() { String::new() } else { unsafe { CStr::from_ptr(name) }.to_string_lossy().into_owned() };
    let driver = unsafe { SDL_GetCurrentVideoDriver() };
    let x11 = !driver.is_null() && unsafe { CStr::from_ptr(driver) } == c"x11";
    let mut orientation = unsafe { SDL_GetCurrentDisplayOrientation(id) };
    let scale = unsafe { SDL_GetDisplayContentScale(id) };
    let mut dpi = if scale > 0.0 { f64::from(scale) * 96.0 } else { 96.0 };
    if x11 {
        if display_count == 1 {
            dpi = x11::display_dpi().unwrap_or(dpi);
        }
        if name.is_empty() || name == "screen" {
            name = "Generic X11 Display".into();
            orientation = 0;
        }
    }
    Some(DisplayDetails { bounds, safe_area, name, dpi, orientation })
}

fn sdl_display(window: Option<*mut c_void>, index: i32) -> Option<Value> {
    let displays = sdl_displays();
    let index = if index == -1 {
        let id = unsafe { SDL_GetDisplayForWindow(window?) };
        displays.iter().position(|&display| display == id)?
    } else {
        usize::try_from(index).ok()?
    };
    let id = *displays.get(index)?;
    let details = sdl_details(id, displays.len())?;
    let current = sdl_current_mode(id)?;
    let mut modes: Vec<_> = sdl_fullscreen_modes(id).into_iter().map(DisplayMode::from).collect();
    if modes.is_empty() { modes.push(current); }
    Some(details.json(index as i32, current, modes))
}

fn winit_screens(host: &flight_host_winit::WinitHost) -> Vec<flight_sdk::ScreenInfo> {
    let mut screens = Vec::new();
    if let Some(query) = flight_host_winit::get_winit_host_screen_query_capability(host) {
        (query.get_screens)(&mut screens);
    }
    screens
}

// Flight's Winit screens leave the refresh rate unset, so the current rate is read from the
// screen's display modes at its physical size.
fn winit_screen_mode(host: &flight_host_winit::WinitHost, screen: &flight_sdk::ScreenInfo) -> DisplayMode {
    let (width, height) = (screen.physical_width as u32, screen.physical_height as u32);
    let refresh = if screen.refresh_rate > 0.0 {
        (screen.refresh_rate * 1000.0).round() as u32
    } else {
        winit_screen_modes(host, screen.id).into_iter()
            .filter(|mode| mode.width as u32 == width && mode.height as u32 == height)
            .map(|mode| (mode.refresh_rate * 1000.0).round() as u32).max().unwrap_or(0)
    };
    DisplayMode::from_winit(width, height, refresh)
}

fn winit_current_screen_info(geometry: &DesktopWindowGeometry, host: &flight_host_winit::WinitHost) -> Option<flight_sdk::ScreenInfo> {
    let id = winit_current_screen(geometry)?;
    winit_screens(host).into_iter().find(|screen| screen.id == id)
}

fn winit_display(geometry: &DesktopWindowGeometry, index: i32) -> Option<Value> {
    let current_id = if index == -1 { Some(winit_current_screen(geometry)?) } else { None };
    with_window_host(geometry.native_window, true, |_| None, |host| {
        let screens = winit_screens(host);
        let index = match current_id {
            Some(id) => screens.iter().position(|screen| screen.id == id)?,
            None => usize::try_from(index).ok()?,
        };
        let screen = screens.get(index)?;
        let scale = screen.scale_factor;
        let bounds = Bounds {
            x: (screen.x * scale).round() as i32, y: (screen.y * scale).round() as i32,
            width: screen.physical_width as i32, height: screen.physical_height as i32,
        };
        let details = with_sdl_video(|| {
            let displays = sdl_displays();
            displays.iter().filter_map(|&id| sdl_details(id, displays.len())).find(|display| display.bounds == bounds)
        }).flatten().unwrap_or_else(|| DisplayDetails {
            bounds,
            safe_area: bounds,
            name: screen.label.clone(),
            dpi: scale * 96.0,
            orientation: 0,
        });
        let current = winit_screen_mode(host, screen);
        let mut modes: Vec<_> = winit_screen_modes(host, screen.id)
            .into_iter().map(|mode| DisplayMode::from_winit(mode.width as u32, mode.height as u32,
                (mode.refresh_rate * 1000.0).round() as u32)).collect();
        if modes.is_empty() { modes.push(current); }
        Some(details.json(index as i32, current, modes))
    }).flatten()
}

pub(super) fn winit_current_screen(geometry: &DesktopWindowGeometry) -> Option<f64> {
    let geometry_capability = geometry.host_capabilities().geometry.as_ref()?;
    flight_sdk::get_window_screen_id(geometry_capability, &geometry.window)
}

fn winit_screen_modes(host: &flight_host_winit::WinitHost, screen: f64) -> Vec<ScreenMode> {
    let mut modes = Vec::new();
    if let Some(capability) = flight_host_winit::get_winit_host_screen_display_mode_capability(host) {
        (capability.get_display_modes)(screen, &mut modes);
    }
    modes
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_display_count(geometry: *const DesktopWindowGeometry) -> i32 {
    let geometry = unsafe { geometry.as_ref() };
    if let Some(geometry) = geometry.filter(|geometry| geometry.winit) {
        return with_window_host(geometry.native_window, true, |_| None, |host| {
            Some(winit_screens(host).len() as i32)
        }).flatten().unwrap_or(0);
    }
    with_sdl_video(|| sdl_displays().len() as i32).unwrap_or(0)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_display_read(
    geometry: *const DesktopWindowGeometry, index: i32, destination: *mut u8, capacity: i32,
) -> i32 {
    let geometry = unsafe { geometry.as_ref() };
    let info = if let Some(geometry) = geometry.filter(|geometry| geometry.winit) {
        winit_display(geometry, index)
    } else {
        with_sdl_video(|| sdl_display(geometry.and_then(DesktopWindowGeometry::sdl_window), index)).flatten()
    };
    let Some(info) = info else { return 0 };
    let Ok(bytes) = serde_json::to_vec(&info) else { return 0 };
    let Ok(length) = i32::try_from(bytes.len()) else { return 0 };
    if !destination.is_null() && capacity >= length {
        unsafe { std::ptr::copy_nonoverlapping(bytes.as_ptr(), destination, bytes.len()) };
    }
    length
}

fn window_mode(geometry: &DesktopWindowGeometry) -> Option<DisplayMode> {
    if let Some(mode) = geometry.display_mode.get() { return Some(mode); }
    if geometry.winit {
        return with_window_host(geometry.native_window, true, |_| None, |host| {
            Some(winit_screen_mode(host, &winit_current_screen_info(geometry, host)?))
        }).flatten();
    }
    let window = geometry.sdl_window()?;
    let fullscreen = unsafe { SDL_GetWindowFullscreenMode(window).as_ref() };
    fullscreen.copied().map(DisplayMode::from).or_else(|| sdl_current_mode(unsafe { SDL_GetDisplayForWindow(window) }))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_display_mode(geometry: *const DesktopWindowGeometry, destination: *mut u8) -> bool {
    if destination.is_null() { return false; }
    let Some(mode) = (unsafe { geometry.as_ref() }).and_then(window_mode) else { return false };
    let bytes = unsafe { std::slice::from_raw_parts_mut(destination, 16) };
    for (field, value) in bytes.chunks_exact_mut(4).zip([mode.width, mode.height, mode.refresh_rate, mode.pixel_format]) {
        field.copy_from_slice(&value.to_le_bytes());
    }
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_display_set_mode(
    geometry: *const DesktopWindowGeometry, width: i32, height: i32, refresh_rate: i32, pixel_format: i32,
) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    if width <= 0 || height <= 0 { return false; }
    let mut mode = if geometry.winit {
        let Some(screen) = winit_current_screen(geometry) else { return false };
        let selected = with_window_host(geometry.native_window, true, |_| None, |host| {
            #[cfg(target_os = "linux")]
            if super::openfl_desktop_window::winit_x11_window_id(host).is_none() { return None; }
            let refresh = if refresh_rate > 0 {
                (refresh_rate as u32).saturating_mul(1000)
            } else {
                winit_screen_mode(host, &winit_current_screen_info(geometry, host)?).refresh_rate as u32 * 1000
            };
            let mode = winit_screen_modes(host, screen).into_iter().min_by_key(|mode| {
                let size_error = u64::from((mode.width as u32).abs_diff(width as u32))
                    + u64::from((mode.height as u32).abs_diff(height as u32));
                let millihertz = (mode.refresh_rate * 1000.0).round() as u32;
                (size_error, millihertz.abs_diff(refresh))
            })?;
            let fullscreen = geometry.host_capabilities().fullscreen.as_ref()
                .and_then(|fullscreen| flight_sdk::get_window_fullscreen_state(fullscreen, &geometry.window));
            if fullscreen == Some(true) {
                let capability = flight_host_winit::get_winit_host_window_fullscreen_capability(host)?;
                let apply = capability.set_exclusive_fullscreen.as_ref()?;
                let _ = apply(&geometry.window, screen, &mode);
            }
            Some(mode)
        }).flatten();
        let Some(mode) = selected else { return false };
        let display = DisplayMode::from_winit(mode.width as u32, mode.height as u32,
            (mode.refresh_rate * 1000.0).round() as u32);
        geometry.winit_display_mode.replace(Some((screen, mode)));
        display
    } else {
        let Some(window) = geometry.sdl_window() else { return false };
        let id = unsafe { SDL_GetDisplayForWindow(window) };
        let exact = sdl_fullscreen_modes(id).into_iter().find(|&mode| {
            let mode = DisplayMode::from(mode);
            mode.width == width && mode.height == height && mode.pixel_format == pixel_format
                && (refresh_rate <= 0 || mode.refresh_rate == refresh_rate)
        });
        let selected = if let Some(mode) = exact { mode } else {
            let mut closest = SdlDisplayMode::default();
            if !unsafe { SDL_GetClosestFullscreenDisplayMode(id, width, height, refresh_rate.max(0) as f32, true, &mut closest) } {
                return false;
            }
            closest
        };
        if !unsafe { SDL_SetWindowFullscreenMode(window, &selected) } { return false; }
        DisplayMode::from(selected)
    };
    // Lime retains a positive requested refresh rate in its window mode.
    if refresh_rate > 0 { mode.refresh_rate = refresh_rate; }
    geometry.display_mode.set(Some(mode));
    true
}

#[cfg(target_os = "linux")]
pub(super) mod x11 {
    use super::*;
    use std::ffi::{c_int, c_long, c_ulong};

    unsafe extern "C" {
        fn SDL_LoadObject(path: *const c_char) -> *mut c_void;
        fn SDL_LoadFunction(library: *mut c_void, name: *const c_char) -> Option<unsafe extern "C" fn()>;
        fn SDL_UnloadObject(library: *mut c_void);
    }

    struct Library(*mut c_void);

    impl Drop for Library {
        fn drop(&mut self) { unsafe { SDL_UnloadObject(self.0) } }
    }

    struct Connection {
        library: Library,
        display: *mut c_void,
        close: unsafe extern "C" fn(*mut c_void) -> c_int,
    }

    impl Connection {
        fn open() -> Option<Self> {
            let library = unsafe { SDL_LoadObject(c"libX11.so.6".as_ptr()) };
            if library.is_null() { return None; }
            let library = Library(library);
            let load = |name: &CStr| unsafe { SDL_LoadFunction(library.0, name.as_ptr()) };
            let open: unsafe extern "C" fn(*const c_char) -> *mut c_void = unsafe { std::mem::transmute(load(c"XOpenDisplay")?) };
            let close = unsafe { std::mem::transmute(load(c"XCloseDisplay")?) };
            let display = unsafe { open(std::ptr::null()) };
            if display.is_null() { return None; }
            Some(Self { library, display, close })
        }

        fn symbol(&self, name: &CStr) -> Option<unsafe extern "C" fn()> {
            unsafe { SDL_LoadFunction(self.library.0, name.as_ptr()) }
        }

        fn opacity_atom(&self) -> Option<c_ulong> {
            let intern: unsafe extern "C" fn(*mut c_void, *const c_char, c_int) -> c_ulong
                = unsafe { std::mem::transmute(self.symbol(c"XInternAtom")?) };
            Some(unsafe { intern(self.display, c"_NET_WM_WINDOW_OPACITY".as_ptr(), 0) })
        }
    }

    impl Drop for Connection {
        fn drop(&mut self) { unsafe { (self.close)(self.display) }; }
    }

    pub fn display_dpi() -> Option<f64> {
        let connection = Connection::open()?;
        let default_screen: unsafe extern "C" fn(*mut c_void) -> i32
            = unsafe { std::mem::transmute(connection.symbol(c"XDefaultScreen")?) };
        let dimensions = [connection.symbol(c"XDisplayWidth")?, connection.symbol(c"XDisplayHeight")?,
            connection.symbol(c"XDisplayWidthMM")?, connection.symbol(c"XDisplayHeightMM")?];
        let screen = unsafe { default_screen(connection.display) };
        let [width, height, width_mm, height_mm] = dimensions.map(|query| {
            let query: unsafe extern "C" fn(*mut c_void, i32) -> i32 = unsafe { std::mem::transmute(query) };
            unsafe { query(connection.display, screen) as f64 }
        });
        (width_mm > 0.0 && height_mm > 0.0)
            .then(|| f64::from((25.4 * width.hypot(height) / width_mm.hypot(height_mm)) as f32))
    }

    const XA_CARDINAL: c_ulong = 6;

    pub fn window_opacity(window: u64) -> Option<f32> {
        let connection = Connection::open()?;
        let atom = connection.opacity_atom()?;
        let get: unsafe extern "C" fn(
            *mut c_void, c_ulong, c_ulong, c_long, c_long, c_int, c_ulong, *mut c_ulong, *mut c_int,
            *mut c_ulong, *mut c_ulong, *mut *mut u8,
        ) -> c_int = unsafe { std::mem::transmute(connection.symbol(c"XGetWindowProperty")?) };
        let free: unsafe extern "C" fn(*mut c_void) -> c_int
            = unsafe { std::mem::transmute(connection.symbol(c"XFree")?) };
        let (mut kind, mut format, mut count, mut remaining) = (0, 0, 0, 0);
        let mut data = std::ptr::null_mut();
        let result = unsafe {
            get(connection.display, window as c_ulong, atom, 0, 1, 0, XA_CARDINAL,
                &mut kind, &mut format, &mut count, &mut remaining, &mut data)
        };
        let opacity = if result == 0 && kind == XA_CARDINAL && format == 32 && count == 1 && !data.is_null() {
            let value = unsafe { *data.cast::<c_ulong>() } as u32;
            (f64::from(value) / f64::from(u32::MAX)) as f32
        } else {
            1.0
        };
        if !data.is_null() { unsafe { free(data.cast()) }; }
        (result == 0).then_some(opacity)
    }

    pub fn set_window_opacity(window: u64, opacity: f32) -> Option<()> {
        if !opacity.is_finite() { return None; }
        let connection = Connection::open()?;
        let atom = connection.opacity_atom()?;
        let sync: unsafe extern "C" fn(*mut c_void, c_int) -> c_int
            = unsafe { std::mem::transmute(connection.symbol(c"XSync")?) };
        let window = window as c_ulong;
        if opacity >= 1.0 {
            let delete: unsafe extern "C" fn(*mut c_void, c_ulong, c_ulong) -> c_int
                = unsafe { std::mem::transmute(connection.symbol(c"XDeleteProperty")?) };
            unsafe { delete(connection.display, window, atom) };
        } else {
            let change: unsafe extern "C" fn(*mut c_void, c_ulong, c_ulong, c_ulong, c_int, c_int, *const u8, c_int) -> c_int
                = unsafe { std::mem::transmute(connection.symbol(c"XChangeProperty")?) };
            let value = (f64::from(opacity.max(0.0)) * f64::from(u32::MAX)) as c_ulong;
            unsafe { change(connection.display, window, atom, XA_CARDINAL, 32, 0, std::ptr::from_ref(&value).cast(), 1) };
        }
        unsafe { sync(connection.display, 0) };
        Some(())
    }
}

#[cfg(not(target_os = "linux"))]
pub(super) mod x11 {
    pub fn display_dpi() -> Option<f64> { None }
    pub fn window_opacity(_: u64) -> Option<f32> { None }
    pub fn set_window_opacity(_: u64, _: f32) -> Option<()> { None }
}
