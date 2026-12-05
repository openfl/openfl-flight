use std::collections::{BTreeMap, VecDeque};
use std::ffi::{CStr, c_char, c_void};

#[repr(C)]
struct SdlGuid([u8; 16]);

enum GamepadEvent {
    Connect(i32, String),
    Disconnect(i32),
    Axis(i32, i32, f32),
    Button(i32, i32, bool),
}

pub struct DesktopGamepadInput {
    events: VecDeque<GamepadEvent>,
    devices: SdlGamepads,
}

// The desktop package already links SDL3. Poll the same gamepad subsystem with either
// window host so OpenFL retains SDL's original button indices and both analog trigger axes.
const SDL_INIT_GAMEPAD: u32 = 0x2000;

unsafe extern "C" {
    fn SDL_InitSubSystem(flags: u32) -> bool;
    fn SDL_QuitSubSystem(flags: u32);
    fn SDL_UpdateGamepads();
    fn SDL_GetGamepads(count: *mut i32) -> *mut u32;
    fn SDL_free(memory: *mut c_void);
    fn SDL_OpenGamepad(joystick: u32) -> *mut c_void;
    fn SDL_CloseGamepad(gamepad: *mut c_void);
    fn SDL_GetGamepadName(gamepad: *mut c_void) -> *const c_char;
    fn SDL_GetGamepadAxis(gamepad: *mut c_void, axis: i32) -> i16;
    fn SDL_GetGamepadButton(gamepad: *mut c_void, button: i32) -> bool;
    fn SDL_GetGamepadGUIDForID(joystick: u32) -> SdlGuid;
    fn SDL_GUIDToString(guid: SdlGuid, buffer: *mut c_char, len: i32);
    fn SDL_RumbleGamepad(gamepad: *mut c_void, low: u16, high: u16, duration: u32) -> bool;
    fn SDL_IOFromConstMem(memory: *const c_void, len: usize) -> *mut c_void;
    fn SDL_AddGamepadMappingsFromIO(io: *mut c_void, close_io: bool) -> i32;
}

struct SdlGamepads {
    devices: BTreeMap<u32, SdlGamepad>,
}

struct SdlGamepad {
    handle: *mut c_void,
    id: i32,
    axes: [i16; 6],
    buttons: [bool; 15],
}

impl Drop for SdlGamepad {
    fn drop(&mut self) {
        unsafe { SDL_CloseGamepad(self.handle) };
    }
}

impl SdlGamepads {
    fn new() -> Option<Self> {
        unsafe { SDL_InitSubSystem(SDL_INIT_GAMEPAD) }.then(|| Self {
            devices: BTreeMap::new(),
        })
    }

    fn poll(&mut self, pending: &mut VecDeque<GamepadEvent>) {
        unsafe { SDL_UpdateGamepads() };
        let mut count = 0;
        let ids = unsafe { SDL_GetGamepads(&mut count) };
        if ids.is_null() {
            return;
        }
        let connected = unsafe { std::slice::from_raw_parts(ids, count.max(0) as usize) };
        self.devices.retain(|joystick, device| {
            let present = connected.contains(joystick);
            if !present {
                pending.push_back(GamepadEvent::Disconnect(device.id));
            }
            present
        });
        for &joystick in connected {
            if let std::collections::btree_map::Entry::Vacant(entry) = self.devices.entry(joystick) {
                let handle = unsafe { SDL_OpenGamepad(joystick) };
                if handle.is_null() {
                    continue;
                }
                let id = joystick as i32;
                let name = unsafe { SDL_GetGamepadName(handle) };
                let name = if name.is_null() {
                    String::new()
                } else {
                    unsafe { CStr::from_ptr(name) }.to_string_lossy().into_owned()
                };
                entry.insert(SdlGamepad { handle, id, axes: [0; 6], buttons: [false; 15] });
                pending.push_back(GamepadEvent::Connect(id, name));
            }
        }
        unsafe { SDL_free(ids.cast()) };

        for device in self.devices.values_mut() {
            for (axis, previous) in device.axes.iter_mut().enumerate() {
                let value = unsafe { SDL_GetGamepadAxis(device.handle, axis as i32) };
                if value != *previous {
                    *previous = value;
                    let value = f32::from(value) / if value < 0 { 32768.0 } else { 32767.0 };
                    pending.push_back(GamepadEvent::Axis(device.id, axis as i32, value));
                }
            }
            for (button, previous) in device.buttons.iter_mut().enumerate() {
                let pressed = unsafe { SDL_GetGamepadButton(device.handle, button as i32) };
                if pressed != *previous {
                    *previous = pressed;
                    pending.push_back(GamepadEvent::Button(device.id, button as i32, pressed));
                }
            }
        }
    }
}

