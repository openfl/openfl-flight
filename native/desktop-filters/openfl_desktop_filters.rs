use std::cell::RefCell;
use std::collections::{HashMap, HashSet};
use std::ffi::c_void;
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::rc::Rc;
use std::sync::{Arc, RwLock};

use crate::openfl_desktop_wgpu_filter::ShaderPipeline;
use crate::openfl_desktop_scene::{dispatch_cached_render_event, render_event_failed, with_render_event_bake};
use flight_sdk::adjustments::create_color_scale_bias_adjustment;
use flight_sdk::effects::{COMPOSITE_OPERATOR_DESTINATION_IN, COMPOSITE_OPERATOR_DESTINATION_OUT, EffectRef, EffectValue,
    create_bevel_effect, create_blend_effect, create_composite_effect, create_convolution_effect,
    create_drop_shadow_effect, create_inner_glow_effect, create_inner_shadow_effect,
    create_outer_glow_effect};
use flight_sdk::effects_gl::contract::{GlEffectContext, GlGaussianBlurOptions,
    apply_blend_effect_to_gl, apply_color_matrix_pass_to_gl, apply_composite_effect_to_gl, apply_gaussian_blur_to_gl, get_gl_effect_program, get_gl_effect_runner,
    get_gl_effect_uniform_location,
    register_gl_bevel_effect, register_gl_convolution_effect, register_gl_drop_shadow_effect,
    register_gl_inner_glow_effect, register_gl_inner_shadow_effect, register_gl_outer_glow_effect,
    register_gl_blend_effect_backdrop, unregister_gl_blend_effect_backdrop};
use flight_sdk::effects_wgpu::contract::{WgpuGaussianBlurOptions, apply_color_matrix_pass_to_wgpu, apply_gaussian_blur_to_wgpu};
use flight_sdk::effects_wgpu::contract::{WgpuEffectBlendMode, WgpuDualSourceEffectPipeline, WgpuEffectPipeline,
    apply_blend_effect_to_wgpu, apply_composite_effect_to_wgpu, register_wgpu_blend_effect_backdrop, unregister_wgpu_blend_effect_backdrop,
    clear_wgpu_effect_target, create_wgpu_dual_source_effect_pipeline, create_wgpu_effect_pipeline, draw_wgpu_dual_source_effect_pass,
    get_wgpu_effect_pass_state,
    get_wgpu_effect_runner, register_wgpu_bevel_effect, register_wgpu_convolution_effect_large_kernel,
    register_wgpu_drop_shadow_effect, register_wgpu_inner_glow_effect,
    register_wgpu_inner_shadow_effect, register_wgpu_outer_glow_effect};
use flight_sdk::materials::contract::{ColorScaleBias, create_color_scale_bias};
use flight_sdk::node::contract::AdjustmentRef;
use flight_sdk::render::contract::{RenderTargetDepth, create_render_proxy_2d, dispose_render_proxy,
    get_or_create_render_proxy_2d, get_render_proxy_cache, register_render_cache_node_renderer,
    update_render_proxy_renderer};
use flight_sdk::render_gl::*;
use flight_sdk::render_wgpu::*;
use flight_sdk::render_wgpu::contract::{get_wgpu_active_render_pass, get_wgpu_active_render_pass_handle};
use flight_sdk::scene2d_gl::contract::*;
use flight_sdk::scene2d_wgpu::contract::*;
use flight_sdk::texture::TextureColorSpace;
use flight_sdk::{
    Bitmap, Matrix, Node2DRef, NodeRef, NodeRenderer, Rectangle, Ref, RenderCache, RenderProxies2D, RenderProxy2D, RenderState,
    RenderTargetClear, RenderTargetDescriptor, compute_node_root_local_bounds_rectangle,
    create_matrix, create_rectangle, create_render_cache, get_entity_id, get_node_children,
    get_node_color_adjustments, get_node_local_matrix, get_node_parent, get_node_world_matrix, inverse_matrix,
    matrix_transform_rectangle, merge_rectangle, multiply_matrix, prepare_scene_2d_render,
    set_node_color_adjustments, set_render_proxy_adapter, use_render_cache,
};
use glow::HasContext;
use serde_json::Value;

enum FilterPass {
    Blur { x: f32, y: f32 },
    ColorMatrix(Vec<f32>),
    Displacement(Displacement),
    Shader(ShaderPass),
    Effect(EffectRef),
}

struct FilterStep {
    pass: FilterPass,
    preserve_input: Option<bool>,
}

struct Request {
    node: NodeRef,
    appearance: Node2DRef,
    passes: Vec<FilterStep>,
    padding: [f64; 4],
    matrix: Option<Matrix>,
    group: Option<BlendGroup>,
    cache_operation: Option<String>,
    render_signature: Option<Vec<u8>>,
    cache_signature: Option<Vec<u8>>,
    first_composite: Option<(&'static str, Vec<u8>)>,
    filter_target_swapped: bool,
    alpha_mask: Option<AlphaMask>,
}

/// A cached mask over a cached object: Flash keeps the object's pixels by the mask's alpha.
struct AlphaMask {
    node: NodeRef,
    appearance: Node2DRef,
    detached: bool,
    cache: Option<Ref<RenderCache>>,
}

struct BlendGroup {
    alpha: f32,
    width: f64,
    height: f64,
    operation: Option<String>,
    color: ColorScaleBias,
}

#[derive(Clone)]
enum GroupDraw<T> {
    Discard,
    Cached(String),
    FirstComposite(&'static str),
    Raster { target: T, operation: Option<String> },
}

struct WgpuBackdropResources {
    pool: WgpuRenderTargetPool,
    invert: Option<WgpuDualSourceEffectPipeline>,
}

struct Entry {
    node: NodeRef,
    cache: Ref<RenderCache>,
    bounds: Rectangle,
    rendered: Rc<RefCell<Option<GlBakeSignature>>>,
    retained: Option<RetainedCacheSignature>,
    composite_signature: Option<GlBakeSignature>,
    swapped_filter_size: Option<(f64, f64)>,
}

#[derive(Default)]
struct Filters {
    pending: Vec<Request>,
    bitmaps: Vec<Option<Ref<Bitmap>>>,
    effects: Vec<Option<EffectRef>>,
    pending_mask: Option<(NodeRef, Node2DRef, bool)>,
    entries: HashMap<u64, Entry>,
    gl_scratch: [Option<GlTextureRenderTarget>; 4],
    gl_deferred: HashMap<u64, GlDeferredBake>,
    wgpu_scratch: [Option<Ref<WgpuTextureRenderTarget>>; 4],
    gl_pool: Option<GlTextureRenderTargetPool>,
    wgpu_pool: Option<WgpuRenderTargetPool>,
    wgpu_displacement: Option<WgpuDualSourceEffectPipeline>,
    wgpu_shaders: HashMap<(String, String, wgpu::TextureFormat), ShaderPipeline>,
    wgpu_shader_flip: Option<WgpuEffectPipeline>,
    wgpu_alpha_mask: Option<WgpuDualSourceEffectPipeline>,
}

struct CacheGeometry {
    width: f64,
    height: f64,
    transform: Matrix,
    placement: Matrix,
    bounds: Rectangle,
}

#[derive(PartialEq)]
struct GlBakeSignature {
    options: Vec<u8>,
    width: f64,
    height: f64,
}

#[derive(PartialEq)]
struct RetainedCacheSignature {
    options: Vec<u8>,
    transform: [f64; 4],
}

struct GlDeferredBake {
    request: Request,
    geometry: CacheGeometry,
    target: Rc<RefCell<GlTextureRenderTarget>>,
    cache: Ref<RenderCache>,
    rendered: Rc<RefCell<Option<GlBakeSignature>>>,
    signature: GlBakeSignature,
}

#[derive(Default)]
struct GlDeferredFrame {
    pending: HashMap<u64, GlDeferredBake>,
    error: Option<String>,
}

thread_local! {
    static DEFERRED_GL_FRAME: RefCell<GlDeferredFrame> = RefCell::new(GlDeferredFrame::default());
    static GL_GROUP_TARGETS: RefCell<HashMap<u64, GroupDraw<GlTextureRenderTarget>>> = RefCell::new(HashMap::new());
    static WGPU_GROUP_TARGETS: RefCell<HashMap<u64, GroupDraw<Ref<WgpuTextureRenderTarget>>>> = RefCell::new(HashMap::new());
    static GL_BACKDROP_POOLS: RefCell<HashMap<u64, GlTextureRenderTargetPool>> = RefCell::new(HashMap::new());
    static WGPU_BACKDROPS: RefCell<HashMap<u64, WgpuBackdropResources>> = RefCell::new(HashMap::new());
}

struct Displacement {
    bitmap: Ref<Bitmap>,
    point: [f64; 2],
    components: [i32; 2],
    scales: [f32; 2],
    mode: i32,
    color: [f32; 4],
}

impl Displacement {
    fn parse(value: &Value, bitmaps: &[Option<Ref<Bitmap>>]) -> Option<Self> {
        let bitmap = bitmaps.get(value["bitmap"].as_u64()? as usize)?.as_ref()?.clone();
        let channel = |key: &str| match value[key].as_i64() {
            Some(1) => 0,
            Some(2) => 1,
            Some(4) => 2,
            Some(8) => 3,
            _ => -1,
        };
        let mode = match value["mode"].as_str() {
            Some("clamp") => 0,
            Some("color") => 1,
            Some("ignore") => 2,
            _ => 3,
        };
        let alpha = number(&value["alpha"]).clamp(0.0, 1.0) as f32;
        let rgb = value["color"].as_i64().unwrap_or_default();
        let color = |shift| ((rgb >> shift) & 255i64) as f32 * alpha / 255.0;
        Some(Self {
            bitmap,
            point: [number(&value["x"]), number(&value["y"])],
            components: [channel("componentX"), channel("componentY")],
            scales: [number(&value["scaleX"]) as f32, number(&value["scaleY"]) as f32],
            mode,
            color: [color(16), color(8), color(0), alpha],
        })
    }

    fn transforms(&self, geometry: &CacheGeometry) -> ([f32; 4], [f32; 2], [f32; 4]) {
        let map = &geometry.placement;
        let mut raster = identity();
        inverse_matrix(&mut raster, map);
        let coefficients = |m: &Matrix| [m.a as f32, m.c as f32, m.b as f32, m.d as f32];
        let offset = [(map.tx - self.point[0]) as f32, (map.ty - self.point[1]) as f32];
        (coefficients(map), offset, coefficients(&raster))
    }

    fn draw_gl(&self, state: &mut GlRenderState, source: &GlTextureRenderTarget, dest: &GlTextureRenderTarget,
        geometry: &CacheGeometry,
    ) -> Result<(), String> {
        // Map channels are byte data. The upload must preserve their encoded values.
        let bitmap = self.bitmap.read().unwrap();
        let map = bind_gl_bitmap_texture(state, &bitmap, None, Some(false), false, TextureColorSpace::Linear)?;
        let program = get_gl_effect_program(state, "openfl.displacement", DISPLACEMENT_GLSL)?;
        let uniform = |name| get_gl_effect_uniform_location(state, &program, name);
        let components = uniform("u_components");
        let scales = uniform("u_scales");
        let map_matrix = uniform("u_mapMatrix");
        let map_offset = uniform("u_mapOffset");
        let displacement_matrix = uniform("u_displacementMatrix");
        let mode = uniform("u_mode");
        let color = uniform("u_color");
        let (raster_to_map, offset, object_to_raster) = self.transforms(geometry);
        draw_gl_fullscreen_pass(state, &program, &[source.texture, map], Some(dest), |gl, _| unsafe {
            gl.uniform_2_i32(components.as_ref(), self.components[0], self.components[1]);
            gl.uniform_2_f32_slice(scales.as_ref(), &self.scales);
            gl.uniform_4_f32_slice(map_matrix.as_ref(), &raster_to_map);
            gl.uniform_2_f32_slice(map_offset.as_ref(), &offset);
            gl.uniform_4_f32_slice(displacement_matrix.as_ref(), &object_to_raster);
            gl.uniform_1_i32(mode.as_ref(), self.mode);
            gl.uniform_4_f32_slice(color.as_ref(), &self.color);
        })
    }

    fn draw_wgpu(&self, state: &mut WgpuRenderState, source: &WgpuTextureRenderTarget, dest: &WgpuTextureRenderTarget,
        geometry: &CacheGeometry, pipeline: &mut Option<WgpuDualSourceEffectPipeline>,
    ) {
        let map = bind_wgpu_bitmap_texture(state, &self.bitmap.read().unwrap(), Some(false), Some(false), Some(TextureColorSpace::Linear));
        let pipeline = pipeline.get_or_insert_with(|| create_wgpu_dual_source_effect_pipeline(
            state, DISPLACEMENT_WGSL, Some(WgpuEffectBlendMode::Replace),
        ));
        let device = get_wgpu_render_state_native_device(state);
        let resources = get_wgpu_effect_pass_state(state);
        let bind = |view| device.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None,
            layout: &resources.texture_bind_group_layout,
            entries: &[
                wgpu::BindGroupEntry { binding: 0, resource: wgpu::BindingResource::TextureView(view) },
                wgpu::BindGroupEntry { binding: 1, resource: wgpu::BindingResource::Sampler(&resources.sampler) },
            ],
        });
        let source_group = bind(&source.view);
        let map_group = bind(&map.read().unwrap().view);
        let (raster_to_map, offset, object_to_raster) = self.transforms(geometry);
        let slot = (resources.acquire_slot)(state);
        (resources.write_slot)(state, slot, &mut |floats, ints| {
            floats[0..4].copy_from_slice(&raster_to_map);
            floats[4..8].copy_from_slice(&object_to_raster);
            floats[8..12].copy_from_slice(&self.color);
            floats[12..14].copy_from_slice(&offset);
            floats[14..16].copy_from_slice(&self.scales);
            ints[16..18].copy_from_slice(&self.components);
            ints[18] = self.mode;
        });
        let mut pass = (resources.begin_pass)(state, Some(dest), wgpu::LoadOp::Load);
        pass.set_pipeline(&pipeline.pipeline);
        pass.set_bind_group(0, &resources.uniform_bind_group, &[slot]);
        pass.set_bind_group(1, &source_group, &[]);
        pass.set_bind_group(2, &map_group, &[]);
        pass.draw(0..6, 0..1);
    }
}

