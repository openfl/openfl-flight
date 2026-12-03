use std::ffi::c_void;

use flight_sdk::{AppWindow, HostWindowGeometryCapability, Ref, WindowBounds};

pub struct DesktopWindowGeometry {
    host: HostWindowGeometryCapability,
    window: Ref<AppWindow>,
}

fn find_geometry(window: *const c_void, winit: bool) -> Option<HostWindowGeometryCapability> {
    if winit {
        let entry = crate::ffi_find_winit_host(window.addr())?;
        let host = entry.host.as_ref()?.try_borrow().ok()?;
        return flight_host_winit::get_winit_host_window_geometry_capability(&host).cloned();
    }

    let token = crate::ffi_resolve_sdl_gl_host(window.cast())?;
    return crate::ffi_with_sdl_gl_registry(|registry| {
        let entry = registry.hosts.get(&token)?;
        return flight_host_sdl::get_sdl_host_window_geometry_capability(&entry.host).cloned();
    })
    .flatten();
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_window_geometry(
    window: *const c_void,
    winit: bool,
) -> *mut DesktopWindowGeometry {
    std::panic::catch_unwind(|| {
        let Some(host) = find_geometry(window, winit) else { return std::ptr::null_mut() };
        let window = flight_sdk::create_app_window();
        return Box::into_raw(Box::new(DesktopWindowGeometry { host, window }));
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
        (geometry.host.get_bounds)(&mut bounds, &geometry.window);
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
        (geometry.host.set_size)(&geometry.window, width as f32, height as f32);
    }))
    .is_ok();
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_window_geometry_free(geometry: *mut DesktopWindowGeometry) {
    if !geometry.is_null() {
        drop(unsafe { Box::from_raw(geometry) });
    }
}
