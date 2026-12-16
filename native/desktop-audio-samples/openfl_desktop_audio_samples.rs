use std::collections::BTreeMap;
use std::sync::Mutex;

use flight_host_sdl::{SdlAudioDeviceStatus, SdlServiceHost};
use flight_sdk::{AudioDeviceHandle, AudioEffectRef, AudioFilterType, AudioSourceHandle, HostAudioCapabilities};

/// The most frames a stream may hold queued, as before Flight's stream sources.
const MAX_QUEUED_FRAMES: usize = 16384;

/// What OpenAL-style sample streams keep beside a Flight stream source: Flight's stream never ends
/// on its own, so the end of input is tracked here, and the direct filter's gain folds into the
/// source gain.
struct SampleStream {
    device: AudioDeviceHandle,
    filter_gain: f32,
    finished: bool,
    gain: f32,
    sample_rate: f32,
}

static STREAMS: Mutex<BTreeMap<(usize, i32), SampleStream>> = Mutex::new(BTreeMap::new());

fn with_host<T>(
    host: *mut crate::FfiSdlServiceHostHandle,
    operation: impl FnOnce(&SdlServiceHost, &HostAudioCapabilities) -> Option<T>,
) -> Option<T> {
    crate::ffi_sdl_service_operation(|| {
        let entry = crate::ffi_find_sdl_service_host(host.addr())?;
        let owner = entry.host.try_borrow().ok()?;
        let owner = owner.as_ref()?;
        operation(owner, flight_host_sdl::get_sdl_service_audio_capabilities(owner))
    })
}

fn with_stream<T>(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    operation: impl FnOnce(&SdlServiceHost, &HostAudioCapabilities, &mut SampleStream) -> Option<T>,
) -> Option<T> {
    with_host(host, |owner, capabilities| {
        let mut streams = STREAMS.lock().ok()?;
        let state = streams.get_mut(&(host.addr(), stream))?;
        operation(owner, capabilities, state)
    })
}

fn apply_gain(capabilities: &HostAudioCapabilities, stream: i32, state: &SampleStream) -> Option<()> {
    let device = capabilities.device.as_ref()?;
    (device.set_source_gain)(AudioSourceHandle(stream), state.gain * state.filter_gain);
    Some(())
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
    with_host(host, |_, capabilities| {
        let device = AudioDeviceHandle(device);
        let sample_rate = crate::openfl_desktop_audio::device_sample_rate(host, device)?;
        let source = (capabilities.stream.as_ref()?.create_stream_source)(device, 2, sample_rate);
        if source.0 == 0 {
            return None;
        }
        (capabilities.device.as_ref()?.start_source)(source, 0.0, 0.0);
        STREAMS.lock().ok()?.insert(
            (host.addr(), source.0),
            SampleStream { device, filter_gain: 1.0, finished: false, gain: 1.0, sample_rate },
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
    with_stream(host, stream, |_, capabilities, state| {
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
    let _ = with_stream(host, stream, |_, _, state| {
        state.finished = true;
        Some(())
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_close(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
) {
    let _ = with_host(host, |_, capabilities| {
        STREAMS.lock().ok()?.remove(&(host.addr(), stream))?;
        (capabilities.device.as_ref()?.destroy_source)(AudioSourceHandle(stream));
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
    with_stream(host, stream, |owner, capabilities, state| {
        if matches!(
            flight_host_sdl::get_sdl_service_audio_device_status(owner, state.device),
            SdlAudioDeviceStatus::Failed(_) | SdlAudioDeviceStatus::Invalid
        ) {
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
    with_stream(host, stream, |_, capabilities, state| {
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
    let _ = with_stream(host, stream, |_, capabilities, state| {
        state.gain = if gain.is_finite() { gain } else { 0.0 };
        let pan = if pan.is_finite() { pan.clamp(-1.0, 1.0) } else { 0.0 };
        (capabilities.device.as_ref()?.set_source_pan)(AudioSourceHandle(stream), pan);
        apply_gain(capabilities, stream, state)
    });
}

/// An EFX-style low-pass/band-pass direct filter: `gain` scales the source, and `gain_lf` and
/// `gain_hf` become Flight shelf effects at 250 Hz and 5 kHz.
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
    let _ = with_stream(host, stream, |_, capabilities, state| {
        let mut effects = Vec::new();
        if gain_lf != 1.0 {
            effects.push(shelf_effect(AudioFilterType::LowShelf, 250.0, gain_lf));
        }
        if gain_hf != 1.0 {
            effects.push(shelf_effect(AudioFilterType::HighShelf, 5000.0, gain_hf));
        }
        let set_effects = capabilities.device.as_ref()?.set_source_effects.clone()?;
        set_effects(AudioSourceHandle(stream), &effects);
        state.filter_gain = gain;
        apply_gain(capabilities, stream, state)
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_aux_open(host: *mut crate::FfiSdlServiceHostHandle, device: i32) -> i32 {
    with_host(host, |owner, _| {
        Some(flight_host_sdl::create_sdl_service_audio_auxiliary_slot(owner, AudioDeviceHandle(device)))
    })
    .unwrap_or(0)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_aux_close(host: *mut crate::FfiSdlServiceHostHandle, slot: i32) {
    let _ = with_host(host, |owner, _| {
        flight_host_sdl::close_sdl_service_audio_auxiliary_slot(owner, slot);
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
    let _ = with_host(host, |owner, _| {
        let params = enabled.then_some([delay, lr_delay, damping, feedback, spread]);
        Some(flight_host_sdl::configure_sdl_service_audio_echo(owner, slot, gain, params))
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
    let _ = with_stream(host, stream, |owner, _, _| {
        let source = AudioSourceHandle(stream);
        for (index, slot) in [first, second].into_iter().enumerate() {
            let index = index as i32;
            if !flight_host_sdl::set_sdl_service_audio_source_auxiliary_send(owner, source, index, slot, [1.0; 3]) {
                flight_host_sdl::set_sdl_service_audio_source_auxiliary_send(owner, source, index, 0, [1.0; 3]);
            }
        }
        Some(flight_host_sdl::set_sdl_service_audio_source_auxiliary_gain(owner, source, gain))
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_set_auxiliary_gain(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    gain: f32,
) {
    let _ = with_stream(host, stream, |owner, _, _| {
        Some(flight_host_sdl::set_sdl_service_audio_source_auxiliary_gain(owner, AudioSourceHandle(stream), gain))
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
    let _ = with_stream(host, stream, |owner, _, _| {
        Some(flight_host_sdl::set_sdl_service_audio_source_auxiliary_send(
            owner,
            AudioSourceHandle(stream),
            index,
            slot,
            [gain, gain_lf, gain_hf],
        ))
    });
}
