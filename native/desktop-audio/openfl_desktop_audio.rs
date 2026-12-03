use std::ffi::c_void;

use flight_sdk::{AudioDeviceHandle, AudioPlayOptions, AudioResource, HostAudioDeviceCapability, Ref};

fn backend(host: *mut crate::FfiSdlServiceHostHandle) -> Option<HostAudioDeviceCapability> {
    let token = unsafe { crate::flight_get_sdl_service_host_audio_device(host) };
    crate::ffi_resolve_sdl_service_audio_device(token)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_open(
    host: *mut crate::FfiSdlServiceHostHandle,
    sample_rate: f32,
) -> i32 {
    crate::ffi_sdl_service_operation(|| {
        let backend = backend(host)?;
        let device = (backend.create_device)(sample_rate);
        if device.0 == 0 {
            return None;
        }
        (backend.resume_device)(device);
        Some(device.0)
    })
    .unwrap_or(0)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_close(
    host: *mut crate::FfiSdlServiceHostHandle,
    device: i32,
) {
    let _ = crate::ffi_sdl_service_operation(|| {
        let backend = backend(host)?;
        (backend.destroy_device)(AudioDeviceHandle(device));
        Some(())
    });
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_audio_play(
    host: *mut crate::FfiSdlServiceHostHandle,
    device: i32,
    source: *const c_void,
    position: f32,
    gain: f32,
    pan: f32,
    loops: i32,
) -> *mut c_void {
    crate::ffi_sdl_service_operation(|| {
        let backend = backend(host)?;
        let resource = unsafe { source.cast::<Ref<AudioResource>>().as_ref() }?;
        let options = AudioPlayOptions {
            current_time: Some(position),
            gain: Some(gain),
            loops: Some(loops),
            playback_rate: None,
        };
        let channel = flight_sdk::play_audio_resource(
            &backend,
            AudioDeviceHandle(device),
            resource,
            Some(&options),
        )?;
        flight_sdk::set_audio_channel_pan(&channel, pan);
        Some(Box::into_raw(Box::new(channel)).cast())
    })
    .unwrap_or(std::ptr::null_mut())
}
