// Development lane for the Haxe-only Stage3D path (dev define openfl_flight_stage3d_wgpu_stock).
// Each function covers one C capability stock Flight lacks at 97fe0b0f; the Haxe path drives
// everything else through Flight's generated C functions. Neutral: no OpenFL names in behavior.
use std::{ffi::c_void, sync::mpsc, time::Duration};

use flight_sdk::{Ref, WgpuRenderState, WgpuRenderTarget, WgpuTextureRenderTarget, get_wgpu_render_state_native_device};

use crate::{FfiWgpuTextureHandle, ffi_issue_wgpu_texture_handle, ffi_resolve_wgpu_texture_handle};

const READ_TIMEOUT: Duration = Duration::from_secs(10);

/// Wraps a shared texture render target (from flight_wgpu_texture_render_target_into_ref) as the
/// render target flight_begin_wgpu_render_pass draws into. Free with
/// openfl_desktop_stage3d_stock_render_target_free. NULL returns NULL.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_stock_render_target(target: *const Ref<WgpuTextureRenderTarget>) -> *mut c_void {
    let Some(target) = (unsafe { target.as_ref() }) else { return std::ptr::null_mut() };
    Box::into_raw(Box::new(WgpuRenderTarget::Texture(target.clone()))).cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_stock_render_target_free(target: *mut c_void) {
    if !target.is_null() {
        drop(unsafe { Box::from_raw(target.cast::<WgpuRenderTarget>()) });
    }
}

/// Issues a caller texture handle for a shared texture render target's color texture, so it can be
/// viewed and bound like a texture from flight_create_wgpu_texture. Free with
/// flight_free_wgpu_texture_handle. NULL or a poisoned target returns NULL.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_stock_render_target_texture(
    state: *const c_void, target: *const Ref<WgpuTextureRenderTarget>,
) -> *mut c_void {
    let (Some(state), Some(target)) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }, unsafe { target.as_ref() }) else {
        return std::ptr::null_mut();
    };
    let Ok(target) = target.read() else { return std::ptr::null_mut() };
    ffi_issue_wgpu_texture_handle(target.texture.clone(), state.device.handle.clone()).cast()
}

/// Copies a width x height region of level 0, layer 0 of an RGBA8 caller texture into output
/// (tightly packed rows) and returns true once the GPU has finished. Any other format, an
/// out-of-range region, a short output or a device error returns false.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_stock_read_texture(
    state: *const c_void, texture: *const c_void, x: i32, y: i32, width: i32, height: i32, output: *mut u8, length: i32,
) -> bool {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return false };
    let Some(entry) = ffi_resolve_wgpu_texture_handle(texture.cast::<FfiWgpuTextureHandle>()) else { return false };
    let texture = &entry.texture;
    if x < 0 || y < 0 || width <= 0 || height <= 0 || output.is_null() || texture.format() != wgpu::TextureFormat::Rgba8Unorm
        || (x + width) as u32 > texture.width() || (y + height) as u32 > texture.height()
    {
        return false;
    }
    let row = width as u32 * 4;
    if (length as usize) < row as usize * height as usize {
        return false;
    }
    let native = get_wgpu_render_state_native_device(state);
    let pitch = row.div_ceil(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT) * wgpu::COPY_BYTES_PER_ROW_ALIGNMENT;
    let size = u64::from(pitch) * height as u64;
    let staging = native.device.create_buffer(&wgpu::BufferDescriptor {
        label: None, size, usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ, mapped_at_creation: false,
    });
    let mut encoder = native.device.create_command_encoder(&Default::default());
    encoder.copy_texture_to_buffer(
        wgpu::TexelCopyTextureInfo { texture, mip_level: 0, origin: wgpu::Origin3d { x: x as u32, y: y as u32, z: 0 }, aspect: wgpu::TextureAspect::All },
        wgpu::TexelCopyBufferInfo { buffer: &staging, layout: wgpu::TexelCopyBufferLayout { offset: 0, bytes_per_row: Some(pitch), rows_per_image: None } },
        wgpu::Extent3d { width: width as u32, height: height as u32, depth_or_array_layers: 1 },
    );
    let submission = native.queue.submit([encoder.finish()]);
    let (sender, receiver) = mpsc::channel();
    let range = staging.slice(..);
    range.map_async(wgpu::MapMode::Read, move |result| { let _ = sender.send(result); });
    if native.device.poll(wgpu::PollType::Wait { submission_index: Some(submission), timeout: Some(READ_TIMEOUT) }).is_err() {
        return false;
    }
    if !matches!(receiver.try_recv(), Ok(Ok(()))) {
        return false;
    }
    let Ok(bytes) = range.get_mapped_range() else { return false };
    let output = unsafe { std::slice::from_raw_parts_mut(output, row as usize * height as usize) };
    for (source, destination) in bytes.chunks_exact(pitch as usize).zip(output.chunks_exact_mut(row as usize)) {
        destination.copy_from_slice(&source[..row as usize]);
    }
    true
}