// Bitmap rows are top-down. Both desktop render caches store their bottom row first.
const DISPLACEMENT_GLSL: &str = r#"#version 300 es
precision highp float;
precision highp int;
in vec2 v_texCoord;
uniform sampler2D u_texture0;
uniform sampler2D u_texture1;
uniform ivec2 u_components;
uniform vec2 u_scales;
uniform vec4 u_mapMatrix;
uniform vec2 u_mapOffset;
uniform vec4 u_displacementMatrix;
uniform int u_mode;
uniform vec4 u_color;
out vec4 result;
vec2 transform(vec4 matrix, vec2 point) { return vec2(dot(matrix.xy, point), dot(matrix.zw, point)); }
vec4 source(ivec2 top, ivec2 size) { return texelFetch(u_texture0, ivec2(top.x, size.y - 1 - top.y), 0); }
void main() {
    ivec2 size = textureSize(u_texture0, 0);
    vec2 point = vec2(v_texCoord.x, 1.0 - v_texCoord.y) * vec2(size);
    ivec2 mapPixel = ivec2(floor(transform(u_mapMatrix, point) + u_mapOffset));
    vec2 channels = vec2(128.0);
    if (all(greaterThanEqual(mapPixel, ivec2(0))) && all(lessThan(mapPixel, textureSize(u_texture1, 0)))) {
        vec4 sampleColor = texelFetch(u_texture1, mapPixel, 0);
        vec3 rgb = sampleColor.a > 0.0 ? clamp(sampleColor.rgb / sampleColor.a, 0.0, 1.0) : vec3(0.0);
        vec4 rgba = round(vec4(rgb, sampleColor.a) * 255.0);
        if (u_components.x >= 0) channels.x = rgba[u_components.x];
        if (u_components.y >= 0) channels.y = rgba[u_components.y];
    }
    vec2 delta = transform(u_displacementMatrix, (channels - 128.0) * u_scales / 256.0);
    ivec2 displaced = ivec2(floor(point + delta));
    if (all(greaterThanEqual(displaced, ivec2(0))) && all(lessThan(displaced, size))) result = source(displaced, size);
    else if (u_mode == 0) result = source(clamp(displaced, ivec2(0), size - 1), size);
    else if (u_mode == 1) result = u_color;
    else if (u_mode == 2) result = source(ivec2(point), size);
    else result = source(ivec2(mod(vec2(displaced), vec2(size))), size);
}"#;

const DISPLACEMENT_WGSL: &str = r#"
struct Uniforms {
    mapMatrix: vec4f,
    displacementMatrix: vec4f,
    color: vec4f,
    mapOffset: vec2f,
    scales: vec2f,
    components: vec2i,
    mode: i32,
}
@group(0) @binding(0) var<uniform> uni: Uniforms;
@group(1) @binding(0) var sourceTexture: texture_2d<f32>;
@group(2) @binding(0) var mapTexture: texture_2d<f32>;
fn transform(matrix: vec4f, point: vec2f) -> vec2f {
    return vec2f(dot(matrix.xy, point), dot(matrix.zw, point));
}
fn source(top: vec2i, size: vec2i) -> vec4f {
    return textureLoad(sourceTexture, vec2i(top.x, size.y - 1 - top.y), 0);
}
@fragment
fn fs_main(@location(0) uv: vec2f) -> @location(0) vec4f {
    let size = vec2i(textureDimensions(sourceTexture));
    let point = vec2f(uv.x, 1.0 - uv.y) * vec2f(size);
    let mapPixel = vec2i(floor(transform(uni.mapMatrix, point) + uni.mapOffset));
    var channels = vec2f(128.0);
    if all(mapPixel >= vec2i(0)) && all(mapPixel < vec2i(textureDimensions(mapTexture))) {
        let sampleColor = textureLoad(mapTexture, mapPixel, 0);
        var rgb = vec3f(0.0);
        if sampleColor.a > 0.0 { rgb = clamp(sampleColor.rgb / sampleColor.a, vec3f(0.0), vec3f(1.0)); }
        let rgba = round(vec4f(rgb, sampleColor.a) * 255.0);
        if uni.components.x >= 0 { channels.x = rgba[uni.components.x]; }
        if uni.components.y >= 0 { channels.y = rgba[uni.components.y]; }
    }
    let delta = transform(uni.displacementMatrix, (channels - 128.0) * uni.scales / 256.0);
    let displaced = vec2i(floor(point + delta));
    if all(displaced >= vec2i(0)) && all(displaced < size) { return source(displaced, size); }
    if uni.mode == 0 { return source(clamp(displaced, vec2i(0), size - 1), size); }
    if uni.mode == 1 { return uni.color; }
    if uni.mode == 2 { return source(vec2i(point), size); }
    return source((displaced % size + size) % size, size);
}"#;

struct ShaderPass {
    key: String,
    fragment: String,
    samplers: Vec<ShaderSampler>,
    texture_bindings: Vec<String>,
    uniforms: Value,
    blend: String,
}

struct ShaderSampler {
    name: String,
    source: bool,
    original: bool,
    bitmap: Option<Ref<Bitmap>>,
    nearest: bool,
    repeat_x: bool,
    repeat_y: bool,
}

impl ShaderPass {
    fn parse(value: &Value, bitmaps: &[Option<Ref<Bitmap>>]) -> Option<Self> {
        let key = value["key"].as_str()?.to_owned();
        let fragment = value["fragment"].as_str()?.to_owned();
        let samplers = value["samplers"].as_array()?.iter().filter_map(|sampler| {
            let bitmap = sampler["bitmap"].as_u64().and_then(|index| bitmaps.get(index as usize)).cloned().flatten();
            Some(ShaderSampler {
                name: sampler["name"].as_str()?.to_owned(),
                source: sampler["source"].as_bool().unwrap_or(false),
                original: sampler["original"].as_bool().unwrap_or(false),
                bitmap,
                nearest: sampler["nearest"].as_bool().unwrap_or(false),
                repeat_x: sampler["repeatX"].as_bool().unwrap_or(false),
                repeat_y: sampler["repeatY"].as_bool().unwrap_or(false),
            })
        }).collect();
        let texture_bindings = value["textureBindings"].as_array().map(|bindings| {
            bindings.iter().filter_map(|binding| binding.as_str().map(str::to_owned)).collect()
        }).unwrap_or_default();
        Some(Self { key, fragment, samplers, texture_bindings, uniforms: value["uniforms"].clone(),
            blend: value["blend"].as_str().unwrap_or("normal").to_owned(),
        })
    }

    fn draw(&self, context: &mut GlEffectContext<'_>, original: Option<&GlTextureRenderTarget>) -> Result<(), String> {
        let mut targets = Vec::new();
        let result = self.draw_with_inputs(context, original, &mut targets);
        for target in targets {
            configure_shader_sampler(context.state, target.texture, false, false, false);
            release_gl_texture_render_target(context.pool, target);
        }
        result
    }

    fn draw_with_inputs(&self, context: &mut GlEffectContext<'_>, original: Option<&GlTextureRenderTarget>,
        targets: &mut Vec<GlTextureRenderTarget>,
    ) -> Result<(), String> {
        let program = get_gl_effect_program(context.state, &self.key, &self.fragment)?;
        let mut textures = vec![context.source.texture];
        let mut bindings = Vec::new();
        for sampler in &self.samplers {
            let Some(location) = get_gl_effect_uniform_location(context.state, &program, &sampler.name) else { continue };
            if sampler.source {
                bindings.push((location, 0));
                continue;
            }
            if let Some(original) = original.filter(|_| sampler.original) {
                bindings.push((location, textures.len() as i32));
                textures.push(original.texture);
                continue;
            }
            let bitmap = sampler.bitmap.as_ref().map(|bitmap| bitmap.read().unwrap());
            let (width, height) = bitmap.as_ref().map_or((1.0, 1.0), |bitmap| (bitmap.width as f64, bitmap.height as f64));
            let target = acquire_gl_texture_render_target(context.state, context.pool, &RenderTargetDescriptor {
                width, height, format: None, color_attachments: None, color_formats: None,
                sample_count: None, depth: None, color_space: Some(context.source.axes.color_space),
            }, None)?.ok_or_else(|| "Could not allocate a ShaderFilter input".to_owned())?;
            targets.push(target);
            let target = targets.last().unwrap();
            clear_gl_render_target(target, &clear());
            if let Some(bitmap) = bitmap {
                let input = bind_gl_bitmap_texture(context.state, &bitmap, None, Some(false), true, TextureColorSpace::Linear)?;
                let reflect = get_gl_effect_program(context.state, "openfl.shader.reflectRows", SHADER_REFLECT_ROWS)?;
                draw_gl_fullscreen_pass(context.state, &reflect, &[input], Some(target), |_gl, _| {})?;
            }
            configure_shader_sampler(context.state, target.texture, sampler.nearest, sampler.repeat_x, sampler.repeat_y);
            bindings.push((location, textures.len() as i32));
            textures.push(target.texture);
        }
        let texture_size = get_gl_effect_uniform_location(context.state, &program, "openfl_TextureSize");
        draw_gl_fullscreen_pass(context.state, &program, &textures, Some(context.dest), |gl, binding| unsafe {
            match self.blend.as_str() {
                "add" => gl.blend_func(glow::ONE, glow::ONE),
                "multiply" => gl.blend_func(glow::DST_COLOR, glow::ONE_MINUS_SRC_ALPHA),
                "screen" => gl.blend_func(glow::ONE, glow::ONE_MINUS_SRC_COLOR),
                "subtract" | "darken" | "lighten" => {
                    gl.blend_func(glow::ONE, glow::ONE);
                    gl.blend_equation(match self.blend.as_str() {
                        "subtract" => glow::FUNC_REVERSE_SUBTRACT,
                        "darken" => glow::MIN,
                        _ => glow::MAX,
                    });
                }
                _ => {}
            }
            for (location, unit) in &bindings {
                gl.uniform_1_i32(Some(location), *unit);
            }
            gl.uniform_2_f32(texture_size.as_ref(), context.source.axes.width as f32, context.source.axes.height as f32);
            for index in 0..gl.get_active_uniforms(binding.program) {
                let Some(active) = gl.get_active_uniform(binding.program, index) else { continue };
                let name = active.name.strip_suffix("[0]").unwrap_or(&active.name);
                if name == "openfl_TextureSize" { continue }
                let value = &self.uniforms[name];
                let values: Vec<_> = if let Some(items) = value.as_array() {
                    items.iter().map(number).map(|item| item as f32).collect()
                } else if let Some(value) = value.as_f64() { vec![value as f32] } else { continue };
                let Some(location) = gl.get_uniform_location(binding.program, &active.name) else { continue };
                upload_shader_uniform(gl, &location, active.utype, &values);
            }
        })
    }

    fn draw_wgpu(
        &self,
        state: &mut WgpuRenderState,
        source: &WgpuTextureRenderTarget,
        destination: &WgpuTextureRenderTarget,
        original: Option<&WgpuTextureRenderTarget>,
        pipelines: &mut HashMap<(String, String, wgpu::TextureFormat), ShaderPipeline>,
        flip: &mut Option<WgpuEffectPipeline>,
    ) -> Result<(), String> {
        let key = (self.key.clone(), self.blend.clone(), destination.format);
        let pipeline = match pipelines.entry(key) {
            std::collections::hash_map::Entry::Occupied(entry) => entry.into_mut(),
            std::collections::hash_map::Entry::Vacant(entry) => entry.insert(ShaderPipeline::compile(
                state, &self.fragment, self.texture_bindings.len(), destination.format, &self.blend,
            )?),
        };
        let device = get_wgpu_render_state_native_device(state).device;
        let address = |repeat| if repeat { wgpu::AddressMode::Repeat } else { wgpu::AddressMode::ClampToEdge };
        let mut bindings = Vec::with_capacity(self.texture_bindings.len());
        for name in &self.texture_bindings {
            let sampler = self.samplers.iter().find(|sampler| sampler.name == *name);
            let view = if sampler.is_some_and(|sampler| sampler.source) {
                source.view.clone()
            } else if let Some(original) = original.filter(|_| sampler.is_some_and(|sampler| sampler.original)) {
                original.view.clone()
            } else {
                let bitmap = sampler.and_then(|sampler| sampler.bitmap.as_ref());
                shader_wgpu_input(state, source, bitmap, flip)
            };
            let filter = if sampler.is_some_and(|sampler| sampler.nearest) { wgpu::FilterMode::Nearest } else { wgpu::FilterMode::Linear };
            let sampler = device.create_sampler(&wgpu::SamplerDescriptor {
                address_mode_u: address(sampler.is_some_and(|sampler| sampler.repeat_x)),
                address_mode_v: address(sampler.is_some_and(|sampler| sampler.repeat_y)),
                min_filter: filter, mag_filter: filter,
                ..Default::default()
            });
            bindings.push((view, sampler));
        }
        pipeline.draw(state, source, destination, &bindings, &self.uniforms);
        Ok(())
    }
}

