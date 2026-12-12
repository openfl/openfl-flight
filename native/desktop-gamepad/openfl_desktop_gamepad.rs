use std::collections::{BTreeMap, BTreeSet, VecDeque};
use std::ffi::{CStr, c_char, c_void};
use flight_host_sdl::{self as service, SdlControllerObservation};
use crate::FfiSdlServiceHostHandle;

#[repr(C)]
struct SdlGuid([u8; 16]);

enum GamepadEvent {
    Connect(i32, String),
    Disconnect(i32),
    Axis(i32, i32, f32),
    Button(i32, i32, bool),
}

pub struct DesktopGamepadInput {
    host: *mut FfiSdlServiceHostHandle,
    joysticks: SdlJoysticks,
    events: VecDeque<GamepadEvent>,
    devices: BTreeMap<u32, SdlGamepad>,
}

// The Flight service owns SDL's controller handles. Borrow them only while
// looking up the Lime-specific GUID, capability counts and mapping state.
unsafe extern "C" {
    fn SDL_LockJoysticks();
    fn SDL_UnlockJoysticks();
    fn SDL_GetGamepadFromID(joystick: u32) -> *mut c_void;
    fn SDL_GetGamepadName(gamepad: *mut c_void) -> *const c_char;
    fn SDL_GetGamepadAxis(gamepad: *mut c_void, axis: i32) -> i16;
    fn SDL_GetGamepadButton(gamepad: *mut c_void, button: i32) -> bool;
    fn SDL_GetGamepadGUIDForID(joystick: u32) -> SdlGuid;
    fn SDL_GUIDToString(guid: SdlGuid, buffer: *mut c_char, len: i32);
    fn SDL_IOFromConstMem(memory: *const c_void, len: usize) -> *mut c_void;
    fn SDL_AddGamepadMappingsFromIO(io: *mut c_void, close_io: bool) -> i32;
    fn SDL_GetJoystickFromID(id: u32) -> *mut c_void;
    fn SDL_GetJoystickName(joystick: *mut c_void) -> *const c_char;
    fn SDL_GetJoystickGUID(joystick: *mut c_void) -> SdlGuid;
    fn SDL_GetNumJoystickAxes(joystick: *mut c_void) -> i32;
    fn SDL_GetNumJoystickButtons(joystick: *mut c_void) -> i32;
    fn SDL_GetNumJoystickHats(joystick: *mut c_void) -> i32;
}

fn axis_value(value: i16) -> f32 {
    f32::from(value) / if value < 0 { 32768.0 } else { 32767.0 }
}

struct SdlGamepad {
    id: i32,
    axes: [i16; 6],
    buttons: [bool; 15],
    needs_snapshot: bool,
}

impl SdlGamepad {
    fn axis(&mut self, axis: usize, value: i16, pending: &mut VecDeque<GamepadEvent>) {
        if let Some(previous) = self.axes.get_mut(axis) {
            if *previous != value {
                *previous = value;
                pending.push_back(GamepadEvent::Axis(self.id, axis as i32, axis_value(value)));
            }
        }
    }

    fn button(&mut self, button: usize, down: bool, pending: &mut VecDeque<GamepadEvent>) {
        if let Some(previous) = self.buttons.get_mut(button) {
            if *previous != down {
                *previous = down;
                pending.push_back(GamepadEvent::Button(self.id, button as i32, down));
            }
        }
    }

    fn snapshot(&mut self, handle: *mut c_void, pending: &mut VecDeque<GamepadEvent>) {
        for axis in 0..self.axes.len() {
            self.axis(axis, unsafe { SDL_GetGamepadAxis(handle, axis as i32) }, pending);
        }
        for button in 0..self.buttons.len() {
            self.button(button, unsafe { SDL_GetGamepadButton(handle, button as i32) }, pending);
        }
        self.needs_snapshot = false;
    }
}

struct SdlJoystickLock;

impl SdlJoystickLock {
    fn acquire() -> Self {
        unsafe { SDL_LockJoysticks() };
        Self
    }
}

impl Drop for SdlJoystickLock {
    fn drop(&mut self) {
        unsafe { SDL_UnlockJoysticks() };
    }
}

