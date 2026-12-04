use std::collections::VecDeque;
use std::ffi::c_void;
use std::sync::{Arc, Mutex};

use flight_sdk::{
    HostInputIngressCapability, InputIngressRelease, InputIngressSink, InputIngressSource,
    InputPointerData, PointerType,
};

#[derive(Clone, Copy)]
#[repr(u8)]
enum PointerAction {
    Move = 1,
    Down,
    Up,
    Cancel,
    Wheel,
    RelativeMove,
    Leave,
}

type PointerQueue = Arc<Mutex<VecDeque<(PointerAction, InputPointerData)>>>;

pub struct DesktopPointerInput {
    pending: PointerQueue,
    releases: [InputIngressRelease; 4],
}

fn pointer_slot(
    pending: &PointerQueue,
    action: PointerAction,
) -> Arc<dyn Fn(&InputPointerData) + Sync + Send> {
    let pending = Arc::clone(pending);
    return Arc::new(move |event| {
        if matches!(event.pointer_type, PointerType::Mouse | PointerType::Touch)
            && let Ok(mut queue) = pending.lock()
        {
            queue.push_back((action, event.clone()));
        }
    });
}

fn ignore<T>() -> Arc<dyn Fn(&T) + Sync + Send> {
    return Arc::new(|_| {});
}

impl DesktopPointerInput {
    fn new(
        ingress: &HostInputIngressCapability,
        source: &InputIngressSource,
        subscribe_leave: impl FnOnce(Arc<dyn Fn() + Send + Sync>) -> InputIngressRelease,
    ) -> Self {
        let pending = PointerQueue::default();
        let sink = InputIngressSink {
            gamepad_axis_move: ignore(),
            gamepad_button_down: ignore(),
            gamepad_button_up: ignore(),
            gamepad_connect: ignore(),
            gamepad_disconnect: ignore(),
            is_enabled: Arc::new(|| true),
            key_down: ignore(),
            key_up: ignore(),
            pointer_cancel: pointer_slot(&pending, PointerAction::Cancel),
            pointer_down: pointer_slot(&pending, PointerAction::Down),
            pointer_move: pointer_slot(&pending, PointerAction::Move),
            pointer_move_relative: pointer_slot(&pending, PointerAction::RelativeMove),
            pointer_up: pointer_slot(&pending, PointerAction::Up),
            text_edit: ignore(),
            text_input: ignore(),
            wheel: pointer_slot(&pending, PointerAction::Wheel),
        };
        let leave_queue = Arc::downgrade(&pending);
        let leave = subscribe_leave(Arc::new(move || {
            if let Some(pending) = leave_queue.upgrade()
                && let Ok(mut queue) = pending.lock()
            {
                queue.push_back((PointerAction::Leave, InputPointerData::default()));
            }
        }));
        let releases = [
            (ingress.attach_pointer)(source, sink.clone(), None),
            (ingress.attach_relative_pointer)(source, sink.clone(), None),
            (ingress.attach_wheel)(source, sink, None),
            leave,
        ];
        return Self { pending, releases };
    }
}

impl Drop for DesktopPointerInput {
    fn drop(&mut self) {
        for release in &self.releases {
            release();
        }
    }
}

fn with_window_host<T>(
    window: *const c_void,
    winit: bool,
    sdl_host: impl FnOnce(&flight_host_sdl::SdlHost) -> T,
    winit_host: impl FnOnce(&flight_host_winit::WinitHost) -> T,
) -> Option<T> {
    if winit {
        let entry = crate::ffi_find_winit_host(window.addr())?;
        let host = entry.host.as_ref()?.try_borrow().ok()?;
        return Some(winit_host(&host));
    }
    let token = crate::ffi_resolve_sdl_gl_host(window.cast())?;
    return crate::ffi_with_sdl_gl_registry(|registry| {
        let entry = registry.hosts.get(&token)?;
        return Some(sdl_host(&entry.host));
    })
    .flatten();
}

