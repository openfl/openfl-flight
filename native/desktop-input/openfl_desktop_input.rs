use std::cell::RefCell;
use std::collections::{HashMap, VecDeque};
use std::ffi::c_void;
use std::sync::atomic::{AtomicBool, Ordering};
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
    Enter,
}

type PointerQueue = Arc<Mutex<VecDeque<(PointerAction, InputPointerData)>>>;

pub struct DesktopPointerInput {
    pending: PointerQueue,
    releases: [InputIngressRelease; 3],
}

// Crossings carry no position OpenFL reads, so they queue empty records.
fn crossing_slot(
    pending: &PointerQueue,
    action: PointerAction,
) -> Arc<dyn Fn(&InputPointerData) + Sync + Send> {
    let pending = Arc::clone(pending);
    return Arc::new(move |_| {
        if let Ok(mut queue) = pending.lock() {
            queue.push_back((action, InputPointerData::default()));
        }
    });
}

fn pointer_slot(
    pending: &PointerQueue,
    action: PointerAction,
    touch_mouse: Option<&TouchMouse>,
    locked: Option<&LockedPointer>,
) -> Arc<dyn Fn(&InputPointerData) + Sync + Send> {
    let pending = Arc::clone(pending);
    let touch_mouse = touch_mouse.cloned();
    let locked = locked.cloned();
    return Arc::new(move |event| {
        if matches!(event.pointer_type, PointerType::Mouse | PointerType::Touch)
            && let Ok(mut queue) = pending.lock()
        {
            if let Some(touch_mouse) = &touch_mouse
                && event.pointer_type == PointerType::Touch
            {
                synthesize_touch_mouse(touch_mouse, &mut queue, action, event);
            }
            if let Some(locked) = &locked
                && event.pointer_type == PointerType::Mouse
            {
                locked.track(&mut queue, action, event);
                return;
            }
            queue.push_back((action, event.clone()));
        }
    });
}

// Where Winit can only confine the cursor, a locked pointer still behaves like a lock: the
// reported position moves by the relative deltas, clamped to the window, and buttons and wheel
// report that position. The confined cursor's own moves are not reported meanwhile.
#[derive(Clone)]
struct LockedPointer {
    grab: Arc<AtomicBool>,
    // The window's scale factor and physical client size, while the window lives.
    window: Arc<dyn Fn() -> Option<(f64, u32, u32)> + Send + Sync>,
    position: Arc<Mutex<(f64, f64)>>,
}

impl LockedPointer {
    fn track(&self, queue: &mut VecDeque<(PointerAction, InputPointerData)>, action: PointerAction, event: &InputPointerData) {
        let Ok(mut position) = self.position.lock() else { return };
        let window = (self.window)();
        let locked = self.grab.load(Ordering::Acquire) && window.is_some();
        let mut event = event.clone();
        match action {
            PointerAction::Move if locked => return,
            PointerAction::RelativeMove if locked => {
                let (scale, width, height) = window.unwrap();
                *position = (
                    (position.0 * scale + event.delta_x).clamp(0.0, f64::from(width.saturating_sub(1))) / scale,
                    (position.1 * scale + event.delta_y).clamp(0.0, f64::from(height.saturating_sub(1))) / scale,
                );
                let mut moved = event.clone();
                moved.x = position.0;
                moved.y = position.1;
                moved.delta_x = 0.0;
                moved.delta_y = 0.0;
                queue.push_back((PointerAction::Move, moved));
            }
            PointerAction::Down | PointerAction::Up | PointerAction::Wheel | PointerAction::Cancel if locked => {
                event.x = position.0;
                event.y = position.1;
            }
            PointerAction::Move | PointerAction::Down | PointerAction::Up => *position = (event.x, event.y),
            _ => {}
        }
        queue.push_back((action, event));
    }
}

thread_local! {
    // Whether Flight holds the pointer grab of each Winit window, keyed by its native window.
    static WINIT_POINTER_GRABS: RefCell<HashMap<usize, Arc<AtomicBool>>> = RefCell::new(HashMap::new());
}

thread_local! {
    // The scale factor and physical client size of each Winit window, registered by its window
    // adapter from Flight's window geometry and screen queries.
    static WINIT_WINDOW_METRICS: RefCell<HashMap<usize, WinitWindowMetrics>> = RefCell::new(HashMap::new());
}

pub(super) type WinitWindowMetrics = Arc<dyn Fn() -> Option<(f64, u32, u32)>>;

pub(super) fn set_winit_window_metrics(window: *const c_void, metrics: Option<WinitWindowMetrics>) {
    WINIT_WINDOW_METRICS.with(|registry| match metrics {
        Some(metrics) => { registry.borrow_mut().insert(window.addr(), metrics); }
        None => { registry.borrow_mut().remove(&window.addr()); }
    });
}

pub(super) fn winit_pointer_grab(window: *const c_void) -> Arc<AtomicBool> {
    WINIT_POINTER_GRABS.with(|grabs| Arc::clone(grabs.borrow_mut().entry(window.addr()).or_default()))
}

// The first finger down drives a mouse until it lifts, in SDL's order: the mouse
// events precede the touch event. Later fingers never take over, as in SDL.
type TouchMouse = Arc<Mutex<Option<(i32, i32)>>>;