fn shader_wgpu_input(
    state: &mut WgpuRenderState,
    source: &WgpuTextureRenderTarget,
    bitmap: Option<&Ref<Bitmap>>,
    flip: &mut Option<WgpuEffectPipeline>,
) -> wgpu::TextureView {
    let bitmap = bitmap.map(|bitmap| bitmap.read().unwrap());
    let (width, height) = bitmap.as_ref().map_or((1.0, 1.0), |bitmap| (f64::from(bitmap.width), f64::from(bitmap.height)));
    let target = create_wgpu_texture_render_target(state, width, height, Some(source.format), Some(source.color_space), Some(1));
    if let Some(bitmap) = bitmap {
        let input = bind_wgpu_bitmap_texture(state, &bitmap, Some(false), Some(true), Some(TextureColorSpace::Linear));
        // Bitmap uploads are top-down, while filter source textures store the bottom row first.
        let flip = flip.get_or_insert_with(|| create_wgpu_effect_pipeline(
            state, SHADER_REFLECT_ROWS_WGSL, Some(WgpuEffectBlendMode::Replace),
        ));
        let resources = get_wgpu_effect_pass_state(state);
        let device = get_wgpu_render_state_native_device(state);
        let group = device.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None,
            layout: &resources.texture_bind_group_layout,
            entries: &[
                wgpu::BindGroupEntry { binding: 0, resource: wgpu::BindingResource::TextureView(&input.read().unwrap().view) },
                wgpu::BindGroupEntry { binding: 1, resource: wgpu::BindingResource::Sampler(&resources.sampler) },
            ],
        });
        let mut pass = (resources.begin_pass)(state, Some(&target), wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT));
        pass.set_pipeline(&flip.pipeline);
        pass.set_bind_group(0, &resources.uniform_bind_group, &[0]);
        pass.set_bind_group(1, &group, &[]);
        pass.draw(0..6, 0..1);
    }
    target.view
}

const SHADER_REFLECT_ROWS_WGSL: &str = r#"
@group(1) @binding(0) var bitmap: texture_2d<f32>;
@fragment
fn fs_main(@builtin(position) position: vec4f) -> @location(0) vec4f {
    let size = vec2i(textureDimensions(bitmap));
    let sample = vec2i(position.xy);
    return textureLoad(bitmap, vec2i(sample.x, size.y - 1 - sample.y), 0);
}"#;

fn upload_shader_uniform(gl: &glow::Context, location: &glow::NativeUniformLocation, kind: u32, values: &[f32]) {
    let location = Some(location);
    unsafe {
        match kind {
            glow::FLOAT => gl.uniform_1_f32_slice(location, values),
            glow::FLOAT_VEC2 => gl.uniform_2_f32_slice(location, values),
            glow::FLOAT_VEC3 => gl.uniform_3_f32_slice(location, values),
            glow::FLOAT_VEC4 => gl.uniform_4_f32_slice(location, values),
            glow::FLOAT_MAT2 => gl.uniform_matrix_2_f32_slice(location, false, values),
            glow::FLOAT_MAT3 => gl.uniform_matrix_3_f32_slice(location, false, values),
            glow::FLOAT_MAT4 => gl.uniform_matrix_4_f32_slice(location, false, values),
            glow::FLOAT_MAT2x3 => gl.uniform_matrix_2x3_f32_slice(location, false, values),
            glow::FLOAT_MAT2x4 => gl.uniform_matrix_2x4_f32_slice(location, false, values),
            glow::FLOAT_MAT3x2 => gl.uniform_matrix_3x2_f32_slice(location, false, values),
            glow::FLOAT_MAT3x4 => gl.uniform_matrix_3x4_f32_slice(location, false, values),
            glow::FLOAT_MAT4x2 => gl.uniform_matrix_4x2_f32_slice(location, false, values),
            glow::FLOAT_MAT4x3 => gl.uniform_matrix_4x3_f32_slice(location, false, values),
            glow::INT | glow::BOOL | glow::INT_VEC2 | glow::BOOL_VEC2 | glow::INT_VEC3 | glow::BOOL_VEC3 | glow::INT_VEC4 | glow::BOOL_VEC4 => {
                let values: Vec<_> = values.iter().map(|value| *value as i32).collect();
                match kind {
                    glow::INT | glow::BOOL => gl.uniform_1_i32_slice(location, &values),
                    glow::INT_VEC2 | glow::BOOL_VEC2 => gl.uniform_2_i32_slice(location, &values),
                    glow::INT_VEC3 | glow::BOOL_VEC3 => gl.uniform_3_i32_slice(location, &values),
                    _ => gl.uniform_4_i32_slice(location, &values),
                }
            }
            _ => {}
        }
    }
}

fn configure_shader_sampler(state: &GlRenderState, texture: glow::NativeTexture, nearest: bool, repeat_x: bool, repeat_y: bool) {
    let wrap = |repeat| if repeat { glow::REPEAT as i32 } else { glow::CLAMP_TO_EDGE as i32 };
    let filter = if nearest { glow::NEAREST } else { glow::LINEAR } as i32;
    let gl = &state.gl;
    unsafe {
        gl.active_texture(glow::TEXTURE0);
        gl.bind_texture(glow::TEXTURE_2D, Some(texture));
        gl.tex_parameter_i32(glow::TEXTURE_2D, glow::TEXTURE_MIN_FILTER, filter);
        gl.tex_parameter_i32(glow::TEXTURE_2D, glow::TEXTURE_MAG_FILTER, filter);
        gl.tex_parameter_i32(glow::TEXTURE_2D, glow::TEXTURE_WRAP_S, wrap(repeat_x));
        gl.tex_parameter_i32(glow::TEXTURE_2D, glow::TEXTURE_WRAP_T, wrap(repeat_y));
        gl.bind_texture(glow::TEXTURE_2D, None);
    }
}

const SHADER_REFLECT_ROWS: &str = r#"#version 300 es
precision highp float;
precision highp int;
in vec2 v_texCoord;
uniform sampler2D u_texture0;
out vec4 result;
void main() {
    ivec2 size = textureSize(u_texture0, 0);
    ivec2 pixel = ivec2(v_texCoord * vec2(size));
    result = texelFetch(u_texture0, ivec2(pixel.x, size.y - 1 - pixel.y), 0);
}"#;

// Flight composites the cached result with the object's opacity, color transform and blend mode.
struct BakeAppearance<'a> {
    request: &'a Request,
    alpha: f32,
    blend_mode: Option<String>,
    color: Option<Ref<Vec<AdjustmentRef>>>,
}

impl<'a> BakeAppearance<'a> {
    fn new(request: &'a Request) -> Self {
        let mut appearance = request.appearance.write().unwrap();
        let fields = appearance.node2d_fields_mut();
        let alpha = std::mem::replace(&mut fields.alpha, request.group.as_ref().map_or(1.0, |group| group.alpha));
        let blend_mode = fields.blend_mode.take();
        drop(appearance);
        let color = get_node_color_adjustments(&*request.node.read().unwrap());
        let group_adjustment = request.group.as_ref().and_then(|group| {
            let color = &group.color;
            let identity = color.red_scale == 1.0 && color.green_scale == 1.0 && color.blue_scale == 1.0
                && color.red_bias == 0.0 && color.green_bias == 0.0 && color.blue_bias == 0.0 && color.alpha_bias == 0.0;
            if identity { return None }
            let adjustment: AdjustmentRef = Arc::new(RwLock::new(create_color_scale_bias_adjustment(color)));
            Some(Arc::new(RwLock::new(vec![adjustment])))
        });
        set_node_color_adjustments(&request.node, group_adjustment);
        Self { request, alpha, blend_mode, color }
    }
}

impl Drop for BakeAppearance<'_> {
    fn drop(&mut self) {
        let mut appearance = self.request.appearance.write().unwrap();
        let fields = appearance.node2d_fields_mut();
        fields.alpha = self.alpha;
        fields.blend_mode = self.blend_mode.take();
        drop(appearance);
        set_node_color_adjustments(&self.request.node, self.color.take());
    }
}

fn number(value: &Value) -> f64 {
    value.as_f64().unwrap_or_default()
}

fn parse_pass(value: &Value, bitmaps: &[Option<Ref<Bitmap>>], effects: &[Option<EffectRef>]) -> Option<FilterPass> {
    match value["kind"].as_str()? {
        // A Flight effect built by the caller, such as a CustomShaderEffect; `effect` indexes the effects added for this request.
        "effect" => value["effect"].as_u64().and_then(|index| effects.get(index as usize)).cloned().flatten().map(FilterPass::Effect),
        "blur" => Some(FilterPass::Blur { x: number(&value["x"]) as f32, y: number(&value["y"]) as f32 }),
        "matrix" => {
            let values = value["matrix"].as_array()?;
            let matrix = (0..20).map(|i| {
                let value = values.get(i).map(number).unwrap_or_default() as f32;
                if i % 5 == 4 { value / 255.0 } else { value }
            }).collect();
            Some(FilterPass::ColorMatrix(matrix))
        }
        "displacement" => Displacement::parse(value, bitmaps).map(FilterPass::Displacement),
        "shader" => ShaderPass::parse(value, bitmaps).map(FilterPass::Shader),
        kind => parse_effect(kind, value).map(FilterPass::Effect),
    }
}

