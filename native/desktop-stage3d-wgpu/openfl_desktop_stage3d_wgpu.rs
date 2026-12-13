use std::{borrow::Cow, ffi::c_void, sync::mpsc, time::Duration};

use flight_sdk::{
    TextureContainer, TextureContainerFormat, TextureContainerLevel, TextureContainerSupercompression, WgpuRenderState,
    generate_wgpu_mipmaps, get_wgpu_compressed_texture_format, get_wgpu_mip_level_count, get_wgpu_render_state_native_device,
    upload_wgpu_compressed_texture_container,
};
use serde_json::Value;
use wgpu::{naga, util::DeviceExt};

use crate::{
    FfiWgpuRenderPassHandle, FfiWgpuRenderPassKind, FfiWgpuRenderPassPhase,
    FfiWgpuRenderPassRelation, ffi_classify_wgpu_render_pass, ffi_start_wgpu_render_pass_call,
};
use crate::openfl_desktop_wgpu_filter::{UniformBlock, parse_glsl, uniform_layout, uniform_number};
use flight_sdk::render_wgpu::contract::WgpuRenderPass;

const FORMAT: wgpu::TextureFormat = wgpu::TextureFormat::Rgba8Unorm;
const DEPTH_STENCIL: wgpu::TextureFormat = wgpu::TextureFormat::Depth24PlusStencil8;
const READ_TIMEOUT: Duration = Duration::from_secs(10);

// Keep the FFI state claim alive through the adapter's draw and contain callback panics.
unsafe fn with_wgpu_render_pass<T>(
    handle: *mut FfiWgpuRenderPassHandle,
    draw: impl FnOnce(&mut WgpuRenderPass<'_>) -> T,
) -> Option<T> {
    let mut call = ffi_start_wgpu_render_pass_call(handle)?;
    match unsafe { ffi_classify_wgpu_render_pass(&call.entry) } {
        FfiWgpuRenderPassRelation::ExactTop => {}
        FfiWgpuRenderPassRelation::ExactBelowTop => return None,
        FfiWgpuRenderPassRelation::Stale => {
            call.settle = FfiWgpuRenderPassPhase::Stale;
            return None;
        }
    }
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        if call.entry.kind == FfiWgpuRenderPassKind::Scoped {
            let pass = std::ptr::with_exposed_provenance_mut::<WgpuRenderPass<'_>>(call.entry.context);
            draw(unsafe { &mut *pass })
        } else {
            let state = std::ptr::with_exposed_provenance_mut::<WgpuRenderState>(call.entry.state);
            let mut pass = WgpuRenderPass { state: unsafe { &mut *state }, index: call.entry.index };
            draw(&mut pass)
        }
    })).ok()
}

fn extent(width: u32, height: u32) -> wgpu::Extent3d {
    wgpu::Extent3d { width, height, depth_or_array_layers: 1 }
}

fn texture_desc(size: wgpu::Extent3d, usage: wgpu::TextureUsages) -> wgpu::TextureDescriptor<'static> {
    wgpu::TextureDescriptor {
        label: None, size, mip_level_count: 1, sample_count: 1, dimension: wgpu::TextureDimension::D2,
        format: FORMAT, usage, view_formats: &[],
    }
}

struct StageProgram {
    vertex: wgpu::ShaderModule,
    fragment: wgpu::ShaderModule,
    vertex_uniforms: UniformBlock,
    fragment_uniforms: UniformBlock,
    pipelines: Vec<(StagePipelineKey, StagePipeline)>,
    reflection: Option<StageReflection>,
}

struct StageReflection {
    bytes: Vec<u8>,
    constants: Vec<String>,
}

#[derive(Clone, Eq, PartialEq)]
struct StagePipelineKey {
    attributes: Vec<StageAttribute>,
    images: Vec<wgpu::TextureViewDimension>,
    source: wgpu::BlendFactor,
    destination: wgpu::BlendFactor,
    color_mask: wgpu::ColorWrites,
    cull: Option<wgpu::Face>,
    depth_stencil: Option<(bool, wgpu::CompareFunction, wgpu::StencilState)>,
    samples: u32,
}

#[derive(Clone, Eq, PartialEq)]
struct StageAttribute {
    location: u32,
    offset: u64,
    stride: u64,
    format: wgpu::VertexFormat,
}

struct StagePipeline {
    layout: wgpu::BindGroupLayout,
    pipeline: wgpu::RenderPipeline,
    draw: Option<StageCachedDraw>,
}

struct StageCachedDraw {
    vertex: Vec<u8>,
    fragment: Vec<u8>,
    textures: Vec<StageTextureBinding>,
    vertices: Vec<wgpu::Buffer>,
    indices: wgpu::Buffer,
    range: std::ops::Range<u32>,
    encoding: StageDrawEncoding,
}

struct StageBatch {
    device: wgpu::Device,
    queue: wgpu::Queue,
    pending: Vec<StageCommand>,
    staging: Option<wgpu::Buffer>,
    hits: u32,
    misses: u32,
    submissions: u32,
    frame_batches: i32,
}

impl StageBatch {
    fn record(&mut self, command: StageCommand) {
        self.pending.push(command);
        if self.pending.len() == 64 { self.flush(); }
    }

    fn submit(&mut self, commands: wgpu::CommandBuffer) -> wgpu::SubmissionIndex {
        self.submissions += 1;
        self.queue.submit([commands])
    }

    fn flush(&mut self) {
        if !self.pending.is_empty() {
            let commands = self.encode();
            self.submit(commands);
        }
    }

    fn encode(&mut self) -> wgpu::CommandBuffer {
        let mut encoder = self.device.create_command_encoder(&Default::default());
        self.encode_into(&mut encoder);
        encoder.finish()
    }

    fn encode_into(&mut self, encoder: &mut wgpu::CommandEncoder) {
        encode_stage_commands(encoder, &self.pending);
        self.pending.clear();
    }

    fn staging(&mut self, device: &wgpu::Device, size: u64) -> wgpu::Buffer {
        if self.staging.as_ref().is_none_or(|buffer| buffer.size() < size) {
            self.staging = Some(create_read_buffer(device, size));
        }
        self.staging.as_ref().unwrap().clone()
    }
}

struct StageDraw {
    indices: wgpu::Buffer,
    range: std::ops::Range<u32>,
    vertices: Vec<(StageAttribute, wgpu::Buffer)>,
    textures: Vec<StageTextureBinding>,
    state: StageDrawState,
}

struct StageDrawState {
    color_mask: wgpu::ColorWrites,
    cull: Option<wgpu::Face>,
    cull_all: bool,
    scissor: Option<[i32; 4]>,
    depth_write: bool,
    depth_compare: wgpu::CompareFunction,
    stencil: wgpu::StencilState,
    stencil_reference: u32,
}

impl Default for StageDrawState {
    fn default() -> Self {
        Self {
            color_mask: wgpu::ColorWrites::ALL, cull: None, cull_all: false, scissor: None,
            depth_write: true, depth_compare: wgpu::CompareFunction::Always,
            stencil: Default::default(), stencil_reference: 0,
        }
    }
}

