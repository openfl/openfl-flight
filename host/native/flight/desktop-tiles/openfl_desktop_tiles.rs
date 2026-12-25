use std::cell::RefCell;
use std::collections::HashMap;
use std::future::Future;
use std::sync::{Arc, OnceLock, RwLock};
use std::task::{Context, Poll, Waker};

use flight_sdk::materials::color_scale_bias::{create_color_scale_bias, set_color_scale_bias};
use flight_sdk::node::contract::AdjustmentRef;
use flight_sdk::quadbatch::{QuadTransformType, create_quad_batch, create_quad_batch_triangles,
    expand_quad_batch_triangles, resize_quad_batch, set_quad_batch_instance_matrix, set_quad_batch_transform_type};
use flight_sdk::render_gl::*;
use flight_sdk::render_wgpu::{
    WgpuRenderState, WgpuShapeMesh, get_wgpu_render_pass_viewport, get_wgpu_render_state_runtime, get_wgpu_sampler,
    register_wgpu_render_state_teardown, resolve_wgpu_texture, set_wgpu_matrix_from_transform,
};
use flight_sdk::render_wgpu::contract::{
    WgpuBlendFactor, WgpuBlendOperation, create_wgpu_blend_realization,
    register_wgpu_blend_mode,
};
use flight_sdk::scene2d::Sprite;
use flight_sdk::scene2d_gl::contract::*;
use flight_sdk::scene2d_wgpu::contract::{
    WGPU_SHAPE_RENDERER, WGPU_SPRITE_RENDERER, draw_wgpu_mesh_shape, draw_wgpu_raster_shape,
    draw_wgpu_shape, draw_wgpu_shape_meshes, draw_wgpu_sprite,
    get_wgpu_shape_data,
};
use flight_sdk::shape::{expand_shape_draw_triangles_commands, get_shape_fill_regions, get_shape_stroke_outline_regions,
    get_shape_stroke_regions, Shape, ShapeCommandToken, ShapeFillRegion};
use flight_sdk::shape::contract::SHAPE_KIND;
use flight_sdk::texture::*;
use flight_sdk::textureatlas::{create_texture_atlas, create_texture_atlas_region};
use flight_sdk::trianglebatch::TRIANGLE_BATCH_KIND;
use flight_sdk::{Entity, NodeRenderer, RenderProxy2D};
use glow::HasContext;
use serde_json::Value;

use crate::openfl_desktop_scene::apply_uniform;
use crate::openfl_desktop_graphics::{ShapeTriangleBatch, prepare_graphics_raster, uses_scale9_raster};
use crate::openfl_desktop_shape_rasterizer::for_each_shape_triangle;
use crate::openfl_desktop_wgpu_display::{DisplaySource, clear_programs as clear_wgpu_programs, get_pipeline};
use crate::openfl_desktop_wgpu_filter::uniform_number;

const MESH_PATH: i32 = 1;
const RASTER_PATH: i32 = 2;