pub(super) fn find_window_input(
    window: *const c_void,
    winit: bool,
) -> Option<(HostInputIngressCapability, InputIngressSource)> {
    return with_window_host(window, winit,
        |host| (
            flight_host_sdl::get_sdl_host_input_ingress_capability(host).clone(),
            flight_host_sdl::get_sdl_host_input_source(host).clone(),
        ),
        |host| (
            flight_host_winit::get_winit_host_input_ingress_capability(host).clone(),
            flight_host_winit::get_winit_host_input_source(host).clone(),
        ),
    );
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_attach_desktop_pointer(
    window: *const c_void,
    winit: bool,
) -> *mut DesktopPointerInput {
    std::panic::catch_unwind(|| {
        with_window_host(window, winit,
            |host| DesktopPointerInput::new(
                flight_host_sdl::get_sdl_host_input_ingress_capability(host),
                flight_host_sdl::get_sdl_host_input_source(host),
                |listener| host.on_cursor_leave(listener),
            ),
            |host| DesktopPointerInput::new(
                flight_host_winit::get_winit_host_input_ingress_capability(host),
                flight_host_winit::get_winit_host_input_source(host),
                |listener| host.on_cursor_leave(listener),
            ),
        ).map_or(std::ptr::null_mut(), |input| Box::into_raw(Box::new(input)))
    })
    .unwrap_or(std::ptr::null_mut())
}

/// Copies one event into a caller-owned 48-byte little-endian record.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_read_desktop_pointer(
    input: *mut DesktopPointerInput,
    destination: *mut u8,
) -> bool {
    unsafe { read_desktop_pointer(input, destination, 48) }
}

/// Copies one event and its native touch metadata into a 72-byte record.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_read_desktop_pointer_with_touch(
    input: *mut DesktopPointerInput,
    destination: *mut u8,
) -> bool {
    unsafe { read_desktop_pointer(input, destination, 72) }
}

unsafe fn read_desktop_pointer(input: *mut DesktopPointerInput, destination: *mut u8, length: usize) -> bool {
    let Some(input) = (unsafe { input.as_ref() }) else { return false };
    if destination.is_null() {
        return false;
    }
    let Ok(mut queue) = input.pending.lock() else { return false };
    let Some((action, event)) = queue.pop_front() else { return false };
    let bytes = unsafe { std::slice::from_raw_parts_mut(destination, length) };
    bytes[0] = action as u8;
    bytes[1] = event.wheel_mode as u8;
    bytes[2] = u8::from(event.ctrl_key)
        | (u8::from(event.alt_key) << 1)
        | (u8::from(event.shift_key) << 2)
        | (u8::from(event.meta_key) << 3);
    bytes[8..16].copy_from_slice(&event.x.to_le_bytes());
    bytes[16..24].copy_from_slice(&event.y.to_le_bytes());
    if event.pointer_type == PointerType::Touch {
        bytes[3] = 1;
        bytes[4..8].copy_from_slice(&event.pointer_id.to_le_bytes());
        bytes[24..32].copy_from_slice(&event.width.to_le_bytes());
        bytes[32..40].copy_from_slice(&event.height.to_le_bytes());
        bytes[40..44].copy_from_slice(&event.pressure.to_le_bytes());
        bytes[44..48].fill(0);
        if length == 72 {
            bytes[48..52].copy_from_slice(&event.touch_finger_id.to_le_bytes());
            bytes[52..56].copy_from_slice(&event.touch_device_id.to_le_bytes());
            bytes[56..64].copy_from_slice(&event.delta_x.to_le_bytes());
            bytes[64..72].copy_from_slice(&event.delta_y.to_le_bytes());
        }
    } else {
        bytes[3] = if event.pointer_type == PointerType::Mouse && !event.is_primary { 2 } else { 0 };
        bytes[4..8].copy_from_slice(&event.button.to_le_bytes());
        bytes[24..32].copy_from_slice(&event.delta_x.to_le_bytes());
        bytes[32..40].copy_from_slice(&event.delta_y.to_le_bytes());
        bytes[40..48].copy_from_slice(&event.time_stamp.to_le_bytes());
    }
    return true;
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_detach_desktop_pointer(input: *mut DesktopPointerInput) {
    if !input.is_null() {
        let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
            drop(unsafe { Box::from_raw(input) });
        }));
    }
}
