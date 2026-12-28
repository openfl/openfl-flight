use std::collections::BTreeMap;
use std::sync::{Arc, Mutex, RwLock};

use flight_host_sdl::{SdlAudioDeviceStatus, SdlServiceHost};
use flight_media_mixer::{SoftwareAudioEffectProcessor, register_software_audio_effect_processor};
use flight_sdk::{
    AudioBusNodeHandle, AudioDeviceHandle, AudioEffect, AudioEffectFields, AudioEffectRef, AudioFilterType,
    AudioMixerGraphHandle, AudioSourceHandle, EntityRuntimeSlot, HostAudioCapabilities, HostAudioMixerCapability,
};

/// The most frames a stream may hold queued, as before Flight's stream sources.
const MAX_QUEUED_FRAMES: usize = 16384;
const ECHO_KIND: &str = "openfl.echo";
const SEND_KIND: &str = "openfl.auxiliarySend";

/// What OpenAL-style sample streams keep beside a Flight stream source. Flight's stream never ends
/// on its own, so the end of input is tracked here. The source plays dry at unity into its own
/// direct bus, which carries the direct filter, gain and pan; auxiliary sends tap the dry source,
/// so the direct filter and panning never reach them, as in OpenAL.
struct SampleStream {
    auxiliary_gain: f32,
    device: AudioDeviceHandle,
    direct: AudioBusNodeHandle,
    filter_gain: f32,
    finished: bool,
    gain: f32,
    graph: AudioMixerGraphHandle,
    sample_rate: f32,
    sends: BTreeMap<i32, AuxiliarySend>,
}

/// One send: a bus holding the send filter, feeding the slot's bus.
struct AuxiliarySend {
    bus: AudioBusNodeHandle,
    slot: i32,
}

/// An auxiliary effect slot: a bus on its device's graph that plays only its echo.
struct AuxiliarySlot {
    bus: AudioBusNodeHandle,
    device: AudioDeviceHandle,
    graph: AudioMixerGraphHandle,
}

#[derive(Default)]
struct SampleAudio {
    /// Each host's audio capabilities, kept when it is first used on its own thread. Flight's service hosts are
    /// found only on the thread that made them, but OpenAL may be called on any thread (a video's sound is fed
    /// from one of its own), and the capabilities' functions reach the mixer through its own locks, as SDL's audio
    /// thread does, so a call on another thread uses them.
    capabilities: BTreeMap<usize, HostAudioCapabilities>,
    graphs: BTreeMap<(usize, i32), AudioMixerGraphHandle>,
    registered: Vec<usize>,
    slots: BTreeMap<(usize, i32), AuxiliarySlot>,
    streams: BTreeMap<(usize, i32), SampleStream>,
}

static AUDIO: Mutex<Option<SampleAudio>> = Mutex::new(None);

/// Runs `operation` with the host's audio capabilities: on the host's thread with the host itself, and on any
/// other thread, once the host has been used on its own, with the capabilities kept then and no host.
fn with_host<T>(
    host: *mut crate::FfiSdlServiceHostHandle,
    operation: impl FnOnce(Option<&SdlServiceHost>, &HostAudioCapabilities, &mut SampleAudio) -> Option<T>,
) -> Option<T> {
    let Some(entry) = crate::ffi_find_sdl_service_host(host.addr()) else {
        return crate::ffi_sdl_service_operation(|| {
            let mut audio = AUDIO.lock().ok()?;
            let audio = audio.as_mut()?;
            let capabilities = audio.capabilities.get(&host.addr())?.clone();
            operation(None, &capabilities, audio)
        });
    };
    crate::ffi_sdl_service_operation(|| {
        let owner = entry.host.try_borrow().ok()?;
        let owner = owner.as_ref()?;
        let mut audio = AUDIO.lock().ok()?;
        let audio = audio.get_or_insert_with(SampleAudio::default);
        if !audio.registered.contains(&host.addr()) {
            let mixer = flight_host_sdl::get_sdl_service_software_audio_mixer(owner);
            register_software_audio_effect_processor(mixer, ECHO_KIND, Some(Arc::new(create_echo_processor)));
            register_software_audio_effect_processor(mixer, SEND_KIND, Some(Arc::new(create_send_processor)));
            audio.registered.push(host.addr());
        }
        let capabilities = flight_host_sdl::get_sdl_service_audio_capabilities(owner);
        audio.capabilities.entry(host.addr()).or_insert_with(|| capabilities.clone());
        operation(Some(owner), capabilities, audio)
    })
}