thread_local! {
    static GRAPHICS_FRAME_DRAWS: RefCell<Vec<HashMap<u64, i32>>> = const { RefCell::new(Vec::new()) };
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_graphics_begin_frame() {
    GRAPHICS_FRAME_DRAWS.with_borrow_mut(|frames| frames.push(HashMap::new()));
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_graphics_was_drawn(node: *const crate::FlightNode) -> bool {
    (unsafe { openfl_desktop_graphics_render_paths(node) } & MESH_PATH) != 0
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_graphics_render_paths(node: *const crate::FlightNode) -> i32 {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return 0 };
    GRAPHICS_FRAME_DRAWS.with_borrow(|frames| {
        let Some(drawn) = frames.last() else { return 0 };
        let paths = |node: &flight_sdk::NodeRef| {
            drawn.get(&flight_sdk::get_entity_id(&*node.read().unwrap())).copied().unwrap_or(0)
        };
        let direct = paths(&node.node);
        if direct != 0 { return direct; }
        let mut segments = Vec::new();
        flight_sdk::get_node_children(&mut segments, &node.node);
        segments.iter().fold(0, |result, segment| result | paths(segment))
    })
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_graphics_end_frame() {
    GRAPHICS_FRAME_DRAWS.with_borrow_mut(|frames| { frames.pop(); });
}

fn record_graphics_draw<S: flight_sdk::RenderState>(proxy: &RenderProxy2D<S>, path: i32) {
    GRAPHICS_FRAME_DRAWS.with_borrow_mut(|frames| {
        if let Some(drawn) = frames.last_mut() {
            *drawn.entry(flight_sdk::get_entity_id(&*proxy.source.read().unwrap())).or_default() |= path;
        }
    });
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_enable_capture(target: *const flight_sdk::WgpuRenderTarget) -> bool {
    let Some(flight_sdk::WgpuRenderTarget::Screen(screen)) = crate::ffi_resolve_winit_lent_render_target(target) else {
        return false;
    };
    flight_sdk::enable_wgpu_screen_render_target_capture(&mut screen.write().unwrap());
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_capture(target: *const flight_sdk::WgpuRenderTarget) -> *mut flight_sdk::Ref<flight_sdk::Bitmap> {
    let Some(flight_sdk::WgpuRenderTarget::Screen(screen)) = crate::ffi_resolve_winit_lent_render_target(target) else {
        return std::ptr::null_mut();
    };
    // The native provider maps and polls the retained GPU buffer synchronously.
    let mut readback = std::pin::pin!(flight_sdk::create_bitmap_from_wgpu_screen_render_target(&screen, Some(2_000)));
    match readback.as_mut().poll(&mut Context::from_waker(Waker::noop())) {
        Poll::Ready(Ok(bitmap)) => Box::into_raw(Box::new(Arc::new(RwLock::new(bitmap)))),
        _ => std::ptr::null_mut(),
    }
}

/// A registered shader source: shared rather than copied per draw, with its hash taken once, so a draw finds its GL
/// program without copying or rehashing the text
#[derive(Clone)]
struct SourceText(Arc<(String, u64)>);

impl SourceText {
    fn new(text: &str) -> Self {
        use std::hash::{Hash, Hasher};
        let mut hasher = std::collections::hash_map::DefaultHasher::new();
        text.hash(&mut hasher);
        Self(Arc::new((text.to_owned(), hasher.finish())))
    }

    fn as_str(&self) -> &str { &self.0.0 }
}

impl PartialEq for SourceText {
    fn eq(&self, other: &Self) -> bool { Arc::ptr_eq(&self.0, &other.0) || (self.0.1 == other.0.1 && self.0.0 == other.0.0) }
}

impl Eq for SourceText {}

impl std::hash::Hash for SourceText {
    fn hash<H: std::hash::Hasher>(&self, state: &mut H) { state.write_u64(self.0.1) }
}

struct DisplayShader {
    vertex: SourceText,
    fragment: SourceText,
    wgpu: Option<Arc<DisplaySource>>,
    uniforms: Value,
    samplers: Vec<String>,
    inputs: RwLock<Vec<Option<Texture2D>>>,
    paint: Option<ShapeShaderPaint>,
}

struct ShapeShaderPaint {
    inverse: [f32; 6],
    atlas_vertex: Option<SourceText>,
    triangle_vertex: Option<SourceText>,
    wgpu_atlas: Option<Arc<DisplaySource>>,
    wgpu_triangles: Option<Arc<DisplaySource>>,
    meshes: RwLock<Option<Arc<ShapeShaderMeshes>>>,
}

struct ShapeShaderMeshes {
    revision: u32,
    fills: Vec<ShaderFill>,
    strokes: Vec<GlShapeMesh>,
    wgpu_strokes: OnceLock<Vec<WgpuShapeMesh>>,
}

enum ShaderFill {
    Geometry(Vec<GlShapeMesh>),
    Atlas(Arc<AtlasBatch>),
    Triangles(TriangleBatch),
}

struct AtlasBatch {
    mesh: GlShapeMesh,
    source_pixels: Vec<[f32; 2]>,
    quad_slots: Vec<usize>,
}

struct TriangleBatch {
    mesh: GlShapeMesh,
    uvt: Vec<[f32; 3]>,
    vertices: Vec<usize>,
    sampler: Option<Sampler>,
}

#[derive(Clone, Copy)]
enum ShaderMeshAttributes<'a> {
    Atlas(&'a AtlasBatch),
    Triangles(&'a TriangleBatch),
}

impl ShaderMeshAttributes<'_> {
    fn value(self, uniforms: &Value, name: &str, components: usize, vertex: usize, component: usize) -> f32 {
        self.value_in(&uniforms[name], name, components, vertex, component)
    }

    /// As `value`, with the attribute's uniform value already found, so a mesh's vertices don't look it up again
    fn value_in(self, value: &Value, name: &str, components: usize, vertex: usize, component: usize) -> f32 {
        let slot = match self {
            Self::Atlas(atlas) => {
                if name == "a_openflQuadSource" { return atlas.source_pixels[vertex][component]; }
                atlas.quad_slots[vertex / 4] * 4 + [0, 1, 3, 2][vertex % 4]
            }
            Self::Triangles(triangles) => {
                if name == "a_openflTriangleUVT" { return triangles.uvt[vertex][component]; }
                triangles.vertices[vertex]
            }
        };
        shader_attribute_number(value, components, slot, component)
    }

    fn texture(self, input: Option<&Texture2D>) -> Option<Texture2D> {
        let Self::Triangles(triangles) = self else { return None; };
        let mut texture = input?.clone();
        texture.texture_fields_mut().sampler = triangles.sampler.clone()?;
        Some(texture)
    }
}

struct ShaderAttribute {
    name: String,
    location: u32,
    components: usize,
}

struct GlDisplayProgram {
    binding: GlShapeMeshBinding,
    // Each active uniform's name (as GL lists it, with "[0]" for an array), type and location
    uniforms: Vec<(String, u32, Option<glow::NativeUniformLocation>)>,
    // The location of every active uniform by name, an array's under its name with and without "[0]", found once
    // when the program is linked rather than asked of GL on each draw
    locations: HashMap<String, glow::NativeUniformLocation>,
    attributes: Vec<ShaderAttribute>,
    attribute_buffer: Option<glow::NativeBuffer>,
}

struct BrushCoordinates {
    width: f32,
    height: f32,
    x: [f32; 3],
    y: [f32; 3],
}

/// Small quad batches by their quads, in two generations: a batch found in the older one moves to the newer, and when
/// the newer fills the older is dropped. A frame's batches stay cached into the next frame however many there are
/// (HaxeFlixel draws one per graphic), while batches no longer drawn are let go.
#[derive(Default)]
struct AtlasBatchCache {
    current: HashMap<Vec<u64>, Arc<AtlasBatch>>,
    previous: HashMap<Vec<u64>, Arc<AtlasBatch>>,
}

impl AtlasBatchCache {
    const GENERATION: usize = 1024;

    fn get(&mut self, key: &Vec<u64>) -> Option<Arc<AtlasBatch>> {
        if let Some(batch) = self.current.get(key) { return Some(batch.clone()); }
        let (key, batch) = self.previous.remove_entry(key)?;
        self.insert(key, batch.clone());
        Some(batch)
    }

    fn insert(&mut self, key: Vec<u64>, batch: Arc<AtlasBatch>) {
        if self.current.len() >= Self::GENERATION {
            self.previous = std::mem::take(&mut self.current);
        }
        self.current.insert(key, batch);
    }

    fn clear(&mut self) {
        self.current.clear();
        self.previous.clear();
    }
}

thread_local! {
    static PROGRAMS: RefCell<HashMap<usize, HashMap<(SourceText, SourceText), Option<Arc<GlDisplayProgram>>>>> =
        RefCell::new(HashMap::new());
    static ATLAS_BATCHES: RefCell<AtlasBatchCache> = RefCell::new(AtlasBatchCache::default());
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_color(
    node: *const crate::FlightNode, present: bool,
    red: f32, green: f32, blue: f32, alpha: f32,
    red_offset: f32, green_offset: f32, blue_offset: f32, alpha_offset: f32,
) {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return };
    let adjustment = present.then(|| {
        let mut color = create_color_scale_bias();
        set_color_scale_bias(&mut color, red, green, blue, alpha, red_offset, green_offset, blue_offset, alpha_offset);
        let adjustment: AdjustmentRef =
            Arc::new(RwLock::new(flight_sdk::create_color_scale_bias_adjustment(&color)));
        Arc::new(RwLock::new(vec![adjustment]))
    });
    flight_sdk::set_node_color_adjustments(&node.node, adjustment);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_subtract(node: *const crate::FlightNode) {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return };
    let Some(view) = &node.node2d else { return };
    view.write().unwrap().node2d_fields_mut().blend_mode = Some("Subtract".to_owned());
}

// A shader's sources, parsed once when the shader first draws and kept for the process, so each draw sends only its
// uniforms, samplers and paint matrix. HaxeFlixel sets a shader on every quad batch, every frame.
struct ShaderSources {
    vertex: SourceText,
    fragment: SourceText,
    wgpu: Option<Arc<DisplaySource>>,
    atlas_vertex: Option<SourceText>,
    triangle_vertex: Option<SourceText>,
    wgpu_atlas: Option<Arc<DisplaySource>>,
    wgpu_triangles: Option<Arc<DisplaySource>>,
    // The shader's uniform names, in the order `openfl_desktop_tile_shader_values` reads their values, and its samplers
    uniform_names: Vec<String>,
    samplers: Vec<String>,
}

static SHADER_SOURCES: std::sync::Mutex<Vec<Arc<ShaderSources>>> = std::sync::Mutex::new(Vec::new());

/// Registers a shader's sources (JSON: vertex, fragment, wgpu, uniformNames and samplers, and for a paint atlasVertex,
/// triangleVertex, wgpuAtlas and wgpuTriangles) and returns the id `openfl_desktop_tile_shader` and
/// `openfl_desktop_tile_shader_values` take, or 0 when they cannot be read.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_shader_sources(data: *const u8, length: i32) -> i32 {
    if data.is_null() || length <= 0 { return 0; }
    let data = unsafe { std::slice::from_raw_parts(data, length as usize) };
    let Ok(value) = serde_json::from_slice::<Value>(data) else { return 0 };
    let (Some(vertex), Some(fragment)) = (value["vertex"].as_str(), value["fragment"].as_str()) else { return 0 };
    let sources = Arc::new(ShaderSources {
        vertex: SourceText::new(vertex),
        fragment: SourceText::new(fragment),
        wgpu: DisplaySource::from_json(&value["wgpu"]).map(Arc::new),
        atlas_vertex: value["atlasVertex"].as_str().map(SourceText::new),
        triangle_vertex: value["triangleVertex"].as_str().map(SourceText::new),
        wgpu_atlas: DisplaySource::from_json(&value["wgpuAtlas"]).map(Arc::new),
        wgpu_triangles: DisplaySource::from_json(&value["wgpuTriangles"]).map(Arc::new),
        uniform_names: json_strings(&value["uniformNames"]),
        samplers: json_strings(&value["samplers"]),
    });
    let Ok(mut registry) = SHADER_SOURCES.lock() else { return 0 };
    registry.push(sources);
    registry.len() as i32
}

/// Sets the node's shader from registered sources (`sources`, an id from `openfl_desktop_tile_shader_sources`) and this
/// draw's values (JSON: uniforms, samplers, and inverse for a paint), or removes it when `sources` is 0.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_shader(node: *const crate::FlightNode, sources: i32, data: *const u8, length: i32) {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return };
    if sources <= 0 {
        update_shader_binding(node, None);
        return;
    }
    let Some(sources) = SHADER_SOURCES.lock().ok().and_then(|registry| registry.get(sources as usize - 1).cloned()) else { return };
    if data.is_null() || length <= 0 { return; }
    let data = unsafe { std::slice::from_raw_parts(data, length as usize) };
    let Ok(value) = serde_json::from_slice::<Value>(data) else { return };
    let samplers: Vec<String> = value["samplers"].as_array().into_iter().flatten()
        .filter_map(|name| name.as_str().map(str::to_owned)).collect();
    let inputs = RwLock::new((0..samplers.len()).map(|_| None).collect());
    let paint = value["inverse"].as_array().filter(|values| values.len() == 6).map(|values| ShapeShaderPaint {
        inverse: std::array::from_fn(|i| values[i].as_f64().unwrap_or(0.0) as f32),
        atlas_vertex: sources.atlas_vertex.clone(),
        triangle_vertex: sources.triangle_vertex.clone(),
        wgpu_atlas: sources.wgpu_atlas.clone(),
        wgpu_triangles: sources.wgpu_triangles.clone(),
        meshes: RwLock::new(None),
    });
    update_shader_binding(node, Some(DisplayShader {
        vertex: sources.vertex.clone(), fragment: sources.fragment.clone(), wgpu: sources.wgpu.clone(),
        uniforms: value["uniforms"].clone(), samplers, inputs, paint,
    }));
}

/// Sets the node's shader from registered sources and this draw's values as numbers: 1 and the six paint inverse values
/// (a, b, c, d, tx, ty) or 0 for a tile, then for each registered uniform name its value count and values. A uniform
/// with no values is left out, one value is a number and more are an array, as the JSON `openfl_desktop_tile_shader`
/// takes would give them.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_shader_values(node: *const crate::FlightNode, sources: i32, data: *const f64, count: i32) {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return };
    if sources <= 0 || data.is_null() || count <= 0 { return; }
    let Some(sources) = SHADER_SOURCES.lock().ok().and_then(|registry| registry.get(sources as usize - 1).cloned()) else { return };
    // The caller's buffer need not be 8-byte aligned (hxcpp's Bytes are not), so the values are read one at a time
    let data: Vec<f64> = (0..count as usize).map(|index| unsafe { std::ptr::read_unaligned(data.add(index)) }).collect();
    let (inverse, mut rest) = match data.as_slice() {
        [flag, values @ ..] if *flag != 0.0 && values.len() >= 6 => (Some(std::array::from_fn(|i| values[i] as f32)), &values[6..]),
        [_, rest @ ..] => (None, rest),
        [] => return,
    };
    let mut uniforms = serde_json::Map::new();
    for name in &sources.uniform_names {
        let Some((&length, values)) = rest.split_first() else { break };
        let length = (length as usize).min(values.len());
        let (value, next) = values.split_at(length);
        rest = next;
        if name.is_empty() { continue; }
        match value {
            [] => (),
            [single] => { uniforms.insert(name.clone(), Value::from(*single)); }
            values => { uniforms.insert(name.clone(), Value::Array(values.iter().map(|&value| Value::from(value)).collect())); }
        }
    }
    let inputs = RwLock::new((0..sources.samplers.len()).map(|_| None).collect());
    let paint = inverse.map(|inverse| ShapeShaderPaint {
        inverse,
        atlas_vertex: sources.atlas_vertex.clone(),
        triangle_vertex: sources.triangle_vertex.clone(),
        wgpu_atlas: sources.wgpu_atlas.clone(),
        wgpu_triangles: sources.wgpu_triangles.clone(),
        meshes: RwLock::new(None),
    });
    update_shader_binding(node, Some(DisplayShader {
        vertex: sources.vertex.clone(), fragment: sources.fragment.clone(), wgpu: sources.wgpu.clone(),
        uniforms: if uniforms.is_empty() { Value::Null } else { Value::Object(uniforms) },
        samplers: sources.samplers.clone(), inputs, paint,
    }));
}

fn json_strings(value: &Value) -> Vec<String> {
    return value.as_array().into_iter().flatten().filter_map(|name| name.as_str().map(str::to_owned)).collect();
}

fn update_shader_binding(node: &crate::FlightNode, shader: Option<DisplayShader>) {
    if let Some(sprite) = crate::ffi_node_concrete::<Sprite>(node) {
        set_shader(&mut *sprite.write().unwrap(), shader);
    } else if let Some(shape) = crate::ffi_node_concrete::<Shape>(node) {
        set_shader(&mut *shape.write().unwrap(), shader);
    }
}

fn set_shader<T: Entity>(node: &mut T, shader: Option<DisplayShader>) {
    if let Some(shader) = shader {
        flight_sdk::attach_entity_binding(node, Box::new(shader));
    } else if flight_sdk::get_entity_binding_as::<DisplayShader, _>(node).is_some() {
        flight_sdk::detach_entity_binding(node);
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_copy_shape_shader(
    source: *const crate::FlightNode, target: *const crate::FlightNode,
) {
    let (Some(source), Some(target)) = (unsafe { crate::ffi_node_handle(source) }, unsafe { crate::ffi_node_handle(target) }) else { return };
    let (Some(source), Some(target)) = (crate::ffi_node_concrete::<Shape>(source), crate::ffi_node_concrete::<Shape>(target)) else { return };
    if Arc::ptr_eq(&source, &target) { return }
    let shader = {
        let source = source.read().unwrap();
        flight_sdk::get_entity_binding_as::<DisplayShader, _>(&*source).and_then(|shader| {
            let paint = shader.paint.as_ref()?;
            Some(DisplayShader {
                vertex: shader.vertex.clone(),
                fragment: shader.fragment.clone(),
                wgpu: shader.wgpu.clone(),
                uniforms: shader.uniforms.clone(),
                samplers: shader.samplers.clone(),
                inputs: RwLock::new(shader.inputs.read().unwrap().clone()),
                paint: Some(ShapeShaderPaint {
                    inverse: paint.inverse, atlas_vertex: paint.atlas_vertex.clone(),
                    triangle_vertex: paint.triangle_vertex.clone(), wgpu_atlas: paint.wgpu_atlas.clone(),
                    wgpu_triangles: paint.wgpu_triangles.clone(), meshes: RwLock::new(None),
                }),
            })
        })
    };
    set_shader(&mut *target.write().unwrap(), shader);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_shader_input(
    node: *const crate::FlightNode, index: i32, bitmap: *const flight_sdk::Ref<flight_sdk::Bitmap>, linear: bool,
) {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return };
    let texture = unsafe { bitmap.as_ref() }.map(|bitmap| {
        let mut texture = create_texture_2d();
        texture.texture_fields_mut().sampler = if linear { create_clamp_linear_sampler() } else { create_pixel_art_sampler() };
        texture.source = Some(bitmap.clone());
        texture
    });
    if let Some(sprite) = crate::ffi_node_concrete::<Sprite>(node) {
        set_shader_input(&*sprite.read().unwrap(), index, texture);
    } else if let Some(shape) = crate::ffi_node_concrete::<Shape>(node) {
        set_shader_input(&*shape.read().unwrap(), index, texture);
    }
}

fn set_shader_input<T: Entity>(node: &T, index: i32, texture: Option<Texture2D>) {
    let Some(shader) = flight_sdk::get_entity_binding_as::<DisplayShader, _>(node) else { return };
    if let Some(input) = shader.inputs.write().unwrap().get_mut(index as usize) {
        *input = texture;
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tiles_install_gl(state: *const GlRenderState) {
    let Some(state) = crate::ffi_resolve_sdl_gl_render_state(state) else { return };
    let state = unsafe { &mut *state };
    enable_gl_blend_mode_support(state);
    state.apply_blend_mode = Some(apply_openfl_gl_blend_mode);
    enable_gl_clip_support(state);
    register_gl_color_adjustment_material_feature(state);
    flight_sdk::register_node_renderer(state, flight_sdk::scene2d::SPRITE_KIND.to_owned(), &TILE_SPRITE_RENDERER);
    flight_sdk::register_node_renderer(state, SHAPE_KIND.to_owned(), &PAINTED_SHAPE_RENDERER);
    flight_sdk::register_node_renderer(state, TRIANGLE_BATCH_KIND.to_owned(), &GL_TRIANGLE_BATCH_RENDERER);
    register_gl_render_state_teardown(state, remove_programs);
}

fn apply_openfl_gl_blend_mode(state: &mut GlRenderState, mode: Option<&String>) {
    if mode.is_some_and(|mode| mode == "Subtract") {
        // Flight's GL blend registry has one equation and factor pair for both channels.
        unsafe {
            state.gl.blend_equation_separate(glow::FUNC_REVERSE_SUBTRACT, glow::FUNC_ADD);
            state.gl.blend_func_separate(glow::ONE, glow::ONE, glow::ZERO, glow::ONE);
        }
        state.context_state.runtime_state.borrow_mut().current_blend_signature = None;
    } else {
        flight_sdk::render_gl::contract::apply_gl_blend_mode(state, mode);
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tiles_install_wgpu(state: *mut WgpuRenderState) -> bool {
    let Some(_claim) = crate::ffi_claim_wgpu_render_state(state, true) else { return false };
    let state = unsafe { &mut *state };
    register_wgpu_blend_mode(
        state,
        "Subtract".to_owned(),
        create_wgpu_blend_realization(
            WgpuBlendFactor::One, WgpuBlendFactor::One, WgpuBlendOperation::ReverseSubtract,
            WgpuBlendFactor::Zero, WgpuBlendFactor::One, WgpuBlendOperation::Add,
        ),
    );
    flight_sdk::register_node_renderer(state, flight_sdk::scene2d::SPRITE_KIND.to_owned(), &WGPU_TILE_SPRITE_RENDERER);
    flight_sdk::register_node_renderer(state, SHAPE_KIND.to_owned(), &WGPU_PAINTED_SHAPE_RENDERER);
    register_wgpu_render_state_teardown(state, Arc::new(clear_wgpu_programs));
    true
}

static WGPU_TILE_SPRITE_RENDERER: NodeRenderer<WgpuRenderState> = NodeRenderer {
    format: WGPU_SPRITE_RENDERER.format,
    create_data: WGPU_SPRITE_RENDERER.create_data,
    destroy_data: WGPU_SPRITE_RENDERER.destroy_data,
    is_dirty: WGPU_SPRITE_RENDERER.is_dirty,
    submit: draw_wgpu_tile,
};

fn draw_wgpu_tile(state: &mut WgpuRenderState, proxy: &RenderProxy2D<WgpuRenderState>) {
    let runtime = get_wgpu_render_state_runtime(state);
    if runtime.render_pass.is_none() { return; }
    if !runtime.mask_write_mode && draw_wgpu_tile_shader(state, proxy) { return; }
    let bitmap = sprite_bitmap(proxy);
    if let Some(bitmap) = &bitmap { keep_unchanged_bitmap_upload(state, bitmap); }
    draw_wgpu_sprite(state, proxy);
    if let Some(bitmap) = &bitmap { remember_bitmap_upload(state, bitmap); }
}

// OpenFL content often rewrites a bitmap with the bytes it already held: a camera buffer cleared and
// redrawn each frame, say. Each rewrite advances the bitmap's version, and Flight then uploads it
// again. Keep a copy of the last two mid-sized sprite uploads, and when a changed version still holds
// the uploaded bytes, carry the cached texture forward to that version instead of uploading.
struct BitmapUpload {
    context: usize,
    id: u64,
    version: u32,
    width: u32,
    height: u32,
    alpha_type: flight_sdk::texture::AlphaType,
    pixels: Vec<u8>,
}

static BITMAP_UPLOADS: std::sync::Mutex<[Option<BitmapUpload>; 2]> = std::sync::Mutex::new([None, None]);

fn sprite_bitmap(proxy: &RenderProxy2D<WgpuRenderState>) -> Option<flight_sdk::texture::TextureSourceRef> {
    let source = proxy.source.read().unwrap();
    let texture = source.as_any().downcast_ref::<Sprite>()?.data.texture.clone()?;
    let texture = texture.read().unwrap();
    let bitmap = flight_sdk::texture::get_texture_source(&*texture)?;
    let is_bitmap = (&*bitmap.read().unwrap() as &dyn std::any::Any).is::<flight_sdk::Bitmap>();
    is_bitmap.then_some(bitmap)
}

fn with_bitmap_upload_entries(state: &WgpuRenderState, id: u64, mut visit: impl FnMut(&mut flight_sdk::render_wgpu::WgpuTextureEntry)) {
    let context = get_wgpu_render_state_runtime(state).context.read().unwrap();
    for cache in [
        &context.texture_source_premultiplied_texture_cache, &context.texture_source_premultiplied_srgb_texture_cache,
        &context.texture_source_straight_texture_cache, &context.texture_source_straight_srgb_texture_cache,
    ] {
        if let Some(entry) = cache.get(&id) { visit(&mut entry.write().unwrap()); }
    }
}

fn keep_unchanged_bitmap_upload(state: &WgpuRenderState, source: &flight_sdk::texture::TextureSourceRef) {
    let source = source.read().unwrap();
    let Some(bitmap) = (&*source as &dyn std::any::Any).downcast_ref::<flight_sdk::Bitmap>() else { return };
    let context = Arc::as_ptr(&get_wgpu_render_state_runtime(state).context) as *const () as usize;
    let id = flight_sdk::get_entity_id(bitmap);
    let mut uploads = BITMAP_UPLOADS.lock().unwrap();
    let Some(upload) = uploads.iter_mut().flatten().find(|upload| upload.context == context && upload.id == id) else { return };
    if upload.version == bitmap.version || upload.width != bitmap.width || upload.height != bitmap.height
        || upload.alpha_type != bitmap.alpha_type || upload.pixels.as_slice() != &*bitmap.data
    {
        return;
    }
    let (previous, current) = (upload.version, bitmap.version);
    with_bitmap_upload_entries(state, id, |entry| {
        if entry.version == Some(previous) { entry.version = Some(current); }
    });
    upload.version = current;
}

fn remember_bitmap_upload(state: &WgpuRenderState, source: &flight_sdk::texture::TextureSourceRef) {
    let source = source.read().unwrap();
    let Some(bitmap) = (&*source as &dyn std::any::Any).downcast_ref::<flight_sdk::Bitmap>() else { return };
    // Small uploads are cheap to repeat; very large ones are not worth a second copy in memory.
    if !(64 * 1024..=8 * 1024 * 1024).contains(&bitmap.data.len()) { return; }
    let context = Arc::as_ptr(&get_wgpu_render_state_runtime(state).context) as *const () as usize;
    let id = flight_sdk::get_entity_id(bitmap);
    let mut uploads = BITMAP_UPLOADS.lock().unwrap();
    let index = uploads.iter().position(|slot| slot.as_ref().is_some_and(|upload| upload.context == context && upload.id == id));
    if index.is_some_and(|index| uploads[index].as_ref().unwrap().version == bitmap.version) { return; }
    let mut uploaded = false;
    with_bitmap_upload_entries(state, id, |entry| uploaded |= entry.version == Some(bitmap.version));
    if !uploaded { return; }
    uploads.swap(0, index.unwrap_or(1));
    let mut pixels = uploads[0].take().map(|upload| upload.pixels).unwrap_or_default();
    pixels.clear();
    pixels.extend_from_slice(&bitmap.data);
    uploads[0] = Some(BitmapUpload {
        context, id, version: bitmap.version, width: bitmap.width, height: bitmap.height, alpha_type: bitmap.alpha_type, pixels,
    });
}

fn draw_wgpu_tile_shader(state: &mut WgpuRenderState, proxy: &RenderProxy2D<WgpuRenderState>) -> bool {
    let source = proxy.source.read().unwrap();
    let Some(sprite) = source.as_any().downcast_ref::<Sprite>() else { return false; };
    let Some(shader) = flight_sdk::get_entity_binding_as::<DisplayShader, _>(sprite) else { return false; };
    let Some(texture) = &sprite.data.texture else { return false; };
    let texture = texture.read().unwrap();
    let mut size = flight_sdk::create_vector2(0.0, 0.0);
    get_texture_view_size(&mut size, &*texture);
    if size.x <= 0.0 || size.y <= 0.0 { return false; }
    let inputs = shader.inputs.read().unwrap();
    let width = size.x as f32;
    let height = size.y as f32;
    let mesh = GlShapeMesh {
        vertices: vec![0.0, 0.0, width, 0.0, width, height, 0.0, height],
        indices: vec![0, 1, 2, 0, 2, 3], color: 0xffffffff, alpha: 1.0,
    };
    let mut uv = flight_sdk::create_matrix3();
    get_texture_uv_matrix(&mut uv, &*texture);
    let brush = BrushCoordinates {
        width: get_texture_width(&*texture) as f32,
        height: get_texture_height(&*texture) as f32,
        x: [(uv.m[0] / size.x) as f32, (uv.m[3] / size.y) as f32, uv.m[6] as f32],
        y: [(uv.m[1] / size.x) as f32, (uv.m[4] / size.y) as f32, uv.m[7] as f32],
    };
    draw_wgpu_shader_meshes(state, proxy, &[mesh], shader, &inputs, Some(&*texture), &brush, None)
}

static WGPU_PAINTED_SHAPE_RENDERER: NodeRenderer<WgpuRenderState> = NodeRenderer {
    format: WGPU_SHAPE_RENDERER.format,
    create_data: WGPU_SHAPE_RENDERER.create_data,
    destroy_data: WGPU_SHAPE_RENDERER.destroy_data,
    is_dirty: WGPU_SHAPE_RENDERER.is_dirty,
    submit: draw_wgpu_painted_shape,
};

fn draw_wgpu_painted_shape(state: &mut WgpuRenderState, proxy: &RenderProxy2D<WgpuRenderState>) {
    let runtime = get_wgpu_render_state_runtime(state);
    if runtime.render_pass.is_none() { return; }
    if runtime.mask_write_mode {
        draw_wgpu_shape(state, proxy);
        return;
    }
    let source = proxy.source.read().unwrap();
    let Some((shape, shader, paint)) = source.as_any().downcast_ref::<Shape>().and_then(|shape| {
        let shader = flight_sdk::get_entity_binding_as::<DisplayShader, _>(shape)?;
        Some((shape, shader, shader.paint.as_ref()?))
    }) else {
        // Scale9 targets keep their pixel-snapped raster rather than a tessellated mesh.
        let pixel_aligned = uses_scale9_raster(&*source);
        drop(source);
        if !pixel_aligned && draw_wgpu_mesh_shape(state, proxy) {
            record_graphics_draw(proxy, MESH_PATH);
        } else {
            if prepare_graphics_raster(&proxy.source, pixel_aligned) {
                draw_wgpu_raster_shape(state, proxy);
                record_graphics_draw(proxy, RASTER_PATH);
            }
        }
        return;
    };
    let meshes = shape_shader_meshes(shape, paint);
    let inputs = shader.inputs.read().unwrap();
    let texture = inputs.first().and_then(Option::as_ref);
    let brush = shape_shader_brush(paint, texture);
    let texture = texture.map(|texture| texture as &dyn TextureVariant);
    let mut drawn = false;
    for fill in &meshes.fills {
        let (fill, attributes) = match fill {
            ShaderFill::Geometry(fill) => (fill.as_slice(), None),
            ShaderFill::Atlas(atlas) => (std::slice::from_ref(&atlas.mesh), Some(ShaderMeshAttributes::Atlas(atlas))),
            ShaderFill::Triangles(triangles) => (std::slice::from_ref(&triangles.mesh), Some(ShaderMeshAttributes::Triangles(triangles))),
        };
        let sampled = attributes.and_then(|attributes| attributes.texture(inputs.first()?.as_ref()));
        let texture = sampled.as_ref().map(|sampled| sampled as &dyn TextureVariant).or(texture);
        drawn |= draw_wgpu_shader_meshes(state, proxy, fill, shader, &inputs, texture, &brush, attributes);
    }
    drop(inputs);
    drop(source);
    if drawn { record_graphics_draw(proxy, MESH_PATH); }
    if meshes.strokes.is_empty() { return; }
    let Some(data) = proxy.renderer_data.as_ref() else { return; };
    let mut data = data.write().unwrap();
    let Some(data) = get_wgpu_shape_data(&mut *data) else { return; };
    let strokes = meshes.wgpu_strokes.get_or_init(|| meshes.strokes.iter().map(|stroke| WgpuShapeMesh {
        vertices: stroke.vertices.clone(), indices: stroke.indices.clone(), color: stroke.color, alpha: stroke.alpha,
    }).collect());
    draw_wgpu_shape_meshes(state, proxy, strokes, &mut data.mesh_buffers);
    if !drawn { record_graphics_draw(proxy, MESH_PATH); }
}

fn draw_wgpu_shader_meshes(
    state: &mut WgpuRenderState,
    proxy: &RenderProxy2D<WgpuRenderState>,
    meshes: &[GlShapeMesh],
    shader: &DisplayShader,
    inputs: &[Option<Texture2D>],
    texture: Option<&dyn TextureVariant>,
    brush: &BrushCoordinates,
    attributes: Option<ShaderMeshAttributes<'_>>,
) -> bool {
    let display = match attributes {
        Some(ShaderMeshAttributes::Atlas(_)) => shader.paint.as_ref().and_then(|paint| paint.wgpu_atlas.as_ref()),
        Some(ShaderMeshAttributes::Triangles(_)) => shader.paint.as_ref().and_then(|paint| paint.wgpu_triangles.as_ref()),
        None => shader.wgpu.as_ref(),
    };
    let Some(display) = display else { return false; };
    let Some(pipeline) = get_pipeline(state, display, proxy.blend_mode.as_ref()) else { return false; };
    let premultiply = shader.paint.is_none() || attributes.is_some();
    let Some(textures) = display.textures.iter().map(|name| {
        let input = shader.samplers.iter().position(|sampler| sampler == name);
        let sampled = if input == Some(0) {
            texture
        } else {
            input.and_then(|index| inputs[index].as_ref()).map(|input| input as &dyn TextureVariant)
        };
        sampled_wgpu_texture(state, sampled.unwrap_or_else(|| transparent_shader_texture()), premultiply)
    }).collect::<Option<Vec<_>>>() else { return false; };

    let mut projection = [0.0_f32; 9];
    set_wgpu_matrix_from_transform(&mut projection, &proxy.transform_2d, &get_wgpu_render_pass_viewport(state));
    let texture_size = [brush.width, brush.height];
    let color = if premultiply { proxy.color_scale_bias.as_ref() } else { None };
    let (scale, bias) = color.map_or(([1.0; 4], [0.0; 4]), |color| (
        [color.red_scale, color.green_scale, color.blue_scale, color.alpha_scale],
        [color.red_bias, color.green_bias, color.blue_bias, color.alpha_bias],
    ));
    let uniform = |name: &str, index: usize| match name {
        "u_matrix" => f64::from(projection[index]),
        "u_brushX" => f64::from(brush.x[index]),
        "u_brushY" => f64::from(brush.y[index]),
        "u_color" => if index == 3 { f64::from(proxy.alpha) } else { 1.0 },
        "openfl_TextureSize" | "u_openflQuadTextureSize" => f64::from(texture_size[index]),
        "openfl_HasColorTransform" => if color.is_some() { 1.0 } else { 0.0 },
        "openfl_ColorMultiplier" | "openfl_ColorMultiplierv" => f64::from(scale[index]),
        "openfl_ColorOffset" => f64::from(bias[index]) * 255.0,
        "openfl_ColorOffsetv" => f64::from(bias[index]),
        _ => uniform_number(&shader.uniforms, name, index),
    };
    let attribute = |name: &str, components: usize, vertex: usize, component: usize| {
        if let Some(attributes) = attributes {
            attributes.value(&shader.uniforms, name, components, vertex, component)
        } else {
            shader_attribute_value(&shader.uniforms, name, components, vertex, component)
        }
    };
    for mesh in meshes {
        pipeline.draw(state, &mesh.vertices, &mesh.indices, &textures, uniform, attribute);
    }
    true
}

fn transparent_shader_texture() -> &'static dyn TextureVariant {
    static TRANSPARENT: OnceLock<Texture2D> = OnceLock::new();
    TRANSPARENT.get_or_init(|| {
        let mut texture = create_texture_2d();
        texture.source = Some(Arc::new(RwLock::new(flight_sdk::create_bitmap(1, 1, Some(0)))));
        texture
    })
}

fn sampled_wgpu_texture(
    state: &mut WgpuRenderState, texture: &dyn TextureVariant, premultiply: bool,
) -> Option<(wgpu::TextureView, wgpu::Sampler)> {
    let entry = resolve_wgpu_texture(state, texture, Some(premultiply), Some(flight_sdk::SCENE2D_WORKING_COLOR_SPACE))?;
    let entry = entry.read().unwrap();
    let sampler = &texture.texture_fields().sampler;
    let filter = |filter| match filter {
        TextureFilter::Nearest | TextureFilter::NearestMipmapNearest | TextureFilter::NearestMipmapLinear => wgpu::FilterMode::Nearest,
        _ => wgpu::FilterMode::Linear,
    };
    let mipmap = if sampler.mipmaps {
        match sampler.min_filter {
            TextureFilter::LinearMipmapNearest | TextureFilter::NearestMipmapNearest => Some(wgpu::MipmapFilterMode::Nearest),
            TextureFilter::LinearMipmapLinear | TextureFilter::NearestMipmapLinear => Some(wgpu::MipmapFilterMode::Linear),
            _ => None,
        }
    } else { None };
    let sampling = entry.sampler.clone().unwrap_or_else(|| get_wgpu_sampler(
        state, filter(sampler.min_filter), filter(sampler.mag_filter), sampler.wrap_u, sampler.wrap_v, mipmap, Some(sampler.anisotropy),
    ));
    Some((entry.view.clone(), sampling))
}

static TILE_SPRITE_RENDERER: NodeRenderer<GlRenderState> = NodeRenderer {
    format: GL_SPRITE_RENDERER.format,
    create_data: GL_SPRITE_RENDERER.create_data,
    destroy_data: GL_SPRITE_RENDERER.destroy_data,
    is_dirty: GL_SPRITE_RENDERER.is_dirty,
    submit: draw_tile,
};

fn draw_tile(state: &mut GlRenderState, proxy: &RenderProxy2D<GlRenderState>) {
    let source = proxy.source.read().unwrap();
    let Some(sprite) = source.as_any().downcast_ref::<Sprite>() else { return };
    let Some(shader) = flight_sdk::get_entity_binding_as::<DisplayShader, _>(sprite) else {
        drop(source);
        draw_gl_sprite(state, proxy);
        return;
    };
    let Some(texture) = &sprite.data.texture else { return };
    let texture = texture.read().unwrap();
    let bitmap_width = get_texture_width(&*texture) as f32;
    let bitmap_height = get_texture_height(&*texture) as f32;
    let mut size = flight_sdk::create_vector2(0.0, 0.0);
    get_texture_view_size(&mut size, &*texture);
    let (width, height) = (size.x as f32, size.y as f32);
    if width <= 0.0 || height <= 0.0 { return }
    let mut matrix = flight_sdk::create_matrix3();
    get_texture_uv_matrix(&mut matrix, &*texture);
    let uv = matrix.m.map(|value| value as f32);
    let brush = BrushCoordinates {
        width: bitmap_width, height: bitmap_height,
        x: [uv[0] / width, uv[3] / height, uv[6]],
        y: [uv[1] / width, uv[4] / height, uv[7]],
    };
    let mesh = GlShapeMesh {
        vertices: vec![0.0, 0.0, width, 0.0, 0.0, height, width, height],
        indices: vec![0, 1, 2, 2, 1, 3],
        color: 0xffffffff,
        alpha: 1.0,
    };
    let inputs = shader.inputs.read().unwrap();
    draw_shader_meshes(state, proxy, &[mesh], shader, &inputs, Some(&*texture), &brush, None);
}

static PAINTED_SHAPE_RENDERER: NodeRenderer<GlRenderState> = NodeRenderer {
    format: GL_SHAPE_RENDERER.format,
    create_data: GL_SHAPE_RENDERER.create_data,
    destroy_data: GL_SHAPE_RENDERER.destroy_data,
    is_dirty: GL_SHAPE_RENDERER.is_dirty,
    submit: draw_painted_shape,
};

fn draw_painted_shape(state: &mut GlRenderState, proxy: &RenderProxy2D<GlRenderState>) {
    let source = proxy.source.read().unwrap();
    let Some(shape) = source.as_any().downcast_ref::<Shape>() else { return };
    if let Some(batch) = flight_sdk::get_entity_binding_as::<ShapeTriangleBatch, _>(shape)
        && (batch.alpha == 1.0 || (proxy.color_scale_bias.is_none() && proxy.color_matrix.is_none()))
    {
        let mut draw = flight_sdk::create_render_proxy_2d(state, &batch.node);
        draw.transform_2d = proxy.transform_2d.clone();
        draw.clip_depth = proxy.clip_depth;
        draw.alpha = proxy.alpha * batch.alpha;
        draw.blend_mode = proxy.blend_mode.clone();
        draw.color_scale_bias = proxy.color_scale_bias.clone();
        draw.color_matrix = proxy.color_matrix;
        (GL_TRIANGLE_BATCH_RENDERER.submit)(state, &draw);
        drop(source);
        record_graphics_draw(proxy, MESH_PATH);
        return;
    }
    let Some(shader) = flight_sdk::get_entity_binding_as::<DisplayShader, _>(shape) else {
        // Scale9 targets keep their pixel-snapped raster rather than a tessellated mesh.
        let pixel_aligned = uses_scale9_raster(&*source);
        drop(source);
        if !pixel_aligned && draw_gl_mesh_shape(state, proxy) {
            record_graphics_draw(proxy, MESH_PATH);
        } else {
            if prepare_graphics_raster(&proxy.source, pixel_aligned) {
                draw_gl_raster_shape(state, proxy);
                record_graphics_draw(proxy, RASTER_PATH);
            }
        }
        return;
    };
    let Some(paint) = &shader.paint else { return };
    let meshes = shape_shader_meshes(shape, paint);
    let inputs = shader.inputs.read().unwrap();
    let texture = inputs.first().and_then(Option::as_ref);
    let brush = shape_shader_brush(paint, texture);
    let texture = texture.map(|texture| texture as &dyn TextureVariant);
    let mut drawn = false;
    for fill in &meshes.fills {
        let (fill, attributes) = match fill {
            ShaderFill::Geometry(fill) => (fill.as_slice(), None),
            ShaderFill::Atlas(atlas) => (std::slice::from_ref(&atlas.mesh), Some(ShaderMeshAttributes::Atlas(atlas))),
            ShaderFill::Triangles(triangles) => (std::slice::from_ref(&triangles.mesh), Some(ShaderMeshAttributes::Triangles(triangles))),
        };
        let sampled = attributes.and_then(|attributes| attributes.texture(inputs.first()?.as_ref()));
        let texture = sampled.as_ref().map(|sampled| sampled as &dyn TextureVariant).or(texture);
        drawn |= draw_shader_meshes(state, proxy, fill, shader, &inputs, texture, &brush, attributes);
    }
    drop(inputs);
    drop(source);
    draw_gl_shape_meshes(state, proxy, &meshes.strokes);
    if drawn || !meshes.strokes.is_empty() { record_graphics_draw(proxy, MESH_PATH); }
}

fn shape_shader_brush(paint: &ShapeShaderPaint, texture: Option<&Texture2D>) -> BrushCoordinates {
    let (width, height) = texture.map_or((1.0, 1.0), |texture| (
        (get_texture_width(texture) as f32).max(1.0),
        (get_texture_height(texture) as f32).max(1.0),
    ));
    let [a, b, c, d, tx, ty] = paint.inverse;
    BrushCoordinates { width, height, x: [a / width, c / width, tx / width], y: [b / height, d / height, ty / height] }
}

fn shape_shader_meshes(shape: &Shape, paint: &ShapeShaderPaint) -> Arc<ShapeShaderMeshes> {
    let revision = flight_sdk::get_node_local_content_revision(shape);
    let mut cached = paint.meshes.write().unwrap();
    if let Some(meshes) = cached.as_ref().filter(|meshes| meshes.revision == revision) {
        return meshes.clone();
    }
    let commands = &shape.data.commands;
    let mut fills = Vec::new();
    let mut active_fill = &[][..];
    let mut geometry = Vec::new();
    let mut atlas_quads = Vec::new();
    let mut remaining = commands.as_slice();
    while let [ShapeCommandToken::String(name), ShapeCommandToken::Number(length), payload @ ..] = remaining {
        let Some(args) = payload.get(..*length as usize) else { break };
        let record = &remaining[..2 + args.len()];
        remaining = &remaining[record.len()..];
        let quad = if paint.atlas_vertex.is_some() && name == "drawPath" {
            args.get(3).and_then(ShapeCommandToken::as_numbers)
        } else {
            None
        };
        if let Some(atlas) = quad.filter(|atlas| atlas.len() >= 10) {
            if geometry.len() > active_fill.len() {
                append_shader_geometry(&mut fills, &geometry);
                geometry.clear();
                geometry.extend_from_slice(active_fill);
            }
            if atlas_quads.len() == 16384 {
                append_shader_atlas(&mut fills, &mut atlas_quads);
            }
            atlas_quads.push(atlas.as_slice());
        } else {
            append_shader_atlas(&mut fills, &mut atlas_quads);
            if paint.triangle_vertex.is_some() && name == "drawTriangles"
                && !active_fill.is_empty()
                && let Some(uvt) = args.get(2).and_then(ShapeCommandToken::as_numbers)
            {
                if geometry.len() > active_fill.len() {
                    append_shader_geometry(&mut fills, &geometry);
                    geometry.clear();
                    geometry.extend_from_slice(active_fill);
                }
                let sampler = match active_fill.get(3) {
                    Some(ShapeCommandToken::Texture(texture)) => Some(texture.read().unwrap().texture_fields().sampler.clone()),
                    _ => None,
                };
                append_shader_triangles(&mut fills, args, uvt, sampler);
                continue;
            }
            match name.as_str() {
                "beginFill" => active_fill = record,
                "endFill" => active_fill = &[],
                _ => (),
            }
            geometry.extend_from_slice(record);
        }
    }
    append_shader_atlas(&mut fills, &mut atlas_quads);
    append_shader_geometry(&mut fills, &geometry);
    let mut expanded = Vec::new();
    let commands = shader_shape_geometry(commands, &mut expanded);
    let strokes = if let Some(outlines) = get_shape_stroke_outline_regions(commands) {
        outlines.into_iter().filter_map(tessellate_region).collect()
    } else {
        // The compact outline path defers closed strokes. Preserve their rings
        // with Flight's stroke tessellator while the shader handles the fill.
        get_shape_stroke_regions(commands).into_iter().flatten().filter_map(|region| {
            let mesh = flight_sdk::path::tessellate_stroke_path(&region.path.read().unwrap(), &region.style, None)?;
            colored_shape_mesh(mesh, region.color)
        }).collect()
    };
    let meshes = Arc::new(ShapeShaderMeshes {
        revision, fills, strokes, wgpu_strokes: OnceLock::new(),
    });
    *cached = Some(meshes.clone());
    meshes
}

fn append_shader_triangles(
    fills: &mut Vec<ShaderFill>, args: &[ShapeCommandToken], uvt: &[f64], sampler: Option<Sampler>,
) {
    let Some(positions) = args.first().and_then(ShapeCommandToken::as_numbers) else { return; };
    let count = positions.len() / 2;
    let stride = if uvt.len() >= count * 3 { 3 } else { 2 };
    let mut triangles = TriangleBatch::new(sampler);
    for_each_shape_triangle(args, |positions, offsets| {
        let [Some(a), Some(b), Some(c)] = offsets.map(|offset| {
            let start = offset / 2 * stride;
            let uv = uvt.get(start..start + stride)?;
            let [u, v, t] = [uv[0] as f32, uv[1] as f32, uv.get(2).copied().unwrap_or(1.0) as f32];
            (u.is_finite() && v.is_finite() && t.is_finite() && t != 0.0).then_some([u, v, t])
        }) else { return; };
        if triangles.vertices.len() + 3 > usize::from(u16::MAX) + 1 {
            let next = TriangleBatch::new(triangles.sampler.clone());
            fills.push(ShaderFill::Triangles(std::mem::replace(&mut triangles, next)));
        }
        for (offset, coordinates) in offsets.into_iter().zip([a, b, c]) {
            triangles.mesh.indices.push(triangles.vertices.len() as u16);
            triangles.mesh.vertices.extend([positions[offset] as f32, positions[offset + 1] as f32]);
            triangles.uvt.push(coordinates);
            triangles.vertices.push(offset / 2);
        }
    });
    if !triangles.vertices.is_empty() {
        fills.push(ShaderFill::Triangles(triangles));
    }
}

impl TriangleBatch {
    fn new(sampler: Option<Sampler>) -> Self {
        Self {
            mesh: GlShapeMesh { vertices: Vec::new(), indices: Vec::new(), color: 0xffffffff, alpha: 1.0 },
            uvt: Vec::new(), vertices: Vec::new(), sampler,
        }
    }
}

fn append_shader_atlas(fills: &mut Vec<ShaderFill>, quads: &mut Vec<&[f64]>) {
    if quads.is_empty() { return; }
    // Flixel records the same small batches again when it clears Graphics each frame.
    let cache_key = (quads.len() <= 128).then(|| {
        quads.iter().enumerate().flat_map(|(index, quad)| {
            quad[..10].iter().copied().chain([quad.get(12).copied().unwrap_or(index as f64)])
        }).map(f64::to_bits).collect::<Vec<_>>()
    });
    if let Some(cached) = cache_key.as_ref().and_then(|key| ATLAS_BATCHES.with_borrow_mut(|cache| cache.get(key))) {
        quads.clear();
        fills.push(ShaderFill::Atlas(cached));
        return;
    }
    let atlas = create_texture_atlas();
    let node = create_quad_batch();
    let mut quad_slots = Vec::with_capacity(quads.len());
    {
        let mut batch = node.write().unwrap();
        set_quad_batch_transform_type(&mut batch, QuadTransformType::Matrix3x2);
        resize_quad_batch(&mut batch, quads.len());
        let mut regions = atlas.write().unwrap();
        let mut region_ids = HashMap::new();
        for (index, quad) in quads.drain(..).enumerate() {
            let &[x, y, width, height, a, b, c, d, tx, ty, ..] = quad else { unreachable!() };
            let dimensions = [x as f32, y as f32, width as f32, height as f32];
            let id = *region_ids.entry(dimensions.map(f32::to_bits)).or_insert_with(|| {
                let id = regions.regions.len() as u16;
                let region = create_texture_atlas_region();
                {
                    let mut region = region.write().unwrap();
                    region.id = i32::from(id);
                    [region.x, region.y, region.width, region.height] = dimensions;
                }
                regions.regions.push(region);
                id
            });
            set_quad_batch_instance_matrix(&mut batch, index as i32, id, a, b, c, d, tx, ty);
            quad_slots.push(quad.get(12).map_or(index, |slot| *slot as usize));
        }
        batch.data.atlas = Some(atlas.clone());
    }
    let mut triangles = create_quad_batch_triangles();
    expand_quad_batch_triangles(&mut triangles, &node.read().unwrap());
    triangles.positions.truncate(triangles.vertex_count * 2);
    // Keep the reference diagonal and read shader attributes in their original corner order.
    let indices = (0..triangles.vertex_count / 4).flat_map(|quad| {
        let vertex = (quad * 4) as u16;
        [vertex, vertex + 1, vertex + 3, vertex + 3, vertex + 1, vertex + 2]
    }).collect();
    // Without a texture bound at expansion, the UVs still represent source pixels.
    let source_pixels = triangles.uvs.chunks_exact(3).take(triangles.vertex_count).map(|uv| [uv[0], uv[1]]).collect();
    let batch = Arc::new(AtlasBatch {
        mesh: GlShapeMesh { vertices: triangles.positions, indices, color: 0xffffffff, alpha: 1.0 },
        source_pixels,
        quad_slots,
    });
    if let Some(key) = cache_key {
        ATLAS_BATCHES.with_borrow_mut(|cache| cache.insert(key, batch.clone()));
    }
    fills.push(ShaderFill::Atlas(batch));
}

fn append_shader_geometry(fills: &mut Vec<ShaderFill>, commands: &[ShapeCommandToken]) {
    let mut expanded = Vec::new();
    let commands = shader_shape_geometry(commands, &mut expanded);
    let meshes: Vec<_> = get_shape_fill_regions(commands).into_iter().flatten().filter_map(|mut region| {
        // Shader paint supplies the fill opacity. The shape command supplies its contour.
        region.color |= 0xFF;
        tessellate_region(region)
    }).collect();
    if !meshes.is_empty() {
        fills.push(ShaderFill::Geometry(meshes));
    }
}

fn shader_shape_geometry<'a>(commands: &'a [ShapeCommandToken], expanded: &'a mut Vec<ShapeCommandToken>) -> &'a [ShapeCommandToken] {
    if !commands.iter().any(|token| token.as_str() == Some("drawTriangles")) { return commands; }
    expand_shape_draw_triangles_commands(expanded, commands);
    expanded
}

fn tessellate_region(region: ShapeFillRegion) -> Option<GlShapeMesh> {
    let mesh = flight_sdk::path::tessellate_path(&region.path.read().unwrap(), None);
    colored_shape_mesh(mesh, region.color)
}

// The packed 0xRRGGBBAA color carries the region's opacity, as Flight's own mesh renderer has it.
fn colored_shape_mesh(mesh: flight_sdk::path::PathMesh, color: u32) -> Option<GlShapeMesh> {
    Some(GlShapeMesh {
        vertices: mesh.vertices.into_iter().map(|value| value as f32).collect(),
        indices: mesh.indices.into_iter().map(u16::try_from).collect::<Result<_, _>>().ok()?,
        color,
        alpha: 1.0,
    })
}

fn draw_shader_meshes(
    state: &mut GlRenderState,
    proxy: &RenderProxy2D<GlRenderState>,
    meshes: &[GlShapeMesh],
    shader: &DisplayShader,
    inputs: &[Option<Texture2D>],
    texture: Option<&dyn TextureVariant>,
    brush: &BrushCoordinates,
    vertex_attributes: Option<ShaderMeshAttributes<'_>>,
) -> bool {
    if meshes.is_empty() { return false }
    let vertex = match vertex_attributes {
        Some(ShaderMeshAttributes::Atlas(_)) => shader.paint.as_ref().and_then(|paint| paint.atlas_vertex.as_ref()),
        Some(ShaderMeshAttributes::Triangles(_)) => shader.paint.as_ref().and_then(|paint| paint.triangle_vertex.as_ref()),
        None => Some(&shader.vertex),
    };
    let Some(program) = vertex.and_then(|vertex| get_program(state, vertex, &shader.fragment)) else { return false };
    let binding = &program.binding;
    let premultiply = vertex_attributes.is_some();
    flush_gl_quad_batch_writer(state);
    for (unit, input) in inputs.iter().enumerate().skip(1) {
        if !program.locations.contains_key(shader.samplers[unit].as_str()) { continue }
        unsafe { state.gl.active_texture(glow::TEXTURE0 + unit as u32) };
        bind_shader_texture(state, input.as_ref().map(|texture| texture as &dyn TextureVariant), premultiply);
    }
    unsafe { state.gl.active_texture(glow::TEXTURE0) };
    if !bind_shader_texture(state, texture, premultiply) && shader.paint.is_none() { return false }
    let attributes = vertex_attributes.and_then(|attributes| bind_shader_attributes(
        state, &program, attributes, meshes[0].vertices.len() / 2, &shader.uniforms,
    ));
    draw_gl_shape_mesh_batch(state, proxy, meshes, binding, Some(&|state| {
        let gl = &state.gl;
        let location = |name: &str| program.locations.get(name).cloned();
        unsafe {
            let primary_sampler = shader.samplers.first().map(String::as_str).unwrap_or("openfl_Texture");
            gl.uniform_1_i32(location(primary_sampler).as_ref(), 0);
            for (unit, sampler) in shader.samplers.iter().enumerate().skip(1) {
                gl.uniform_1_i32(location(sampler).as_ref(), unit as i32);
            }
            gl.uniform_2_f32(location("openfl_TextureSize").as_ref(), brush.width, brush.height);
            gl.uniform_2_f32(location("u_openflQuadTextureSize").as_ref(), brush.width, brush.height);
            gl.uniform_3_f32_slice(location("u_brushX").as_ref(), &brush.x);
            gl.uniform_3_f32_slice(location("u_brushY").as_ref(), &brush.y);
            let color = if shader.paint.is_none() || vertex_attributes.is_some() { proxy.color_scale_bias.as_ref() } else { None };
            gl.uniform_1_i32(location("openfl_HasColorTransform").as_ref(), i32::from(color.is_some()));
            let (scale, bias) = color.map_or(([1.0; 4], [0.0; 4]), |color| (
                [color.red_scale, color.green_scale, color.blue_scale, color.alpha_scale],
                [color.red_bias, color.green_bias, color.blue_bias, color.alpha_bias],
            ));
            gl.uniform_4_f32_slice(location("openfl_ColorMultiplierv").as_ref(), &scale);
            gl.uniform_4_f32_slice(location("openfl_ColorOffsetv").as_ref(), &bias);
            gl.uniform_4_f32_slice(location("openfl_ColorMultiplier").as_ref(), &scale);
            gl.uniform_4_f32_slice(location("openfl_ColorOffset").as_ref(), &bias.map(|channel| channel * 255.0));
            for (name, kind, uniform) in &program.uniforms {
                let key = name.strip_suffix("[0]").unwrap_or(name);
                if key == "openfl_TextureSize" { continue }
                let Some(value) = shader.uniforms.get(key) else { continue };
                let Some(uniform) = uniform else { continue };
                apply_uniform(gl, uniform, *kind, value);
            }
        }
    }));
    if let Some((previous_vao, previous_buffer)) = attributes {
        unsafe {
            for attribute in &program.attributes {
                state.gl.disable_vertex_attrib_array(attribute.location);
            }
            state.gl.bind_vertex_array(previous_vao);
            state.gl.bind_buffer(glow::ARRAY_BUFFER, previous_buffer);
        }
    }
    true
}

fn bind_shader_attributes(
    state: &GlRenderState, program: &GlDisplayProgram, attributes: ShaderMeshAttributes<'_>,
    vertices: usize, uniforms: &Value,
) -> Option<(Option<glow::NativeVertexArray>, Option<glow::NativeBuffer>)> {
    let buffer = program.attribute_buffer?;
    let stride = program.attributes.iter().map(|attribute| attribute.components).sum::<usize>() * 4;
    let mut data = Vec::with_capacity(vertices * stride);
    let values: Vec<&Value> = program.attributes.iter().map(|attribute| &uniforms[attribute.name.as_str()]).collect();
    for vertex in 0..vertices {
        for (attribute, uniform) in program.attributes.iter().zip(&values) {
            for component in 0..attribute.components {
                let value = attributes.value_in(uniform, &attribute.name, attribute.components, vertex, component);
                data.extend(value.to_ne_bytes());
            }
        }
    }
    let gl = &state.gl;
    unsafe {
        let previous_vao = gl.get_parameter_vertex_array(glow::VERTEX_ARRAY_BINDING);
        let previous_buffer = gl.get_parameter_buffer(glow::ARRAY_BUFFER_BINDING);
        gl.bind_vertex_array(Some(program.binding.vertex_array));
        gl.bind_buffer(glow::ARRAY_BUFFER, Some(buffer));
        gl.buffer_data_u8_slice(glow::ARRAY_BUFFER, &data, glow::STREAM_DRAW);
        let mut offset = 0;
        for attribute in &program.attributes {
            gl.enable_vertex_attrib_array(attribute.location);
            gl.vertex_attrib_pointer_f32(attribute.location, attribute.components as i32, glow::FLOAT, false, stride as i32, offset);
            offset += attribute.components as i32 * 4;
        }
        Some((previous_vao, previous_buffer))
    }
}

fn shader_attribute_value(uniforms: &Value, name: &str, components: usize, vertex: usize, component: usize) -> f32 {
    shader_attribute_number(&uniforms[name], components, vertex, component)
}

fn shader_attribute_number(value: &Value, components: usize, vertex: usize, component: usize) -> f32 {
    let number = if let Some(values) = value.as_array() {
        let start = if values.len() > components { components * vertex } else { 0 };
        values.get(start + component).and_then(Value::as_f64)
    } else {
        value.as_f64().filter(|_| component == 0)
    };
    number.map_or(if component == 3 { 1.0 } else { 0.0 }, |number| number as f32)
}

fn bind_shader_texture(state: &mut GlRenderState, texture: Option<&dyn TextureVariant>, premultiply: bool) -> bool {
    if let Some(texture) = texture
        && resolve_gl_texture(state, texture, Some(premultiply), Some(flight_sdk::SCENE2D_WORKING_COLOR_SPACE)).is_some() {
        return true;
    }
    bind_gl_texture_realization(state, None);
    false
}

fn get_program(state: &GlRenderState, vertex: &SourceText, fragment: &SourceText) -> Option<Arc<GlDisplayProgram>> {
    PROGRAMS.with_borrow_mut(|programs| {
        let bindings = programs.entry(state as *const GlRenderState as usize).or_default();
        bindings.entry((vertex.clone(), fragment.clone())).or_insert_with(|| {
            let stock = ensure_gl_shape_mesh_program(state);
            let gl = &state.gl;
            let (vertex, fragment) = (vertex.as_str(), fragment.as_str());
            let program = create_gl_program(gl, &native_glsl_source(vertex),
                &native_glsl_source(fragment), Some("OpenFL display shader"))
                .inspect_err(|message| eprintln!("{message}")).ok()?;
            unsafe {
                let binding = GlShapeMeshBinding {
                    program,
                    position_location: gl.get_attrib_location(program, "a_position").unwrap_or(0),
                    matrix_location: gl.get_uniform_location(program, "u_matrix"),
                    color_location: gl.get_uniform_location(program, "u_color"),
                    ..stock
                };
                let uniforms: Vec<_> = (0..gl.get_active_uniforms(program)).filter_map(|index| {
                    let uniform = gl.get_active_uniform(program, index)?;
                    let location = gl.get_uniform_location(program, &uniform.name);
                    Some((uniform.name, uniform.utype, location))
                }).collect();
                let mut locations = HashMap::new();
                for (name, _, location) in &uniforms {
                    let Some(location) = location else { continue };
                    if let Some(base) = name.strip_suffix("[0]") { locations.insert(base.to_owned(), location.clone()); }
                    locations.insert(name.clone(), location.clone());
                }
                let mut attributes = Vec::new();
                if vertex.contains("a_openflQuadSource") || vertex.contains("a_openflTriangleUVT") {
                    for index in 0..gl.get_active_attributes(program) {
                        let Some(attribute) = gl.get_active_attribute(program, index) else { continue };
                        if attribute.name == "a_position" { continue; }
                        let components = match attribute.atype {
                            glow::FLOAT => 1,
                            glow::FLOAT_VEC2 => 2,
                            glow::FLOAT_VEC3 => 3,
                            glow::FLOAT_VEC4 => 4,
                            _ => continue,
                        };
                        let Some(location) = gl.get_attrib_location(program, &attribute.name) else { continue };
                        attributes.push(ShaderAttribute { name: attribute.name, location, components });
                    }
                }
                let attribute_buffer = if attributes.is_empty() { None } else { gl.create_buffer().ok() };
                Some(Arc::new(GlDisplayProgram { binding, uniforms, locations, attributes, attribute_buffer }))
            }
        }).clone()
    })
}

fn remove_programs(state: &mut GlRenderState) {
    ATLAS_BATCHES.with_borrow_mut(|cache| cache.clear());
    let bindings = PROGRAMS.with_borrow_mut(|programs| programs.remove(&(state as *const GlRenderState as usize)));
    if let Some(bindings) = bindings {
        for binding in bindings.into_values().flatten() {
            unsafe {
                if let Some(buffer) = binding.attribute_buffer {
                    state.gl.delete_buffer(buffer);
                }
                state.gl.delete_program(binding.binding.program);
            }
        }
    }
}