fn parse_effect(kind: &str, value: &Value) -> Option<EffectRef> {
    let effect: EffectRef = match kind {
        "BevelEffect" => create_bevel_effect(),
        "ConvolutionEffect" => create_convolution_effect(),
        "DropShadowEffect" => create_drop_shadow_effect(),
        "InnerGlowEffect" => create_inner_glow_effect(),
        "InnerShadowEffect" => create_inner_shadow_effect(),
        "OuterGlowEffect" => create_outer_glow_effect(),
        _ => return None,
    };
    {
        let mut effect = effect.write().unwrap();
        for (key, value) in value.as_object()? {
            let field = match value {
                Value::Number(_) if matches!(key.as_str(), "color" | "highlightColor" | "shadowColor") =>
                    EffectValue::Color(number(value) as i64 as u32),
                Value::Number(_) => EffectValue::Number(number(value)),
                Value::Bool(value) => EffectValue::Boolean(*value),
                Value::String(value) if key != "kind" => EffectValue::Text(value.clone()),
                Value::Array(values) => EffectValue::NumberList(values.iter().map(|value| number(value) as f32).collect()),
                _ => continue,
            };
            effect.set_effect_field(key, field);
        }
    }
    Some(effect)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_filters_create() -> *mut c_void {
    Box::into_raw(Box::<Filters>::default()).cast()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_filters_bitmap(filters: *mut c_void, bitmap: *const Ref<Bitmap>) {
    let Some(filters) = (unsafe { filters.cast::<Filters>().as_mut() }) else { return };
    filters.bitmaps.push(unsafe { bitmap.as_ref() }.cloned());
}

/// Adds a Flight effect for the next request's `{"kind": "effect", "effect": index}` passes. The caller keeps its handle.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_filters_effect(filters: *mut c_void, effect: *const EffectRef) {
    let Some(filters) = (unsafe { filters.cast::<Filters>().as_mut() }) else { return };
    filters.effects.push(unsafe { effect.as_ref() }.cloned());
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_filters_mask(filters: *mut c_void, node: *const crate::FlightNode, detached: bool) {
    let Some(filters) = (unsafe { filters.cast::<Filters>().as_mut() }) else { return };
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return };
    let Some(appearance) = &node.node2d else { return };
    filters.pending_mask = Some((node.node.clone(), appearance.clone(), detached));
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_filters_add(
    filters: *mut c_void, node: *const crate::FlightNode, data: *const u8, length: i32,
) {
    let Some(filters) = (unsafe { filters.cast::<Filters>().as_mut() }) else { return };
    let bitmaps = std::mem::take(&mut filters.bitmaps);
    let effects = std::mem::take(&mut filters.effects);
    let alpha_mask = filters.pending_mask.take().map(|(node, appearance, detached)| AlphaMask { node, appearance, detached, cache: None });
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return };
    let Some(appearance) = &node.node2d else { return };
    if data.is_null() || length <= 0 { return }
    let data = unsafe { std::slice::from_raw_parts(data, length as usize) };
    let Ok(value) = serde_json::from_slice::<Value>(data) else { return };
    let passes: Vec<_> = value["passes"].as_array().into_iter().flatten()
        .filter_map(|value| parse_pass(value, &bitmaps, &effects).map(|pass| FilterStep {
            pass, preserve_input: value["preserveInput"].as_bool(),
        })).collect();
    let first_blend = match passes.last().map(|step| &step.pass) {
        Some(FilterPass::Shader(shader)) => Some(shader.blend.as_str()),
        None => value["maskedBlend"].as_str(),
        _ => None,
    };
    let first_composite = match first_blend {
        Some("add") => Some("Add"),
        Some("screen") => Some("Screen"),
        Some("darken") => Some("Darken"),
        Some("lighten") => Some("Lighten"),
        _ => None,
    }.map(|mode| (mode, data.to_vec()));
    let filter_target_swapped = value["filterTargetSwapped"].as_bool().unwrap_or(false);
    let padding = std::array::from_fn(|i| number(&value["padding"][i]));
    let matrix = value["matrix"].as_array().filter(|values| values.len() == 6).map(|values| {
        let [a, b, c, d, x, y] = std::array::from_fn(|i| number(&values[i]));
        create_matrix(a, b, c, d, x, y)
    });
    let render_signature = value["renderRevision"].is_number().then(|| data.to_vec());
    let cache_signature = value["cacheRevision"].is_array().then(|| data.to_vec());
    let group = value["group"].is_object().then(|| {
        let color = &value["group"]["color"];
        let mut adjustment = create_color_scale_bias();
        adjustment.red_scale = color[0].as_f64().unwrap_or(1.0) as f32;
        adjustment.green_scale = color[1].as_f64().unwrap_or(1.0) as f32;
        adjustment.blue_scale = color[2].as_f64().unwrap_or(1.0) as f32;
        adjustment.red_bias = (number(&color[3]) / 255.0) as f32;
        adjustment.green_bias = (number(&color[4]) / 255.0) as f32;
        adjustment.blue_bias = (number(&color[5]) / 255.0) as f32;
        adjustment.alpha_bias = (number(&color[6]) / 255.0) as f32;
        BlendGroup {
            alpha: number(&value["group"]["alpha"]) as f32,
            width: number(&value["group"]["width"]),
            height: number(&value["group"]["height"]),
            operation: value["group"]["operation"].as_str().map(str::to_owned),
            color: adjustment,
        }
    });
    let cache_operation = value["cacheOperation"].as_str().map(str::to_owned);
    filters.pending.push(Request { node: node.node.clone(), appearance: appearance.clone(), passes, padding, matrix, group,
        cache_operation, render_signature, cache_signature, first_composite, filter_target_swapped, alpha_mask });
}

fn node_id(node: &NodeRef) -> u64 {
    get_entity_id(&*node.read().unwrap())
}

fn child_cache_bounds(node: &NodeRef, parent: &Matrix, entries: &HashMap<u64, Entry>, bounds: &mut Rectangle) {
    let mut children = Vec::new();
    get_node_children(&mut children, node);
    for child in children {
        let mut transform = identity();
        multiply_matrix(&mut transform, parent, &get_node_local_matrix(&child));
        if let Some(entry) = entries.get(&node_id(&child)) {
            let mut rectangle = create_rectangle(0.0, 0.0, 0.0, 0.0);
            matrix_transform_rectangle(&mut rectangle, &transform, &entry.bounds);
            let previous = bounds.clone();
            merge_rectangle(bounds, &previous, &rectangle);
        } else {
            child_cache_bounds(&child, &transform, entries, bounds);
        }
    }
}

fn identity() -> Matrix {
    create_matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
}

fn geometry(request: &Request, entries: &HashMap<u64, Entry>, limit: f64) -> Option<CacheGeometry> {
    let local = get_node_local_matrix(&request.node);
    let mut inverse_local = identity();
    if !inverse_matrix(&mut inverse_local, &local) { return None }
    let raster = request.matrix.clone().unwrap_or_else(|| create_matrix(local.a, local.b, local.c, local.d, 0.0, 0.0));
    let mut inverse_raster = identity();
    if !inverse_matrix(&mut inverse_raster, &raster) { return None }

    let mut bounds = create_rectangle(0.0, 0.0, 0.0, 0.0);
    compute_node_root_local_bounds_rectangle(&mut bounds, &request.node);
    child_cache_bounds(&request.node, &identity(), entries, &mut bounds);
    if bounds.width <= 0.0 || bounds.height <= 0.0 { return None }
    let mut raster_bounds = bounds.clone();
    matrix_transform_rectangle(&mut raster_bounds, &raster, &bounds);
    let [left, top, right, bottom] = request.padding;
    let mut x = (raster_bounds.x - left).floor();
    let mut y = (raster_bounds.y - top).floor();
    let mut far_x = (raster_bounds.x + raster_bounds.width + right).ceil();
    let mut far_y = (raster_bounds.y + raster_bounds.height + bottom).ceil();
    if let Some(group) = &request.group {
        x = x.max(0.0);
        y = y.max(0.0);
        far_x = far_x.min(group.width);
        far_y = far_y.min(group.height);
    }
    let width = far_x - x;
    let height = far_y - y;
    if !(width > 0.0 && height > 0.0 && width <= limit && height <= limit) { return None }

    let mut transform = identity();
    multiply_matrix(&mut transform, &raster, &inverse_local);
    transform.tx -= x;
    transform.ty -= y;
    let mut placement = inverse_raster.clone();
    placement.tx += placement.a * x + placement.c * y;
    placement.ty += placement.b * x + placement.d * y;
    matrix_transform_rectangle(&mut bounds, &inverse_raster, &create_rectangle(x, y, width, height));
    Some(CacheGeometry { width, height, transform, placement, bounds })
}

fn clear() -> RenderTargetClear {
    RenderTargetClear { color: Some([0.0; 4]), stencil: Some(0), ..Default::default() }
}

fn remove_cache<S: RenderState>(
    state: &mut S, entry: Entry, release: impl FnOnce(&mut S, &RenderCache),
) {
    set_render_proxy_adapter(state, &entry.node, None);
    release(state, &entry.cache.read().unwrap());
}

fn expire<S: RenderState>(
    state: &mut S, proxies: &mut RenderProxies2D<S>, entries: &mut HashMap<u64, Entry>, pending: &[Request],
    release: impl Fn(&mut S, &RenderCache),
) {
    let requested: HashSet<_> = pending.iter().map(|request| node_id(&request.node)).collect();
    let stale: Vec<_> = entries.keys().filter(|id| !requested.contains(id)).copied().collect();
    for id in stale {
        let entry = entries.remove(&id).unwrap();
        reset_cache_proxy(state, proxies, &entry.node);
        remove_cache(state, entry, &release);
    }
}

fn register_cache(entries: &mut HashMap<u64, Entry>, request: &Request, shape: &CacheGeometry) -> Ref<RenderCache> {
    let entry = entries.entry(node_id(&request.node)).or_insert_with(|| Entry {
        node: request.node.clone(),
        cache: Arc::new(RwLock::new(create_render_cache())),
        bounds: shape.bounds.clone(),
        rendered: Rc::new(RefCell::new(None)),
        retained: None,
        composite_signature: None,
        swapped_filter_size: None,
    });
    entry.bounds = shape.bounds.clone();
    entry.cache.write().unwrap().transform = shape.placement.clone();
    entry.cache.clone()
}

fn retained_cache_signature(request: &mut Request) -> Option<RetainedCacheSignature> {
    let options = request.cache_signature.take()?;
    let matrix = request.matrix.clone().unwrap_or_else(|| get_node_local_matrix(&request.node));
    Some(RetainedCacheSignature { options, transform: [matrix.a, matrix.b, matrix.c, matrix.d] })
}

fn reuse_retained_cache<S: RenderState>(
    state: &mut S, entry: Option<&Entry>, signature: Option<&RetainedCacheSignature>,
) -> bool {
    let (Some(entry), Some(signature)) = (entry, signature) else { return false };
    if entry.retained.as_ref() != Some(signature) { return false }
    use_render_cache(state, &entry.node, entry.cache.clone());
    true
}

fn reuse_swapped_filter_target(entry: Option<&Entry>, size: &CacheGeometry) -> bool {
    let Some(entry) = entry else { return false; };
    let Some((width, height)) = entry.swapped_filter_size else { return false; };
    let cache = entry.cache.read().unwrap();
    let old = &cache.transform;
    let new = &size.placement;
    // The existing texture was the second filter target. Keep it at the new cache origin if the allocation still fits.
    width >= size.width && height >= size.height && [old.a, old.b, old.c, old.d] == [new.a, new.b, new.c, new.d]
}

fn gl_scratch<'a>(
    state: &GlRenderState, slot: &'a mut Option<GlTextureRenderTarget>, size: &CacheGeometry,
    depth: Option<RenderTargetDepth>,
) -> Result<&'a GlTextureRenderTarget, String> {
    if let Some(target) = slot {
        resize_gl_texture_render_target(state, target, size.width, size.height)?;
    } else {
        *slot = create_gl_texture_render_target(state, &RenderTargetDescriptor {
            width: size.width, height: size.height, format: None, color_attachments: None,
            color_formats: None, sample_count: None, depth, color_space: None,
        }, None)?;
    }
    slot.as_ref().ok_or_else(|| "Flight could not allocate a filter texture".into())
}

fn gl_bake(
    state: &mut GlRenderState, proxies: &mut RenderProxies2D<GlRenderState>,
    request: &Request, size: &CacheGeometry, target: &GlTextureRenderTarget,
) -> Result<(), String> {
    let appearance = BakeAppearance::new(request);
    let pass = begin_gl_render_pass(state, target, Some(&clear()), None)?;
    reset_cache_proxy(state, proxies, &request.node);
    prepare_scene_2d_render(state, proxies, &request.node);
    render_gl_scene2d(state, proxies, &pass, &request.node, Some(&size.transform));
    get_or_create_render_proxy_2d(state, proxies, &request.node).last_local_transform_id = -1;
    let ended = end_gl_render_pass(state, &pass);
    drop(appearance);
    ended
}

fn reset_cache_proxy<S: RenderState>(state: &mut S, proxies: &mut RenderProxies2D<S>, node: &NodeRef) {
    let kind = node.read().unwrap().node_fields().kind.clone();
    let proxy = get_or_create_render_proxy_2d(state, proxies, node);
    // The screen proxy may still use the cache renderer and its placement.
    proxy.last_local_transform_id = -1;
    if proxy.kind != kind {
        proxy.kind = kind;
        update_render_proxy_renderer(state, &mut proxy.proxy);
    }
}

fn bake_gl_request(
    state: &mut GlRenderState, proxies: &mut RenderProxies2D<GlRenderState>, request: &Request,
    size: &CacheGeometry, target: &GlTextureRenderTarget, slots: &mut [Option<GlTextureRenderTarget>; 4],
    pool: &mut GlTextureRenderTargetPool,
) -> Result<(), String> {
    let Some((mask, transform)) = request.alpha_mask.as_ref()
        .and_then(|mask| alpha_mask_transform(request, mask, size).map(|transform| (mask, transform))) else {
        return bake_gl_content(state, proxies, request, size, target, slots, pool);
    };
    let descriptor = RenderTargetDescriptor {
        width: size.width, height: size.height, format: None, color_attachments: None,
        color_formats: None, sample_count: None, depth: Some(RenderTargetDepth::DepthStencil), color_space: None,
    };
    let content = acquire_gl_texture_render_target(state, pool, &descriptor, None)?
        .ok_or_else(|| "Flight could not allocate a masked cache".to_owned())?;
    let coverage = match acquire_gl_texture_render_target(state, pool, &descriptor, None) {
        Ok(Some(coverage)) => coverage,
        other => {
            release_gl_texture_render_target(pool, content);
            return Err(other.err().unwrap_or_else(|| "Flight could not allocate a cache mask".to_owned()));
        }
    };
    let result = bake_gl_content(state, proxies, request, size, &content, slots, pool)
        .and_then(|_| gl_bake_alpha_mask(state, proxies, mask, &transform, &coverage))
        .and_then(|_| with_gl_render_state(state, |state| {
            clear_gl_render_target(target, &clear());
            let program = get_gl_effect_program(state, "openfl.AlphaMask", ALPHA_MASK_GL)?;
            draw_gl_fullscreen_pass(state, &program, &[content.texture, coverage.texture], Some(target), |_, _| {})
        }));
    release_gl_texture_render_target(pool, content);
    release_gl_texture_render_target(pool, coverage);
    result
}

const ALPHA_MASK_GL: &str = r#"#version 300 es
precision highp float;
uniform sampler2D u_texture0;
uniform sampler2D u_texture1;
in vec2 v_texCoord;
out vec4 o_color;
void main() {
    o_color = texture(u_texture0, v_texCoord) * texture(u_texture1, v_texCoord).a;
}
"#;

const ALPHA_MASK_WGPU: &str = r#"
@group(1) @binding(0) var contentTexture : texture_2d<f32>;
@group(1) @binding(1) var contentSampler : sampler;
@group(2) @binding(0) var maskTexture : texture_2d<f32>;
@group(2) @binding(1) var maskSampler : sampler;

@fragment fn fs_main(@location(0) uv : vec2f) -> @location(0) vec4f {
    let content = textureSampleLevel(contentTexture, contentSampler, uv, 0.0);
    return content * textureSampleLevel(maskTexture, maskSampler, uv, 0.0).a;
}
"#;

