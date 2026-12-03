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
}

type PointerQueue = Arc<Mutex<VecDeque<(PointerAction, InputPointerData)>>>;

pub struct DesktopPointerInput {
    pending: PointerQueue,
    releases: [InputIngressRelease; 3],
}

fn pointer_slot(
    pending: &PointerQueue,
    action: PointerAction,
) -> Arc<dyn Fn(&InputPointerData) + Sync + Send> {
    let pending = Arc::clone(pending);
    return Arc::new(move |event| {
        if event.pointer_type == PointerType::Mouse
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
    fn new(ingress: &HostInputIngressCapability, source: &InputIngressSource) -> Self {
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
        let releases = [
            (ingress.attach_pointer)(source, sink.clone(), None),
            (ingress.attach_relative_pointer)(source, sink.clone(), None),
            (ingress.attach_wheel)(source, sink, None),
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

pub(super) fn find_window_input(
    window: *const c_void,
    winit: bool,
) -> Option<(HostInputIngressCapability, InputIngressSource)> {
    if winit {
        let entry = crate::ffi_find_winit_host(window.addr())?;
        let host = entry.host.as_ref()?.try_borrow().ok()?;
        return Some((
            flight_host_winit::get_winit_host_input_ingress_capability(&host).clone(),
            flight_host_winit::get_winit_host_input_source(&host).clone(),
        ));
    }
    let token = crate::ffi_resolve_sdl_gl_host(window.cast())?;
    return crate::ffi_with_sdl_gl_registry(|registry| {
        let entry = registry.hosts.get(&token)?;
        return Some((
            flight_host_sdl::get_sdl_host_input_ingress_capability(&entry.host).clone(),
            flight_host_sdl::get_sdl_host_input_source(&entry.host).clone(),
        ));
    })
    .flatten();
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_attach_desktop_pointer(
    window: *const c_void,
    winit: bool,
) -> *mut DesktopPointerInput {
    std::panic::catch_unwind(|| {
        find_window_input(window, winit).map_or(std::ptr::null_mut(), |(ingress, source)| {
            return Box::into_raw(Box::new(DesktopPointerInput::new(&ingress, &source)));
        })
    })
    .unwrap_or(std::ptr::null_mut())
}

/// Copies one event into a caller-owned 48-byte little-endian record.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_read_desktop_pointer(
    input: *mut DesktopPointerInput,
    destination: *mut u8,
) -> bool {
    let Some(input) = (unsafe { input.as_ref() }) else { return false };
    if destination.is_null() {
        return false;
    }
    let Ok(mut queue) = input.pending.lock() else { return false };
    let Some((action, event)) = queue.pop_front() else { return false };
    let bytes = unsafe { std::slice::from_raw_parts_mut(destination, 48) };
    bytes[0] = action as u8;
    bytes[1] = event.wheel_mode as u8;
    bytes[2] = u8::from(event.ctrl_key)
        | (u8::from(event.alt_key) << 1)
        | (u8::from(event.shift_key) << 2)
        | (u8::from(event.meta_key) << 3);
    bytes[3] = 0;
    bytes[4..8].copy_from_slice(&event.button.to_le_bytes());
    bytes[8..16].copy_from_slice(&event.x.to_le_bytes());
    bytes[16..24].copy_from_slice(&event.y.to_le_bytes());
    bytes[24..32].copy_from_slice(&event.delta_x.to_le_bytes());
    bytes[32..40].copy_from_slice(&event.delta_y.to_le_bytes());
    bytes[40..48].copy_from_slice(&event.time_stamp.to_le_bytes());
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
