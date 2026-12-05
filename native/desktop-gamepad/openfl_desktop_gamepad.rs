use std::collections::{BTreeMap, VecDeque};
use std::ffi::{CStr, c_char, c_void};
use std::sync::Mutex;

#[repr(C)]
struct SdlGuid([u8; 16]);

enum GamepadEvent {
    Connect(i32, String),
    Disconnect(i32),
    Axis(i32, i32, f32),
    Button(i32, i32, bool),
}

pub struct DesktopGamepadInput {
    // Release the observer and any joystick handles before quitting SDL's gamepad subsystem.
    watch: Option<SdlControllerWatch>,
    joysticks: Option<SdlJoysticks>,
    events: VecDeque<GamepadEvent>,
    devices: SdlGamepads,
}

// The desktop package already links SDL3. Use the same gamepad subsystem with either
// window host so OpenFL retains SDL's original button indices and both analog trigger axes.
const SDL_INIT_GAMEPAD: u32 = 0x2000;

unsafe extern "C" {
    fn SDL_InitSubSystem(flags: u32) -> bool;
    fn SDL_QuitSubSystem(flags: u32);
    fn SDL_UpdateGamepads();
    fn SDL_LockJoysticks();
    fn SDL_UnlockJoysticks();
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
    fn SDL_AddEventWatch(watch: SdlEventWatch, userdata: *mut c_void) -> bool;
    fn SDL_RemoveEventWatch(watch: SdlEventWatch, userdata: *mut c_void);
    fn SDL_GetJoysticks(count: *mut i32) -> *mut u32;
    fn SDL_OpenJoystick(id: u32) -> *mut c_void;
    fn SDL_CloseJoystick(joystick: *mut c_void);
    fn SDL_GetJoystickName(joystick: *mut c_void) -> *const c_char;
    fn SDL_GetJoystickGUID(joystick: *mut c_void) -> SdlGuid;
    fn SDL_GetNumJoystickAxes(joystick: *mut c_void) -> i32;
    fn SDL_GetNumJoystickButtons(joystick: *mut c_void) -> i32;
    fn SDL_GetNumJoystickHats(joystick: *mut c_void) -> i32;
}

fn axis_value(value: i16) -> f32 {
    f32::from(value) / if value < 0 { 32768.0 } else { 32767.0 }
}

struct SdlGamepads {
    devices: BTreeMap<u32, SdlGamepad>,
}

struct SdlGamepad {
    handle: *mut c_void,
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

    fn snapshot(&mut self, pending: &mut VecDeque<GamepadEvent>) {
        for axis in 0..self.axes.len() {
            self.axis(axis, unsafe { SDL_GetGamepadAxis(self.handle, axis as i32) }, pending);
        }
        for button in 0..self.buttons.len() {
            self.button(button, unsafe { SDL_GetGamepadButton(self.handle, button as i32) }, pending);
        }
        self.needs_snapshot = false;
    }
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

    fn connect(&mut self, joystick: u32, pending: &mut VecDeque<GamepadEvent>) {
        let std::collections::btree_map::Entry::Vacant(entry) = self.devices.entry(joystick) else { return };
        let handle = unsafe { SDL_OpenGamepad(joystick) };
        if handle.is_null() {
            return;
        }
        let id = joystick as i32;
        let name = unsafe { SDL_GetGamepadName(handle) };
        let name = if name.is_null() {
            String::new()
        } else {
            unsafe { CStr::from_ptr(name) }.to_string_lossy().into_owned()
        };
        entry.insert(SdlGamepad { handle, id, axes: [0; 6], buttons: [false; 15], needs_snapshot: true });
        pending.push_back(GamepadEvent::Connect(id, name));
    }

    fn observe(&mut self, observation: ControllerEvent, pending: &mut VecDeque<GamepadEvent>) {
        match observation {
            ControllerEvent::Add(id) => self.connect(id, pending),
            ControllerEvent::Remove(id) => {
                if let Some(device) = self.devices.remove(&id) {
                    pending.push_back(GamepadEvent::Disconnect(device.id));
                }
            }
            ControllerEvent::Remap(id) => {
                if let Some(device) = self.devices.get_mut(&id) {
                    device.needs_snapshot = true;
                }
            }
            ControllerEvent::Axis(id, axis, value) => {
                if let Some(device) = self.devices.get_mut(&id) {
                    device.axis(usize::from(axis), value, pending);
                }
            }
            ControllerEvent::Button(id, button, down) => {
                if let Some(device) = self.devices.get_mut(&id) {
                    device.button(usize::from(button), down, pending);
                }
            }
            ControllerEvent::Hat(..) => {}
        }
    }

    fn scan(&mut self, pending: &mut VecDeque<GamepadEvent>, watching: bool) {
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
        for &id in connected {
            self.connect(id, pending);
        }
        unsafe { SDL_free(ids.cast()) };

        // SDL emits mapped events only after a gamepad is opened. Read its initial
        // state once, and resync when SDL replaces the mapping for an open device.
        for device in self.devices.values_mut() {
            if device.needs_snapshot || !watching {
                device.snapshot(pending);
            }
        }
    }
}