/// Maps the mask's subtree into the masked object's cache pixels.
fn alpha_mask_transform(request: &Request, mask: &AlphaMask, size: &CacheGeometry) -> Option<Matrix> {
    let mut transform = identity();
    multiply_matrix(&mut transform, &size.transform, &get_node_local_matrix(&request.node));
    if mask.detached { return Some(transform) }
    // A mask on the display list keeps its own position, relative to the masked object.
    let mut inverse_world = identity();
    if !inverse_matrix(&mut inverse_world, &get_node_world_matrix(&request.node)) { return None }
    let mut inverse_local = identity();
    if !inverse_matrix(&mut inverse_local, &get_node_local_matrix(&mask.node)) { return None }
    let mut placed = identity();
    multiply_matrix(&mut placed, &transform, &inverse_world);
    let mut world = identity();
    multiply_matrix(&mut world, &placed, &get_node_world_matrix(&mask.node));
    let mut result = identity();
    multiply_matrix(&mut result, &world, &inverse_local);
    Some(result)
}

/// Shows the mask, without its own alpha, color or blend, while its coverage is rendered.
struct MaskAppearance<'a> {
    mask: &'a AlphaMask,
    alpha: f32,
    visible: bool,
    blend_mode: Option<String>,
    color: Option<Ref<Vec<AdjustmentRef>>>,
}

impl<'a> MaskAppearance<'a> {
    fn new(mask: &'a AlphaMask) -> Self {
        let mut appearance = mask.appearance.write().unwrap();
        let fields = appearance.node2d_fields_mut();
        let alpha = std::mem::replace(&mut fields.alpha, 1.0);
        let visible = std::mem::replace(&mut fields.visible, true);
        let blend_mode = fields.blend_mode.take();
        drop(appearance);
        let color = get_node_color_adjustments(&*mask.node.read().unwrap());
        set_node_color_adjustments(&mask.node, None);
        Self { mask, alpha, visible, blend_mode, color }
    }
}

impl Drop for MaskAppearance<'_> {
    fn drop(&mut self) {
        let mut appearance = self.mask.appearance.write().unwrap();
        let fields = appearance.node2d_fields_mut();
        fields.alpha = self.alpha;
        fields.visible = self.visible;
        fields.blend_mode = self.blend_mode.take();
        drop(appearance);
        set_node_color_adjustments(&self.mask.node, self.color.take());
    }
}

fn gl_bake_alpha_mask(
    state: &mut GlRenderState, proxies: &mut RenderProxies2D<GlRenderState>, mask: &AlphaMask,
    transform: &Matrix, target: &GlTextureRenderTarget,
) -> Result<(), String> {
    let appearance = MaskAppearance::new(mask);
    // Render the mask's own content rather than its cache, which may not be baked yet this frame.
    set_render_proxy_adapter(state, &mask.node, None);
    let pass = begin_gl_render_pass(state, target, Some(&clear()), None)?;
    reset_cache_proxy(state, proxies, &mask.node);
    prepare_scene_2d_render(state, proxies, &mask.node);
    render_gl_scene2d(state, proxies, &pass, &mask.node, Some(transform));
    get_or_create_render_proxy_2d(state, proxies, &mask.node).last_local_transform_id = -1;
    let ended = end_gl_render_pass(state, &pass);
    drop(appearance);
    if let Some(cache) = &mask.cache { use_render_cache(state, &mask.node, cache.clone()); }
    ended
}

fn wgpu_bake_alpha_mask(
    state: &mut WgpuRenderState, proxies: &mut RenderProxies2D<WgpuRenderState>, mask: &AlphaMask,
    transform: &Matrix, size: &CacheGeometry, target: Ref<WgpuTextureRenderTarget>,
) {
    let appearance = MaskAppearance::new(mask);
    set_render_proxy_adapter(state, &mask.node, None);
    let flip = create_matrix(1.0, 0.0, 0.0, -1.0, 0.0, size.height);
    let mut flipped = identity();
    multiply_matrix(&mut flipped, &flip, transform);
    let mut pass = begin_wgpu_render_pass(state, &WgpuRenderTarget::Texture(target), Some(&clear()));
    reset_cache_proxy(pass.state, proxies, &mask.node);
    prepare_scene_2d_render(pass.state, proxies, &mask.node);
    render_wgpu_scene2d(&mut pass, proxies, &mask.node, Some(&flipped));
    get_or_create_render_proxy_2d(pass.state, proxies, &mask.node).last_local_transform_id = -1;
    end_wgpu_render_pass(pass);
    drop(appearance);
    if let Some(cache) = &mask.cache { use_render_cache(state, &mask.node, cache.clone()); }
}

fn bake_gl_content(
    state: &mut GlRenderState, proxies: &mut RenderProxies2D<GlRenderState>, request: &Request,
    size: &CacheGeometry, target: &GlTextureRenderTarget, slots: &mut [Option<GlTextureRenderTarget>; 4],
    pool: &mut GlTextureRenderTargetPool,
) -> Result<(), String> {
    if request.passes.is_empty() {
        return gl_bake(state, proxies, request, size, target);
    }
    let [source_slot, scratch_slot, spare_slot, temp_slot] = slots;
    let source = gl_scratch(state, source_slot, size, Some(RenderTargetDepth::DepthStencil))?;
    gl_bake(state, proxies, request, size, source)?;
    let scratch = if request.passes.len() > 1 { Some(gl_scratch(state, scratch_slot, size, None)?) } else { None };
    let spare = if needs_spare_filter_target(&request.passes) { Some(gl_scratch(state, spare_slot, size, None)?) } else { None };
    let temp = if request.passes.iter().any(|step| matches!(step.pass, FilterPass::Blur { .. })) {
        Some(gl_scratch(state, temp_slot, size, None)?)
    } else { None };
    with_gl_render_state(state, |state| -> Result<(), String> {
        let targets = [Some(source), scratch, spare, Some(target)];
        let mut current = 0;
        let mut preserved = None;
        for (index, step) in request.passes.iter().enumerate() {
            if let Some(preserve) = step.preserve_input { preserved = preserve.then_some(current) }
            let next = next_filter_target(index, request.passes.len(), current, preserved);
            let input = targets[current].unwrap();
            let output = targets[next].unwrap();
            clear_gl_render_target(output, &clear());
            match &step.pass {
                FilterPass::Blur { x, y } => {
                    let temp = temp.unwrap();
                    clear_gl_render_target(temp, &clear());
                    apply_gaussian_blur_to_gl(state, input, output, temp, &GlGaussianBlurOptions {
                        blur_x: Some(*x), blur_y: Some(*y),
                    })?;
                }
                FilterPass::ColorMatrix(matrix) => apply_color_matrix_pass_to_gl(state, input, output, matrix)?,
                FilterPass::Displacement(filter) => filter.draw_gl(state, input, output, size)?,
                FilterPass::Shader(shader) => shader.draw(&mut GlEffectContext {
                    state, source: input, dest: output, pool, scene_depth_texture: None, scene_velocity_texture: None,
                }, preserved.and_then(|slot| targets[slot]))?,
                FilterPass::Effect(effect) => {
                    let effect = effect.read().unwrap();
                    let run = get_gl_effect_runner(state, &effect.effect_fields().kind)
                        .ok_or_else(|| "Flight could not find the requested GL filter".to_owned())?;
                    run(&mut GlEffectContext {
                        state, source: input, dest: output, pool,
                        scene_depth_texture: None, scene_velocity_texture: None,
                    }, &*effect)?;
                }
            }
            current = next;
        }
        Ok(())
    })
}

fn needs_spare_filter_target(steps: &[FilterStep]) -> bool {
    steps.len() > 2 && steps.iter().any(|step| step.preserve_input == Some(true))
}

fn next_filter_target(index: usize, length: usize, current: usize, preserved: Option<usize>) -> usize {
    if index + 1 == length { return 3 }
    (0..3).find(|slot| *slot != current && Some(*slot) != preserved).unwrap()
}

pub(crate) unsafe fn with_deferred_gl_bakes(filters: *mut c_void, draw: impl FnOnce()) -> bool {
    let pending = (unsafe { filters.cast::<Filters>().as_mut() })
        .map(|filters| std::mem::take(&mut filters.gl_deferred)).unwrap_or_default();
    let previous = DEFERRED_GL_FRAME.replace(GlDeferredFrame { pending, error: None });
    draw();
    let frame = DEFERRED_GL_FRAME.replace(previous);
    if let Some(error) = frame.error {
        eprintln!("Flight desktop filters: {error}");
        return false;
    }
    true
}

static GL_RENDER_EVENT_CACHE_RENDERER: NodeRenderer<GlRenderState> = NodeRenderer {
    format: None,
    create_data: GL_RENDER_CACHE_RENDERER.create_data,
    destroy_data: None,
    is_dirty: None,
    submit: submit_render_event_cache,
};

fn submit_render_event_cache(state: &mut GlRenderState, proxy: &RenderProxy2D<GlRenderState>) {
    if render_event_failed() { return; }
    let id = node_id(&proxy.source);
    let mut mode = proxy.blend_mode.clone();
    let group = GL_GROUP_TARGETS.with_borrow(|targets| match targets.get(&id) {
        Some(GroupDraw::Discard) => Some(Ok(())),
        Some(GroupDraw::Cached(operation)) => { mode = Some(operation.clone()); None }
        Some(GroupDraw::Raster { target, operation }) => {
            flush_gl_quad_batch_writer(state);
            let Some(pass) = get_gl_current_render_pass(state) else { return Some(Ok(())) };
            let mut composite = create_render_proxy_2d(state, &proxy.source);
            composite.alpha = 1.0;
            composite.transform_2d = proxy.transform_2d.clone();
            composite.blend_mode = operation.clone().or_else(|| mode.clone());
            Some(draw_gl_group_composite(state, &pass, &mut composite, target))
        }
        Some(GroupDraw::FirstComposite(_)) | None => None,
    });
    if let Some(result) = group {
        if let Err(error) = result { eprintln!("Flight desktop blend group: {error}"); }
        return;
    }
    let deferred = DEFERRED_GL_FRAME.with_borrow_mut(|frame| frame.pending.remove(&id));
    if let Some(deferred) = deferred {
        if let Err(error) = render_deferred_gl_cache(state, deferred) {
            DEFERRED_GL_FRAME.with_borrow_mut(|frame| { frame.error.get_or_insert(error); });
            return;
        }
    }
    let first = take_first_composite(&GL_GROUP_TARGETS, id);
    let first = first.filter(|_| normal_blend(mode.as_deref()));
    if let Some(first) = first {
        flush_gl_quad_batch_writer(state);
        let previous = state.context_state.runtime_state.borrow().current_blend_signature;
        if previous.is_none_or(|blend| blend.src == glow::ONE && blend.dst == glow::ONE_MINUS_SRC_ALPHA && blend.equation == glow::FUNC_ADD) {
            let mut composite = cache_composite_proxy(state, proxy, first);
            if first == "Darken" {
                if let Some(cache) = get_render_proxy_cache(state, &proxy.source) &&
                    let Some(target) = get_gl_render_cache_target(state, &cache.read().unwrap())
                {
                    let target = target.borrow();
                    let mesh = GlShapeMesh {
                        vertices: cache_quad_vertices(target.axes.width, target.axes.height),
                        indices: vec![0, 1, 2, 0, 2, 3], color: 0, alpha: 1.0,
                    };
                    draw_gl_shape_meshes(state, &composite, &[mesh]);
                }
            } else {
                composite.color_scale_bias = proxy.color_scale_bias.clone();
                composite.color_matrix = proxy.color_matrix;
                (GL_RENDER_CACHE_RENDERER.submit)(state, &composite);
                flush_gl_quad_batch_writer(state);
            }
            apply_gl_blend_mode(state, proxy.blend_mode.as_ref());
        } else {
            (GL_RENDER_CACHE_RENDERER.submit)(state, proxy);
        }
    } else if backdrop_blend(mode.as_deref()) || layer_composite(mode.as_deref()) {
        let Some(pass) = get_gl_current_render_pass(state) else { return };
        let Some(cache) = get_render_proxy_cache(state, &proxy.source) else { return };
        let Some(target) = get_gl_render_cache_target(state, &cache.read().unwrap()) else { return };
        flush_gl_quad_batch_writer(state);
        let mut composite = create_render_proxy_2d(state, &proxy.source);
        composite.alpha = proxy.alpha;
        composite.blend_mode = mode;
        composite.transform_2d = proxy.transform_2d.clone();
        if let Err(error) = draw_gl_group_composite(state, &pass, &mut composite, &target.borrow()) {
            eprintln!("Flight desktop blend group: {error}");
        }
    } else {
        (GL_RENDER_CACHE_RENDERER.submit)(state, proxy);
    }
    dispatch_cached_render_event(state, proxy);
}

fn normal_blend(mode: Option<&str>) -> bool {
    matches!(mode, None | Some("Normal"))
}

fn cache_composite_proxy<S: RenderState>(state: &mut S, proxy: &RenderProxy2D<S>, mode: &str) -> RenderProxy2D<S> {
    let mut composite = create_render_proxy_2d(state, &proxy.source);
    composite.alpha = proxy.alpha;
    composite.transform_2d = proxy.transform_2d.clone();
    composite.blend_mode = Some(mode.to_owned());
    composite
}

fn cache_quad_vertices(width: u32, height: u32) -> Vec<f32> {
    let width = width as f32;
    let height = height as f32;
    vec![0.0, 0.0, width, 0.0, width, height, 0.0, height]
}

