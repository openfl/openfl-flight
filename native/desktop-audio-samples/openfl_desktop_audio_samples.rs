use flight_sdk::AudioDeviceHandle;
use flight_host_sdl::SdlServiceHost;

fn with_host<T>(
    host: *mut crate::FfiSdlServiceHostHandle,
    operation: impl FnOnce(&SdlServiceHost) -> T,
) -> Option<T> {
    crate::ffi_sdl_service_operation(|| {
        let entry = crate::ffi_find_sdl_service_host(host.addr())?;
        let owner = entry.host.try_borrow().ok()?;
        Some(operation(owner.as_ref()?))
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_open(
    host: *mut crate::FfiSdlServiceHostHandle,
    device: i32,
) -> i32 {
    with_host(host, |owner| {
        flight_host_sdl::create_sdl_service_audio_sample_stream(owner, AudioDeviceHandle(device))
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
    with_host(host, |owner| {
        flight_host_sdl::queue_sdl_service_audio_samples(owner, stream, input)
    })
    .unwrap_or(false)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_finish(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
) {
    let _ = with_host(host, |owner| {
        flight_host_sdl::finish_sdl_service_audio_sample_stream(owner, stream)
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_close(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
) {
    let _ = with_host(host, |owner| {
        flight_host_sdl::close_sdl_service_audio_sample_stream(owner, stream)
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_pending(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
) -> i32 {
    with_host(host, |owner| {
        flight_host_sdl::get_sdl_service_audio_sample_stream_pending(owner, stream)
    })
    .unwrap_or(-2)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_position(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
) -> f64 {
    with_host(host, |owner| {
        flight_host_sdl::get_sdl_service_audio_sample_stream_position(owner, stream)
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
    let _ = with_host(host, |owner| {
        flight_host_sdl::set_sdl_service_audio_sample_stream_transform(owner, stream, gain, pan)
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_set_direct_filter(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    gain: f32,
    gain_lf: f32,
    gain_hf: f32,
) {
    let _ = with_host(host, |owner| {
        flight_host_sdl::set_sdl_service_audio_sample_stream_direct_filter(owner, stream, gain, gain_lf, gain_hf);
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_aux_open(host: *mut crate::FfiSdlServiceHostHandle, device: i32) -> i32 {
    with_host(host, |owner| {
        flight_host_sdl::create_sdl_service_audio_auxiliary_slot(owner, AudioDeviceHandle(device))
    })
    .unwrap_or(0)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_aux_close(host: *mut crate::FfiSdlServiceHostHandle, slot: i32) {
    let _ = with_host(host, |owner| {
        flight_host_sdl::close_sdl_service_audio_auxiliary_slot(owner, slot);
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
    let _ = with_host(host, |owner| {
        let params = enabled.then_some([delay, lr_delay, damping, feedback, spread]);
        flight_host_sdl::configure_sdl_service_audio_echo(owner, slot, gain, params);
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_set_sends(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    first: i32,
    second: i32,
    gain: f32,
) {
    let _ = with_host(host, |owner| {
        flight_host_sdl::set_sdl_service_audio_sample_stream_sends(owner, stream, [first, second], gain);
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_samples_set_auxiliary_gain(
    host: *mut crate::FfiSdlServiceHostHandle,
    stream: i32,
    gain: f32,
) {
    let _ = with_host(host, |owner| {
        flight_host_sdl::set_sdl_service_audio_sample_stream_auxiliary_gain(owner, stream, gain);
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
    let _ = with_host(host, |owner| {
        flight_host_sdl::set_sdl_service_audio_sample_stream_auxiliary_send(owner, stream, index, slot, [gain, gain_lf, gain_hf]);
    });
}
