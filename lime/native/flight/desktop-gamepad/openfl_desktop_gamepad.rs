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
    // A motion sensor's readings: the sensor, as SDL and Lime number it, and x, y and z
    Sensor(i32, i32, [f32; 3]),
    // A touchpad finger: 0 down, 1 moved, 2 up, then the finger and where it is
    Touchpad(i32, i32, i32, f32, f32),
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
    Sensor(u32, i32, [f32; 3]),
    Touchpad(u32, i32, i32, f32, f32),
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
    let read_i32 = |offset: usize| read_u32(offset) as i32;
    let read_f32 = |offset: usize| f32::from_bits(read_u32(offset));
    let observation = match read_u32(0) {
        // SDL_GamepadTouchpadEvent: which at 16, touchpad at 20, finger at 24, then x, y and pressure
        kind @ 0x656..=0x658 => Observation::Touchpad(which, (kind - 0x656) as i32, read_i32(24), read_f32(28), read_f32(32)),
        // SDL_GamepadSensorEvent: which at 16, sensor at 20, then its three readings
        0x659 => Observation::Sensor(which, read_i32(20), [read_f32(24), read_f32(28), read_f32(32)]),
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
                // Sensors and touchpads are Lime's only, and go to the gamepad of that id whoever opened it
                Observation::Sensor(id, sensor, data) => self.events.push_back(GamepadEvent::Sensor(id as i32, sensor, data)),
                Observation::Touchpad(id, phase, finger, x, y) => {
                    self.events.push_back(GamepadEvent::Touchpad(id as i32, phase, finger, x, y));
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
    let mut extra = [0u8; 8];
    let (kind, device, control, value, name) = match event {
        GamepadEvent::Connect(id, name) => (1i32, *id, 0i32, 0.0f32, name.as_bytes()),
        GamepadEvent::Disconnect(id) => (2, *id, 0, 0.0, &[][..]),
        GamepadEvent::Axis(id, axis, value) => (3, *id, *axis, *value, &[][..]),
        GamepadEvent::Button(id, button, pressed) => (4, *id, *button, f32::from(u8::from(*pressed)), &[][..]),
        // Kinds 5 to 8 carry two more floats after the value: y and z, or y and nothing
        GamepadEvent::Sensor(id, sensor, data) => {
            extra[..4].copy_from_slice(&data[1].to_le_bytes());
            extra[4..].copy_from_slice(&data[2].to_le_bytes());
            (5, *id, *sensor, data[0], &extra[..])
        }
        GamepadEvent::Touchpad(id, phase, finger, x, y) => {
            extra[..4].copy_from_slice(&y.to_le_bytes());
            (6 + *phase, *id, *finger, *x, &extra[..])
        }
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

// Lime 8.4's gamepad controls, which Flight's gamepad service does not give: the light, trigger rumble, motion
// sensors and the controller's kind, by SDL instance id as Lime gives them, and a virtual controller for its suite.
unsafe extern "C" {
    fn SDL_OpenGamepad(id: u32) -> *mut c_void;
    fn SDL_CloseGamepad(gamepad: *mut c_void);
    fn SDL_GetGamepadProperties(gamepad: *mut c_void) -> u32;
    fn SDL_GetBooleanProperty(props: u32, name: *const c_char, default: bool) -> bool;
    fn SDL_SetGamepadLED(gamepad: *mut c_void, red: u8, green: u8, blue: u8) -> bool;
    fn SDL_RumbleGamepad(gamepad: *mut c_void, low: u16, high: u16, duration: u32) -> bool;
    fn SDL_RumbleGamepadTriggers(gamepad: *mut c_void, left: u16, right: u16, duration: u32) -> bool;
    fn SDL_GamepadHasSensor(gamepad: *mut c_void, sensor: i32) -> bool;
    fn SDL_SetGamepadSensorEnabled(gamepad: *mut c_void, sensor: i32, enabled: bool) -> bool;
    fn SDL_GetGamepadType(gamepad: *mut c_void) -> i32;
    fn SDL_GetGamepadVendor(gamepad: *mut c_void) -> u16;
    fn SDL_GetGamepadProduct(gamepad: *mut c_void) -> u16;
    fn SDL_IsJoystickVirtual(id: u32) -> bool;
    fn SDL_AttachVirtualJoystick(desc: *const VirtualJoystickDesc) -> u32;
    fn SDL_DetachVirtualJoystick(id: u32) -> bool;
    fn SDL_PushEvent(event: *mut u8) -> bool;
}

// SDL 3.4's SDL_VirtualJoystickDesc
#[repr(C)]
struct VirtualJoystickDesc {
    version: u32,
    kind: u16,
    padding: u16,
    vendor_id: u16,
    product_id: u16,
    naxes: u16,
    nbuttons: u16,
    nballs: u16,
    nhats: u16,
    ntouchpads: u16,
    nsensors: u16,
    padding2: [u16; 2],
    button_mask: u32,
    axis_mask: u32,
    name: *const c_char,
    touchpads: *const c_void,
    sensors: *const c_void,
    userdata: *mut c_void,
    update: Option<unsafe extern "C" fn(*mut c_void)>,
    set_player_index: Option<unsafe extern "C" fn(*mut c_void, i32)>,
    rumble: Option<unsafe extern "C" fn(*mut c_void, u16, u16) -> bool>,
    rumble_triggers: Option<unsafe extern "C" fn(*mut c_void, u16, u16) -> bool>,
    set_led: Option<unsafe extern "C" fn(*mut c_void, u8, u8, u8) -> bool>,
    send_effect: Option<unsafe extern "C" fn(*mut c_void, *const c_void, i32) -> bool>,
    set_sensors_enabled: Option<unsafe extern "C" fn(*mut c_void, bool) -> bool>,
    cleanup: Option<unsafe extern "C" fn(*mut c_void)>,
}

// What a virtual controller was told, -1 where it was told nothing: its light, then its low, high, left and right motors
struct VirtualOutput([std::sync::atomic::AtomicI32; 5]);

struct VirtualGamepad {
    gamepad: usize,
    output: Box<VirtualOutput>,
}

static VIRTUAL_GAMEPADS: Mutex<BTreeMap<u32, VirtualGamepad>> = Mutex::new(BTreeMap::new());

unsafe extern "C" fn virtual_rumble(userdata: *mut c_void, low: u16, high: u16) -> bool {
    let output = unsafe { &*userdata.cast::<VirtualOutput>() };
    output.0[1].store(i32::from(low), std::sync::atomic::Ordering::Relaxed);
    output.0[2].store(i32::from(high), std::sync::atomic::Ordering::Relaxed);
    true
}

unsafe extern "C" fn virtual_rumble_triggers(userdata: *mut c_void, left: u16, right: u16) -> bool {
    let output = unsafe { &*userdata.cast::<VirtualOutput>() };
    output.0[3].store(i32::from(left), std::sync::atomic::Ordering::Relaxed);
    output.0[4].store(i32::from(right), std::sync::atomic::Ordering::Relaxed);
    true
}

unsafe extern "C" fn virtual_set_led(userdata: *mut c_void, red: u8, green: u8, blue: u8) -> bool {
    let output = unsafe { &*userdata.cast::<VirtualOutput>() };
    output.0[0].store(i32::from(red) << 16 | i32::from(green) << 8 | i32::from(blue), std::sync::atomic::Ordering::Relaxed);
    true
}

// SDL 3's gamepad kinds as Lime's GamepadType, which keeps SDL 2's numbering; SDL 3 reports no Amazon Luna, Google
// Stadia or NVIDIA SHIELD kind, so those are told by their USB ids as SDL 2 told them
fn lime_gamepad_type(gamepad: *mut c_void, id: u32) -> i32 {
    if unsafe { SDL_IsJoystickVirtual(id) } { return 6; }
    match (unsafe { SDL_GetGamepadVendor(gamepad) }, unsafe { SDL_GetGamepadProduct(gamepad) }) {
        (0x1949, 0x0419) => return 8,
        (0x18d1, 0x9400) => return 9,
        (0x0955, 0x7210 | 0x7214) => return 10,
        _ => {}
    }
    match unsafe { SDL_GetGamepadType(gamepad) } {
        2 => 1,
        3 => 2,
        4 => 3,
        5 => 4,
        6 => 7,
        7 => 5,
        8 => 11,
        9 => 12,
        10 => 13,
        _ => 0,
    }
}

/// A controller operation by SDL instance id, as `GamepadControl` in DesktopGamepadInput.hx numbers them: 1 or 0
/// for a yes-or-no answer or whether it was done, a value where one is asked for, and -1 where there is no such
/// controller. A virtual controller's output is -2 where `id` is none.
#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_gamepad_control(id: i32, operation: i32, a: i32, b: i32, c: i32) -> i32 {
    std::panic::catch_unwind(|| {
        let id = id as u32;
        match operation {
            8 => return attach_virtual_gamepad(),
            9 => {
                if let Some(device) = VIRTUAL_GAMEPADS.lock().ok().and_then(|mut list| list.remove(&id)) {
                    unsafe { SDL_CloseGamepad(device.gamepad as *mut c_void) };
                    unsafe { SDL_DetachVirtualJoystick(id) };
                }
                return 1;
            }
            10..=14 => {
                let Ok(list) = VIRTUAL_GAMEPADS.lock() else { return -2 };
                return list.get(&id).map_or(-2, |device| device.output.0[(operation - 10) as usize].load(std::sync::atomic::Ordering::Relaxed));
            }
            _ => {}
        }
        let gamepad = unsafe { SDL_GetGamepadFromID(id) };
        if gamepad.is_null() { return if operation == 0 { 0 } else { -1 }; }
        let answer = |value: bool| i32::from(value);
        let motor = |value: i32| value.clamp(0, i32::from(u16::MAX)) as u16;
        match operation {
            0 => lime_gamepad_type(gamepad, id),
            1 => answer(unsafe { SDL_GetBooleanProperty(SDL_GetGamepadProperties(gamepad), c"SDL.joystick.cap.rgb_led".as_ptr(), false) }),
            2 => answer(unsafe { SDL_SetGamepadLED(gamepad, (a >> 16) as u8, (a >> 8) as u8, a as u8) }),
            3 => answer(unsafe { SDL_GetBooleanProperty(SDL_GetGamepadProperties(gamepad), c"SDL.joystick.cap.trigger_rumble".as_ptr(), false) }),
            4 => answer(unsafe { SDL_RumbleGamepadTriggers(gamepad, motor(a), motor(b), c.max(0) as u32) }),
            5 => answer(unsafe { SDL_GamepadHasSensor(gamepad, a) }),
            6 => answer(unsafe { SDL_SetGamepadSensorEnabled(gamepad, a, b != 0) }),
            7 => answer(unsafe { SDL_RumbleGamepad(gamepad, motor(a), motor(b), c.max(0) as u32) }),
            _ => -1,
        }
    }).unwrap_or(-1)
}

fn attach_virtual_gamepad() -> i32 {
    use std::sync::atomic::AtomicI32;
    let output = Box::new(VirtualOutput([AtomicI32::new(-1), AtomicI32::new(-1), AtomicI32::new(-1), AtomicI32::new(-1), AtomicI32::new(-1)]));
    let desc = VirtualJoystickDesc {
        version: std::mem::size_of::<VirtualJoystickDesc>() as u32,
        // SDL_JOYSTICK_TYPE_GAMEPAD, with SDL 3's 6 axes and 26 buttons, as Lime's SDL 2 controller
        kind: 1,
        padding: 0,
        vendor_id: 0,
        product_id: 0,
        naxes: 6,
        nbuttons: 26,
        nballs: 0,
        nhats: 0,
        ntouchpads: 0,
        nsensors: 0,
        padding2: [0; 2],
        button_mask: 0,
        axis_mask: 0,
        name: c"Lime Virtual Gamepad".as_ptr(),
        touchpads: std::ptr::null(),
        sensors: std::ptr::null(),
        userdata: std::ptr::from_ref(output.as_ref()).cast_mut().cast(),
        update: None,
        set_player_index: None,
        rumble: Some(virtual_rumble),
        rumble_triggers: Some(virtual_rumble_triggers),
        set_led: Some(virtual_set_led),
        send_effect: None,
        set_sensors_enabled: None,
        cleanup: None,
    };
    let id = unsafe { SDL_AttachVirtualJoystick(&desc) };
    if id == 0 { return -1; }
    // Opened here, as Lime opens it, so it can be told things before the service host's pump sees it
    let gamepad = unsafe { SDL_OpenGamepad(id) };
    if gamepad.is_null() {
        unsafe { SDL_DetachVirtualJoystick(id) };
        return -1;
    }
    let Ok(mut list) = VIRTUAL_GAMEPADS.lock() else { return -1 };
    list.insert(id, VirtualGamepad { gamepad: gamepad as usize, output });
    id as i32
}

/// Pushes a gamepad touchpad (0x656 to 0x658) or sensor (0x659) event as SDL queues it, for Lime's suite: `index` the
/// touchpad or sensor, `finger` the finger, and `x`, `y` and `z` the position and pressure or the three readings.
#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_gamepad_push_event(
    event_type: i32, which: i32, index: i32, finger: i32, x: f64, y: f64, z: f64,
) -> bool {
    let mut event = [0u8; 128];
    let mut put = |offset: usize, bytes: [u8; 4]| event[offset..offset + 4].copy_from_slice(&bytes);
    match event_type {
        0x656..=0x658 => {
            put(0, (event_type as u32).to_ne_bytes());
            put(16, (which as u32).to_ne_bytes());
            put(20, index.to_ne_bytes());
            put(24, finger.to_ne_bytes());
            put(28, (x as f32).to_ne_bytes());
            put(32, (y as f32).to_ne_bytes());
            put(36, (z as f32).to_ne_bytes());
        }
        0x659 => {
            put(0, (event_type as u32).to_ne_bytes());
            put(16, (which as u32).to_ne_bytes());
            put(20, index.to_ne_bytes());
            put(24, (x as f32).to_ne_bytes());
            put(28, (y as f32).to_ne_bytes());
            put(32, (z as f32).to_ne_bytes());
        }
        _ => return false,
    }
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| unsafe { SDL_PushEvent(event.as_mut_ptr()) })).unwrap_or(false)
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
