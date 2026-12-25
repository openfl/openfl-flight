use std::collections::VecDeque;
use std::ffi::c_void;
use std::sync::{Arc, Mutex};

use flight_sdk::{
    HostInputIngressCapability, InputIngressRelease, InputIngressSink, InputIngressSource,
    InputKeyboardData, InputTextData,
};

use super::openfl_desktop_input::with_window_host;

enum KeyboardEvent {
    Key(bool, InputKeyboardData),
    Text(String),
    Edit(String, i32, i32),
}

type PendingEvents = Arc<Mutex<VecDeque<KeyboardEvent>>>;
pub struct DesktopKeyboardInput {
    events: PendingEvents,
    keyboard: InputIngressRelease,
    // Text input is attached on its own, as the host starts text input (SDL) or allows IME (Winit) exactly while a
    // text attachment is active, so the application can stop it while it wants no text
    ingress: HostInputIngressCapability,
    source: InputIngressSource,
    sink: InputIngressSink,
    text: Mutex<Option<InputIngressRelease>>,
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

fn text_listener(events: &PendingEvents) -> Arc<dyn Fn(&InputTextData) + Send + Sync> {
    let events = Arc::clone(events);
    Arc::new(move |event| {
        if !event.is_composing && let Ok(mut queue) = events.lock() {
            queue.push_back(KeyboardEvent::Text(event.text.clone()));
        }
    })
}

fn edit_listener(events: &PendingEvents) -> Arc<dyn Fn(&InputTextData) + Send + Sync> {
    let events = Arc::clone(events);
    Arc::new(move |event| {
        let (start, length) = edit_character_range(event);
        if let Ok(mut queue) = events.lock() {
            queue.push_back(KeyboardEvent::Edit(event.text.clone(), start, length));
        }
    })
}

fn edit_character_range(event: &InputTextData) -> (i32, i32) {
    fn character_index(text: &str, utf16_index: i32) -> Option<i32> {
        if utf16_index < 0 { return None; }
        let mut utf16 = 0;
        let mut characters = 0;
        for character in text.chars() {
            if utf16 >= utf16_index { break; }
            utf16 += character.len_utf16() as i32;
            characters += 1;
        }
        (utf16 == utf16_index).then_some(characters)
    }
    let Some(begin) = character_index(&event.text, event.selection_begin_index) else { return (-1, -1); };
    let Some(end) = character_index(&event.text, event.selection_end_index) else { return (-1, -1); };
    (begin.min(end), end.abs_diff(begin) as i32)
}

impl DesktopKeyboardInput {
    fn new(
        ingress: &HostInputIngressCapability,
        source: &InputIngressSource,
    ) -> Self {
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
            pointer_enter: ignore(),
            pointer_leave: ignore(),
            pointer_move: ignore(),
            pointer_move_relative: ignore(),
            pointer_up: ignore(),
            text_edit: edit_listener(&events),
            text_input: text_listener(&events),
            wheel: ignore(),
        };
        let keyboard = (ingress.attach_keyboard)(source, sink.clone(), None);
        let text = Mutex::new(Some((ingress.attach_text)(source, sink.clone(), None)));
        Self { events, keyboard, ingress: ingress.clone(), source: source.clone(), sink, text }
    }

    fn set_text_input(&self, enabled: bool) -> bool {
        let Ok(mut text) = self.text.lock() else { return false };
        match (enabled, text.is_some()) {
            (true, false) => *text = Some((self.ingress.attach_text)(&self.source, self.sink.clone(), None)),
            (false, true) => {
                if let Some(release) = text.take() { release(); }
            }
            _ => {}
        }
        true
    }
}

impl Drop for DesktopKeyboardInput {
    fn drop(&mut self) {
        (self.keyboard)();
        if let Ok(mut text) = self.text.lock() {
            if let Some(release) = text.take() { release(); }
        }
    }
}

/// Attaches the window's text input (text and compositions) while `enabled`, and releases it otherwise. The host
/// starts its text input, or allows IME, while one is attached; it is attached when the keyboard is.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_keyboard_set_text_input(input: *const DesktopKeyboardInput, enabled: bool) -> bool {
    let Some(input) = (unsafe { input.as_ref() }) else { return false };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| input.set_text_input(enabled))).unwrap_or(false)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_attach_desktop_keyboard(window: *const c_void, winit: bool) -> *mut DesktopKeyboardInput {
    std::panic::catch_unwind(|| {
        with_window_host(window, winit,
            |host| DesktopKeyboardInput::new(
                flight_host_sdl::get_sdl_host_input_ingress_capability(host),
                flight_host_sdl::get_sdl_host_input_source(host),
            ),
            |host| DesktopKeyboardInput::new(
                flight_host_winit::get_winit_host_input_ingress_capability(host),
                flight_host_winit::get_winit_host_input_source(host),
            ),
        ).map_or(std::ptr::null_mut(), |input| Box::into_raw(Box::new(input)))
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
        KeyboardEvent::Text(text) => (3, 0, 0, 0, 0.0, text.as_str(), ""),
        KeyboardEvent::Edit(text, start, length) => (4, 1, *start, *length, 0.0, text.as_str(), ""),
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