fn synthesize_touch_mouse(
    touch_mouse: &TouchMouse,
    queue: &mut VecDeque<(PointerAction, InputPointerData)>,
    action: PointerAction,
    event: &InputPointerData,
) {
    let Ok(mut tracked) = touch_mouse.lock() else { return };
    let contact = (event.device_id, event.pointer_id);
    let mouse = |button_action: PointerAction, buttons: u32| {
        let mut data = InputPointerData::default();
        data.pointer_type = PointerType::Mouse;
        data.is_primary = false;
        data.x = event.x;
        data.y = event.y;
        data.buttons = buttons;
        data.time_stamp = event.time_stamp;
        data.ctrl_key = event.ctrl_key;
        data.alt_key = event.alt_key;
        data.shift_key = event.shift_key;
        data.meta_key = event.meta_key;
        (button_action, data)
    };
    match action {
        PointerAction::Down if tracked.is_none() => {
            *tracked = Some(contact);
            queue.push_back(mouse(PointerAction::Move, 0));
            queue.push_back(mouse(PointerAction::Down, 1));
        }
        PointerAction::Move if *tracked == Some(contact) => queue.push_back(mouse(PointerAction::Move, 1)),
        PointerAction::Up | PointerAction::Cancel if *tracked == Some(contact) => {
            *tracked = None;
            queue.push_back(mouse(PointerAction::Up, 0));
        }
        _ => {}
    }
}

fn ignore<T>() -> Arc<dyn Fn(&T) + Sync + Send> {
    return Arc::new(|_| {});
}

impl DesktopPointerInput {
    fn new(
        ingress: &HostInputIngressCapability,
        source: &InputIngressSource,
        touch_mouse: bool,
        locked: Option<LockedPointer>,
    ) -> Self {
        let pending = PointerQueue::default();
        let touch_mouse = touch_mouse.then(TouchMouse::default);
        let touch_mouse = touch_mouse.as_ref();
        let locked = locked.as_ref();
        let sink = InputIngressSink {
            gamepad_axis_move: ignore(),
            gamepad_button_down: ignore(),
            gamepad_button_up: ignore(),
            gamepad_connect: ignore(),
            gamepad_disconnect: ignore(),
            is_enabled: Arc::new(|| true),
            key_down: ignore(),
            key_up: ignore(),
            pointer_cancel: pointer_slot(&pending, PointerAction::Cancel, touch_mouse, locked),
            pointer_down: pointer_slot(&pending, PointerAction::Down, touch_mouse, locked),
            pointer_enter: crossing_slot(&pending, PointerAction::Enter),
            pointer_leave: crossing_slot(&pending, PointerAction::Leave),
            pointer_move: pointer_slot(&pending, PointerAction::Move, touch_mouse, locked),
            pointer_move_relative: pointer_slot(&pending, PointerAction::RelativeMove, None, locked),
            pointer_up: pointer_slot(&pending, PointerAction::Up, touch_mouse, locked),
            text_edit: ignore(),
            text_input: ignore(),
            wheel: pointer_slot(&pending, PointerAction::Wheel, None, locked),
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

pub(super) fn with_window_host<T>(
    window: *const c_void,
    winit: bool,
    sdl_host: impl FnOnce(&flight_host_sdl::SdlHost) -> T,
    winit_host: impl FnOnce(&flight_host_winit::WinitHost) -> T,
) -> Option<T> {
    if winit {
        let entry = crate::ffi_find_winit_host(window.addr())?;
        return crate::ffi_with_winit_host(entry, |host| Some(winit_host(host)));
    }
    // A window without a renderer (Flight's caller-presents backend) is owned as an SDL WGPU window is.
    if let Some(owner) = crate::ffi_find_sdl_wgpu_compat(window.addr()) {
        return crate::ffi_with_sdl_native_window_host(owner.window.get(), sdl_host);
    }
    let token = crate::ffi_resolve_sdl_gl_host(window.cast())?;
    return crate::ffi_with_sdl_gl_compat_host(token, sdl_host);
}

// Mutable access to the SDL host that Flight's GL or WGPU compatibility owner keeps in its native window.
pub(super) fn with_sdl_host_mut<T>(
    window: *const c_void,
    call: impl FnOnce(&mut flight_host_sdl::SdlHost) -> T,
) -> Option<T> {
    let native_window = match crate::ffi_find_sdl_wgpu_compat(window.addr()) {
        Some(owner) => owner.window.get(),
        None => crate::ffi_sdl_gl_compat_window(crate::ffi_resolve_sdl_gl_host(window.cast())?)?,
    };
    let pointer = crate::ffi_native_window_pointer(native_window)?;
    let owner = unsafe { pointer.as_ref() }?;
    let mut host = flight_host_native_loop::borrow_sdl_native_window_mut(&owner.window)?;
    return Some(call(&mut host));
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
                true,
                None,
            ),
            |host| DesktopPointerInput::new(
                flight_host_winit::get_winit_host_input_ingress_capability(host),
                flight_host_winit::get_winit_host_input_source(host),
                false,
                Some(LockedPointer {
                    grab: winit_pointer_grab(window),
                    window: {
                        let key = window.addr();
                        Arc::new(move || {
                            let metrics = WINIT_WINDOW_METRICS.with(|registry| registry.borrow().get(&key).cloned())?;
                            metrics()
                        })
                    },
                    position: Arc::default(),
                }),
            ),
        ).map_or(std::ptr::null_mut(), |input| Box::into_raw(Box::new(input)))
    })
    .unwrap_or(std::ptr::null_mut())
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
            // Lime numbers a contact by finger and device; Flight's stable ids serve as both.
            bytes[48..52].copy_from_slice(&event.pointer_id.to_le_bytes());
            bytes[52..56].copy_from_slice(&event.device_id.to_le_bytes());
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