enum JoystickEvent {
    Connect { id: u32, axes: i32, buttons: i32, hats: i32, guid: [u8; 32], name: String },
    Disconnect(u32),
    Axis(u32, u8, f32),
    Button(u32, u8, bool),
    Hat(u32, u8, u8),
}

#[derive(Default)]
struct SdlJoysticks {
    devices: BTreeSet<u32>,
    events: VecDeque<JoystickEvent>,
}

impl SdlJoysticks {
    fn connect(&mut self, id: u32) -> bool {
        if self.devices.contains(&id) {
            return true;
        }
        let handle = unsafe { SDL_GetJoystickFromID(id) };
        if handle.is_null() {
            return false;
        }
        let name = sdl_name(unsafe { SDL_GetJoystickName(handle) });
        let mut guid = [0; 33];
        unsafe { SDL_GUIDToString(SDL_GetJoystickGUID(handle), guid.as_mut_ptr().cast(), 33) };
        self.events.push_back(JoystickEvent::Connect {
            id,
            axes: unsafe { SDL_GetNumJoystickAxes(handle) }.max(0),
            buttons: unsafe { SDL_GetNumJoystickButtons(handle) }.max(0),
            hats: unsafe { SDL_GetNumJoystickHats(handle) }.max(0),
            guid: guid[..32].try_into().unwrap(),
            name,
        });
        self.devices.insert(id);
        true
    }
}

fn sdl_name(value: *const c_char) -> String {
    if value.is_null() { return String::new(); }
    unsafe { CStr::from_ptr(value) }.to_string_lossy().into_owned()
}

fn with_service<T>(host: *mut FfiSdlServiceHostHandle, operation: impl FnOnce(&mut service::SdlServiceHost) -> T) -> Option<T> {
    crate::ffi_sdl_service_operation(|| {
        let entry = crate::ffi_find_sdl_service_host(host.addr())?;
        let mut owner = entry.host.try_borrow_mut().ok()?;
        Some(operation(owner.as_mut()?))
    })
}

impl DesktopGamepadInput {
    fn connect_gamepad(&mut self, id: u32) -> bool {
        let std::collections::btree_map::Entry::Vacant(entry) = self.devices.entry(id) else { return true; };
        let handle = unsafe { SDL_GetGamepadFromID(id) };
        if handle.is_null() { return false; }
        entry.insert(SdlGamepad { id: id as i32, axes: [0; 6], buttons: [false; 15], needs_snapshot: true });
        let name = sdl_name(unsafe { SDL_GetGamepadName(handle) });
        self.events.push_back(GamepadEvent::Connect(id as i32, name));
        true
    }