impl Drop for SdlGamepads {
    fn drop(&mut self) {
        self.devices.clear();
        unsafe { SDL_QuitSubSystem(SDL_INIT_GAMEPAD) };
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_attach_desktop_gamepad() -> *mut DesktopGamepadInput {
    SdlGamepads::new().map_or(std::ptr::null_mut(), |devices| {
        Box::into_raw(Box::new(DesktopGamepadInput { devices, events: VecDeque::new() }))
    })
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_poll_desktop_gamepad(input: *mut DesktopGamepadInput) {
    if let Some(input) = unsafe { input.as_mut() } {
        input.devices.poll(&mut input.events);
    }
}

/// Returns the record size. An undersized buffer leaves the event queued.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_read_desktop_gamepad(
    input: *mut DesktopGamepadInput,
    dest: *mut u8,
    capacity: i32,
) -> i32 {
    let Some(input) = (unsafe { input.as_mut() }) else { return 0 };
    let Some(event) = input.events.front() else { return 0 };
    let (kind, device, control, value, name) = match event {
        GamepadEvent::Connect(id, name) => (1i32, *id, 0i32, 0.0f32, name.as_bytes()),
        GamepadEvent::Disconnect(id) => (2, *id, 0, 0.0, &[][..]),
        GamepadEvent::Axis(id, axis, value) => (3, *id, *axis, *value, &[][..]),
        GamepadEvent::Button(id, button, pressed) => (4, *id, *button, f32::from(u8::from(*pressed)), &[][..]),
    };
    let size = 16 + name.len();
    if dest.is_null() || capacity < size as i32 {
        return size as i32;
    }
    let bytes = unsafe { std::slice::from_raw_parts_mut(dest, size) };
    bytes[..4].copy_from_slice(&kind.to_le_bytes());
    bytes[4..8].copy_from_slice(&device.to_le_bytes());
    bytes[8..12].copy_from_slice(&control.to_le_bytes());
    bytes[12..16].copy_from_slice(&value.to_le_bytes());
    bytes[16..].copy_from_slice(name);
    input.events.pop_front();
    size as i32
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_detach_desktop_gamepad(input: *mut DesktopGamepadInput) {
    if !input.is_null() {
        let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
            drop(unsafe { Box::from_raw(input) });
        }));
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_gamepad_guid(
    input: *const DesktopGamepadInput,
    id: i32,
    dest: *mut u8,
    capacity: i32,
) -> bool {
    let Some(input) = (unsafe { input.as_ref() }) else { return false };
    if dest.is_null() || capacity < 33 || !input.devices.devices.contains_key(&(id as u32)) {
        return false;
    }
    unsafe { SDL_GUIDToString(SDL_GetGamepadGUIDForID(id as u32), dest.cast(), capacity) };
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_rumble_desktop_gamepad(
    input: *const DesktopGamepadInput,
    id: i32,
    low: i32,
    high: i32,
    duration: i32,
) -> bool {
    let Some(input) = (unsafe { input.as_ref() }) else { return false };
    let Some(device) = input.devices.devices.get(&(id as u32)) else { return false };
    unsafe { SDL_RumbleGamepad(device.handle, low.clamp(0, u16::MAX as i32) as u16,
        high.clamp(0, u16::MAX as i32) as u16, duration.max(0) as u32) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_add_desktop_gamepad_mappings(mappings: *const u8, len: i32) -> i32 {
    if mappings.is_null() || len <= 0 {
        return 0;
    }
    let io = unsafe { SDL_IOFromConstMem(mappings.cast(), len as usize) };
    if io.is_null() {
        return -1;
    }
    unsafe { SDL_AddGamepadMappingsFromIO(io, true) }
}