fn backdrop_blend(mode: Option<&str>) -> bool {
    matches!(mode, Some("Darken" | "Difference" | "HardLight" | "openfl.Invert" | "Lighten" | "Overlay"))
}

const INVERT_GL: &str = r#"#version 300 es
precision highp float;
uniform sampler2D u_texture0;
uniform sampler2D u_texture1;
in vec2 v_texCoord;
out vec4 o_color;
void main() {
    vec4 layer = texture(u_texture0, v_texCoord);
    vec4 back = texture(u_texture1, v_texCoord);
    vec3 rgb = layer.rgb * (1.0 - back.a) + layer.a * (vec3(back.a) - back.rgb) + back.rgb * (1.0 - layer.a);
    o_color = vec4(rgb, layer.a + back.a * (1.0 - layer.a));
}
"#;

const INVERT_WGPU: &str = r#"
@group(1) @binding(0) var layerTexture : texture_2d<f32>;
@group(1) @binding(1) var layerSampler : sampler;
@group(2) @binding(0) var backdropTexture : texture_2d<f32>;
@group(2) @binding(1) var backdropSampler : sampler;

@fragment fn fs_main(@location(0) uv : vec2f) -> @location(0) vec4f {
    let layer = textureSampleLevel(layerTexture, layerSampler, uv, 0.0);
    let back = textureSampleLevel(backdropTexture, backdropSampler, uv, 0.0);
    let rgb = layer.rgb * (1.0 - back.a) + layer.a * (vec3f(back.a) - back.rgb) + back.rgb * (1.0 - layer.a);
    return vec4f(rgb, layer.a + back.a * (1.0 - layer.a));
}
"#;

fn layer_composite(mode: Option<&str>) -> bool {
    matches!(mode, Some(COMPOSITE_OPERATOR_DESTINATION_IN | COMPOSITE_OPERATOR_DESTINATION_OUT))
}

fn backdrop_region(transform: &Matrix, width: u32, height: u32, viewport_width: f64, viewport_height: f64) -> Option<[u32; 4]> {
    let local = create_rectangle(0.0, 0.0, f64::from(width), f64::from(height));
    let mut raster = local.clone();
    matrix_transform_rectangle(&mut raster, transform, &local);
    let x = raster.x.floor().max(0.0) as u32;
    let y = raster.y.floor().max(0.0) as u32;
    let right = (raster.x + raster.width).ceil().min(viewport_width) as u32;
    let bottom = (raster.y + raster.height).ceil().min(viewport_height) as u32;
    (right > x && bottom > y).then(|| [x, y, right - x, bottom - y])
}

fn draw_gl_group_composite(
    state: &mut GlRenderState, pass: &GlRenderPass, composite: &mut RenderProxy2D<GlRenderState>, target: &GlTextureRenderTarget,
) -> Result<(), String> {
    let mode = composite.blend_mode.as_deref();
    let porter_duff = layer_composite(mode);
    if !porter_duff && !backdrop_blend(mode) {
        return draw_gl_texture_render_target_result(state, pass, composite, target, &identity());
    }
    let mut viewport = [0; 4];
    unsafe { state.gl.get_parameter_i32_slice(glow::VIEWPORT, &mut viewport); }
    let Some([x, y, width, height]) = backdrop_region(&composite.transform_2d, target.axes.width, target.axes.height,
        f64::from(viewport[2]), f64::from(viewport[3])) else { return Ok(()) };
    let box_format = RenderTargetDescriptor {
        width: f64::from(width), height: f64::from(height), format: None, color_attachments: None,
        color_formats: None, sample_count: None, depth: None, color_space: None,
    };
    let key = "openflGroupBackdrop";
    let mode = composite.blend_mode.take().unwrap();
    let viewport_x = viewport[0] + x as i32;
    let viewport_y = viewport[1] + viewport[3] - (y + height) as i32;
    let destination = pass.0.borrow().target.framebuffer;
    let state_id = get_entity_id(state);
    GL_BACKDROP_POOLS.with_borrow_mut(|pools| {
        let pool = pools.entry(state_id).or_insert_with(create_gl_texture_render_target_pool);
        let mut targets = Vec::with_capacity(3);
        let prepared = with_gl_render_state(state, |state| -> Result<(), String> {
            for _ in 0..3 {
                let scratch = acquire_gl_texture_render_target(state, pool, &box_format, None)?
                    .ok_or_else(|| "Flight could not allocate a backdrop texture".to_owned())?;
                targets.push(scratch);
            }
            let [source, backdrop, output] = targets.as_slice() else { unreachable!() };
            state.gl_runtime.borrow_mut().current_scissor_rect = None;
            let offscreen = begin_gl_render_pass(state, source, Some(&clear()), None)?;
            composite.transform_2d.tx -= f64::from(x);
            composite.transform_2d.ty -= f64::from(y);
            let draw = draw_gl_texture_render_target_result(state, &offscreen, composite, target, &identity());
            let ended = end_gl_render_pass(state, &offscreen);
            draw.and(ended)?;
            unsafe {
                state.gl.bind_framebuffer(glow::READ_FRAMEBUFFER, destination);
                state.gl.bind_framebuffer(glow::DRAW_FRAMEBUFFER, Some(backdrop.framebuffer));
                state.gl.disable(glow::SCISSOR_TEST);
                state.gl.blit_framebuffer(viewport_x, viewport_y, viewport_x + width as i32, viewport_y + height as i32,
                    0, 0, width as i32, height as i32, glow::COLOR_BUFFER_BIT, glow::NEAREST);
            }
            if mode == "openfl.Invert" {
                let program = get_gl_effect_program(state, &mode, INVERT_GL)?;
                return draw_gl_fullscreen_pass(state, &program, &[source.texture, backdrop.texture], Some(output), |_, _| {});
            }
            register_gl_blend_effect_backdrop(state, key, backdrop.texture);
            let result = if porter_duff {
                let effect = create_composite_effect();
                let mut effect = effect.write().unwrap();
                effect.operator = mode;
                effect.backdrop_key = Some(key.into());
                apply_composite_effect_to_gl(state, source, output, &effect)
            } else {
                let effect = create_blend_effect();
                let mut effect = effect.write().unwrap();
                effect.mode = mode;
                effect.backdrop_key = Some(key.into());
                apply_blend_effect_to_gl(state, source, output, &effect)
            };
            unregister_gl_blend_effect_backdrop(state, key);
            result
        });
        state.gl_runtime.borrow_mut().current_pass = Some(pass.clone());
        let drawn = prepared.and_then(|_| {
            composite.transform_2d = create_matrix(1.0, 0.0, 0.0, 1.0, f64::from(x), f64::from(y));
            composite.blend_mode = Some("openflBackdrop".into());
            composite.alpha = 1.0;
            draw_gl_texture_render_target_result(state, pass, composite, &targets[2], &identity())
        });
        for target in targets { release_gl_texture_render_target(pool, target); }
        drawn
    })
}

fn render_deferred_gl_cache(state: &mut GlRenderState, deferred: GlDeferredBake) -> Result<(), String> {
    flush_gl_quad_batch_writer(state);
    let pass = get_gl_current_render_pass(state);
    let mut proxies = RenderProxies2D::default();
    let mut slots = [None, None, None, None];
    let mut pool = create_gl_texture_render_target_pool();
    let result = with_gl_render_state(state, |state| {
        // The enclosing clip is applied when compositing the cache, in the enclosing viewport.
        state.gl_runtime.borrow_mut().current_scissor_rect = None;
        set_render_proxy_adapter(state, &deferred.request.node, None);
        let result = with_render_event_bake(node_id(&deferred.request.node), || {
            bake_gl_request(state, &mut proxies, &deferred.request, &deferred.geometry,
                &deferred.target.borrow(), &mut slots, &mut pool)
        });
        use_render_cache(state, &deferred.request.node, deferred.cache);
        result
    });
    state.gl_runtime.borrow_mut().current_pass = pass;
    let sources: Vec<_> = proxies.entries.iter().flatten().map(|proxy| proxy.source.clone()).collect();
    for source in sources { dispose_render_proxy(state, &mut proxies, &source); }
    for target in slots.iter_mut().flatten() { destroy_gl_texture_render_target(target); }
    destroy_gl_texture_render_target_pool(&mut pool);
    if result.is_ok() && !render_event_failed() {
        deferred.rendered.replace(Some(deferred.signature));
    } else {
        deferred.rendered.replace(None);
    }
    result
}

fn prepare_gl(
    filters: &mut Filters, state: &mut GlRenderState, proxies: &mut RenderProxies2D<GlRenderState>,
) -> Result<(), String> {
    let pending = std::mem::take(&mut filters.pending);
    filters.gl_deferred.clear();
    if filters.gl_pool.is_none() {
        register_render_cache_node_renderer(state, &GL_RENDER_EVENT_CACHE_RENDERER);
        register_gl_blend_mode(state, "openflBackdrop".into(), GlBlendRealization {
            src: GlBlendFactor::One, dst: GlBlendFactor::Zero, equation: None,
        });
        register_gl_bevel_effect(state);
        register_gl_convolution_effect(state);
        register_gl_drop_shadow_effect(state);
        register_gl_inner_glow_effect(state);
        register_gl_inner_shadow_effect(state);
        register_gl_outer_glow_effect(state);
    }
    let pool = filters.gl_pool.get_or_insert_with(create_gl_texture_render_target_pool);
    reclaim_gl_groups(filters.entries.keys(), pool);
    let release = |state: &mut GlRenderState, cache: &RenderCache| release_gl_render_cache(state, cache);
    expire(state, proxies, &mut filters.entries, &pending, release);
    // SAFETY: the SDL FFI resolver requires the state to have its context current.
    let limit = f64::from(unsafe { state.gl.get_parameter_i32(glow::MAX_TEXTURE_SIZE) });
    let mut dirty_ancestors = HashSet::new();
    for mut request in pending {
        let id = node_id(&request.node);
        if let Some(mask) = request.alpha_mask.as_mut() {
            mask.cache = filters.entries.get(&node_id(&mask.node)).map(|entry| entry.cache.clone());
        }
        let retained = retained_cache_signature(&mut request);
        if reuse_retained_cache(state, filters.entries.get(&id), retained.as_ref()) {
            register_cached_operation(&GL_GROUP_TARGETS, id, &request);
            continue;
        }
        let Some(size) = geometry(&request, &filters.entries, limit) else {
            if let Some(entry) = filters.entries.remove(&id) {
                reset_cache_proxy(state, proxies, &entry.node);
                remove_cache(state, entry, release);
            }
            continue;
        };
        let reuse_swapped = retained.is_some() && request.passes.is_empty() && reuse_swapped_filter_target(filters.entries.get(&id), &size);
        let cache = register_cache(&mut filters.entries, &request, &size);
        register_cached_operation(&GL_GROUP_TARGETS, id, &request);
        let entry = filters.entries.get_mut(&id).unwrap();
        entry.swapped_filter_size = None;
        if reuse_swapped {
            entry.retained = retained;
            entry.composite_signature = None;
            use_render_cache(state, &request.node, cache);
            continue;
        }
        entry.retained = None;
        if let Some(group) = &request.group {
            release_gl_render_cache(state, &cache.read().unwrap());
            if group.operation.as_deref() == Some("discard") {
                GL_GROUP_TARGETS.with_borrow_mut(|targets| targets.insert(id, GroupDraw::Discard));
                use_render_cache(state, &request.node, cache);
                continue;
            }
            let descriptor = RenderTargetDescriptor {
                width: size.width, height: size.height, format: None, color_attachments: None,
                color_formats: None, sample_count: None, depth: Some(RenderTargetDepth::DepthStencil), color_space: None,
            };
            let target = acquire_gl_texture_render_target(state, pool, &descriptor, None)?
                .ok_or_else(|| "Flight could not allocate a blend group".to_owned())?;
            set_render_proxy_adapter(state, &request.node, None);
            if let Err(error) = gl_bake(state, proxies, &request, &size, &target) {
                release_gl_texture_render_target(pool, target);
                return Err(error);
            }
            GL_GROUP_TARGETS.with_borrow_mut(|targets| targets.insert(id, GroupDraw::Raster {target, operation: group.operation.clone()}));
            use_render_cache(state, &request.node, cache);
            continue;
        }
        let target = ensure_gl_render_cache_target(state, &cache.read().unwrap(), size.width, size.height);
        let rendered = filters.entries.get(&id).unwrap().rendered.clone();
        if let Some(options) = request.render_signature.take() {
            use_render_cache(state, &request.node, cache.clone());
            let signature = GlBakeSignature { options, width: size.width, height: size.height };
            if rendered.borrow().as_ref() != Some(&signature) || dirty_ancestors.contains(&id) {
                rendered.replace(None);
                let mut parent = get_node_parent(&request.node);
                while let Some(node) = parent {
                    if !dirty_ancestors.insert(node_id(&node)) { break; }
                    parent = get_node_parent(&node);
                }
                register_first_composite(&GL_GROUP_TARGETS, id, filters.entries.get_mut(&id).unwrap(), &mut request, &size);
                filters.gl_deferred.insert(id, GlDeferredBake {
                    request, geometry: size, target, cache, rendered, signature,
                });
            }
        } else {
            rendered.replace(None);
            set_render_proxy_adapter(state, &request.node, None);
            bake_gl_request(state, proxies, &request, &size, &target.borrow(), &mut filters.gl_scratch, pool)?;
            let entry = filters.entries.get_mut(&id).unwrap();
            entry.retained = retained;
            entry.swapped_filter_size = request.filter_target_swapped.then_some((size.width, size.height));
            register_first_composite(&GL_GROUP_TARGETS, id, entry, &mut request, &size);
            use_render_cache(state, &request.node, cache);
        }
    }
    destroy_gl_texture_render_target_pool(pool);
    Ok(())
}

