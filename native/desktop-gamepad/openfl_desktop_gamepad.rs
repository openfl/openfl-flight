use std::collections::{BTreeMap, BTreeSet, VecDeque};
use std::ffi::{CStr, c_char, c_void};
use std::sync::Mutex;
use flight_host_sdl as service;
use flight_sdk::{GamepadMapping, GamepadRumbleOptions, InputGamepadConnectData};
use crate::FfiSdlServiceHostHandle;

enum GamepadEvent {
    Connect(i32, String),
    Disconnect(i32),
    Axis(i32, i32, f32),
    Button(i32, i32, bool),
}

pub struct DesktopGamepadInput {
    host: *mut FfiSdlServiceHostHandle,
    watch: *mut ObservationQueue,
    joysticks: SdlJoysticks,
    events: VecDeque<GamepadEvent>,
    devices: BTreeMap<u32, SdlGamepad>,
}

// Flight reports connections, identity and physical counts, and plays rumble. Lime also needs every
// controller's physical controls and the mapped controls in SDL's own axis and button order, with
// analog triggers, delivered even when the service host is pumped more than once between polls.
// Flight's normalized ingress uses the standard layout and its raw mapped events last one pump, so
// this overlay keeps its own SDL event watch for the controls, in SDL's order.
unsafe extern "C" {
    fn SDL_LockJoysticks();
    fn SDL_UnlockJoysticks();
    fn SDL_AddEventWatch(filter: unsafe extern "C" fn(*mut c_void, *mut u8) -> bool, userdata: *mut c_void) -> bool;
    fn SDL_RemoveEventWatch(filter: unsafe extern "C" fn(*mut c_void, *mut u8) -> bool, userdata: *mut c_void);
    fn SDL_GetGamepadFromID(joystick: u32) -> *mut c_void;
    fn SDL_GetGamepadAxis(gamepad: *mut c_void, axis: i32) -> i16;
    fn SDL_GetGamepadButton(gamepad: *mut c_void, button: i32) -> bool;
    fn SDL_IOFromConstMem(memory: *const c_void, len: usize) -> *mut c_void;
    fn SDL_AddGamepadMappingsFromIO(io: *mut c_void, close_io: bool) -> i32;
    fn SDL_GetJoystickFromID(id: u32) -> *mut c_void;
    fn SDL_GetJoystickName(joystick: *mut c_void) -> *const c_char;
}

// SDL controller observations keyed by SDL instance id; `true` marks the mapped gamepad view.
#[derive(Clone, Copy)]
enum Observation {
    Added(u32, bool),
    Removed(u32, bool),
    Remapped(u32),
    Axis(u32, bool, u8, i16),
    Button(u32, bool, u8, bool),
    Hat(u32, u8, u8),
}

type ObservationQueue = Mutex<Vec<Observation>>;

// SDL_Event layouts (SDL 3.4): type u32, reserved u32, timestamp u64, which u32 at 16, then the
// control index at 20 and its value at 21 (button, hat) or 24 (axis).
unsafe extern "C" fn observe_sdl_event(userdata: *mut c_void, event: *mut u8) -> bool {
    if userdata.is_null() || event.is_null() { return true; }
    let read_u32 = |offset: usize| unsafe { event.add(offset).cast::<u32>().read_unaligned() };
    let read_u8 = |offset: usize| unsafe { event.add(offset).read() };
    let which = read_u32(16);
    let axis = || i16::from_le_bytes([read_u8(24), read_u8(25)]);
    let observation = match read_u32(0) {
        0x600 => Observation::Axis(which, false, read_u8(20), axis()),
        0x602 => Observation::Hat(which, read_u8(20), read_u8(21)),
        0x603 => Observation::Button(which, false, read_u8(20), true),
        0x604 => Observation::Button(which, false, read_u8(20), false),
        0x605 => Observation::Added(which, false),
        0x606 => Observation::Removed(which, false),
        0x650 => Observation::Axis(which, true, read_u8(20), axis()),
        0x651 => Observation::Button(which, true, read_u8(20), true),
        0x652 => Observation::Button(which, true, read_u8(20), false),
        0x653 => Observation::Added(which, true),
        0x654 => Observation::Removed(which, true),
        0x655 => Observation::Remapped(which),
        _ => return true,
    };
    let queue = unsafe { &*userdata.cast::<ObservationQueue>() };
    if let Ok(mut queue) = queue.lock() { queue.push(observation); }
    true
}

fn axis_value(value: i16) -> f32 {
    f32::from(value) / if value < 0 { 32768.0 } else { 32767.0 }
}