#[derive(Clone, PartialEq)]
struct StageTextureBinding {
    view: wgpu::TextureView,
    dimension: wgpu::TextureViewDimension,
    sampler: wgpu::SamplerDescriptor<'static>,
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_batch_create(state: *const c_void) -> *mut c_void {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return std::ptr::null_mut() };
    let native = get_wgpu_render_state_native_device(state);
    Box::into_raw(Box::new(StageBatch {
        device: native.device, queue: native.queue, pending: Vec::new(), staging: None, hits: 0, misses: 0, submissions: 0, frame_batches: 0,
    })).cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_batch_flush(batch: *mut c_void) {
    if let Some(batch) = unsafe { batch.cast::<StageBatch>().as_mut() } { batch.flush(); }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_batch_destroy(batch: *mut c_void) {
    if !batch.is_null() { drop(unsafe { Box::from_raw(batch.cast::<StageBatch>()) }); }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_batch_stats(batch: *const c_void, output: *mut u8) {
    let Some(batch) = (unsafe { batch.cast::<StageBatch>().as_ref() }) else { return };
    if output.is_null() { return; }
    let bytes = unsafe { std::slice::from_raw_parts_mut(output, 12) };
    for (output, value) in bytes.chunks_exact_mut(4).zip([batch.hits, batch.misses, batch.submissions]) {
        output.copy_from_slice(&value.to_le_bytes());
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_batch_frame_count(batch: *const c_void) -> i32 {
    unsafe { batch.cast::<StageBatch>().as_ref() }.map_or(0, |batch| batch.frame_batches)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_batch_prepend(
    handle: *mut crate::FfiWgpuRenderPassHandle, batch: *mut c_void,
) -> bool {
    let Some(batch) = (unsafe { batch.cast::<StageBatch>().as_mut() }) else { return false };
    if batch.pending.is_empty() { return true; }
    unsafe { with_wgpu_render_pass(handle, |pass| {
        let mut commands = vec![batch.encode()];
        if flight_sdk::render_wgpu::contract::queue_wgpu_frame_prefix(pass.state, &mut commands) {
            batch.frame_batches += 1;
        } else {
            batch.submit(commands.pop().unwrap());
        }
        true
    }) }.unwrap_or(false)
}

struct StageBuffer {
    buffer: wgpu::Buffer,
    queue: wgpu::Queue,
    capacity: usize,
    uploaded: usize,
    index: bool,
}

struct StageTexture {
    texture: wgpu::Texture,
    view: wgpu::TextureView,
    queue: wgpu::Queue,
    dimension: wgpu::TextureViewDimension,
    depth_stencil: Option<wgpu::TextureView>,
}

impl StageTexture {
    fn new(texture: wgpu::Texture, queue: wgpu::Queue, cube: bool) -> Self {
        let dimension = if cube { wgpu::TextureViewDimension::Cube } else { wgpu::TextureViewDimension::D2 };
        let view = texture.create_view(&wgpu::TextureViewDescriptor { dimension: Some(dimension), ..Default::default() });
        Self { texture, view, queue, dimension, depth_stencil: None }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_texture_create(
    state: *const c_void, width: i32, height: i32,
) -> *mut c_void {
    unsafe { openfl_desktop_stage3d_wgpu_texture_create_storage(state, width, height, false, false) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_texture_create_storage(
    state: *const c_void, width: i32, height: i32, cube: bool, mipmaps: bool,
) -> *mut c_void {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return std::ptr::null_mut() };
    let native = get_wgpu_render_state_native_device(state);
    let limit = native.device.limits().max_texture_dimension_2d;
    if width <= 0 || height <= 0 || width as u32 > limit || height as u32 > limit || (cube && width != height) {
        return std::ptr::null_mut();
    }
    let mut desc = texture_desc(extent(width as u32, height as u32),
        wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_DST | wgpu::TextureUsages::COPY_SRC | wgpu::TextureUsages::RENDER_ATTACHMENT);
    desc.size.depth_or_array_layers = if cube { 6 } else { 1 };
    if mipmaps {
        desc.mip_level_count = get_wgpu_mip_level_count(desc.size.width, desc.size.height);
    }
    let texture = native.device.create_texture(&desc);
    Box::into_raw(Box::new(StageTexture::new(texture, native.queue, cube))).cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_texture_upload(
    texture: *const c_void, rgba: *const u8, length: i32,
) -> bool {
    unsafe { openfl_desktop_stage3d_wgpu_texture_upload_level(texture, rgba, length, 0, 0, false) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_texture_upload_level(
    texture: *const c_void, data: *const u8, length: i32, side: i32, level: i32, bgra: bool,
) -> bool {
    let Some(texture) = (unsafe { texture.cast::<StageTexture>().as_ref() }) else { return false };
    let target = &texture.texture;
    if data.is_null() || length <= 0 || side < 0 || level < 0 || side as u32 >= target.depth_or_array_layers() ||
        level as u32 >= target.mip_level_count() || target.format() != FORMAT
    {
        return false;
    }
    let level = level as u32;
    let size = extent((target.width() >> level).max(1), (target.height() >> level).max(1));
    let stride = size.width * 4;
    let required = stride as usize * size.height as usize;
    if (length as usize) < required {
        return false;
    }
    let bytes = unsafe { std::slice::from_raw_parts(data, required) };
    let converted = bgra.then(|| bytes.chunks_exact(4).flat_map(|pixel| [pixel[2], pixel[1], pixel[0], pixel[3]]).collect::<Vec<_>>());
    let source = converted.as_deref().unwrap_or(bytes);
    let region = wgpu::TexelCopyTextureInfo {
        texture: target, mip_level: level, origin: wgpu::Origin3d { x: 0, y: 0, z: side as u32 }, aspect: wgpu::TextureAspect::All,
    };
    texture.queue.write_texture(region, source, wgpu::TexelCopyBufferLayout {
        offset: 0, bytes_per_row: Some(stride), rows_per_image: None,
    }, size);
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_texture_mipmaps(state: *mut c_void, texture: *const c_void) -> bool {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_mut() }) else { return false };
    let Some(texture) = (unsafe { texture.cast::<StageTexture>().as_ref() }) else { return false };
    let target = &texture.texture;
    if target.format() != FORMAT || target.mip_level_count() <= 1 {
        return false;
    }
    generate_wgpu_mipmaps(state, target, target.width(), target.height(), FORMAT);
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_texture_bc_supported(state: *const c_void, alpha: bool) -> bool {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return false };
    let native = get_wgpu_render_state_native_device(state);
    let format = if alpha { TextureContainerFormat::Bc3 } else { TextureContainerFormat::Bc1 };
    get_wgpu_compressed_texture_format(&native.device, format).is_some()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_texture_upload_bc(
    state: *const c_void, texture: *mut c_void, data: *const u8, length: i32, mip_count: i32, alpha: bool,
) -> bool {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return false };
    let Some(target) = (unsafe { texture.cast::<StageTexture>().as_mut() }) else { return false };
    let width = target.texture.width() as usize;
    let height = target.texture.height() as usize;
    let faces = target.texture.depth_or_array_layers() as usize;
    if data.is_null() || length <= 0 || mip_count <= 0 || mip_count as u32 > get_wgpu_mip_level_count(width as u32, height as u32) {
        return false;
    }
    let mip_levels = mip_count as usize;
    let format = if alpha { TextureContainerFormat::Bc3 } else { TextureContainerFormat::Bc1 };
    let bytes_per_block = if alpha { 16 } else { 8 };
    let mut byte_offset = 0;
    let mut levels = Vec::with_capacity(faces * mip_levels);
    for level in (0..faces).flat_map(|_| 0..mip_levels) {
        let width = (width >> level).max(1);
        let height = (height >> level).max(1);
        let byte_length = width.div_ceil(4) * height.div_ceil(4) * bytes_per_block;
        levels.push(TextureContainerLevel { byte_offset, byte_length, width, height });
        byte_offset += byte_length;
    }
    if byte_offset != length as usize {
        return false;
    }
    let container = TextureContainer {
        format, width, height, depth: 1, mip_levels, layers: 1, faces,
        supercompression: TextureContainerSupercompression::None, levels,
    };
    let bytes = unsafe { std::slice::from_raw_parts(data, length as usize) };
    let native = get_wgpu_render_state_native_device(state);
    let validation = native.device.push_error_scope(wgpu::ErrorFilter::Validation);
    let result = upload_wgpu_compressed_texture_container(state, &container, bytes, None, None);
    if let Some(error) = futures::executor::block_on(validation.pop()) {
        eprintln!("WGPU compressed Stage3D upload failed validation: {error}");
        return false;
    }
    let Some(texture) = result else { return false };
    *target = StageTexture::new(texture, native.queue, faces == 6);
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_texture_destroy(texture: *mut c_void) {
    if !texture.is_null() {
        drop(unsafe { Box::from_raw(texture.cast::<StageTexture>()) });
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_buffer_create(
    state: *const c_void, capacity: i32, index: bool,
) -> *mut c_void {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return std::ptr::null_mut() };
    let native = get_wgpu_render_state_native_device(state);
    let Ok(capacity) = usize::try_from(capacity) else { return std::ptr::null_mut() };
    let size = (capacity as u64).next_multiple_of(wgpu::COPY_BUFFER_ALIGNMENT);
    if capacity == 0 || size > native.device.limits().max_buffer_size {
        return std::ptr::null_mut();
    }
    let usage = if index { wgpu::BufferUsages::INDEX } else { wgpu::BufferUsages::VERTEX };
    let buffer = native.device.create_buffer(&wgpu::BufferDescriptor {
        label: None, size, usage: usage | wgpu::BufferUsages::COPY_DST, mapped_at_creation: false,
    });
    Box::into_raw(Box::new(StageBuffer { buffer, queue: native.queue, capacity, uploaded: 0, index })).cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_buffer_upload(
    buffer: *mut c_void, data: *const u8, length: i32,
) -> bool {
    let Some(buffer) = (unsafe { buffer.cast::<StageBuffer>().as_mut() }) else { return false };
    let Ok(length) = usize::try_from(length) else { return false };
    if length > buffer.capacity || (length != 0 && data.is_null()) {
        return false;
    }
    if length != 0 {
        let bytes = unsafe { std::slice::from_raw_parts(data, length) };
        let aligned = length.next_multiple_of(wgpu::COPY_BUFFER_ALIGNMENT as usize);
        if aligned == length {
            buffer.queue.write_buffer(&buffer.buffer, 0, bytes);
        } else {
            let mut padded = bytes.to_vec();
            padded.resize(aligned, 0);
            buffer.queue.write_buffer(&buffer.buffer, 0, &padded);
        }
    }
    buffer.uploaded = length;
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_buffer_destroy(buffer: *mut c_void) {
    if !buffer.is_null() {
        drop(unsafe { Box::from_raw(buffer.cast::<StageBuffer>()) });
    }
}

impl StageProgram {
    fn compile(device: &wgpu::Device, vertex: &str, fragment: &str, authored: bool) -> Result<Self, String> {
        let mut vertex = parse_glsl(vertex, naga::ShaderStage::Vertex)?;
        let mut fragment = parse_glsl(fragment, naga::ShaderStage::Fragment)?;
        let reflection = if authored { Some(link_authored_glsl(&mut vertex, &mut fragment)?) } else { None };
        let vertex_uniforms = uniform_layout(&vertex, 0)?;
        let fragment_uniforms = uniform_layout(&fragment, 1)?;
        let vertex = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: None, source: wgpu::ShaderSource::Naga(Cow::Owned(vertex)),
        });
        let fragment = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: None, source: wgpu::ShaderSource::Naga(Cow::Owned(fragment)),
        });
        Ok(Self { vertex, fragment, vertex_uniforms, fragment_uniforms, pipelines: Vec::new(), reflection })
    }
}

fn active_stage_inputs(module: &mut naga::Module) -> Result<(), String> {
    let info = naga::valid::Validator::new(naga::valid::ValidationFlags::all(), naga::valid::Capabilities::empty())
        .validate(module).map_err(|error| error.to_string())?;
    let (main, _) = module.functions.iter().find(|(_, function)| function.name.as_deref() == Some("main"))
        .ok_or("Missing GLSL main function")?;
    let inputs = &mut module.entry_points[0].function;
    let mut index = 0;
    let mapping: Vec<_> = inputs.arguments.iter().map(|arg| {
        let active = !matches!(arg.binding, Some(naga::Binding::Location { .. })) ||
            module.global_variables.iter().any(|(handle, global)| global.name == arg.name && !info[main][handle].is_empty());
        if active {
            index += 1;
            (Some(index - 1), arg.ty)
        } else { (None, arg.ty) }
    }).collect();
    let mut decisions = mapping.iter();
    inputs.arguments.retain(|_| decisions.next().unwrap().0.is_some());
    for (_, expression) in inputs.expressions.iter_mut() {
        if let naga::Expression::FunctionArgument(index) = *expression {
            let (index, ty) = mapping[index as usize];
            *expression = index.map_or(naga::Expression::ZeroValue(ty), naga::Expression::FunctionArgument);
        }
    }
    Ok(())
}

fn authored_uniforms(module: &naga::Module, binding: u32) -> Vec<(&str, naga::Handle<naga::Type>, bool)> {
    let Some((block, global)) = module.global_variables.iter().find(|(_, global)| {
        global.binding.as_ref().is_some_and(|slot| slot.group == 0 && slot.binding == binding)
    }) else { return Vec::new() };
    let naga::TypeInner::Struct { members, .. } = &module.types[global.ty].inner else { return Vec::new() };
    let mut used = vec![false; members.len()];
    for function in module.functions.iter().map(|(_, function)| function).chain([&module.entry_points[0].function]) {
        for (_, expression) in function.expressions.iter() {
            if let naga::Expression::AccessIndex { base, index } = *expression {
                if matches!(function.expressions[base], naga::Expression::GlobalVariable(handle) if handle == block) {
                    used[index as usize] = true;
                }
            }
        }
    }
    members.iter().zip(used).filter_map(|(member, used)| {
        let name = member.name.as_deref()?;
        Some((name.strip_prefix("openflBool_").unwrap_or(name), member.ty, used))
    }).collect()
}

fn same_authored_type(a: &naga::Module, a_ty: naga::Handle<naga::Type>, b: &naga::Module, b_ty: naga::Handle<naga::Type>) -> bool {
    match (&a.types[a_ty].inner, &b.types[b_ty].inner) {
        (naga::TypeInner::Array { base: lhs, size: lhs_size, .. }, naga::TypeInner::Array { base: rhs, size: rhs_size, .. }) => {
            lhs_size == rhs_size && same_authored_type(a, *lhs, b, *rhs)
        }
        (lhs, rhs) => lhs == rhs,
    }
}

fn link_authored_glsl(vertex: &mut naga::Module, fragment: &mut naga::Module) -> Result<StageReflection, String> {
    for module in [&mut *vertex, &mut *fragment] {
        naga::compact::compact(module, naga::compact::KeepUnused::No);
        active_stage_inputs(module)?;
    }
    let vertex_entry = &vertex.entry_points[0].function;
    let vertex_outputs = vertex_entry.result.as_ref().and_then(|result| match &vertex.types[result.ty].inner {
        naga::TypeInner::Struct { members, .. } => Some(members.as_slice()),
        _ => None,
    }).unwrap_or_default();
    for input in &fragment.entry_points[0].function.arguments {
        let Some(naga::Binding::Location { location, .. }) = input.binding else { continue };
        if !vertex_outputs.iter().any(|output| {
            output.binding == input.binding && same_authored_type(vertex, output.ty, fragment, input.ty)
        }) {
            return Err(format!("Incompatible GLSL varying at location {location}"));
        }
    }
    let attributes: Vec<_> = vertex_entry.arguments.iter().filter_map(|input| {
        let Some(naga::Binding::Location { location, .. }) = input.binding else { return None };
        Some(serde_json::json!({"name": input.name, "location": location}))
    }).collect();
    let vertex_uniforms = authored_uniforms(vertex, 0);
    let fragment_uniforms = authored_uniforms(fragment, 1);
    for (name, ty, _) in &vertex_uniforms {
        if let Some((_, rhs, _)) = fragment_uniforms.iter().find(|(rhs, _, _)| rhs == name) {
            if !same_authored_type(vertex, *ty, fragment, *rhs) { return Err(format!("Incompatible GLSL uniform {name}")); }
        }
    }
    let mut constants = Vec::new();
    let mut matrices = Vec::new();
    for (module, uniforms) in [(&*vertex, vertex_uniforms), (&*fragment, fragment_uniforms)] {
        for (name, ty, used) in uniforms {
            if used && !constants.iter().any(|existing| existing == name) {
                let element = match module.types[ty].inner { naga::TypeInner::Array { base, .. } => base, _ => ty };
                if matches!(module.types[element].inner, naga::TypeInner::Matrix { columns: naga::VectorSize::Quad, rows: naga::VectorSize::Quad, .. }) {
                    matrices.push(constants.len());
                }
                constants.push(name.to_owned());
            }
        }
    }
    let bytes = serde_json::to_vec(&serde_json::json!({"attributes": attributes, "constants": constants, "matrices": matrices}))
        .map_err(|error| error.to_string())?;
    Ok(StageReflection { bytes, constants })
}

fn render(state: &WgpuRenderState, commands: &Value, output: &mut [u8]) -> Result<(), String> {
    let native = get_wgpu_render_state_native_device(state);
    let device = &native.device;
    let queue = &native.queue;
    let shader = |name: &str| commands[name].as_str().ok_or("Missing shader source");
    let StageProgram { vertex, fragment, vertex_uniforms, fragment_uniforms, .. } =
        StageProgram::compile(device, shader("vertex")?, shader("fragment")?, false)?;

    let arrays = |name: &str| commands[name].as_array().ok_or_else(|| format!("Missing {name} array"));
    let attributes = arrays("attributes")?.iter().enumerate().map(|(index, location)| {
        let shader_location = location.as_u64().and_then(|value| u32::try_from(value).ok()).ok_or("Invalid attribute location")?;
        Ok(wgpu::VertexAttribute { format: wgpu::VertexFormat::Float32x4, offset: index as u64 * 16, shader_location })
    }).collect::<Result<Vec<_>, &str>>()?;
    let vertex_layout = wgpu::VertexBufferLayout {
        array_stride: attributes.len() as u64 * 16, step_mode: wgpu::VertexStepMode::Vertex, attributes: &attributes,
    };

    let images = arrays("images")?;
    let layout_entries = [(0, wgpu::ShaderStages::VERTEX, vertex_uniforms.size), (1, wgpu::ShaderStages::FRAGMENT, fragment_uniforms.size)];
    let mut entries = Vec::new();
    for (binding, visibility, size) in layout_entries {
        if size != 0 {
            entries.push(wgpu::BindGroupLayoutEntry {
                binding, visibility, count: None, ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform, has_dynamic_offset: false, min_binding_size: wgpu::BufferSize::new(size as u64),
                },
            });
        }
    }
    for index in 0..images.len() as u32 {
        entries.push(wgpu::BindGroupLayoutEntry {
            binding: 2 + index * 2, visibility: wgpu::ShaderStages::FRAGMENT, count: None,
            ty: wgpu::BindingType::Texture {
                sample_type: wgpu::TextureSampleType::Float { filterable: true }, view_dimension: wgpu::TextureViewDimension::D2, multisampled: false,
            },
        });
        entries.push(wgpu::BindGroupLayoutEntry {
            binding: 3 + index * 2, visibility: wgpu::ShaderStages::FRAGMENT, count: None,
            ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
        });
    }
    let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor { label: None, entries: &entries });
    let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
        label: None, bind_group_layouts: &[Some(&layout)], immediate_size: 0,
    });
    let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
        label: None, layout: Some(&pipeline_layout),
        vertex: wgpu::VertexState {
            module: &vertex, entry_point: Some("main"), buffers: &[Some(vertex_layout)], compilation_options: Default::default(),
        },
        fragment: Some(wgpu::FragmentState {
            module: &fragment, entry_point: Some("main"), compilation_options: Default::default(),
            targets: &[Some(wgpu::ColorTargetState { format: FORMAT, blend: None, write_mask: wgpu::ColorWrites::ALL })],
        }),
        primitive: Default::default(), depth_stencil: None, multisample: Default::default(), multiview_mask: None, cache: None,
    });
    let vertices = arrays("vertices")?.iter().map(|value| value.as_f64().ok_or("Invalid vertex component"))
        .collect::<Result<Vec<_>, _>>()?;
    let vertex_bytes: Vec<_> = vertices.into_iter().flat_map(|value| (value as f32).to_le_bytes()).collect();
    let index_values = arrays("indices")?.iter().map(|value| value.as_u64().and_then(|value| u16::try_from(value).ok())
        .ok_or("Invalid index")).collect::<Result<Vec<_>, _>>()?;
    let index_count = u32::try_from(index_values.len()).map_err(|_| "Too many indices")?;
    let index_bytes: Vec<_> = index_values.into_iter().flat_map(u16::to_le_bytes).collect();
    let buffer = |contents: &[u8], usage| {
        device.create_buffer_init(&wgpu::util::BufferInitDescriptor { label: None, contents, usage })
    };
    let vertex_buffer = buffer(&vertex_bytes, wgpu::BufferUsages::VERTEX);
    let index_buffer = buffer(&index_bytes, wgpu::BufferUsages::INDEX);

    let dimension = |value: &Value, name: &str| -> Result<u32, String> {
        value[name].as_u64().and_then(|value| u32::try_from(value).ok())
            .filter(|value| *value > 0 && *value <= device.limits().max_texture_dimension_2d)
            .ok_or_else(|| format!("Invalid {name}"))
    };
    let views = images.iter().map(|image| {
        let size = extent(dimension(image, "width")?, dimension(image, "height")?);
        let pixels = image["pixels"].as_array().ok_or("Missing pixels")?.iter()
            .map(|value| value.as_u64().and_then(|value| u8::try_from(value).ok()).ok_or("Invalid pixel"))
            .collect::<Result<Vec<_>, _>>()?;
        if pixels.len() != size.width as usize * size.height as usize * 4 {
            return Err("Pixel data does not cover the texture".to_owned());
        }
        let texture = device.create_texture(&texture_desc(size, wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_DST));
        queue.write_texture(texture.as_image_copy(), &pixels, wgpu::TexelCopyBufferLayout {
            offset: 0, bytes_per_row: Some(size.width * 4), rows_per_image: None,
        }, size);
        Ok(texture.create_view(&Default::default()))
    }).collect::<Result<Vec<_>, String>>()?;
    let sampler = device.create_sampler(&wgpu::SamplerDescriptor::default());

    // Each draw owns its register storage, so queued uploads cannot change an earlier draw.
    let groups = arrays("draws")?.iter().map(|draw| {
        let uniform_buffer = |layout: &crate::openfl_desktop_wgpu_filter::UniformBlock, values: &Value| {
            (layout.size > 0).then(|| {
                let bytes = layout.encode(|name, index| uniform_number(values, name, index));
                buffer(&bytes, wgpu::BufferUsages::UNIFORM)
            })
        };
        let vertex = uniform_buffer(&vertex_uniforms, &draw["vertex"]);
        let fragment = uniform_buffer(&fragment_uniforms, &draw["fragment"]);
        let mut entries = Vec::new();
        if let Some(buffer) = &vertex {
            entries.push(wgpu::BindGroupEntry { binding: 0, resource: buffer.as_entire_binding() });
        }
        if let Some(buffer) = &fragment {
            entries.push(wgpu::BindGroupEntry { binding: 1, resource: buffer.as_entire_binding() });
        }
        for (index, view) in views.iter().enumerate() {
            entries.push(wgpu::BindGroupEntry { binding: 2 + index as u32 * 2, resource: wgpu::BindingResource::TextureView(view) });
            entries.push(wgpu::BindGroupEntry { binding: 3 + index as u32 * 2, resource: wgpu::BindingResource::Sampler(&sampler) });
        }
        device.create_bind_group(&wgpu::BindGroupDescriptor { label: None, layout: &layout, entries: &entries })
    }).collect::<Vec<_>>();

    let size = extent(dimension(commands, "width")?, dimension(commands, "height")?);
    let target = device.create_texture(&texture_desc(size, wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC));
    let view = target.create_view(&Default::default());
    let mut encoder = device.create_command_encoder(&Default::default());
    {
        let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                view: &view, depth_slice: None, resolve_target: None,
                ops: wgpu::Operations { load: wgpu::LoadOp::Clear(wgpu::Color::BLACK), store: wgpu::StoreOp::Store },
            })],
            ..Default::default()
        });
        for group in &groups {
            pass.set_pipeline(&pipeline);
            pass.set_bind_group(0, group, &[]);
            pass.set_vertex_buffer(0, vertex_buffer.slice(..));
            pass.set_index_buffer(index_buffer.slice(..), wgpu::IndexFormat::Uint16);
            pass.draw_indexed(0..index_count, 0, 0..1);
        }
    }
    read_texture(device, queue, encoder, target.as_image_copy(), size, output, None)
}