fn reclaim_gl_groups<'a>(ids: impl Iterator<Item = &'a u64>, pool: &mut GlTextureRenderTargetPool) {
    GL_GROUP_TARGETS.with_borrow_mut(|targets| {
        for id in ids {
            if let Some(GroupDraw::Raster { target, .. }) = targets.remove(id) { release_gl_texture_render_target(pool, target); }
        }
    });
}

fn reclaim_wgpu_groups<'a>(ids: impl Iterator<Item = &'a u64>, pool: &mut WgpuRenderTargetPool) {
    WGPU_GROUP_TARGETS.with_borrow_mut(|targets| {
        for id in ids {
            if let Some(GroupDraw::Raster { target, .. }) = targets.remove(id) { release_wgpu_texture_render_target(pool, target); }
        }
    });
}

fn register_cached_operation<T: 'static>(
    groups: &'static std::thread::LocalKey<RefCell<HashMap<u64, GroupDraw<T>>>>, id: u64, request: &Request,
) {
    if let Some(operation) = &request.cache_operation {
        let group = if operation == "discard" { GroupDraw::Discard } else { GroupDraw::Cached(operation.clone()) };
        groups.with_borrow_mut(|targets| targets.insert(id, group));
    }
}

fn register_first_composite<T: 'static>(
    groups: &'static std::thread::LocalKey<RefCell<HashMap<u64, GroupDraw<T>>>>, id: u64,
    entry: &mut Entry, request: &mut Request, size: &CacheGeometry,
) {
    let Some((mode, options)) = request.first_composite.take() else {
        entry.composite_signature = None;
        return;
    };
    let signature = GlBakeSignature { options, width: size.width, height: size.height };
    // Match the first presentation of a logical cache even when the backend refreshes its texture each frame.
    if entry.composite_signature.as_ref() != Some(&signature) && request.cache_operation.is_none() {
        groups.with_borrow_mut(|targets| targets.insert(id, GroupDraw::FirstComposite(mode)));
    }
    entry.composite_signature = Some(signature);
}

fn take_first_composite<T: 'static>(
    groups: &'static std::thread::LocalKey<RefCell<HashMap<u64, GroupDraw<T>>>>, id: u64,
) -> Option<&'static str> {
    groups.with_borrow_mut(|targets| {
        let Some(GroupDraw::FirstComposite(mode)) = targets.get(&id) else { return None };
        let mode = *mode;
        targets.remove(&id);
        Some(mode)
    })
}

fn wgpu_scratch(
    state: &mut WgpuRenderState, slot: &mut Option<Ref<WgpuTextureRenderTarget>>, size: &CacheGeometry,
) -> Ref<WgpuTextureRenderTarget> {
    if let Some(target) = slot {
        resize_wgpu_texture_render_target(state, &mut target.write().unwrap(), size.width, size.height, None);
        return target.clone();
    }
    let target = Arc::new(RwLock::new(create_wgpu_texture_render_target(state, size.width, size.height, None, None, None)));
    *slot = Some(target.clone());
    target
}

fn wgpu_bake(
    state: &mut WgpuRenderState, proxies: &mut RenderProxies2D<WgpuRenderState>,
    request: &Request, size: &CacheGeometry, target: Ref<WgpuTextureRenderTarget>,
) {
    let appearance = BakeAppearance::new(request);
    let flip = create_matrix(1.0, 0.0, 0.0, -1.0, 0.0, size.height);
    let mut transform = identity();
    multiply_matrix(&mut transform, &flip, &size.transform);
    let mut pass = begin_wgpu_render_pass(state, &WgpuRenderTarget::Texture(target), Some(&clear()));
    reset_cache_proxy(pass.state, proxies, &request.node);
    prepare_scene_2d_render(pass.state, proxies, &request.node);
    render_wgpu_scene2d(&mut pass, proxies, &request.node, Some(&transform));
    get_or_create_render_proxy_2d(pass.state, proxies, &request.node).last_local_transform_id = -1;
    end_wgpu_render_pass(pass);
    drop(appearance);
}

fn prepare_wgpu(filters: &mut Filters, state: &mut WgpuRenderState, proxies: &mut RenderProxies2D<WgpuRenderState>) {
    let pending = std::mem::take(&mut filters.pending);
    if filters.wgpu_pool.is_none() {
        register_render_cache_node_renderer(state, &WGPU_GROUP_CACHE_RENDERER);
        register_wgpu_blend_mode(
            state,
            WGPU_BACKDROP_REPLACEMENT.to_owned(),
            create_wgpu_blend_realization(
                WgpuBlendFactor::One, WgpuBlendFactor::Zero, WgpuBlendOperation::Add,
                WgpuBlendFactor::One, WgpuBlendFactor::Zero, WgpuBlendOperation::Add,
            ),
        );
        register_wgpu_bevel_effect(state);
        register_wgpu_convolution_effect_large_kernel(state);
        register_wgpu_drop_shadow_effect(state);
        register_wgpu_inner_glow_effect(state);
        register_wgpu_inner_shadow_effect(state);
        register_wgpu_outer_glow_effect(state);
    }
    let pool = filters.wgpu_pool.get_or_insert_with(create_wgpu_render_target_pool);
    reclaim_wgpu_groups(filters.entries.keys(), pool);
    expire(state, proxies, &mut filters.entries, &pending, release_wgpu_render_cache);
    let device = get_wgpu_render_state_native_device(state);
    let limit = f64::from(device.device.limits().max_texture_dimension_2d);
    let [source_slot, scratch_slot, spare_slot, temp_slot] = &mut filters.wgpu_scratch;
    for mut request in pending {
        let id = node_id(&request.node);
        if let Some(mask) = request.alpha_mask.as_mut() {
            mask.cache = filters.entries.get(&node_id(&mask.node)).map(|entry| entry.cache.clone());
        }
        let retained = retained_cache_signature(&mut request);
        if reuse_retained_cache(state, filters.entries.get(&id), retained.as_ref()) {
            register_cached_operation(&WGPU_GROUP_TARGETS, id, &request);
            continue;
        }
        let Some(size) = geometry(&request, &filters.entries, limit) else {
            if let Some(entry) = filters.entries.remove(&id) {
                reset_cache_proxy(state, proxies, &entry.node);
                remove_cache(state, entry, release_wgpu_render_cache);
            }
            continue;
        };
        let reuse_swapped = retained.is_some() && request.passes.is_empty() && reuse_swapped_filter_target(filters.entries.get(&id), &size);
        let cache = register_cache(&mut filters.entries, &request, &size);
        register_cached_operation(&WGPU_GROUP_TARGETS, id, &request);
        let entry = filters.entries.get_mut(&id).unwrap();
        entry.swapped_filter_size = None;
        if reuse_swapped {
            entry.retained = retained;
            entry.composite_signature = None;
            use_render_cache(state, &request.node, cache);
            continue;
        }
        if let Some(group) = &request.group {
            release_wgpu_render_cache(state, &cache.read().unwrap());
            filters.entries.get_mut(&id).unwrap().retained = None;
            if group.operation.as_deref() == Some("discard") {
                WGPU_GROUP_TARGETS.with_borrow_mut(|targets| targets.insert(id, GroupDraw::Discard));
                use_render_cache(state, &request.node, cache);
                continue;
            }
            let target = acquire_wgpu_texture_render_target(state, pool, &WgpuTextureRenderTargetDescriptor {
                width: size.width, height: size.height, format: None, sample_count: None, color_space: None,
            });
            set_render_proxy_adapter(state, &request.node, None);
            wgpu_bake(state, proxies, &request, &size, target.clone());
            WGPU_GROUP_TARGETS.with_borrow_mut(|targets| targets.insert(id, GroupDraw::Raster {target, operation: group.operation.clone()}));
            use_render_cache(state, &request.node, cache);
            continue;
        }
        let cache_target = ensure_wgpu_render_cache_target(state, &cache.read().unwrap(), size.width, size.height);
        let masked = request.alpha_mask.as_ref().and_then(|mask| alpha_mask_transform(&request, mask, &size)).map(|transform| {
            let descriptor = WgpuTextureRenderTargetDescriptor {
                width: size.width, height: size.height, format: None, sample_count: None, color_space: None,
            };
            (transform, acquire_wgpu_texture_render_target(state, pool, &descriptor), acquire_wgpu_texture_render_target(state, pool, &descriptor))
        });
        let target = masked.as_ref().map_or_else(|| cache_target.clone(), |(_, content, _)| content.clone());
        set_render_proxy_adapter(state, &request.node, None);
        if request.passes.is_empty() {
            wgpu_bake(state, proxies, &request, &size, target);
        } else {
            let source = wgpu_scratch(state, source_slot, &size);
            let scratch = if request.passes.len() > 1 { Some(wgpu_scratch(state, scratch_slot, &size)) } else { None };
            let spare = if needs_spare_filter_target(&request.passes) { Some(wgpu_scratch(state, spare_slot, &size)) } else { None };
            let temp = if request.passes.iter().any(|step| matches!(step.pass, FilterPass::Blur { .. })) {
                Some(wgpu_scratch(state, temp_slot, &size))
            } else { None };
            begin_wgpu_frame(state);
            wgpu_bake(state, proxies, &request, &size, source.clone());
            let targets = [Some(&source), scratch.as_ref(), spare.as_ref(), Some(&target)];
            let mut current = 0;
            let mut preserved = None;
            for (index, step) in request.passes.iter().enumerate() {
                if let Some(preserve) = step.preserve_input { preserved = preserve.then_some(current) }
                let next = next_filter_target(index, request.passes.len(), current, preserved);
                let input = targets[current].unwrap();
                let output = targets[next].unwrap();
                match &step.pass {
                    FilterPass::Blur { x, y } => {
                        apply_gaussian_blur_to_wgpu(
                            state, &input.read().unwrap(), &output.read().unwrap(), &temp.as_ref().unwrap().read().unwrap(),
                            &WgpuGaussianBlurOptions { blur_x: Some(*x), blur_y: Some(*y) },
                        );
                    }
                    FilterPass::ColorMatrix(matrix) => {
                        apply_color_matrix_pass_to_wgpu(state, &input.read().unwrap(), &output.read().unwrap(), matrix);
                    }
                    FilterPass::Displacement(filter) => {
                        filter.draw_wgpu(state, &input.read().unwrap(), &output.read().unwrap(), &size, &mut filters.wgpu_displacement);
                    }
                    FilterPass::Shader(shader) => {
                        let original = preserved.and_then(|slot| targets[slot]).map(|target| target.read().unwrap());
                        let output = output.read().unwrap();
                        if let Err(error) = shader.draw_wgpu(state, &input.read().unwrap(), &output, original.as_deref(),
                            &mut filters.wgpu_shaders, &mut filters.wgpu_shader_flip)
                        {
                            eprintln!("Flight Winit ShaderFilter: {error}");
                            clear_wgpu_effect_target(state, &output);
                        }
                    }
                    FilterPass::Effect(effect) => {
                        let effect = effect.read().unwrap();
                        if let Some(run) = get_wgpu_effect_runner(state, &effect.effect_fields().kind) {
                            clear_wgpu_effect_target(state, &output.read().unwrap());
                            run(&mut WgpuEffectContext {
                                state, source: input.clone(), dest: output.clone(), pool,
                                scene_depth_texture: None, scene_velocity_texture: None,
                            }, &*effect);
                        }
                    }
                }
                current = next;
            }
            submit_wgpu_frame(state);
        }
        if let (Some((transform, content, coverage)), Some(mask)) = (masked, request.alpha_mask.as_ref()) {
            begin_wgpu_frame(state);
            wgpu_bake_alpha_mask(state, proxies, mask, &transform, &size, coverage.clone());
            let pipeline = filters.wgpu_alpha_mask.get_or_insert_with(|| {
                create_wgpu_dual_source_effect_pipeline(state, ALPHA_MASK_WGPU, Some(WgpuEffectBlendMode::Replace))
            });
            draw_wgpu_dual_source_effect_pass(state, &content.read().unwrap(), &coverage.read().unwrap(),
                Some(&cache_target.read().unwrap()), pipeline, &mut |_, _| {});
            submit_wgpu_frame(state);
            release_wgpu_texture_render_target(pool, content);
            release_wgpu_texture_render_target(pool, coverage);
        }
        let entry = filters.entries.get_mut(&id).unwrap();
        entry.retained = retained;
        entry.swapped_filter_size = request.filter_target_swapped.then_some((size.width, size.height));
        register_first_composite(&WGPU_GROUP_TARGETS, id, entry, &mut request, &size);
        use_render_cache(state, &request.node, cache);
    }
    destroy_wgpu_render_target_pool(pool);
}