struct SdlGamepad {
    id: i32,
    guid: String,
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

// Flight assigns dense, reusable session slots; a live connection always holds one below this bound.
const MAX_GAMEPAD_SLOTS: i32 = 256;

fn flight_connections(host: &service::SdlServiceHost) -> BTreeMap<u32, InputGamepadConnectData> {
    (0..MAX_GAMEPAD_SLOTS)
        .filter_map(|slot| service::get_sdl_service_gamepad_connection(host, slot))
        .filter_map(|data| Some((data.instance_id?, data)))
        .collect()
}

fn flight_connection(host: &service::SdlServiceHost, instance: u32) -> Option<InputGamepadConnectData> {
    (0..MAX_GAMEPAD_SLOTS)
        .filter_map(|slot| service::get_sdl_service_gamepad_connection(host, slot))
        .find(|data| data.instance_id == Some(instance))
}

impl SdlJoysticks {
    fn connect(&mut self, host: *mut FfiSdlServiceHostHandle, id: u32) -> bool {
        if self.devices.contains(&id) {
            return true;
        }
        let Some(data) = with_service(host, |host| flight_connection(host, id)).flatten() else { return false };
        // Flight names a mapped device by its mapping; Lime's joystick view keeps SDL's joystick name.
        let name = if data.mapping == GamepadMapping::Raw {
            data.id.clone()
        } else {
            let handle = unsafe { SDL_GetJoystickFromID(id) };
            if handle.is_null() { return false; }
            sdl_name(unsafe { SDL_GetJoystickName(handle) })
        };
        let mut guid = [b'0'; 32];
        let model = data.model_id.as_deref().unwrap_or_default().as_bytes();
        guid[..model.len().min(32)].copy_from_slice(&model[..model.len().min(32)]);
        let count = |value: Option<u32>| value.map_or(0, |value| value.min(i32::MAX as u32) as i32);
        self.events.push_back(JoystickEvent::Connect {
            id,
            axes: count(data.axis_count),
            buttons: count(data.button_count),
            hats: count(data.hat_count),
            guid,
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
        if self.devices.contains_key(&id) { return true; }
        if unsafe { SDL_GetGamepadFromID(id) }.is_null() { return false; }
        let Some(data) = with_service(self.host, |host| flight_connection(host, id)).flatten() else { return false };
        if data.mapping != GamepadMapping::Standard { return false; }
        let guid = data.model_id.clone().unwrap_or_default();
        self.devices.insert(id, SdlGamepad { id: id as i32, guid, axes: [0; 6], buttons: [false; 15], needs_snapshot: true });
        self.events.push_back(GamepadEvent::Connect(id as i32, data.id));
        true
    }

    fn poll(&mut self) {
        let observations = std::mem::take(&mut *unsafe { &*self.watch }.lock().unwrap());
        if observations.is_empty() && !self.devices.values().any(|device| device.needs_snapshot) { return; }
        let host = self.host;
        let _lock = SdlJoystickLock::acquire();
        for event in observations {
            match event {
                Observation::Added(id, true) => { self.connect_gamepad(id); }
                Observation::Added(id, false) => { self.joysticks.connect(host, id); }
                Observation::Removed(id, true) => {
                    if self.devices.remove(&id).is_some() {
                        self.events.push_back(GamepadEvent::Disconnect(id as i32));
                    }
                }
                Observation::Removed(id, false) => {
                    if self.joysticks.devices.remove(&id) {
                        self.joysticks.events.push_back(JoystickEvent::Disconnect(id));
                    }
                }
                Observation::Remapped(id) => {
                    if let Some(device) = self.devices.get_mut(&id) { device.needs_snapshot = true; }
                }
                Observation::Axis(id, true, axis, value) => {
                    if let Some(device) = self.devices.get_mut(&id) { device.axis(usize::from(axis), value, &mut self.events); }
                }
                Observation::Button(id, true, button, down) => {
                    if let Some(device) = self.devices.get_mut(&id) { device.button(usize::from(button), down, &mut self.events); }
                }
                Observation::Axis(id, false, axis, value) => {
                    if self.joysticks.connect(host, id) { self.joysticks.events.push_back(JoystickEvent::Axis(id, axis, axis_value(value))); }
                }
                Observation::Button(id, false, button, down) => {
                    if self.joysticks.connect(host, id) { self.joysticks.events.push_back(JoystickEvent::Button(id, button, down)); }
                }
                Observation::Hat(id, hat, position) => {
                    if self.joysticks.connect(host, id) { self.joysticks.events.push_back(JoystickEvent::Hat(id, hat, position)); }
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
    // Start from the controllers Flight already opened, in SDL instance order.
    let Some(connected) = with_service(host, |host| flight_connections(host)) else {
        return std::ptr::null_mut();
    };
    let watch = Box::into_raw(Box::new(ObservationQueue::default()));
    {
        let mut queue = unsafe { &*watch }.lock().unwrap();
        for (&id, data) in &connected {
            queue.push(Observation::Added(id, false));
            if data.mapping == GamepadMapping::Standard { queue.push(Observation::Added(id, true)); }
        }
    }
    if !unsafe { SDL_AddEventWatch(observe_sdl_event, watch.cast()) } {
        drop(unsafe { Box::from_raw(watch) });
        return std::ptr::null_mut();
    }
    let mut input = Box::new(DesktopGamepadInput { host, watch, joysticks: SdlJoysticks::default(), events: VecDeque::new(), devices: BTreeMap::new() });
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
            unsafe { SDL_RemoveEventWatch(observe_sdl_event, input.watch.cast()) };
            drop(unsafe { Box::from_raw(input.watch) });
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
    let Some(device) = input.devices.get(&(id as u32)) else { return false };
    if dest.is_null() || capacity < 33 || device.guid.len() > 32 {
        return false;
    }
    let output = unsafe { std::slice::from_raw_parts_mut(dest, device.guid.len() + 1) };
    output[..device.guid.len()].copy_from_slice(device.guid.as_bytes());
    output[device.guid.len()] = 0;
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
    // Flight's magnitudes are 0..1 and round back to SDL's 16-bit motor values.
    let options = GamepadRumbleOptions {
        duration_ms: duration.max(0) as f32,
        strong_magnitude: low.clamp(0, u16::MAX as i32) as f32 / f32::from(u16::MAX),
        weak_magnitude: high.clamp(0, u16::MAX as i32) as f32 / f32::from(u16::MAX),
    };
    with_service(input.host, |host| {
        let Some(slot) = flight_connection(host, id as u32).map(|data| data.gamepad) else { return false };
        (service::get_sdl_service_gamepad_rumble_capability(host).play)(slot, &options)
    }).unwrap_or(false)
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