fn with_stream<T>(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    operation: impl FnOnce(Option<&SdlServiceHost>, &HostAudioCapabilities, &mut SampleStream, &BTreeMap<(usize, i32), AuxiliarySlot>) -> Option<T>,
) -> Option<T> {
    with_host(host, |owner, capabilities, audio| {
        let state = audio.streams.get_mut(&(host.addr(), stream))?;
        operation(owner, capabilities, state, &audio.slots)
    })
}

fn device_graph(
    host: *mut crate::FfiSdlServiceHostHandle,
    mixer: &HostAudioMixerCapability,
    audio: &mut SampleAudio,
    device: AudioDeviceHandle,
) -> Option<AudioMixerGraphHandle> {
    let key = (host.addr(), device.0);
    if let Some(graph) = audio.graphs.get(&key) {
        return Some(*graph);
    }
    let graph = (mixer.create_mixer_graph)(device, 1.0);
    if graph.0 == 0 {
        return None;
    }
    audio.graphs.insert(key, graph);
    Some(graph)
}

/// Forgets the graph, slots and streams of a device that is being destroyed; destroying the device
/// releases their Flight handles.
pub(crate) fn forget_device(host: *mut crate::FfiSdlServiceHostHandle, device: AudioDeviceHandle) {
    let Ok(mut audio) = AUDIO.lock() else { return };
    let Some(audio) = audio.as_mut() else { return };
    audio.graphs.remove(&(host.addr(), device.0));
    // A host's address can be reused by one made after it, so what was kept for it goes with its device
    audio.capabilities.remove(&host.addr());
    audio.slots.retain(|(owner, _), slot| *owner != host.addr() || slot.device != device);
    audio.streams.retain(|(owner, _), stream| *owner != host.addr() || stream.device != device);
}

fn apply_direct(mixer: &HostAudioMixerCapability, state: &SampleStream) {
    (mixer.set_bus_node_gain)(state.graph, state.direct, state.gain * state.filter_gain);
}

fn apply_send(mixer: &HostAudioMixerCapability, stream: i32, state: &SampleStream, send: &AuxiliarySend) -> bool {
    let Some(set_send) = mixer.set_source_send.as_ref() else { return false };
    set_send(state.graph, AudioSourceHandle(stream), send.bus, state.auxiliary_gain)
}

fn remove_send(mixer: &HostAudioMixerCapability, stream: i32, state: &mut SampleStream, index: i32) {
    let Some(send) = state.sends.remove(&index) else { return };
    if let Some(set_send) = mixer.set_source_send.as_ref() {
        set_send(state.graph, AudioSourceHandle(stream), send.bus, 0.0);
    }
    (mixer.destroy_bus_node)(state.graph, send.bus);
}

/// Sends the stream's dry source into `slot` through a bus with the EFX send filter, replacing any
/// send at `index`; slot 0 or a slot on another device clears it.
fn set_send(
    mixer: &HostAudioMixerCapability,
    stream: i32,
    state: &mut SampleStream,
    slots: &BTreeMap<(usize, i32), AuxiliarySlot>,
    host: usize,
    index: i32,
    slot: i32,
    filter: [f32; 3],
) -> bool {
    if !(0..16).contains(&index) || !filter.iter().all(|gain| (0.0..=1.0).contains(gain)) {
        return false;
    }
    remove_send(mixer, stream, state, index);
    if slot == 0 {
        return true;
    }
    let Some(target) = slots.get(&(host, slot)).filter(|target| target.graph == state.graph) else { return false };
    let (Some(set_effects), Some(set_parent)) = (mixer.set_bus_node_effects.as_ref(), mixer.set_bus_node_parent.as_ref()) else {
        return false;
    };
    let bus = (mixer.create_bus_node)(state.graph, 1.0, 0.0);
    if bus.0 == 0 {
        return false;
    }
    let effect: AudioEffectRef = Arc::new(RwLock::new(AuxiliarySendEffect::new(filter)));
    let send = AuxiliarySend { bus, slot };
    if !set_parent(state.graph, bus, Some(target.bus)) || !set_effects(state.graph, bus, &[effect]) || !apply_send(mixer, stream, state, &send) {
        (mixer.destroy_bus_node)(state.graph, bus);
        return false;
    }
    state.sends.insert(index, send);
    true
}