fn create_read_buffer(device: &wgpu::Device, size: u64) -> wgpu::Buffer {
    device.create_buffer(&wgpu::BufferDescriptor {
        label: None, size, usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ, mapped_at_creation: false,
    })
}

fn read_texture(
    device: &wgpu::Device, queue: &wgpu::Queue, mut encoder: wgpu::CommandEncoder,
    source: wgpu::TexelCopyTextureInfo<'_>, size: wgpu::Extent3d, output: &mut [u8], mut batch: Option<&mut StageBatch>,
) -> Result<(), String> {
    let row = size.width * 4;
    if output.len() != row as usize * size.height as usize {
        return Err("Output does not cover the target".into());
    }
    let pitch = row.div_ceil(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT) * wgpu::COPY_BYTES_PER_ROW_ALIGNMENT;
    let length = u64::from(pitch) * u64::from(size.height);
    let staging = match batch.as_deref_mut() {
        Some(batch) => {
            batch.encode_into(&mut encoder);
            batch.staging(device, length)
        }
        None => create_read_buffer(device, length),
    };
    encoder.copy_texture_to_buffer(source, wgpu::TexelCopyBufferInfo {
        buffer: &staging, layout: wgpu::TexelCopyBufferLayout { offset: 0, bytes_per_row: Some(pitch), rows_per_image: None },
    }, size);
    let command = encoder.finish();
    let submission = if let Some(batch) = batch.as_deref_mut() {
        batch.submit(command)
    } else { queue.submit([command]) };
    let result = (|| {
        let (sender, receiver) = mpsc::channel();
        let range = staging.slice(..length);
        range.map_async(wgpu::MapMode::Read, move |result| { let _ = sender.send(result); });
        device.poll(wgpu::PollType::Wait { submission_index: Some(submission), timeout: Some(READ_TIMEOUT) })
            .map_err(|error| error.to_string())?;
        receiver.try_recv().map_err(|error| error.to_string())?.map_err(|error| error.to_string())?;
        let bytes = range.get_mapped_range().map_err(|error| error.to_string())?;
        for (source, destination) in bytes.chunks_exact(pitch as usize).zip(output.chunks_exact_mut(row as usize)) {
            destination.copy_from_slice(&source[..row as usize]);
        }
        Ok(())
    })();
    if result.is_ok() {
        staging.unmap();
    } else if let Some(batch) = batch {
        batch.staging = None;
    }
    result
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_program_create(
    state: *const c_void, vertex: *const u8, vertex_length: i32, fragment: *const u8, fragment_length: i32,
) -> *mut c_void {
    unsafe { create_stage_program(state, vertex, vertex_length, fragment, fragment_length, false) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_program_create_glsl(
    state: *const c_void, vertex: *const u8, vertex_length: i32, fragment: *const u8, fragment_length: i32,
) -> *mut c_void {
    unsafe { create_stage_program(state, vertex, vertex_length, fragment, fragment_length, true) }
}

unsafe fn create_stage_program(
    state: *const c_void, vertex: *const u8, vertex_length: i32, fragment: *const u8, fragment_length: i32, authored: bool,
) -> *mut c_void {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return std::ptr::null_mut() };
    if vertex.is_null() || vertex_length <= 0 || fragment.is_null() || fragment_length <= 0 {
        return std::ptr::null_mut();
    }
    let (Ok(vertex), Ok(fragment)) = (unsafe {
        (
            std::str::from_utf8(std::slice::from_raw_parts(vertex, vertex_length as usize)),
            std::str::from_utf8(std::slice::from_raw_parts(fragment, fragment_length as usize)),
        )
    }) else { return std::ptr::null_mut() };
    let native = get_wgpu_render_state_native_device(state);
    let validation = native.device.push_error_scope(wgpu::ErrorFilter::Validation);
    let program = StageProgram::compile(&native.device, vertex, fragment, authored);
    if let Some(error) = futures::executor::block_on(validation.pop()) {
        eprintln!("WGPU Stage3D program failed validation: {error}");
        return std::ptr::null_mut();
    }
    match program {
        Ok(program) => Box::into_raw(Box::new(program)).cast(),
        Err(error) => {
            eprintln!("WGPU Stage3D program failed to compile: {error}");
            std::ptr::null_mut()
        }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_program_reflect(
    program: *const c_void, output: *mut u8, length: i32,
) -> i32 {
    let Some(program) = (unsafe { program.cast::<StageProgram>().as_ref() }) else { return 0 };
    let Some(reflection) = &program.reflection else { return 0 };
    let size = reflection.bytes.len() as i32;
    if !output.is_null() && length >= size {
        unsafe { std::ptr::copy_nonoverlapping(reflection.bytes.as_ptr(), output, size as usize); }
    }
    size
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_program_destroy(program: *mut c_void) {
    if !program.is_null() {
        drop(unsafe { Box::from_raw(program.cast::<StageProgram>()) });
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw(
    state: *const c_void, commands: *const u8, length: i32, output: *mut u8, output_length: i32,
) -> bool {
    if state.is_null() || commands.is_null() || output.is_null() || length <= 0 || output_length <= 0 {
        return false;
    }
    let state = unsafe { &*state.cast::<WgpuRenderState>() };
    let commands = unsafe { std::slice::from_raw_parts(commands, length as usize) };
    let output = unsafe { std::slice::from_raw_parts_mut(output, output_length as usize) };
    let native = get_wgpu_render_state_native_device(state);
    let validation = native.device.push_error_scope(wgpu::ErrorFilter::Validation);
    let result = serde_json::from_slice::<Value>(commands).map_err(|error| error.to_string())
        .and_then(|commands| render(state, &commands, output));
    if let Some(error) = futures::executor::block_on(validation.pop()) {
        eprintln!("WGPU indexed render failed validation: {error}");
        return false;
    }
    if let Err(error) = result {
        eprintln!("WGPU indexed render failed: {error}");
        return false;
    }
    true
}

struct StageLayer {
    texture: wgpu::Texture,
    attachments: StageAttachments,
    side: u32,
    samples: u32,
    compositor: Option<LayerCompositor>,
}

#[derive(Clone, PartialEq)]
struct StageAttachments {
    view: wgpu::TextureView,
    multisample: Option<wgpu::TextureView>,
    depth_stencil: Option<wgpu::TextureView>,
}

impl StageAttachments {
    fn color_attachment(&self, load: wgpu::LoadOp<wgpu::Color>) -> wgpu::RenderPassColorAttachment<'_> {
        wgpu::RenderPassColorAttachment {
            view: self.multisample.as_ref().unwrap_or(&self.view), depth_slice: None,
            resolve_target: self.multisample.as_ref().map(|_| &self.view),
            ops: wgpu::Operations { load, store: wgpu::StoreOp::Store },
        }
    }

    fn depth_attachment(&self, depth: wgpu::LoadOp<f32>, stencil: wgpu::LoadOp<u32>) -> Option<wgpu::RenderPassDepthStencilAttachment<'_>> {
        self.depth_stencil.as_ref().map(|view| wgpu::RenderPassDepthStencilAttachment {
            view, depth_ops: Some(wgpu::Operations { load: depth, store: wgpu::StoreOp::Store }),
            stencil_ops: Some(wgpu::Operations { load: stencil, store: wgpu::StoreOp::Store }),
        })
    }
}

#[derive(Clone, Copy)]
struct StageLoads {
    color: wgpu::LoadOp<wgpu::Color>,
    depth: wgpu::LoadOp<f32>,
    stencil: wgpu::LoadOp<u32>,
}

impl Default for StageLoads {
    fn default() -> Self {
        Self { color: wgpu::LoadOp::Load, depth: wgpu::LoadOp::Load, stencil: wgpu::LoadOp::Load }
    }
}

struct StagePreparedDraw {
    attachments: StageAttachments,
    encoding: StageDrawEncoding,
    scissor: [u32; 4],
    stencil_reference: u32,
}

#[derive(Clone)]
enum StageDrawEncoding {
    Bundle(wgpu::RenderBundle),
    Direct {
        pipeline: wgpu::RenderPipeline,
        group: wgpu::BindGroup,
        vertices: Vec<wgpu::Buffer>,
        indices: wgpu::Buffer,
        range: std::ops::Range<u32>,
    },
}

impl StagePreparedDraw {
    fn encode(&self, pass: &mut wgpu::RenderPass<'_>) {
        let [x, y, width, height] = self.scissor;
        pass.set_scissor_rect(x, y, width, height);
        if self.attachments.depth_stencil.is_some() {
            pass.set_stencil_reference(self.stencil_reference);
        }
        match &self.encoding {
            StageDrawEncoding::Bundle(bundle) => pass.execute_bundles([bundle]),
            StageDrawEncoding::Direct { pipeline, group, vertices, indices, range } => {
                pass.set_pipeline(pipeline);
                pass.set_bind_group(0, group, &[]);
                for (index, buffer) in vertices.iter().enumerate() {
                    pass.set_vertex_buffer(index as u32, buffer.slice(..));
                }
                pass.set_index_buffer(indices.slice(..), wgpu::IndexFormat::Uint16);
                pass.draw_indexed(range.clone(), 0, 0..1);
            }
        }
    }
}

enum StageCommand {
    Clear(StageAttachments, StageLoads),
    Draw(StagePreparedDraw),
}

fn encode_stage_commands(encoder: &mut wgpu::CommandEncoder, commands: &[StageCommand]) {
    let mut pending = commands.iter().peekable();
    while let Some(command) = pending.next() {
        let (target, loads, first_draw) = match command {
            StageCommand::Clear(target, loads) => (target, *loads, None),
            StageCommand::Draw(draw) => (&draw.attachments, StageLoads::default(), Some(draw)),
        };
        let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
            color_attachments: &[Some(target.color_attachment(loads.color))],
            depth_stencil_attachment: target.depth_attachment(loads.depth, loads.stencil),
            ..Default::default()
        });
        if let Some(draw) = first_draw { draw.encode(&mut pass); }
        // A target switch or another clear starts a new pass. Each draw retains its own bindings and dynamic state.
        while let Some(StageCommand::Draw(draw)) = pending.next_if(|entry| {
            matches!(entry, StageCommand::Draw(draw) if &draw.attachments == target)
        }) {
            draw.encode(&mut pass);
        }
    }
}

fn stage_attachment(device: &wgpu::Device, size: wgpu::Extent3d, format: wgpu::TextureFormat, samples: u32) -> wgpu::TextureView {
    let mut desc = texture_desc(size, wgpu::TextureUsages::RENDER_ATTACHMENT);
    desc.format = format;
    desc.sample_count = samples;
    device.create_texture(&desc).create_view(&Default::default())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw_create(
    index: *const c_void, first: i32, count: i32,
) -> *mut c_void {
    let Some(index) = (unsafe { index.cast::<StageBuffer>().as_ref() }) else { return std::ptr::null_mut() };
    if !index.index || first < 0 || count <= 0 || first as usize + count as usize > index.uploaded / 2 {
        return std::ptr::null_mut();
    }
    let range = first as u32..first as u32 + count as u32;
    Box::into_raw(Box::new(StageDraw {
        indices: index.buffer.clone(), range, vertices: Vec::new(), textures: Vec::new(), state: StageDrawState::default(),
    })).cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw_raster(
    draw: *mut c_void, color_mask: i32, cull: i32, scissor: bool, x: i32, y: i32, width: i32, height: i32,
) -> bool {
    let Some(draw) = (unsafe { draw.cast::<StageDraw>().as_mut() }) else { return false };
    draw.state.cull = match cull {
        0 => Some(wgpu::Face::Back),
        1 => Some(wgpu::Face::Front),
        2 | 3 => None,
        _ => return false,
    };
    draw.state.cull_all = cull == 2;
    draw.state.color_mask = wgpu::ColorWrites::from_bits_truncate(color_mask as u32);
    draw.state.scissor = scissor.then_some([x, y, width, height]);
    true
}

fn stage_compare(mode: i32) -> Option<wgpu::CompareFunction> {
    use wgpu::CompareFunction::*;
    Some(match mode {
        0 => Always, 1 => Equal, 2 => Greater, 3 => GreaterEqual, 4 => Less, 5 => LessEqual, 6 => Never, 7 => NotEqual,
        _ => return None,
    })
}

fn stage_stencil_face(compare: wgpu::CompareFunction, actions: i32) -> wgpu::StencilFaceState {
    use wgpu::StencilOperation::*;
    let action = |bits: i32| match bits & 7 {
        0 => DecrementClamp, 1 => DecrementWrap, 2 => IncrementClamp, 3 => IncrementWrap,
        4 => Invert, 6 => Replace, 7 => Zero, _ => Keep,
    };
    wgpu::StencilFaceState { compare, fail_op: action(actions), depth_fail_op: action(actions >> 3), pass_op: action(actions >> 6) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw_depth_stencil(
    draw: *mut c_void, depth_write: bool, depth_compare: i32, stencil_compare: i32, reference: i32,
    read_mask: i32, write_mask: i32, front_actions: i32, back_actions: i32,
) -> bool {
    let Some(draw) = (unsafe { draw.cast::<StageDraw>().as_mut() }) else { return false };
    let Some(depth_compare) = stage_compare(depth_compare) else { return false };
    let stencil_compare = stage_compare(stencil_compare).unwrap_or(wgpu::CompareFunction::Equal);
    draw.state.depth_write = depth_write;
    draw.state.depth_compare = depth_compare;
    draw.state.stencil_reference = reference.clamp(0, 255) as u32;
    draw.state.stencil = wgpu::StencilState {
        front: stage_stencil_face(stencil_compare, front_actions), back: stage_stencil_face(stencil_compare, back_actions),
        read_mask: read_mask as u32 & 0xff, write_mask: write_mask as u32 & 0xff,
    };
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw_vertex(
    draw: *mut c_void, buffer: *const c_void, location: i32, offset: i32, stride: i32, format: i32,
) -> bool {
    let Some(draw) = (unsafe { draw.cast::<StageDraw>().as_mut() }) else { return false };
    let Some(buffer) = (unsafe { buffer.cast::<StageBuffer>().as_ref() }) else { return false };
    let format = match format {
        1 => wgpu::VertexFormat::Float32,
        2 => wgpu::VertexFormat::Float32x2,
        3 => wgpu::VertexFormat::Float32x3,
        4 => wgpu::VertexFormat::Float32x4,
        5 => wgpu::VertexFormat::Unorm8x4,
        _ => return false,
    };
    if buffer.index || !(0..16).contains(&location) || offset < 0 || stride <= 0 ||
        offset as u64 + format.size() > stride as u64 || buffer.uploaded < stride as usize ||
        draw.vertices.iter().any(|(input, _)| input.location == location as u32)
    {
        return false;
    }
    let attribute = StageAttribute { location: location as u32, offset: offset as u64, stride: stride as u64, format };
    draw.vertices.push((attribute, buffer.buffer.clone()));
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw_texture(
    draw: *mut c_void, texture: *const c_void, repeat_u: bool, repeat_v: bool, linear: bool,
) -> bool {
    unsafe { openfl_desktop_stage3d_wgpu_draw_texture_sampler(draw, texture, repeat_u, repeat_v, linear, 0, 1) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw_texture_sampler(
    draw: *mut c_void, texture: *const c_void, repeat_u: bool, repeat_v: bool, linear: bool, mip_filter: i32, anisotropy: i32,
) -> bool {
    let Some(draw) = (unsafe { draw.cast::<StageDraw>().as_mut() }) else { return false };
    let Some(texture) = (unsafe { texture.cast::<StageTexture>().as_ref() }) else { return false };
    let mode = |repeat| if repeat { wgpu::AddressMode::Repeat } else { wgpu::AddressMode::ClampToEdge };
    let anisotropy_clamp = anisotropy.clamp(1, 16) as u16;
    let filter = if linear || anisotropy_clamp > 1 { wgpu::FilterMode::Linear } else { wgpu::FilterMode::Nearest };
    let mipmap_filter = if mip_filter == 2 || anisotropy_clamp > 1 { wgpu::MipmapFilterMode::Linear } else { wgpu::MipmapFilterMode::Nearest };
    let last_level = if mip_filter == 0 { 0 } else { texture.texture.mip_level_count() - 1 };
    let sampler = wgpu::SamplerDescriptor {
        address_mode_u: mode(repeat_u), address_mode_v: mode(repeat_v), mag_filter: filter, min_filter: filter,
        mipmap_filter, lod_max_clamp: last_level as f32, anisotropy_clamp, ..Default::default()
    };
    draw.textures.push(StageTextureBinding { view: texture.view.clone(), dimension: texture.dimension, sampler });
    true
}

fn stage_blend_factor(code: i32) -> Option<wgpu::BlendFactor> {
    use wgpu::BlendFactor::*;
    Some(match code {
        0 => DstAlpha, 1 => Dst, 2 => One, 3 => OneMinusDstAlpha, 4 => OneMinusDst,
        5 => OneMinusSrcAlpha, 6 => OneMinusSrc, 7 => SrcAlpha, 8 => Src, 9 => Zero,
        _ => return None,
    })
}

fn alpha_factor(factor: wgpu::BlendFactor) -> wgpu::BlendFactor {
    use wgpu::BlendFactor::*;
    match factor {
        Dst => DstAlpha,
        OneMinusDst => OneMinusDstAlpha,
        Src => SrcAlpha,
        OneMinusSrc => OneMinusSrcAlpha,
        _ => factor,
    }
}

impl StagePipeline {
    fn new(device: &wgpu::Device, program: &StageProgram, key: &StagePipelineKey) -> Self {
        let mut entries = Vec::new();
        for (binding, visibility, size) in [
            (0, wgpu::ShaderStages::VERTEX, program.vertex_uniforms.size),
            (1, wgpu::ShaderStages::FRAGMENT, program.fragment_uniforms.size),
        ] {
            if size != 0 {
                entries.push(wgpu::BindGroupLayoutEntry {
                    binding, visibility, count: None, ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Uniform, has_dynamic_offset: false, min_binding_size: wgpu::BufferSize::new(size as u64),
                    },
                });
            }
        }
        for (index, &view_dimension) in (0u32..).zip(&key.images) {
            let stages = if program.reflection.is_some() { wgpu::ShaderStages::VERTEX_FRAGMENT } else { wgpu::ShaderStages::FRAGMENT };
            entries.push(wgpu::BindGroupLayoutEntry {
                binding: 2 + index * 2, visibility: stages, count: None,
                ty: wgpu::BindingType::Texture {
                    sample_type: wgpu::TextureSampleType::Float { filterable: true }, view_dimension, multisampled: false,
                },
            });
            entries.push(wgpu::BindGroupLayoutEntry {
                binding: 3 + index * 2, visibility: stages, count: None,
                ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
            });
        }
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor { label: None, entries: &entries });
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: None, bind_group_layouts: &[Some(&layout)], immediate_size: 0,
        });
        let attributes: Vec<_> = key.attributes.iter().map(|attribute| wgpu::VertexAttribute {
            format: attribute.format, offset: attribute.offset, shader_location: attribute.location,
        }).collect();
        let buffers: Vec<_> = key.attributes.iter().zip(&attributes).map(|(input, attribute)| {
            Some(wgpu::VertexBufferLayout {
                array_stride: input.stride, step_mode: wgpu::VertexStepMode::Vertex, attributes: std::slice::from_ref(attribute),
            })
        }).collect();
        let component = |src_factor, dst_factor| wgpu::BlendComponent { src_factor, dst_factor, operation: wgpu::BlendOperation::Add };
        let blend = wgpu::BlendState {
            color: component(key.source, key.destination),
            alpha: component(alpha_factor(key.source), alpha_factor(key.destination)),
        };
        let depth_stencil = key.depth_stencil.as_ref().map(|(write, compare, stencil)| wgpu::DepthStencilState {
            format: DEPTH_STENCIL, depth_write_enabled: Some(*write), depth_compare: Some(*compare),
            stencil: stencil.clone(), bias: Default::default(),
        });
        let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: None, layout: Some(&pipeline_layout),
            vertex: wgpu::VertexState {
                module: &program.vertex, entry_point: Some("main"), buffers: &buffers, compilation_options: Default::default(),
            },
            fragment: Some(wgpu::FragmentState {
                module: &program.fragment, entry_point: Some("main"), compilation_options: Default::default(),
                targets: &[Some(wgpu::ColorTargetState { format: FORMAT, blend: Some(blend), write_mask: key.color_mask })],
            }),
            primitive: wgpu::PrimitiveState { front_face: wgpu::FrontFace::Cw, cull_mode: key.cull, ..Default::default() },
            depth_stencil, multisample: wgpu::MultisampleState { count: key.samples, ..Default::default() }, multiview_mask: None, cache: None,
        });
        Self { layout, pipeline, draw: None }
    }
}

fn register_value(bytes: &[u8], name: &str, component: usize) -> f64 {
    if name == "vcPositionScale" {
        return 1.0;
    }
    let register = name.strip_prefix("vc").or_else(|| name.strip_prefix("fc")).and_then(|register| {
        if register.is_empty() { Some(0) } else { register.parse::<usize>().ok() }
    });
    register.and_then(|register| {
        let start = (register.checked_mul(4)?.checked_add(component)?).checked_mul(4)?;
        let end = start.checked_add(4)?;
        let value = bytes.get(start..end)?.try_into().ok()?;
        Some(f32::from_le_bytes(value) as f64)
    }).unwrap_or(0.0)
}

fn submit_stage_draw(
    native: &flight_sdk::render_wgpu::contract::WgpuNativeDevice, target: &StageLayer, program: &mut StageProgram, draw: &StageDraw,
    vertex_values: &[u8], fragment_values: &[u8], source: wgpu::BlendFactor, destination: wgpu::BlendFactor, batch: Option<&mut StageBatch>,
) -> bool {
    let device = &native.device;
    let state = &draw.state;
    if state.cull_all { return true; }
    let scissor = if let Some([x, y, width, height]) = state.scissor {
        let clip = |start: i32, count: i32, limit: u32| {
            let bound = |value: i64| value.clamp(0, limit as i64) as u32;
            let start_clipped = bound(start as i64);
            (start_clipped, bound(start as i64 + count as i64).saturating_sub(start_clipped))
        };
        let (x, width) = clip(x, width, target.texture.width());
        let (y, height) = clip(y, height, target.texture.height());
        if width == 0 || height == 0 { return true; }
        [x, y, width, height]
    } else { [0, 0, target.texture.width(), target.texture.height()] };
    if draw.textures.iter().any(|texture| texture.view.texture() == &target.texture) {
        return false;
    }
    let key = StagePipelineKey {
        attributes: draw.vertices.iter().map(|(attribute, _)| attribute.clone()).collect(),
        images: draw.textures.iter().map(|texture| texture.dimension).collect(), source, destination,
        color_mask: state.color_mask, cull: state.cull,
        depth_stencil: target.attachments.depth_stencil.as_ref().map(|_| (state.depth_write, state.depth_compare, state.stencil.clone())),
        samples: target.samples,
    };
    // Draws that use a dynamic stencil reference or scissor keep their state in the render pass.
    let direct = state.scissor.is_some() || key.depth_stencil.as_ref().is_some_and(|(_, _, stencil)| stencil.needs_ref_value());
    let existing = program.pipelines.iter().position(|(cached, _)| cached == &key);
    let cached = existing.and_then(|index| program.pipelines[index].1.draw.as_ref()).filter(|cached| {
        cached.vertex == vertex_values && cached.fragment == fragment_values && cached.textures == draw.textures &&
            cached.indices == draw.indices && cached.range == draw.range &&
            cached.vertices.iter().eq(draw.vertices.iter().map(|(_, buffer)| buffer)) &&
            matches!(cached.encoding, StageDrawEncoding::Direct { .. }) == direct
    });
    let encoding = if let Some(cached) = cached {
        cached.encoding.clone()
    } else {
        let validation = device.push_error_scope(wgpu::ErrorFilter::Validation);
        let mut fresh = existing.is_none().then(|| StagePipeline::new(device, program, &key));
        let pipeline = match existing {
            Some(index) => &mut program.pipelines[index].1,
            None => fresh.as_mut().unwrap(),
        };
        let group = stage_bind_group(device, &pipeline.layout, draw, &program.vertex_uniforms, &program.fragment_uniforms,
            vertex_values, fragment_values, program.reflection.as_ref());
        let mut encoder = device.create_render_bundle_encoder(&wgpu::RenderBundleEncoderDescriptor {
            color_formats: &[Some(FORMAT)], sample_count: key.samples,
            depth_stencil: key.depth_stencil.as_ref().map(|_| wgpu::RenderBundleDepthStencil {
                format: DEPTH_STENCIL, depth_read_only: false, stencil_read_only: false,
            }),
            ..Default::default()
        });
        encoder.set_pipeline(&pipeline.pipeline);
        encoder.set_bind_group(0, &group, &[]);
        for (index, (_, buffer)) in draw.vertices.iter().enumerate() {
            encoder.set_vertex_buffer(index as u32, buffer.slice(..));
        }
        encoder.set_index_buffer(draw.indices.slice(..), wgpu::IndexFormat::Uint16);
        encoder.draw_indexed(draw.range.clone(), 0, 0..1);
        let bundle = encoder.finish(&Default::default());
        if let Some(error) = futures::executor::block_on(validation.pop()) {
            eprintln!("WGPU Stage3D draw failed validation: {error}");
            return false;
        }
        let vertices: Vec<_> = draw.vertices.iter().map(|(_, buffer)| buffer.clone()).collect();
        let encoding = if direct {
            StageDrawEncoding::Direct {
                pipeline: pipeline.pipeline.clone(), group, vertices: vertices.clone(),
                indices: draw.indices.clone(), range: draw.range.clone(),
            }
        } else {
            StageDrawEncoding::Bundle(bundle)
        };
        pipeline.draw = Some(StageCachedDraw {
            vertex: vertex_values.to_vec(), fragment: fragment_values.to_vec(), textures: draw.textures.clone(),
            vertices, indices: draw.indices.clone(), range: draw.range.clone(), encoding: encoding.clone(),
        });
        if let Some(pipeline) = fresh { program.pipelines.push((key, pipeline)); }
        encoding
    };
    let command = StageCommand::Draw(StagePreparedDraw {
        attachments: target.attachments.clone(), encoding, scissor, stencil_reference: state.stencil_reference,
    });
    if let Some(batch) = batch {
        if existing.is_some() { batch.hits += 1; } else { batch.misses += 1; }
        batch.record(command);
    } else {
        let mut encoder = device.create_command_encoder(&Default::default());
        encode_stage_commands(&mut encoder, &[command]);
        native.queue.submit([encoder.finish()]);
    }
    true
}

fn stage_bind_group(
    device: &wgpu::Device, layout: &wgpu::BindGroupLayout, draw: &StageDraw, vertex: &UniformBlock, fragment: &UniformBlock,
    vertex_values: &[u8], fragment_values: &[u8], reflection: Option<&StageReflection>,
) -> wgpu::BindGroup {
    let uniform = |layout: &UniformBlock, values| {
        (layout.size != 0).then(|| device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: None, contents: &layout.encode(|name, component| {
                let Some(reflection) = reflection else { return register_value(values, name, component) };
                let Some(location) = reflection.constants.iter().position(|constant| constant == name) else { return 0.0 };
                if component >= 16 { return 0.0; }
                let start = (location * 16 + component) * 4;
                values.get(start..start + 4).map_or(0.0, |bytes| f32::from_le_bytes(bytes.try_into().unwrap()) as f64)
            }),
            usage: wgpu::BufferUsages::UNIFORM,
        }))
    };
    let vertex = uniform(vertex, vertex_values);
    let fragment = uniform(fragment, fragment_values);
    let samplers: Vec<_> = draw.textures.iter().map(|texture| device.create_sampler(&texture.sampler)).collect();
    let mut entries = Vec::new();
    for (binding, uniform) in [(0, vertex.as_ref()), (1, fragment.as_ref())] {
        if let Some(buffer) = uniform {
            entries.push(wgpu::BindGroupEntry { binding, resource: buffer.as_entire_binding() });
        }
    }
    for (index, (texture, sampler)) in draw.textures.iter().zip(&samplers).enumerate() {
        entries.push(wgpu::BindGroupEntry { binding: 2 + index as u32 * 2, resource: wgpu::BindingResource::TextureView(&texture.view) });
        entries.push(wgpu::BindGroupEntry { binding: 3 + index as u32 * 2, resource: wgpu::BindingResource::Sampler(sampler) });
    }
    device.create_bind_group(&wgpu::BindGroupDescriptor { label: None, layout, entries: &entries })
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw_submit(
    state: *const c_void, target: *const c_void, program: *mut c_void, draw: *const c_void,
    vertex: *const u8, vertex_length: i32, fragment: *const u8, fragment_length: i32, source: i32, destination: i32,
) -> bool {
    unsafe { openfl_desktop_stage3d_wgpu_batch_draw(state, std::ptr::null_mut(), target, program, draw,
        vertex, vertex_length, fragment, fragment_length, source, destination) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_batch_draw(
    state: *const c_void, batch: *mut c_void, target: *const c_void, program: *mut c_void, draw: *const c_void,
    vertex: *const u8, vertex_length: i32, fragment: *const u8, fragment_length: i32, source: i32, destination: i32,
) -> bool {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return false };
    let Some(target) = (unsafe { target.cast::<StageLayer>().as_ref() }) else { return false };
    let Some(program) = (unsafe { program.cast::<StageProgram>().as_mut() }) else { return false };
    let Some(draw) = (unsafe { draw.cast::<StageDraw>().as_ref() }) else { return false };
    let (Some(source), Some(destination)) = (stage_blend_factor(source), stage_blend_factor(destination)) else { return false };
    if vertex.is_null() || fragment.is_null() || vertex_length <= 0 || fragment_length <= 0 {
        return false;
    }
    let vertex_values = unsafe { std::slice::from_raw_parts(vertex, vertex_length as usize) };
    let fragment_values = unsafe { std::slice::from_raw_parts(fragment, fragment_length as usize) };
    let native = get_wgpu_render_state_native_device(state);
    let batch = unsafe { batch.cast::<StageBatch>().as_mut() };
    submit_stage_draw(&native, target, program, draw, vertex_values, fragment_values, source, destination, batch)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_draw_destroy(draw: *mut c_void) {
    if !draw.is_null() {
        drop(unsafe { Box::from_raw(draw.cast::<StageDraw>()) });
    }
}

struct LayerCompositor {
    format: wgpu::TextureFormat,
    pipeline: wgpu::RenderPipeline,
    layout: wgpu::BindGroupLayout,
    sampler: wgpu::Sampler,
    placement_group: Option<([f32; 4], wgpu::BindGroup)>,
}

const LAYER_SHADER: &str = r#"
struct Placement {
    origin: vec2f,
    extent: vec2f,
}

struct Vertex {
    @builtin(position) position: vec4f,
    @location(0) uv: vec2f,
}

@group(0) @binding(0) var<uniform> placement: Placement;
@group(0) @binding(1) var image: texture_2d<f32>;
@group(0) @binding(2) var image_sampler: sampler;

@vertex fn layer_vertex(@builtin(vertex_index) vertex: u32) -> Vertex {
    let uv = array(vec2f(0, 0), vec2f(0, 1), vec2f(1, 0), vec2f(1, 0), vec2f(0, 1), vec2f(1, 1))[vertex];
    return Vertex(vec4f(placement.origin + placement.extent * uv, 0, 1), uv);
}

@fragment fn layer_fragment(input: Vertex) -> @location(0) vec4f {
    return textureSample(image, image_sampler, input.uv);
}
"#;

impl LayerCompositor {
    fn new(device: &wgpu::Device, format: wgpu::TextureFormat) -> Self {
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: None,
            entries: &[
                wgpu::BindGroupLayoutEntry {
                    binding: 0, count: None, visibility: wgpu::ShaderStages::VERTEX,
                    ty: wgpu::BindingType::Buffer {
                        ty: wgpu::BufferBindingType::Uniform, has_dynamic_offset: false,
                        min_binding_size: wgpu::BufferSize::new(16),
                    },
                },
                wgpu::BindGroupLayoutEntry {
                    binding: 1, count: None, visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Texture {
                        sample_type: wgpu::TextureSampleType::Float { filterable: true },
                        view_dimension: wgpu::TextureViewDimension::D2, multisampled: false,
                    },
                },
                wgpu::BindGroupLayoutEntry {
                    binding: 2, count: None, visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
                },
            ],
        });
        let pipeline_layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: None, bind_group_layouts: &[Some(&layout)], immediate_size: 0,
        });
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor {
            label: None, source: wgpu::ShaderSource::Wgsl(LAYER_SHADER.into()),
        });
        let pipeline = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: None, layout: Some(&pipeline_layout),
            vertex: wgpu::VertexState {
                module: &module, entry_point: Some("layer_vertex"), buffers: &[], compilation_options: Default::default(),
            },
            fragment: Some(wgpu::FragmentState {
                module: &module, entry_point: Some("layer_fragment"), compilation_options: Default::default(),
                targets: &[Some(wgpu::ColorTargetState { format, blend: None, write_mask: wgpu::ColorWrites::ALL })],
            }),
            primitive: Default::default(),
            depth_stencil: Some(wgpu::DepthStencilState {
                format: wgpu::TextureFormat::Depth24PlusStencil8, depth_write_enabled: Some(false),
                depth_compare: Some(wgpu::CompareFunction::Always), stencil: Default::default(), bias: Default::default(),
            }),
            multisample: Default::default(), multiview_mask: None, cache: None,
        });
        let sampler = device.create_sampler(&wgpu::SamplerDescriptor {
            mag_filter: wgpu::FilterMode::Linear, min_filter: wgpu::FilterMode::Linear, ..Default::default()
        });
        Self { format, pipeline, layout, sampler, placement_group: None }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_color_limit(state: *const c_void) -> i32 {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return 0 };
    get_wgpu_render_state_native_device(state).device.limits().max_texture_dimension_2d as i32
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_layer_create(
    state: *const c_void, width: i32, height: i32,
) -> *mut c_void {
    unsafe { openfl_desktop_stage3d_wgpu_layer_create_configured(state, width, height, 0, false) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_layer_create_configured(
    state: *const c_void, width: i32, height: i32, anti_alias: i32, depth_stencil: bool,
) -> *mut c_void {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return std::ptr::null_mut() };
    let native = get_wgpu_render_state_native_device(state);
    let limit = native.device.limits().max_texture_dimension_2d;
    if width <= 0 || height <= 0 || width as u32 > limit || height as u32 > limit {
        return std::ptr::null_mut();
    }
    let size = extent(width as u32, height as u32);
    // WebGPU guarantees four samples for both attachment formats.
    let samples = if anti_alias > 1 { 4 } else { 1 };
    let texture = native.device.create_texture(&texture_desc(size,
        wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_SRC));
    let view = texture.create_view(&Default::default());
    let multisample = (samples > 1).then(|| stage_attachment(&native.device, size, FORMAT, samples));
    let depth_stencil = depth_stencil.then(|| stage_attachment(&native.device, size, DEPTH_STENCIL, samples));
    let attachments = StageAttachments { view, multisample, depth_stencil };
    Box::into_raw(Box::new(StageLayer { texture, attachments, side: 0, samples, compositor: None })).cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_layer_create_texture(
    state: *const c_void, texture: *mut c_void, side: i32, depth_stencil: bool,
) -> *mut c_void {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return std::ptr::null_mut() };
    let Some(texture) = (unsafe { texture.cast::<StageTexture>().as_mut() }) else { return std::ptr::null_mut() };
    let color = &texture.texture;
    if side < 0 || side as u32 >= color.depth_or_array_layers() || !color.usage().contains(wgpu::TextureUsages::RENDER_ATTACHMENT) {
        return std::ptr::null_mut();
    }
    let view = color.create_view(&wgpu::TextureViewDescriptor {
        dimension: Some(wgpu::TextureViewDimension::D2), base_array_layer: side as u32, array_layer_count: Some(1),
        mip_level_count: Some(1), usage: Some(wgpu::TextureUsages::RENDER_ATTACHMENT), ..Default::default()
    });
    let depth_stencil = depth_stencil.then(|| texture.depth_stencil.get_or_insert_with(|| {
        let native = get_wgpu_render_state_native_device(state);
        stage_attachment(&native.device, extent(color.width(), color.height()), DEPTH_STENCIL, 1)
    }).clone());
    let attachments = StageAttachments { view, multisample: None, depth_stencil };
    Box::into_raw(Box::new(StageLayer {
        texture: color.clone(), attachments, side: side as u32, samples: 1, compositor: None,
    })).cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_layer_destroy(layer: *mut c_void) {
    if !layer.is_null() {
        drop(unsafe { Box::from_raw(layer.cast::<StageLayer>()) });
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_layer_clear(
    state: *const c_void, layer: *const c_void, red: f64, green: f64, blue: f64, alpha: f64,
) -> bool {
    unsafe { openfl_desktop_stage3d_wgpu_layer_clear_masked(state, layer, red, green, blue, alpha, 1.0, 0, 1) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_layer_clear_masked(
    state: *const c_void, layer: *const c_void, red: f64, green: f64, blue: f64, alpha: f64,
    depth: f64, stencil: i32, mask: i32,
) -> bool {
    unsafe { openfl_desktop_stage3d_wgpu_batch_clear(state, std::ptr::null_mut(), layer, red, green, blue, alpha, depth, stencil, mask) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_batch_clear(
    state: *const c_void, batch: *mut c_void, layer: *const c_void, red: f64, green: f64, blue: f64, alpha: f64,
    depth: f64, stencil: i32, mask: i32,
) -> bool {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return false };
    let Some(layer) = (unsafe { layer.cast::<StageLayer>().as_ref() }) else { return false };
    let loads = StageLoads {
        color: clear_value(mask, 1, wgpu::Color { r: red, g: green, b: blue, a: alpha }),
        depth: clear_value(mask, 2, depth.clamp(0.0, 1.0) as f32),
        stencil: clear_value(mask, 4, stencil as u32 & 0xff),
    };
    let command = StageCommand::Clear(layer.attachments.clone(), loads);
    if let Some(batch) = unsafe { batch.cast::<StageBatch>().as_mut() } {
        batch.record(command);
    } else {
        let native = get_wgpu_render_state_native_device(state);
        let mut encoder = native.device.create_command_encoder(&Default::default());
        encode_stage_commands(&mut encoder, &[command]);
        native.queue.submit([encoder.finish()]);
    }
    true
}

fn clear_value<T>(mask: i32, attachment: i32, value: T) -> wgpu::LoadOp<T> {
    if mask & attachment != 0 { wgpu::LoadOp::Clear(value) } else { wgpu::LoadOp::Load }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_layer_read(
    state: *const c_void, layer: *const c_void, output: *mut u8, length: i32,
) -> bool {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return false };
    let Some(layer) = (unsafe { layer.cast::<StageLayer>().as_ref() }) else { return false };
    let source = wgpu::TexelCopyTextureInfo {
        origin: wgpu::Origin3d { z: layer.side, ..wgpu::Origin3d::ZERO }, ..layer.texture.as_image_copy()
    };
    read_layer(state, source, extent(layer.texture.width(), layer.texture.height()), output, length, None)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_layer_read_region(
    state: *const c_void, layer: *const c_void, x: i32, y: i32, width: i32, height: i32,
    output: *mut u8, length: i32,
) -> bool {
    unsafe { openfl_desktop_stage3d_wgpu_batch_read(state, std::ptr::null_mut(), layer, x, y, width, height, output, length) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_batch_read(
    state: *const c_void, batch: *mut c_void, layer: *const c_void, x: i32, y: i32, width: i32, height: i32,
    output: *mut u8, length: i32,
) -> bool {
    let Some(state) = (unsafe { state.cast::<WgpuRenderState>().as_ref() }) else { return false };
    let Some(layer) = (unsafe { layer.cast::<StageLayer>().as_ref() }) else { return false };
    if x < 0 || y < 0 || width <= 0 || height <= 0 {
        return false;
    }
    let (x, y, width, height) = (x as u32, y as u32, width as u32, height as u32);
    if x + width > layer.texture.width() || y + height > layer.texture.height() {
        return false;
    }
    let source = wgpu::TexelCopyTextureInfo {
        origin: wgpu::Origin3d { x, y, z: layer.side }, ..layer.texture.as_image_copy()
    };
    let batch = unsafe { batch.cast::<StageBatch>().as_mut() };
    read_layer(state, source, extent(width, height), output, length, batch)
}

fn read_layer(
    state: &WgpuRenderState, source: wgpu::TexelCopyTextureInfo<'_>, size: wgpu::Extent3d, output: *mut u8, length: i32,
    batch: Option<&mut StageBatch>,
) -> bool {
    if output.is_null() || length <= 0 {
        return false;
    }
    let native = get_wgpu_render_state_native_device(state);
    let encoder = native.device.create_command_encoder(&Default::default());
    let output = unsafe { std::slice::from_raw_parts_mut(output, length as usize) };
    read_texture(&native.device, &native.queue, encoder, source, size, output, batch).is_ok()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_stage3d_wgpu_layer_composite(
    handle: *mut crate::FfiWgpuRenderPassHandle, layer: *mut c_void,
    x: i32, y: i32, width: i32, height: i32,
) -> bool {
    use flight_sdk::render_wgpu::contract::{
        begin_wgpu_custom_draw, get_wgpu_custom_draw_pass, get_wgpu_custom_draw_pipeline_target,
        get_wgpu_render_pass_viewport,
    };

    let Some(layer) = (unsafe { layer.cast::<StageLayer>().as_mut() }) else { return false };
    if width <= 0 || height <= 0 {
        return true;
    }
    unsafe { with_wgpu_render_pass(handle, |pass| {
        let viewport = get_wgpu_render_pass_viewport(pass.state);
        if viewport.width <= 0.0 || viewport.height <= 0.0 {
            return false;
        }
        let Some(mut draw) = begin_wgpu_custom_draw(pass.state) else { return false };
        let (device, format, _) = get_wgpu_custom_draw_pipeline_target(&draw);
        if layer.compositor.as_ref().is_none_or(|pipeline| pipeline.format != format) {
            layer.compositor = Some(LayerCompositor::new(&device, format));
        }
        let compositor = layer.compositor.as_mut().unwrap();
        let placement = [
            2.0 * x as f32 / viewport.width - 1.0,
            1.0 - 2.0 * y as f32 / viewport.height,
            2.0 * width as f32 / viewport.width,
            -2.0 * height as f32 / viewport.height,
        ];
        if compositor.placement_group.as_ref().is_none_or(|(cached, _)| cached != &placement) {
            let bytes: Vec<_> = placement.into_iter().flat_map(f32::to_le_bytes).collect();
            let uniforms = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
                label: None, contents: &bytes, usage: wgpu::BufferUsages::UNIFORM,
            });
            let group = device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: None, layout: &compositor.layout,
                entries: &[
                    wgpu::BindGroupEntry { binding: 0, resource: uniforms.as_entire_binding() },
                    wgpu::BindGroupEntry { binding: 1, resource: wgpu::BindingResource::TextureView(&layer.attachments.view) },
                    wgpu::BindGroupEntry { binding: 2, resource: wgpu::BindingResource::Sampler(&compositor.sampler) },
                ],
            });
            compositor.placement_group = Some((placement, group));
        }
        let (_, group) = compositor.placement_group.as_ref().unwrap();
        let pass = get_wgpu_custom_draw_pass(&mut draw);
        pass.set_pipeline(&compositor.pipeline);
        pass.set_bind_group(0, group, &[]);
        pass.draw(0..6, 0..1);
        true
    }) }.unwrap_or(false)
}
