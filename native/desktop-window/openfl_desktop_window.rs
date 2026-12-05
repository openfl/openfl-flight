use std::cell::RefCell;
use std::ffi::{CString, c_char, c_void};
use std::sync::Arc;
use std::sync::atomic::{AtomicU32, Ordering};

use flight_sdk::{AppLifecycleState, AppUnsubscribe, AppWindow, HostLifecycleCapability, HostWindowCapabilities, Ref, WindowBounds};

unsafe extern "C" {
    fn SDL_OpenURL(url: *const c_char) -> bool;
    fn SDL_CreateSystemCursor(id: i32) -> *mut c_void;
    fn SDL_SetCursor(cursor: *mut c_void) -> bool;
    fn SDL_DestroyCursor(cursor: *mut c_void);
    fn SDL_ShowCursor() -> bool;
    fn SDL_HideCursor() -> bool;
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
    lifecycle: HostLifecycleCapability,
    window: Ref<AppWindow>,
    native_window: *const c_void,
    winit: bool,
    sdl_cursors: RefCell<[*mut c_void; 12]>,
    close_requests: RefCell<Option<DesktopCloseRequests>>,
}

struct DesktopCloseRequests {
    pending: Arc<AtomicU32>,
    unsubscribe: AppUnsubscribe,
}

impl DesktopWindowGeometry {
    fn set_decorated(&self, decorated: bool) -> Option<()> {
        if self.winit {
            let entry = crate::ffi_find_winit_host(self.native_window.addr())?;
            let host = entry.host.as_ref()?.try_borrow().ok()?;
            return host.set_decorated(decorated).then_some(());
        }
        let token = crate::ffi_resolve_sdl_gl_host(self.native_window.cast())?;
        crate::ffi_with_sdl_gl_registry(|registry| {
            registry.hosts.get_mut(&token)?.host.set_decorated(decorated).then_some(())
        }).flatten()
    }

    fn set_cursor(&self, style: i32) -> bool {
        if self.winit {
            let Some(entry) = crate::ffi_find_winit_host(self.native_window.addr()) else { return false };
            let Some(host) = entry.host.as_ref().and_then(|host| host.try_borrow().ok()) else { return false };
            return host.set_system_cursor(style);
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

impl Drop for DesktopWindowGeometry {
    fn drop(&mut self) {
        if let Some(requests) = self.close_requests.get_mut().take() {
            (requests.unsubscribe)();
        }
        if self.winit {
            return;
        }
        // SDL resets the active cursor to its default when that cursor is destroyed.
        for cursor in self.sdl_cursors.get_mut().iter().copied().filter(|cursor| !cursor.is_null()) {
            unsafe { SDL_DestroyCursor(cursor) };
        }
        unsafe { SDL_ShowCursor() };
    }
}

fn find_window(window: *const c_void, winit: bool) -> Option<(HostWindowCapabilities, HostLifecycleCapability)> {
    if winit {
        let entry = crate::ffi_find_winit_host(window.addr())?;
        let host = entry.host.as_ref()?.try_borrow().ok()?;
        return Some((
            flight_host_winit::get_winit_host_window_capabilities(&host).clone(),
            flight_host_winit::get_winit_host_lifecycle_capability(&host).clone(),
        ));
    }

    let token = crate::ffi_resolve_sdl_gl_host(window.cast())?;
    return crate::ffi_with_sdl_gl_registry(|registry| {
        let entry = registry.hosts.get(&token)?;
        return Some((
            flight_host_sdl::get_sdl_host_window_capabilities(&entry.host).clone(),
            flight_host_sdl::get_sdl_host_lifecycle_capability(&entry.host).clone(),
        ));
    })
    .flatten();
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_window_geometry(
    window: *const c_void,
    winit: bool,
) -> *mut DesktopWindowGeometry {
    std::panic::catch_unwind(|| {
        let Some((host, lifecycle)) = find_window(window, winit) else { return std::ptr::null_mut() };
        if host.geometry.is_none() { return std::ptr::null_mut(); }
        let geometry = DesktopWindowGeometry {
            host, lifecycle, window: flight_sdk::create_app_window(), native_window: window, winit,
            sdl_cursors: RefCell::new([std::ptr::null_mut(); 12]),
            close_requests: RefCell::new(None),
        };
        return Box::into_raw(Box::new(geometry));
    })
    .unwrap_or(std::ptr::null_mut())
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
        (geometry.lifecycle.get_state)() == AppLifecycleState::Active
    })).unwrap_or(false);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_fullscreen(geometry: *const DesktopWindowGeometry) -> bool {
    let Some(geometry) = (unsafe { geometry.as_ref() }) else { return false };
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        if geometry.winit {
            let entry = crate::ffi_find_winit_host(geometry.native_window.addr())?;
            let host = entry.host.as_ref()?.try_borrow().ok()?;
            return Some(host.is_fullscreen());
        }
        let token = crate::ffi_resolve_sdl_gl_host(geometry.native_window.cast())?;
        crate::ffi_with_sdl_gl_registry(|registry| {
            let entry = registry.hosts.get(&token)?;
            Some(entry.host.is_fullscreen())
        }).flatten()
    })).ok().flatten().unwrap_or(false);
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
            2 => (host.fullscreen.as_ref()?.set_fullscreen)(window, first != 0),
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
