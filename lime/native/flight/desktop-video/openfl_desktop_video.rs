use std::ffi::c_void;
use std::sync::{
    Arc, RwLock,
    mpsc::{self, Receiver, TryRecvError},
};

use flight_host_video_gl::{GlVideoHost, create_gl_video_host, get_gl_video_host_capability};
use flight_host_video_wgpu::{WgpuVideoHost, create_wgpu_video_host, get_wgpu_video_host_capability};
use flight_sdk::stream::{AbortController, abort_controller, create_abort_controller};
use flight_sdk::texture::{
    Texture, TextureFilter, TextureUvTransform, create_pixel_art_sampler, create_texture_2d,
};
use flight_sdk::video::{
    HostVideoCapability, VideoResource, advance_video_texture, destroy_video_texture,
    get_video_resource_duration, get_video_resource_height, get_video_resource_width,
    load_video_resource_from_url, set_video_texture_source,
};
use flight_sdk::{HostImageSource, Ref};
use futures::executor::block_on;

enum VideoHost {
    Gl(GlVideoHost),
    Wgpu(WgpuVideoHost),
}

impl VideoHost {
    fn capability(&self) -> &HostVideoCapability {
        match self {
            Self::Gl(host) => get_gl_video_host_capability(host),
            Self::Wgpu(host) => get_wgpu_video_host_capability(host),
        }
    }
}

struct VideoPlayback {
    host: VideoHost,
    abort: AbortController,
    pending: Option<Receiver<Option<VideoResource>>>,
    resource: Option<VideoResource>,
    paused: bool,
    seek: Option<f64>,
}

impl Drop for VideoPlayback {
    fn drop(&mut self) {
        abort_controller(&self.abort, None);
    }
}

impl VideoPlayback {
    fn poll(&mut self) {
        let Some(receiver) = &self.pending else { return };
        match receiver.try_recv() {
            Ok(resource) => self.resource = resource,
            Err(TryRecvError::Disconnected) => {}
            Err(TryRecvError::Empty) => return,
        }
        self.pending = None;
        self.apply_seek();
        self.apply_pause();
    }

    fn element(&self) -> Option<&Arc<HostImageSource>> {
        self.resource.as_ref()?.element.as_ref()
    }

    fn time(&self) -> f64 {
        self.element()
            .and_then(|element| self.host.capability().get_current_time.as_ref().map(|get| get(element)))
            .unwrap_or(0.0)
    }

    fn apply_pause(&self) {
        let Some(element) = self.element() else { return };
        let capability = self.host.capability();
        if self.paused {
            if let Some(pause) = &capability.pause {
                pause(element);
            }
        } else if let Some(play) = &capability.play {
            let _ = block_on(play(element));
        }
    }

    fn apply_seek(&mut self) {
        let Some(time) = self.seek else { return };
        let Some(element) = self.element() else { return };
        if let Some(seek) = &self.host.capability().set_current_time {
            seek(element, time);
        }
        self.seek = None;
    }
}