type SdlEventWatch = unsafe extern "C" fn(*mut c_void, *mut c_void) -> bool;
const SDL_JOY_AXIS: u32 = 0x600;
const SDL_JOY_HAT: u32 = 0x602;
const SDL_JOY_BUTTON_DOWN: u32 = 0x603;
const SDL_JOY_BUTTON_UP: u32 = 0x604;
const SDL_JOY_ADDED: u32 = 0x605;
const SDL_JOY_REMOVED: u32 = 0x606;
const SDL_GAMEPAD_AXIS: u32 = 0x650;
const SDL_GAMEPAD_BUTTON_DOWN: u32 = 0x651;
const SDL_GAMEPAD_BUTTON_UP: u32 = 0x652;
const SDL_GAMEPAD_ADDED: u32 = 0x653;
const SDL_GAMEPAD_REMOVED: u32 = 0x654;
const SDL_GAMEPAD_REMAPPED: u32 = 0x655;

#[repr(C)]
struct SdlEventHeader {
    kind: u32,
    reserved: u32,
    timestamp: u64,
}

#[repr(C)]
struct SdlDeviceEvent {
    header: SdlEventHeader,
    device: u32,
}

#[repr(C)]
struct SdlAxisEvent {
    header: SdlEventHeader,
    device: u32,
    axis: u8,
    padding: [u8; 3],
    value: i16,
}

#[repr(C)]
struct SdlControlEvent {
    header: SdlEventHeader,
    device: u32,
    control: u8,
    value: u8,
}

// SDL's joystick and gamepad events share these control offsets.
const _: () = assert!(std::mem::offset_of!(SdlAxisEvent, axis) == 20);
const _: () = assert!(std::mem::offset_of!(SdlAxisEvent, value) == 24);
const _: () = assert!(std::mem::offset_of!(SdlControlEvent, value) == 21);

enum ControllerEvent {
    Add(u32),
    Remove(u32),
    Remap(u32),
    Axis(u32, u8, i16),
    Button(u32, u8, bool),
    Hat(u32, u8, u8),
}

enum ControllerObservation {
    Joystick(ControllerEvent),
    Gamepad(ControllerEvent),
}

type ControllerQueue = Mutex<VecDeque<ControllerObservation>>;

unsafe extern "C" fn watch_controller(userdata: *mut c_void, event: *mut c_void) -> bool {
    let kind = unsafe { event.cast::<u32>().read() };
    let observation = match kind {
        SDL_JOY_AXIS | SDL_GAMEPAD_AXIS => {
            let event = unsafe { &*event.cast::<SdlAxisEvent>() };
            ControllerEvent::Axis(event.device, event.axis, event.value)
        }
        SDL_JOY_HAT => {
            let event = unsafe { &*event.cast::<SdlControlEvent>() };
            ControllerEvent::Hat(event.device, event.control, event.value)
        }
        SDL_JOY_BUTTON_DOWN | SDL_JOY_BUTTON_UP | SDL_GAMEPAD_BUTTON_DOWN | SDL_GAMEPAD_BUTTON_UP => {
            let event = unsafe { &*event.cast::<SdlControlEvent>() };
            ControllerEvent::Button(event.device, event.control, matches!(kind, SDL_JOY_BUTTON_DOWN | SDL_GAMEPAD_BUTTON_DOWN))
        }
        SDL_JOY_ADDED | SDL_JOY_REMOVED | SDL_GAMEPAD_ADDED | SDL_GAMEPAD_REMOVED | SDL_GAMEPAD_REMAPPED => {
            let id = unsafe { (*event.cast::<SdlDeviceEvent>()).device };
            match kind {
                SDL_JOY_ADDED | SDL_GAMEPAD_ADDED => ControllerEvent::Add(id),
                SDL_GAMEPAD_REMAPPED => ControllerEvent::Remap(id),
                _ => ControllerEvent::Remove(id),
            }
        }
        _ => return true,
    };
    let queue = unsafe { &*userdata.cast::<ControllerQueue>() };
    if let Ok(mut pending) = queue.lock() {
        pending.push_back(if kind >= SDL_GAMEPAD_AXIS {
            ControllerObservation::Gamepad(observation)
        } else {
            ControllerObservation::Joystick(observation)
        });
    }
    true
}

struct SdlControllerWatch(Box<ControllerQueue>);

impl SdlControllerWatch {
    fn new() -> Option<Self> {
        let observations = Box::new(Mutex::new(VecDeque::new()));
        let userdata = std::ptr::from_ref(observations.as_ref()).cast_mut().cast();
        unsafe { SDL_AddEventWatch(watch_controller, userdata) }.then(|| Self(observations))
    }

    fn take(&self) -> VecDeque<ControllerObservation> {
        // Opening or closing a device can itself publish SDL events. Release the queue lock first.
        self.0.lock().map_or_else(|_| VecDeque::new(), |mut queue| std::mem::take(&mut *queue))
    }
}

