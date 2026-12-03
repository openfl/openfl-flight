use std::collections::VecDeque;
use std::ffi::c_void;
use std::sync::{Arc, Mutex};

use flight_sdk::{
    HostInputIngressCapability, InputIngressRelease, InputIngressSink, InputIngressSource,
    InputKeyboardData, InputTextData,
};

use super::openfl_desktop_input::find_window_input;

enum KeyboardEvent {
    Key(bool, InputKeyboardData),
    Text(bool, InputTextData),
}

type PendingEvents = Arc<Mutex<VecDeque<KeyboardEvent>>>;
pub struct DesktopKeyboardInput {
    events: PendingEvents,
    releases: [InputIngressRelease; 2],
}

fn ignore<T>() -> Arc<dyn Fn(&T) + Send + Sync> {
    Arc::new(|_| {})
}

fn key_listener(events: &PendingEvents, down: bool) -> Arc<dyn Fn(&InputKeyboardData) + Send + Sync> {
    let events = Arc::clone(events);
    Arc::new(move |event| {
        if let Ok(mut queue) = events.lock() {
            queue.push_back(KeyboardEvent::Key(down, event.clone()));
        }
    })
}

fn text_listener(events: &PendingEvents, composing: bool) -> Arc<dyn Fn(&InputTextData) + Send + Sync> {
    let events = Arc::clone(events);
    Arc::new(move |event| {
        if let Ok(mut queue) = events.lock() {
            queue.push_back(KeyboardEvent::Text(composing || event.is_composing, event.clone()));
        }
    })
}

impl DesktopKeyboardInput {
    fn new(ingress: &HostInputIngressCapability, source: &InputIngressSource) -> Self {
        let events = PendingEvents::default();
        let sink = InputIngressSink {
            gamepad_axis_move: ignore(),
            gamepad_button_down: ignore(),
            gamepad_button_up: ignore(),
            gamepad_connect: ignore(),
            gamepad_disconnect: ignore(),
            is_enabled: Arc::new(|| true),
            key_down: key_listener(&events, true),
            key_up: key_listener(&events, false),
            pointer_cancel: ignore(),
            pointer_down: ignore(),
            pointer_move: ignore(),
            pointer_move_relative: ignore(),
            pointer_up: ignore(),
            text_edit: text_listener(&events, true),
            text_input: text_listener(&events, false),
            wheel: ignore(),
        };
        let releases = [
            (ingress.attach_keyboard)(source, sink.clone(), None),
            (ingress.attach_text)(source, sink, None),
        ];
        Self { events, releases }
    }
}

impl Drop for DesktopKeyboardInput {
    fn drop(&mut self) {
        for release in &self.releases {
            release();
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_attach_desktop_keyboard(window: *const c_void, winit: bool) -> *mut DesktopKeyboardInput {
    std::panic::catch_unwind(|| {
        find_window_input(window, winit).map_or(std::ptr::null_mut(), |(ingress, source)| {
            Box::into_raw(Box::new(DesktopKeyboardInput::new(&ingress, &source)))
        })
    }).unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_read_desktop_keyboard(input: *const DesktopKeyboardInput, output: *mut u8, capacity: i32) -> i32 {
    let Some(input) = (unsafe { input.as_ref() }) else { return 0 };
    let Ok(mut queue) = input.events.lock() else { return 0 };
    let Some(event) = queue.front() else { return 0 };
    let (kind, flags, key_code, location, timestamp, key, code) = match event {
        KeyboardEvent::Key(down, event) => {
            let flags = u8::from(event.ctrl_key) | (u8::from(event.alt_key) << 1)
                | (u8::from(event.shift_key) << 2) | (u8::from(event.meta_key) << 3)
                | (u8::from(event.repeat) << 4);
            (if *down { 1 } else { 2 }, flags, event.key_code, event.location, event.time_stamp, event.key.as_str(), event.code.as_str())
        }
        KeyboardEvent::Text(composing, event) => (if *composing { 4 } else { 3 }, 0, 0, 0, 0.0, event.text.as_str(), ""),
    };
    let length = 24 + key.len() + code.len();
    if output.is_null() || capacity < length as i32 { return length as i32; }
    let output = unsafe { std::slice::from_raw_parts_mut(output, length) };
    output[0] = kind;
    output[1] = flags;
    output[2..4].fill(0);
    output[4..8].copy_from_slice(&key_code.to_le_bytes());
    output[8..12].copy_from_slice(&location.to_le_bytes());
    output[12..16].copy_from_slice(&(key.len() as i32).to_le_bytes());
    output[16..24].copy_from_slice(&timestamp.to_le_bytes());
    output[24..24 + key.len()].copy_from_slice(key.as_bytes());
    output[24 + key.len()..].copy_from_slice(code.as_bytes());
    queue.pop_front();
    length as i32
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_detach_desktop_keyboard(input: *mut DesktopKeyboardInput) {
    if !input.is_null() {
        let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| drop(unsafe { Box::from_raw(input) })));
    }
}
