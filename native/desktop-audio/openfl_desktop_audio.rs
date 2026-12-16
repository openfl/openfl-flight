use std::collections::BTreeMap;
use std::ffi::c_void;
use std::sync::{Arc, Mutex};

use flight_sdk::{AudioDeviceHandle, AudioPlayOptions, AudioResource, HostAudioDeviceCapability, Ref};

/// Each open device's sample rate by (host, device), for streams created on it.
static DEVICE_RATES: Mutex<BTreeMap<(usize, i32), f32>> = Mutex::new(BTreeMap::new());

pub(crate) fn device_sample_rate(host: *mut crate::FfiSdlServiceHostHandle, device: AudioDeviceHandle) -> Option<f32> {
    DEVICE_RATES.lock().ok()?.get(&(host.addr(), device.0)).copied()
}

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
        DEVICE_RATES.lock().ok()?.insert((host.addr(), device.0), sample_rate);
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
        crate::openfl_desktop_audio_samples::forget_device(host, AudioDeviceHandle(device));
        (backend.destroy_device)(AudioDeviceHandle(device));
        DEVICE_RATES.lock().ok()?.remove(&(host.addr(), device));
        Some(())
    });
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_audio_set_suspended(
    host: *mut crate::FfiSdlServiceHostHandle,
    device: i32,
    suspended: bool,
) -> bool {
    crate::ffi_sdl_service_operation(|| {
        let entry = crate::ffi_find_sdl_service_host(host.addr())?;
        let owner = entry.host.try_borrow().ok()?;
        let owner = owner.as_ref()?;
        let device = AudioDeviceHandle(device);
        if flight_host_sdl::get_sdl_service_audio_device_status(owner, device) == flight_host_sdl::SdlAudioDeviceStatus::Invalid {
            return Some(false);
        }
        let backend = flight_host_sdl::get_sdl_service_audio_capabilities(owner).device.clone()?;
        if suspended {
            (backend.suspend_device.as_ref()?)(device);
        } else {
            (backend.resume_device)(device);
        }
        Some(true)
    })
    .unwrap_or(false)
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
        let mut backend = backend(host)?;
        // The SDL adapter starts the device when it opens. Playback preserves its suspend state.
        backend.resume_device = Arc::new(|_| {});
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