impl Drop for SdlControllerWatch {
    fn drop(&mut self) {
        let userdata = std::ptr::from_ref(self.0.as_ref()).cast_mut().cast();
        unsafe { SDL_RemoveEventWatch(watch_controller, userdata) };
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

struct SdlJoystick(*mut c_void);

impl Drop for SdlJoystick {
    fn drop(&mut self) {
        unsafe { SDL_CloseJoystick(self.0) };
    }
}

enum JoystickEvent {
    Connect { id: u32, axes: i32, buttons: i32, hats: i32, guid: [u8; 32], name: String },
    Disconnect(u32),
    Axis(u32, u8, f32),
    Button(u32, u8, bool),
    Hat(u32, u8, u8),
}

struct SdlJoysticks {
    devices: BTreeMap<u32, SdlJoystick>,
    events: VecDeque<JoystickEvent>,
}

impl SdlJoysticks {
    fn new() -> Self {
        let mut input = Self { devices: BTreeMap::new(), events: VecDeque::new() };
        input.scan();
        input
    }

    fn connect(&mut self, id: u32) -> bool {
        let std::collections::btree_map::Entry::Vacant(entry) = self.devices.entry(id) else { return true };
        let handle = unsafe { SDL_OpenJoystick(id) };
        if handle.is_null() {
            return false;
        }
        let name = unsafe { SDL_GetJoystickName(handle) };
        let name = if name.is_null() {
            String::new()
        } else {
            unsafe { CStr::from_ptr(name) }.to_string_lossy().into_owned()
        };
        let mut encoded_guid = [0; 33];
        unsafe { SDL_GUIDToString(SDL_GetJoystickGUID(handle), encoded_guid.as_mut_ptr().cast(), 33) };
        let mut guid = [0; 32];
        guid.copy_from_slice(&encoded_guid[..32]);
        self.events.push_back(JoystickEvent::Connect {
            id,
            axes: unsafe { SDL_GetNumJoystickAxes(handle) }.max(0),
            buttons: unsafe { SDL_GetNumJoystickButtons(handle) }.max(0),
            hats: unsafe { SDL_GetNumJoystickHats(handle) }.max(0),
            guid,
            name,
        });
        entry.insert(SdlJoystick(handle));
        true
    }

    fn scan(&mut self) {
        let mut count = 0;
        let ids = unsafe { SDL_GetJoysticks(&mut count) };
        if ids.is_null() {
            return;
        }
        let ids = unsafe { std::slice::from_raw_parts(ids, count.max(0) as usize) };
        for &id in ids {
            self.connect(id);
        }
        self.devices.retain(|id, _| {
            let connected = ids.contains(id);
            if !connected {
                self.events.push_back(JoystickEvent::Disconnect(*id));
            }
            connected
        });
        unsafe { SDL_free(ids.as_ptr().cast_mut().cast()) };
    }

    fn observe(&mut self, observation: ControllerEvent) {
        let event = match observation {
            ControllerEvent::Add(id) => { self.connect(id); return; }
            ControllerEvent::Remove(id) if self.devices.remove(&id).is_some() => JoystickEvent::Disconnect(id),
            ControllerEvent::Axis(id, axis, value) if self.connect(id) => JoystickEvent::Axis(id, axis, axis_value(value)),
            ControllerEvent::Button(id, button, down) if self.connect(id) => JoystickEvent::Button(id, button, down),
            ControllerEvent::Hat(id, hat, position) if self.connect(id) => JoystickEvent::Hat(id, hat, position),
            _ => return,
        };
        self.events.push_back(event);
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
    SdlGamepads::new().map_or(std::ptr::null_mut(), |mut devices| {
        let _lock = SdlJoystickLock::acquire();
        let watch = SdlControllerWatch::new();
        let joysticks = watch.as_ref().map(|_| SdlJoysticks::new());
        let mut events = VecDeque::new();
        devices.scan(&mut events, watch.is_some());
        Box::into_raw(Box::new(DesktopGamepadInput { watch, joysticks, devices, events }))
    })
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_poll_desktop_gamepad(input: *mut DesktopGamepadInput) {
    if let Some(input) = unsafe { input.as_mut() } {
        unsafe { SDL_UpdateGamepads() };
        // Keep inventory and initial state consistent with the queued SDL changes.
        let _lock = SdlJoystickLock::acquire();
        if let Some(watch) = &input.watch {
            for observation in watch.take() {
                match observation {
                    ControllerObservation::Joystick(event) => {
                        if let Some(joysticks) = &mut input.joysticks {
                            joysticks.observe(event);
                        }
                    }
                    ControllerObservation::Gamepad(event) => input.devices.observe(event, &mut input.events),
                }
            }
        }
        if let Some(joysticks) = &mut input.joysticks {
            joysticks.scan();
        }
        input.devices.scan(&mut input.events, input.watch.is_some());
    }
}

/// Uses the gamepad record header, followed by raw joystick metadata on connect.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_read_desktop_joystick(
    input: *mut DesktopGamepadInput,
    dest: *mut u8,
    capacity: i32,
) -> i32 {
    let Some(input) = (unsafe { input.as_mut() }) else { return 0 };
    let Some(joysticks) = input.joysticks.as_mut() else { return 0 };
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