/// The shelf gain in dB for an EFX-style shelf control, which gives the square root of the shelf's
/// amplitude gain.
fn shelf_gain_db(gain: f32) -> f32 {
    40.0 * gain.max(0.0001).log10()
}

fn shelf_effect(filter_type: AudioFilterType, frequency: f32, gain: f32) -> AudioEffectRef {
    let effect = flight_sdk::create_audio_filter_effect();
    {
        let mut filter = effect.write().unwrap();
        filter.filter_type = filter_type;
        filter.frequency = frequency;
        filter.gain = shelf_gain_db(gain);
    }
    effect
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_open(
    host: *mut crate::FfiSdlServiceHostHandle,
    device: i32,
) -> i32 {
    with_host(host, |_, capabilities, audio| {
        let device = AudioDeviceHandle(device);
        let mixer = capabilities.mixer.as_ref()?;
        let sample_rate = crate::openfl_desktop_audio::device_sample_rate(host, device)?;
        let graph = device_graph(host, mixer, audio, device)?;
        let source = (capabilities.stream.as_ref()?.create_stream_source)(device, 2, sample_rate);
        if source.0 == 0 {
            return None;
        }
        let direct = (mixer.create_bus_node)(graph, 1.0, 0.0);
        if direct.0 == 0 {
            (capabilities.device.as_ref()?.destroy_source)(source);
            return None;
        }
        (mixer.route_source_to_bus)(graph, source, direct);
        (capabilities.device.as_ref()?.start_source)(source, 0.0, 0.0);
        audio.streams.insert(
            (host.addr(), source.0),
            SampleStream {
                auxiliary_gain: 1.0, device, direct, filter_gain: 1.0, finished: false, gain: 1.0, graph, sample_rate,
                sends: BTreeMap::new(),
            },
        );
        Some(source.0)
    })
    .unwrap_or(0)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_audio_samples_queue(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    samples: *const u8,
    frames: i32,
) -> bool {
    let samples = samples.cast::<f32>();
    if samples.is_null() || !samples.is_aligned() || !(1..=8192).contains(&frames) {
        return false;
    }
    let input = unsafe { std::slice::from_raw_parts(samples, frames as usize * 2) };
    with_stream(host, stream, |_, capabilities, state, _| {
        let capability = capabilities.stream.as_ref()?;
        let source = AudioSourceHandle(stream);
        if state.finished || (capability.get_stream_pending_length)(source) + frames as usize > MAX_QUEUED_FRAMES {
            return Some(false);
        }
        let finite: Vec<f32> = input.iter().map(|sample| if sample.is_finite() { *sample } else { 0.0 }).collect();
        Some((capability.queue_stream_samples)(source, &finite))
    })
    .unwrap_or(false)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_finish(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
) {
    let _ = with_stream(host, stream, |_, _, state, _| {
        state.finished = true;
        Some(())
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_close(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
) {
    let _ = with_host(host, |_, capabilities, audio| {
        let mut state = audio.streams.remove(&(host.addr(), stream))?;
        let mixer = capabilities.mixer.as_ref()?;
        for index in state.sends.keys().copied().collect::<Vec<_>>() {
            remove_send(mixer, stream, &mut state, index);
        }
        (capabilities.device.as_ref()?.destroy_source)(AudioSourceHandle(stream));
        (mixer.destroy_bus_node)(state.graph, state.direct);
        Some(())
    });
}

/// Queued frames, -1 once the input has finished and every frame has played, or -2 for an unknown
/// stream or a failed device.
#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_pending(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
) -> i32 {
    with_stream(host, stream, |owner, capabilities, state, _| {
        // The device's status is read on the host's thread; elsewhere a failed device shows there next
        if let Some(owner) = owner
            && matches!(
                flight_host_sdl::get_sdl_service_audio_device_status(owner, state.device),
                SdlAudioDeviceStatus::Failed(_) | SdlAudioDeviceStatus::Invalid
            )
        {
            return Some(-2);
        }
        let pending = (capabilities.stream.as_ref()?.get_stream_pending_length)(AudioSourceHandle(stream));
        Some(if state.finished && pending == 0 { -1 } else { pending as i32 })
    })
    .unwrap_or(-2)
}

/// Milliseconds of the stream that have played.
#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_position(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
) -> f64 {
    with_stream(host, stream, |_, capabilities, state, _| {
        let frames = (capabilities.stream.as_ref()?.get_stream_position)(AudioSourceHandle(stream));
        Some(frames as f64 * 1000.0 / f64::from(state.sample_rate))
    })
    .unwrap_or(0.0)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_transform(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    gain: f32,
    pan: f32,
) {
    let _ = with_stream(host, stream, |_, capabilities, state, _| {
        let mixer = capabilities.mixer.as_ref()?;
        state.gain = if gain.is_finite() { gain } else { 0.0 };
        let pan = if pan.is_finite() { pan.clamp(-1.0, 1.0) } else { 0.0 };
        (mixer.set_bus_node_pan)(state.graph, state.direct, pan);
        apply_direct(mixer, state);
        Some(())
    });
}

/// An EFX-style low-pass/band-pass direct filter: `gain` scales the direct path, and `gain_lf` and
/// `gain_hf` become Flight shelf effects at 250 Hz and 5 kHz on the stream's direct bus.
#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_set_direct_filter(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    gain: f32,
    gain_lf: f32,
    gain_hf: f32,
) {
    if ![gain, gain_lf, gain_hf].iter().all(|gain| (0.0..=1.0).contains(gain)) {
        return;
    }
    let _ = with_stream(host, stream, |_, capabilities, state, _| {
        let mixer = capabilities.mixer.as_ref()?;
        let mut effects = Vec::new();
        if gain_lf != 1.0 {
            effects.push(shelf_effect(AudioFilterType::LowShelf, 250.0, gain_lf));
        }
        if gain_hf != 1.0 {
            effects.push(shelf_effect(AudioFilterType::HighShelf, 5000.0, gain_hf));
        }
        (mixer.set_bus_node_effects.as_ref()?)(state.graph, state.direct, &effects);
        state.filter_gain = gain;
        apply_direct(mixer, state);
        Some(())
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_aux_open(host: *mut crate::FfiSdlServiceHostHandle, device: i32) -> i32 {
    with_host(host, |_, capabilities, audio| {
        let device = AudioDeviceHandle(device);
        let mixer = capabilities.mixer.as_ref()?;
        let graph = device_graph(host, mixer, audio, device)?;
        // Silent until it holds an echo: a slot with no effect plays nothing.
        let bus = (mixer.create_bus_node)(graph, 0.0, 0.0);
        if bus.0 == 0 {
            return None;
        }
        audio.slots.insert((host.addr(), bus.0), AuxiliarySlot { bus, device, graph });
        Some(bus.0)
    })
    .unwrap_or(0)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_aux_close(host: *mut crate::FfiSdlServiceHostHandle, slot: i32) {
    let _ = with_host(host, |_, capabilities, audio| {
        let removed = audio.slots.remove(&(host.addr(), slot))?;
        let mixer = capabilities.mixer.as_ref()?;
        for ((owner, stream), state) in &mut audio.streams {
            if *owner != host.addr() {
                continue;
            }
            let indices: Vec<i32> = state.sends.iter().filter(|(_, send)| send.slot == slot).map(|(index, _)| *index).collect();
            for index in indices {
                remove_send(mixer, *stream, state, index);
            }
        }
        (mixer.destroy_bus_node)(removed.graph, removed.bus);
        Some(())
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_aux_configure_echo(
    host: *mut crate::FfiSdlServiceHostHandle,
    slot: i32,
    enabled: bool,
    gain: f32,
    delay: f32,
    lr_delay: f32,
    damping: f32,
    feedback: f32,
    spread: f32,
) {
    if !(0.0..=1.0).contains(&gain) {
        return;
    }
    let parameters = [delay, lr_delay, damping, feedback, spread];
    if enabled
        && (!(0.0..=0.207).contains(&delay)
            || !(0.0..=0.404).contains(&lr_delay)
            || !(0.0..=0.99).contains(&damping)
            || !(0.0..=1.0).contains(&feedback)
            || !(-1.0..=1.0).contains(&spread))
    {
        return;
    }
    let _ = with_host(host, |_, capabilities, audio| {
        let target = audio.slots.get(&(host.addr(), slot))?;
        let mixer = capabilities.mixer.as_ref()?;
        let effects: Vec<AudioEffectRef> = if enabled {
            vec![Arc::new(RwLock::new(EchoEffect::new(parameters)))]
        } else {
            Vec::new()
        };
        (mixer.set_bus_node_effects.as_ref()?)(target.graph, target.bus, &effects);
        (mixer.set_bus_node_gain)(target.graph, target.bus, if enabled { gain } else { 0.0 });
        Some(())
    });
}

/// Routes the stream's first two sends unfiltered; a slot that is not on the stream's device clears
/// that send.
#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_set_sends(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    first: i32,
    second: i32,
    gain: f32,
) {
    if !gain.is_finite() || gain < 0.0 {
        return;
    }
    let _ = with_stream(host, stream, |_, capabilities, state, slots| {
        let mixer = capabilities.mixer.as_ref()?;
        state.auxiliary_gain = gain;
        for (index, slot) in [first, second].into_iter().enumerate() {
            if !set_send(mixer, stream, state, slots, host.addr(), index as i32, slot, [1.0; 3]) {
                remove_send(mixer, stream, state, index as i32);
            }
        }
        Some(())
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_set_auxiliary_gain(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    gain: f32,
) {
    if !gain.is_finite() || gain < 0.0 {
        return;
    }
    let _ = with_stream(host, stream, |_, capabilities, state, _| {
        let mixer = capabilities.mixer.as_ref()?;
        state.auxiliary_gain = gain;
        for send in state.sends.values() {
            apply_send(mixer, stream, state, send);
        }
        Some(())
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_set_auxiliary_send(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    index: i32,
    slot: i32,
    gain: f32,
    gain_lf: f32,
    gain_hf: f32,
) {
    let _ = with_stream(host, stream, |_, capabilities, state, slots| {
        let mixer = capabilities.mixer.as_ref()?;
        Some(set_send(mixer, stream, state, slots, host.addr(), index, slot, [gain, gain_lf, gain_hf]))
    });
}

// Effect descriptors OpenFL registers with Flight's SDL service mixer. Each processor works on
// interleaved stereo frames.

/// OpenAL's EFX echo, `[delay, tap_delay, damping, feedback, spread]`: see `EchoProcessor`.
#[derive(Debug)]
struct EchoEffect {
    fields: AudioEffectFields,
    parameters: [f32; 5],
}

/// An EFX send filter, `[gain, gain_lf, gain_hf]`: a gain with 250 Hz and 5 kHz shelves.
#[derive(Debug)]
struct AuxiliarySendEffect {
    fields: AudioEffectFields,
    filter: [f32; 3],
}

impl EchoEffect {
    fn new(parameters: [f32; 5]) -> Self {
        let mut effect = Self { fields: AudioEffectFields::default(), parameters };
        flight_sdk::initialize_audio_effect(&mut effect, ECHO_KIND);
        effect
    }
}

impl AuxiliarySendEffect {
    fn new(filter: [f32; 3]) -> Self {
        let mut effect = Self { fields: AudioEffectFields::default(), filter };
        flight_sdk::initialize_audio_effect(&mut effect, SEND_KIND);
        effect
    }
}

macro_rules! openfl_audio_effect {
    ($t:ty) => {
        impl flight_sdk::Entity for $t {
            fn entity_runtime(&self) -> &EntityRuntimeSlot {
                flight_sdk::Entity::entity_runtime(&self.fields)
            }

            fn entity_runtime_mut(&mut self) -> &mut EntityRuntimeSlot {
                flight_sdk::Entity::entity_runtime_mut(&mut self.fields)
            }
        }

        impl AudioEffect for $t {
            fn audio_effect_fields(&self) -> &AudioEffectFields {
                &self.fields
            }

            fn audio_effect_fields_mut(&mut self) -> &mut AudioEffectFields {
                &mut self.fields
            }
        }
    };
}

openfl_audio_effect!(EchoEffect);
openfl_audio_effect!(AuxiliarySendEffect);

/// A second-order shelf in f64, so its state keeps precision near DC.
struct ShelfFilter {
    delay: [f64; 2],
    feedback: [f64; 2],
    feedforward: [f64; 3],
}

// The standard second-order shelf with a slope of 1, where `gain` is the square root of the shelf's
// amplitude gain.
fn create_shelf_filter(gain: f32, frequency: f64, sample_rate: f32, high: bool) -> Option<ShelfFilter> {
    if gain == 1.0 {
        return None;
    }
    let a = f64::from(gain.max(0.0001));
    let angle = std::f64::consts::TAU * (frequency / f64::from(sample_rate)).min(0.49);
    let (sine, cosine) = angle.sin_cos();
    let sign = if high { 1.0 } else { -1.0 };
    let sum = a + 1.0;
    let difference = a - 1.0;
    let offset = sign * difference * cosine;
    let slope = sine * (2.0 * a).sqrt();
    let a0 = sum - offset + slope;
    let b = sum + offset;
    Some(ShelfFilter {
        delay: [0.0; 2],
        feedback: [2.0 * sign * (difference - sign * sum * cosine) / a0, (sum - offset - slope) / a0],
        feedforward: [a * (b + slope) / a0, -2.0 * sign * a * (difference + sign * sum * cosine) / a0, a * (b - slope) / a0],
    })
}

fn process_shelf_filter(filter: &mut ShelfFilter, input: f64) -> f64 {
    let [b0, b1, b2] = filter.feedforward;
    let [a1, a2] = filter.feedback;
    let [z1, z2] = &mut filter.delay;
    let output = input * b0 + *z1;
    *z1 = input * b1 - output * a1 + *z2;
    *z2 = input * b2 - output * a2;
    output
}

/// A send's mono downmix through its shelves and gain, written to both channels.
struct SendProcessor {
    gain: f32,
    high: Option<ShelfFilter>,
    low: Option<ShelfFilter>,
}

impl SoftwareAudioEffectProcessor for SendProcessor {
    fn process(&mut self, frames: &mut [f32]) {
        for pair in frames.chunks_exact_mut(2) {
            let mut wet = f64::from((pair[0] + pair[1]) * 0.5);
            if let Some(low) = self.low.as_mut() {
                wet = process_shelf_filter(low, wet);
            }
            if let Some(high) = self.high.as_mut() {
                wet = process_shelf_filter(high, wet);
            }
            let wet = wet as f32 * self.gain;
            pair[0] = wet;
            pair[1] = wet;
        }
    }

    fn update(&mut self, effect: &dyn AudioEffect, sample_rate: f32) {
        let any: &dyn std::any::Any = effect;
        let Some(send) = any.downcast_ref::<AuxiliarySendEffect>() else { return };
        let [gain, low, high] = send.filter;
        self.gain = gain;
        update_shelf_filter(&mut self.high, create_shelf_filter(high, 5000.0, sample_rate, true));
        update_shelf_filter(&mut self.low, create_shelf_filter(low, 250.0, sample_rate, false));
    }
}

// Takes new shelf coefficients and keeps the running filter's history.
fn update_shelf_filter(filter: &mut Option<ShelfFilter>, next: Option<ShelfFilter>) {
    *filter = match (filter.take(), next) {
        (Some(current), Some(next)) => Some(ShelfFilter { delay: current.delay, ..next }),
        (_, next) => next,
    };
}

fn create_send_processor(effect: &dyn AudioEffect, sample_rate: f32) -> Option<Box<dyn SoftwareAudioEffectProcessor>> {
    let any: &dyn std::any::Any = effect;
    let [gain, low, high] = any.downcast_ref::<AuxiliarySendEffect>()?.filter;
    Some(Box::new(SendProcessor {
        gain,
        high: create_shelf_filter(high, 5000.0, sample_rate, true),
        low: create_shelf_filter(low, 250.0, sample_rate, false),
    }))
}

/// A two-tap echo over the mono input: the second tap feeds back through an optional
/// high-frequency damping shelf, and the taps are spread across the speakers. Only the echo plays.
struct EchoProcessor {
    cursor: usize,
    damping: Option<ShelfFilter>,
    delay_line: Vec<f32>,
    feedback: f32,
    left_gain: [f32; 2],
    right_gain: [f32; 2],
    taps: [usize; 2],
}

impl SoftwareAudioEffectProcessor for EchoProcessor {
    fn process(&mut self, frames: &mut [f32]) {
        let mask = self.delay_line.len() - 1;
        for pair in frames.chunks_exact_mut(2) {
            let input = (pair[0] + pair[1]) * 0.5;
            let [first, second] = self.taps.map(|delay| self.delay_line[self.cursor.wrapping_sub(delay) & mask]);
            let mut feedback = second * self.feedback;
            if let Some(damping) = self.damping.as_mut() {
                feedback = process_shelf_filter(damping, f64::from(feedback)) as f32;
            }
            self.delay_line[self.cursor] = input + feedback;
            self.cursor = (self.cursor + 1) & mask;
            pair[0] = first * self.left_gain[0] + second * self.left_gain[1];
            pair[1] = first * self.right_gain[0] + second * self.right_gain[1];
        }
    }

    // The delay line is sized for the longest taps, so new parameters keep the echoes in flight.
    fn update(&mut self, effect: &dyn AudioEffect, sample_rate: f32) {
        let any: &dyn std::any::Any = effect;
        let Some(echo) = any.downcast_ref::<EchoEffect>() else { return };
        let damping = self.damping.take();
        let next = configure_echo_processor(echo, sample_rate, std::mem::take(&mut self.delay_line), self.cursor);
        *self = next;
        let next_damping = self.damping.take();
        self.damping = damping;
        update_shelf_filter(&mut self.damping, next_damping);
    }
}

fn configure_echo_processor(echo: &EchoEffect, sample_rate: f32, delay_line: Vec<f32>, cursor: usize) -> EchoProcessor {
    let [delay, tap_delay, damping, feedback, spread] = echo.parameters;
    let first = ((delay * sample_rate).round() as usize).max(1);
    // A stereo decode gives both speakers the front component of each tap.
    let center = 0.5 + 0.095_662_12 * (1.0 - spread * spread).sqrt();
    let side = spread * 0.5;
    EchoProcessor {
        cursor,
        damping: create_shelf_filter(1.0 - damping, 5000.0, sample_rate, true),
        delay_line,
        feedback,
        left_gain: [center + side, center - side],
        right_gain: [center - side, center + side],
        taps: [first, first + (tap_delay * sample_rate).round() as usize],
    }
}

fn create_echo_processor(effect: &dyn AudioEffect, sample_rate: f32) -> Option<Box<dyn SoftwareAudioEffectProcessor>> {
    let any: &dyn std::any::Any = effect;
    let echo = any.downcast_ref::<EchoEffect>()?;
    let length = ((sample_rate * (0.207 + 0.404)).ceil() as usize + 2).next_power_of_two();
    Some(Box::new(configure_echo_processor(echo, sample_rate, vec![0.0; length], 0)))
}