struct VideoSurface {
    texture: Ref<Texture>,
    element: Option<Arc<HostImageSource>>,
    time: f64,
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_video_surface_create() -> *mut c_void {
    let mut texture = create_texture_2d();
    texture.texture_fields_mut().sampler = create_pixel_art_sampler();
    Box::into_raw(Box::new(VideoSurface {
        texture: Arc::new(RwLock::new(Texture::Texture2D(texture))),
        element: None,
        time: f64::NAN,
    }))
    .cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_surface_destroy(surface: *mut c_void) {
    if !surface.is_null() {
        drop(unsafe { Box::from_raw(surface.cast::<VideoSurface>()) });
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_surface_texture(surface: *const c_void) -> *mut c_void {
    let Some(surface) = (unsafe { surface.cast::<VideoSurface>().as_ref() }) else {
        return std::ptr::null_mut();
    };
    std::ptr::from_ref(&surface.texture).cast_mut().cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_surface_linear(surface: *const c_void) -> bool {
    let Some(surface) = (unsafe { surface.cast::<VideoSurface>().as_ref() }) else { return false };
    surface.texture.read().unwrap().texture_fields().sampler.mag_filter == TextureFilter::Linear
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_surface_update(surface: *mut c_void, source: *mut c_void) -> bool {
    let Some(surface) = (unsafe { surface.cast::<VideoSurface>().as_mut() }) else { return false };
    let mut playback = unsafe { source.cast::<VideoPlayback>().as_mut() };
    if let Some(playback) = playback.as_deref_mut() {
        playback.poll();
    }
    let ready = playback.and_then(|playback| {
        let resource = playback.resource.as_ref()?;
        let element = resource.element.as_ref()?;
        Some((playback.host.capability(), resource, element, playback.time()))
    });
    let element = ready.as_ref().map(|(_, _, element, _)| *element);
    let changed = match (&surface.element, element) {
        (Some(previous), Some(current)) => !Arc::ptr_eq(previous, current),
        (None, None) => false,
        _ => true,
    };
    if !changed && element.is_none() {
        return false;
    }

    let mut texture = surface.texture.write().unwrap();
    let Some((capability, resource, element, time)) = ready else {
        if let Texture::Texture2D(texture) = &mut *texture {
            destroy_video_texture(texture);
        }
        surface.element = None;
        surface.time = f64::NAN;
        return true;
    };
    if changed {
        set_video_texture_source(capability, &mut *texture, resource);
        surface.element = Some(element.clone());
    } else if surface.time == time {
        return false;
    }
    surface.time = time;
    advance_video_texture(capability, &mut *texture);
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_playback_create(
    wgpu: bool, address: *const u8, length: i32, paused: bool, seek: f64,
) -> *mut c_void {
    if address.is_null() || length <= 0 {
        return std::ptr::null_mut();
    }
    let Ok(address) = std::str::from_utf8(unsafe { std::slice::from_raw_parts(address, length as usize) }) else {
        return std::ptr::null_mut();
    };
    let address = address.to_owned();
    let host = if wgpu {
        VideoHost::Wgpu(create_wgpu_video_host())
    } else {
        VideoHost::Gl(create_gl_video_host())
    };
    let capability = host.capability().clone();
    let abort = create_abort_controller();
    let signal = abort.signal.clone();
    let (sender, receiver) = mpsc::channel();
    if std::thread::Builder::new()
        .name("openfl-video".into())
        .spawn(move || {
            let resource = block_on(load_video_resource_from_url(&capability, &address, None, Some(&signal))).ok();
            let _ = sender.send(resource);
        })
        .is_err()
    {
        return std::ptr::null_mut();
    }
    Box::into_raw(Box::new(VideoPlayback {
        host,
        abort,
        pending: Some(receiver),
        resource: None,
        paused,
        seek: (seek > 0.0).then_some(seek),
    }))
    .cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_playback_destroy(source: *mut c_void) {
    if !source.is_null() {
        drop(unsafe { Box::from_raw(source.cast::<VideoPlayback>()) });
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_playback_pause(source: *mut c_void, paused: bool) {
    if let Some(playback) = unsafe { source.cast::<VideoPlayback>().as_mut() } {
        playback.paused = paused;
        playback.apply_pause();
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_playback_seek(source: *mut c_void, time: f64) {
    if let Some(playback) = unsafe { source.cast::<VideoPlayback>().as_mut() } {
        playback.seek = Some(time);
        playback.apply_seek();
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_playback_time(source: *const c_void) -> f64 {
    unsafe { source.cast::<VideoPlayback>().as_ref() }.map_or(0.0, VideoPlayback::time)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_video_playback_info(source: *mut c_void, output: *mut u8) -> i32 {
    let Some(playback) = (unsafe { source.cast::<VideoPlayback>().as_mut() }) else { return -1 };
    playback.poll();
    if playback.pending.is_some() {
        return 0;
    }
    let Some(resource) = &playback.resource else { return -1 };
    if resource.element.is_none() {
        return -1;
    }
    if !output.is_null() {
        let capability = playback.host.capability();
        let width = get_video_resource_width(capability, resource) as i32;
        let height = get_video_resource_height(capability, resource) as i32;
        let duration = get_video_resource_duration(capability, resource);
        let output = unsafe { std::slice::from_raw_parts_mut(output, 16) };
        output[0..4].copy_from_slice(&width.to_le_bytes());
        output[4..8].copy_from_slice(&height.to_le_bytes());
        output[8..16].copy_from_slice(&duration.to_le_bytes());
    }
    1
}