static WGPU_GROUP_CACHE_RENDERER: NodeRenderer<WgpuRenderState> = NodeRenderer {
    format: None,
    create_data: WGPU_RENDER_CACHE_RENDERER.create_data,
    destroy_data: None,
    is_dirty: None,
    submit: submit_wgpu_group_cache,
};

const WGPU_BACKDROP_REPLACEMENT: &str = "openfl.BackdropReplacement";

fn submit_wgpu_group_cache(state: &mut WgpuRenderState, proxy: &RenderProxy2D<WgpuRenderState>) {
    let id = node_id(&proxy.source);
    let mut mode = proxy.blend_mode.clone();
    match WGPU_GROUP_TARGETS.with_borrow(|targets| targets.get(&id).cloned()) {
        Some(GroupDraw::Discard) => return,
        Some(GroupDraw::Cached(operation)) => mode = Some(operation),
        Some(GroupDraw::Raster { target, operation }) => {
            flush_wgpu_quad_batch_writer(state);
            draw_wgpu_group_composite(state, &proxy.transform_2d, 1.0, &target, operation.as_ref().or(mode.as_ref()));
            return;
        }
        Some(GroupDraw::FirstComposite(_)) | None => {}
    }
    if backdrop_blend(mode.as_deref()) || layer_composite(mode.as_deref()) {
        let Some(cache) = get_render_proxy_cache(state, &proxy.source) else { return };
        let Some(target) = get_wgpu_render_cache_target(state, &cache.read().unwrap()) else { return };
        flush_wgpu_quad_batch_writer(state);
        draw_wgpu_group_composite(state, &proxy.transform_2d, proxy.alpha, &target, mode.as_ref());
    } else {
        flush_wgpu_quad_batch_writer(state);
        let previous = get_wgpu_render_state_runtime(state).current_blend_mode.clone();
        let first = take_first_composite(&WGPU_GROUP_TARGETS, id)
            .filter(|_| normal_blend(mode.as_deref()) && normal_blend(previous.as_deref()));
        if first == Some("Darken") {
            if let Some(cache) = get_render_proxy_cache(state, &proxy.source) &&
                let Some(target) = get_wgpu_render_cache_target(state, &cache.read().unwrap())
            {
                // MIN over the clear filter target leaves transparent black. The flat mesh covers
                // the cache under the active clip without the standard bitmap shader's alpha discard.
                let target = target.read().unwrap();
                let mesh = WgpuShapeMesh {
                    vertices: cache_quad_vertices(target.width, target.height),
                    indices: vec![0, 1, 2, 0, 2, 3], color: 0, alpha: 1.0,
                };
                let composite = cache_composite_proxy(state, proxy, "Darken");
                draw_wgpu_shape_meshes(state, &composite, &[mesh], &mut WgpuShapeMeshBuffers::default());
            }
        } else {
            let first = first.map(str::to_owned);
            apply_wgpu_blend_mode(state, first.as_ref().or(proxy.blend_mode.as_ref()));
            (WGPU_RENDER_CACHE_RENDERER.submit)(state, proxy);
        }
        apply_wgpu_blend_mode(state, previous.as_ref());
    }
}

fn draw_wgpu_group_composite(
    state: &mut WgpuRenderState, transform: &Matrix, alpha: f32, target: &Ref<WgpuTextureRenderTarget>, mode: Option<&String>,
) {
    let previous = get_wgpu_render_state_runtime(state).current_blend_mode.clone();
    let porter_duff = layer_composite(mode.map(String::as_str));
    if !porter_duff && !backdrop_blend(mode.map(String::as_str)) {
        apply_wgpu_blend_mode(state, mode);
        draw_wgpu_texture_render_target_result(state, alpha, None, transform, &mut target.write().unwrap(), &identity());
        apply_wgpu_blend_mode(state, previous.as_ref());
        return;
    }
    let attachment = get_wgpu_active_render_pass(state).map(|pass| pass.color_view.texture().clone())
        .filter(|texture| texture.sample_count() == 1 && texture.usage().contains(wgpu::TextureUsages::COPY_SRC));
    let Some(attachment) = attachment else {
        if porter_duff { return }
        apply_wgpu_blend_mode(state, None);
        draw_wgpu_texture_render_target_result(state, alpha, None, transform, &mut target.write().unwrap(), &identity());
        apply_wgpu_blend_mode(state, previous.as_ref());
        return;
    };
    let viewport = get_wgpu_render_pass_viewport(state);
    let region = {
        let target = target.read().unwrap();
        backdrop_region(transform, target.width, target.height, f64::from(viewport.width), f64::from(viewport.height))
    };
    let Some([x, y, width, height]) = region else { return };
    let descriptor = WgpuTextureRenderTargetDescriptor {
        width: f64::from(width), height: f64::from(height), format: Some(attachment.format()), sample_count: None, color_space: None,
    };
    let key = "openflGroupBackdrop";
    let mode = mode.unwrap();
    let state_id = get_entity_id(state);
    WGPU_BACKDROPS.with_borrow_mut(|backdrops| {
        let WgpuBackdropResources { pool, invert } = backdrops.entry(state_id).or_insert_with(|| WgpuBackdropResources {
            pool: create_wgpu_render_target_pool(), invert: None,
        });
        let copied = acquire_wgpu_texture_render_target(state, pool, &descriptor);
        let backdrop = acquire_wgpu_texture_render_target(state, pool, &descriptor);
        let source = acquire_wgpu_texture_render_target(state, pool, &descriptor);
        let output = acquire_wgpu_texture_render_target(state, pool, &descriptor);
        if let Some(mut active) = get_wgpu_active_render_pass_handle(state) {
            suspend_wgpu_render_pass(&mut active);
            let mut copy = copied.write().unwrap();
            if !copy.texture.usage().contains(wgpu::TextureUsages::COPY_DST) {
                let device = get_wgpu_render_state_native_device(active.state);
                copy.texture = device.device.create_texture(&wgpu::TextureDescriptor {
                    label: Some("OpenFL backdrop snapshot"),
                    size: copy.texture.size(), mip_level_count: 1, sample_count: 1,
                    dimension: wgpu::TextureDimension::D2, format: copy.format,
                    usage: copy.texture.usage() | wgpu::TextureUsages::COPY_DST,
                    view_formats: &[],
                });
                copy.view = copy.texture.create_view(&wgpu::TextureViewDescriptor::default());
                copy.bindings.clear();
            }
            if let Some(encoder) = get_wgpu_render_state_runtime_mut(active.state).command_encoder.as_mut() {
                encoder.copy_texture_to_texture(
                    wgpu::TexelCopyTextureInfo { texture: &attachment, mip_level: 0, origin: wgpu::Origin3d {x, y, z: 0}, aspect: wgpu::TextureAspect::All },
                    copy.texture.as_image_copy(),
                    wgpu::Extent3d { width, height, depth_or_array_layers: 1 },
                );
            }
            resume_wgpu_render_pass(&mut active);
        }
        // Flight's bitmap cache textures store their first display row at the bottom.
        // Convert the attachment copy to the same orientation before blending.
        let pass = begin_wgpu_render_pass(state, &WgpuRenderTarget::Texture(backdrop.clone()), Some(&clear()));
        apply_wgpu_blend_mode(pass.state, None);
        draw_wgpu_texture_render_target_result(pass.state, 1.0, None, &identity(), &mut copied.write().unwrap(), &identity());
        end_wgpu_render_pass(pass);
        let mut region_transform = transform.clone();
        region_transform.tx -= f64::from(x);
        region_transform.ty -= f64::from(y);
        let flip = create_matrix(1.0, 0.0, 0.0, -1.0, 0.0, f64::from(height));
        let mut raster = identity();
        multiply_matrix(&mut raster, &flip, &region_transform);
        let pass = begin_wgpu_render_pass(state, &WgpuRenderTarget::Texture(source.clone()), Some(&clear()));
        apply_wgpu_blend_mode(pass.state, None);
        draw_wgpu_texture_render_target_result(pass.state, alpha, None, &raster, &mut target.write().unwrap(), &identity());
        end_wgpu_render_pass(pass);
        if mode == "openfl.Invert" {
            let pipeline = invert.get_or_insert_with(|| create_wgpu_dual_source_effect_pipeline(state, INVERT_WGPU, Some(WgpuEffectBlendMode::Replace)));
            draw_wgpu_dual_source_effect_pass(state, &source.read().unwrap(), &backdrop.read().unwrap(),
                Some(&output.read().unwrap()), pipeline, &mut |_, _| {});
        } else if porter_duff {
            register_wgpu_blend_effect_backdrop(state, key, backdrop.clone());
            let effect = create_composite_effect();
            let mut effect = effect.write().unwrap();
            effect.operator = mode.clone();
            effect.backdrop_key = Some(key.into());
            apply_composite_effect_to_wgpu(state, &source.read().unwrap(), &output.read().unwrap(), &effect);
            unregister_wgpu_blend_effect_backdrop(state, key);
        } else {
            register_wgpu_blend_effect_backdrop(state, key, backdrop.clone());
            let effect = create_blend_effect();
            let mut effect = effect.write().unwrap();
            effect.mode = mode.clone();
            effect.backdrop_key = Some(key.into());
            apply_blend_effect_to_wgpu(state, &source.read().unwrap(), &output.read().unwrap(), &effect);
            unregister_wgpu_blend_effect_backdrop(state, key);
        }
        if let Some(mut active) = get_wgpu_active_render_pass_handle(state) {
            resume_wgpu_render_pass(&mut active);
        }
        apply_wgpu_blend_mode(state, Some(&WGPU_BACKDROP_REPLACEMENT.to_owned()));
        let placement = create_matrix(1.0, 0.0, 0.0, 1.0, f64::from(x), f64::from(y));
        draw_wgpu_texture_render_target_result(state, 1.0, None, &placement, &mut output.write().unwrap(), &identity());
        apply_wgpu_blend_mode(state, previous.as_ref());
        for target in [copied, backdrop, source, output] { release_wgpu_texture_render_target(pool, target); }
    });
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_filters_prepare_gl(
    filters: *mut c_void, state: *mut GlRenderState, proxies: *mut c_void,
) -> bool {
    let Some(filters) = (unsafe { filters.cast::<Filters>().as_mut() }) else { return false };
    let Some(state) = crate::ffi_resolve_sdl_gl_render_state(state) else { return false };
    let Some(proxies) = crate::ffi_resolve_sdl_gl_scene_2d_render_proxies(proxies) else { return false };
    catch_unwind(AssertUnwindSafe(|| {
        let state = unsafe { &mut *state };
        let proxies = unsafe { &mut *proxies };
        match with_gl_render_state(state, |state| prepare_gl(filters, state, proxies)) {
            Ok(()) => true,
            Err(error) => { eprintln!("Flight desktop filters: {error}"); false }
        }
    })).unwrap_or(false)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_filters_prepare_wgpu(
    filters: *mut c_void, state: *mut WgpuRenderState, proxies: *mut RenderProxies2D<WgpuRenderState>,
) -> bool {
    let (Some(filters), Some(state), Some(proxies)) =
        (unsafe { (filters.cast::<Filters>().as_mut(), state.as_mut(), proxies.as_mut()) }) else { return false };
    catch_unwind(AssertUnwindSafe(|| prepare_wgpu(filters, state, proxies))).is_ok()
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_filters_close_gl(filters: *mut c_void, state: *mut GlRenderState) {
    if filters.is_null() { return }
    let mut filters = unsafe { Box::from_raw(filters.cast::<Filters>()) };
    let Some(state) = crate::ffi_resolve_sdl_gl_render_state(state) else { return };
    let state = unsafe { &mut *state };
    if let Some(mut pool) = GL_BACKDROP_POOLS.with_borrow_mut(|pools| pools.remove(&get_entity_id(state))) {
        destroy_gl_texture_render_target_pool(&mut pool);
    }
    if let Some(pool) = filters.gl_pool.as_mut() { reclaim_gl_groups(filters.entries.keys(), pool); }
    for (_, entry) in filters.entries.drain() {
        remove_cache(state, entry, |state, cache| release_gl_render_cache(state, cache));
    }
    for target in filters.gl_scratch.iter_mut().flatten() {
        destroy_gl_texture_render_target(target);
    }
    if let Some(pool) = filters.gl_pool.as_mut() {
        destroy_gl_texture_render_target_pool(pool);
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_filters_close_wgpu(filters: *mut c_void, state: *mut WgpuRenderState) {
    if filters.is_null() { return }
    let mut filters = unsafe { Box::from_raw(filters.cast::<Filters>()) };
    let Some(state) = (unsafe { state.as_mut() }) else { return };
    if let Some(mut resources) = WGPU_BACKDROPS.with_borrow_mut(|backdrops| backdrops.remove(&get_entity_id(state))) {
        destroy_wgpu_render_target_pool(&mut resources.pool);
    }
    if let Some(pool) = filters.wgpu_pool.as_mut() { reclaim_wgpu_groups(filters.entries.keys(), pool); }
    for (_, entry) in filters.entries.drain() {
        remove_cache(state, entry, release_wgpu_render_cache);
    }
    for target in filters.wgpu_scratch.iter().flatten() {
        destroy_wgpu_texture_render_target(&target.read().unwrap());
    }
    if let Some(pool) = filters.wgpu_pool.as_mut() {
        destroy_wgpu_render_target_pool(pool);
    }
}