    fn poll(&mut self) {
        let Some(observations) = with_service(self.host, service::take_sdl_service_controller_observations) else { return; };
        if observations.is_empty() { return; }
        let _lock = SdlJoystickLock::acquire();
        for event in observations {
            match event {
                SdlControllerObservation::Added(id, true) => { self.connect_gamepad(id); }
                SdlControllerObservation::Added(id, false) => { self.joysticks.connect(id); }
                SdlControllerObservation::Removed(id, true) => {
                    if self.devices.remove(&id).is_some() {
                        self.events.push_back(GamepadEvent::Disconnect(id as i32));
                    }
                }
                SdlControllerObservation::Removed(id, false) => {
                    if self.joysticks.devices.remove(&id) {
                        self.joysticks.events.push_back(JoystickEvent::Disconnect(id));
                    }
                }
                SdlControllerObservation::Remapped(id) => {
                    if let Some(device) = self.devices.get_mut(&id) { device.needs_snapshot = true; }
                }
                SdlControllerObservation::Axis(id, true, axis, value) => {
                    if let Some(device) = self.devices.get_mut(&id) { device.axis(usize::from(axis), value, &mut self.events); }
                }
                SdlControllerObservation::Button(id, true, button, down) => {
                    if let Some(device) = self.devices.get_mut(&id) { device.button(usize::from(button), down, &mut self.events); }
                }
                SdlControllerObservation::Axis(id, false, axis, value) => {
                    if self.joysticks.connect(id) { self.joysticks.events.push_back(JoystickEvent::Axis(id, axis, axis_value(value))); }
                }
                SdlControllerObservation::Button(id, false, button, down) => {
                    if self.joysticks.connect(id) { self.joysticks.events.push_back(JoystickEvent::Button(id, button, down)); }
                }
                SdlControllerObservation::Hat(id, hat, position) => {
                    if self.joysticks.connect(id) { self.joysticks.events.push_back(JoystickEvent::Hat(id, hat, position)); }
                }
            }
        }
        // Mapped events begin when Flight opens the controller. Synchronize the
        // held buttons and axes after that open or after SDL replaces its mapping.
        for (&id, device) in &mut self.devices {
            if !device.needs_snapshot { continue; }
            let handle = unsafe { SDL_GetGamepadFromID(id) };
            if !handle.is_null() { device.snapshot(handle, &mut self.events); }
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_attach_desktop_gamepad(host: *mut FfiSdlServiceHostHandle) -> *mut DesktopGamepadInput {
    if !with_service(host, service::observe_sdl_service_controllers).unwrap_or(false) {
        return std::ptr::null_mut();
    }
    let mut input = Box::new(DesktopGamepadInput { host, joysticks: SdlJoysticks::default(), events: VecDeque::new(), devices: BTreeMap::new() });
    input.poll();
    Box::into_raw(input)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_poll_desktop_gamepad(input: *mut DesktopGamepadInput) {
    if let Some(input) = unsafe { input.as_mut() } { input.poll(); }
}

/// Uses the gamepad record header, followed by raw joystick metadata on connect.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_read_desktop_joystick(
    input: *mut DesktopGamepadInput,
    dest: *mut u8,
    capacity: i32,
) -> i32 {
    let Some(input) = (unsafe { input.as_mut() }) else { return 0 };
    let joysticks = &mut input.joysticks;
    let Some(event) = joysticks.events.front() else { return 0 };
    let (kind, id, control, value, size) = match event {
        JoystickEvent::Connect { id, name, .. } => (1i32, *id, 0i32, 0.0f32, 60 + name.len()),
        JoystickEvent::Disconnect(id) => (2, *id, 0, 0.0, 16),
        JoystickEvent::Axis(id, axis, value) => (3, *id, i32::from(*axis), *value, 16),
        JoystickEvent::Button(id, button, down) => (4, *id, i32::from(*button), f32::from(u8::from(*down)), 16),
        JoystickEvent::Hat(id, hat, position) => (5, *id, i32::from(*hat), f32::from(*position), 16),
    };
    if dest.is_null() || capacity < size as i32 {
        return size as i32;
    }
    let bytes = unsafe { std::slice::from_raw_parts_mut(dest, size) };
    bytes[..4].copy_from_slice(&kind.to_le_bytes());
    bytes[4..8].copy_from_slice(&id.to_le_bytes());
    bytes[8..12].copy_from_slice(&control.to_le_bytes());
    bytes[12..16].copy_from_slice(&value.to_le_bytes());
    if let JoystickEvent::Connect { axes, buttons, hats, guid, name, .. } = event {
        bytes[16..20].copy_from_slice(&axes.to_le_bytes());
        bytes[20..24].copy_from_slice(&buttons.to_le_bytes());
        bytes[24..28].copy_from_slice(&hats.to_le_bytes());
        bytes[28..60].copy_from_slice(guid);
        bytes[60..].copy_from_slice(name.as_bytes());
    }
    joysticks.events.pop_front();
    size as i32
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
            let input = unsafe { Box::from_raw(input) };
            let _ = with_service(input.host, service::stop_observing_sdl_service_controllers);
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
    if dest.is_null() || capacity < 33 || !input.devices.contains_key(&(id as u32)) {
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
    if !input.devices.contains_key(&(id as u32)) { return false; }
    let low = low.clamp(0, u16::MAX as i32) as u16;
    let high = high.clamp(0, u16::MAX as i32) as u16;
    let duration = duration.max(0) as u32;
    with_service(input.host, |host| service::rumble_sdl_service_controller(host, id as u32, low, high, duration)).unwrap_or(false)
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
