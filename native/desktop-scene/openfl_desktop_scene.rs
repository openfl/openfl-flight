use std::cell::{Cell, RefCell};
use std::collections::HashMap;
use std::ffi::c_void;
use std::num::NonZeroU32;

use flight_sdk::render_gl::{
    GlRenderState, bind_gl_bitmap_texture, bind_gl_texture_realization, create_gl_program,
    native_glsl_source, register_gl_render_state_teardown, with_gl_render_state,
};
use flight_sdk::scene2d::contract::{DisplayObject, create_node2d, publish_node2d};
use flight_sdk::scene2d_gl::contract::flush_gl_quad_batch_writer;
use flight_sdk::texture::{TextureColorSpace, TextureWrap, create_clamp_linear_sampler, create_pixel_art_sampler};
use flight_sdk::{
    Matrix, NodeRef, NodeRenderer, RenderProxy2D, create_matrix, get_node_children,
    get_node_world_matrix, get_render_proxy_cache, inverse_matrix, multiply_matrix,
};
use glow::HasContext;
use serde_json::Value;

const RENDER_EVENT_KIND: &str = "openfl-render-event";
type RenderCallback = unsafe extern "C" fn(*mut c_void, i32, *const f64);
type CachedRenderCallback = unsafe extern "C" fn(*mut c_void, i32, *const f64) -> bool;
type RenderPrograms = HashMap<(String, String), glow::NativeProgram>;

#[derive(Clone, Copy)]
enum RenderDispatch {
    Direct(RenderCallback, *mut c_void),
    Cached(CachedRenderCallback, *mut c_void),
}

thread_local! {
    static RENDER_CALLBACK: Cell<Option<RenderDispatch>> = const { Cell::new(None) };
    static RENDER_SHADER_STATE: Cell<*const GlRenderState> = const { Cell::new(std::ptr::null()) };
    static RENDER_PROGRAMS: RefCell<HashMap<usize, RenderPrograms>> = RefCell::new(HashMap::new());
    static RENDER_EVENT_SCENE_TRANSFORM: RefCell<Option<Matrix>> = const { RefCell::new(None) };
    static RENDER_EVENT_BAKE: Cell<u64> = const { Cell::new(0) };
    static RENDER_EVENT_FAILED: Cell<bool> = const { Cell::new(false) };
}

unsafe extern "C" {
    #[link_name = "flight_render_gl_scene2d"]
    fn draw_gl_scene(state: *mut c_void, proxies: *mut c_void, pass: *mut c_void,
        root: *const crate::FlightNode, transform: *mut c_void);
}

/// Returns an owned node handle to the root of an existing Flight Scene2D.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_scene_root(scene: *const c_void) -> *mut crate::FlightNode {
    let Some(scene) = (unsafe { scene.cast::<flight_sdk::Ref<flight_sdk::Scene2D>>().as_ref() }) else {
        return std::ptr::null_mut();
    };
    let Ok(scene) = scene.read() else { return std::ptr::null_mut() };
    return Box::into_raw(Box::new(crate::ffi_node_from_node2d_ref(scene.root.clone())));
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_scene_clear(argb: u32) -> *mut flight_sdk::RenderTargetClear {
    let color = [16, 8, 0, 24].map(|shift| ((argb >> shift) & 0xff) as f32 / 255.0);
    Box::into_raw(Box::new(flight_sdk::RenderTargetClear { color: Some(color), ..Default::default() }))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_scene_clear_free(clear: *mut flight_sdk::RenderTargetClear) {
    if !clear.is_null() {
        drop(unsafe { Box::from_raw(clear) });
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_render_event_create(id: i32) -> *mut crate::FlightNode {
    let mut marker: DisplayObject = create_node2d(RENDER_EVENT_KIND.to_owned(), None);
    flight_sdk::attach_entity_binding(&mut marker, Box::new(id));
    Box::into_raw(Box::new(crate::ffi_node_from_concrete_2d(publish_node2d(marker))))
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_render_event_install(state: *const GlRenderState) -> bool {
    let Some(state) = crate::ffi_resolve_sdl_gl_render_state(state) else { return false; };
    let state = unsafe { &mut *state };
    flight_sdk::register_node_renderer(state, RENDER_EVENT_KIND.to_owned(), &RENDER_EVENT_RENDERER);
    register_gl_render_state_teardown(state, close_render_programs);
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_render_event_draw(
    state: *mut c_void, proxies: *mut c_void, pass: *mut c_void, root: *const crate::FlightNode,
    transform: *mut c_void, callback: RenderCallback, context: *mut c_void,
) {
    // The closure belongs to the synchronous caller and never lives on the native scene.
    let previous = RENDER_CALLBACK.replace(Some(RenderDispatch::Direct(callback, context)));
    unsafe { draw_gl_scene(state, proxies, pass, root, transform); }
    RENDER_CALLBACK.set(previous);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_render_event_draw_cached(
    filters: *mut c_void, state: *mut c_void, proxies: *mut c_void, pass: *mut c_void,
    root: *const crate::FlightNode, transform: *mut c_void, callback: CachedRenderCallback, context: *mut c_void,
) -> bool {
    let matrix = unsafe { transform.cast::<Matrix>().as_ref() }.cloned();
    let previous_transform = RENDER_EVENT_SCENE_TRANSFORM.replace(matrix);
    let previous_bake = RENDER_EVENT_BAKE.replace(0);
    let previous_callback = RENDER_CALLBACK.replace(Some(RenderDispatch::Cached(callback, context)));
    let previous_failure = RENDER_EVENT_FAILED.replace(false);
    let rendered = unsafe { crate::openfl_desktop_filters::with_deferred_gl_bakes(filters, || {
        draw_gl_scene(state, proxies, pass, root, transform);
    }) };
    let failed = RENDER_EVENT_FAILED.replace(previous_failure);
    RENDER_CALLBACK.set(previous_callback);
    RENDER_EVENT_BAKE.set(previous_bake);
    RENDER_EVENT_SCENE_TRANSFORM.replace(previous_transform);
    rendered && !failed
}

pub(crate) fn with_render_event_bake<T>(id: u64, bake: impl FnOnce() -> T) -> T {
    let previous = RENDER_EVENT_BAKE.replace(id);
    let result = bake();
    RENDER_EVENT_BAKE.set(previous);
    result
}

pub(crate) fn render_event_failed() -> bool { RENDER_EVENT_FAILED.get() }

static RENDER_EVENT_RENDERER: NodeRenderer<GlRenderState> = NodeRenderer {
    format: None,
    create_data: flight_sdk::render::contract::noop_renderer_data,
    destroy_data: None,
    is_dirty: None,
    submit: submit_render_event,
};

fn submit_render_event(state: &mut GlRenderState, proxy: &RenderProxy2D<GlRenderState>) {
    let Some(id) = marker_id(&proxy.proxy.source) else { return; };
    dispatch_render_event(state, &proxy.proxy.source, id, &proxy.transform_2d);
}

pub(crate) fn dispatch_cached_render_event(state: &mut GlRenderState, proxy: &RenderProxy2D<GlRenderState>) {
    if RENDER_CALLBACK.get().is_none() { return; }
    let mut children = Vec::new();
    get_node_children(&mut children, &proxy.proxy.source);
    let Some(id) = children.iter().find_map(marker_id) else { return; };
    let Some(cache) = get_render_proxy_cache(state, &proxy.proxy.source) else { return; };
    let mut unplace = create_matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0);
    if !inverse_matrix(&mut unplace, &cache.read().unwrap().transform) { return; }
    let mut matrix = unplace.clone();
    multiply_matrix(&mut matrix, &proxy.transform_2d, &unplace);
    dispatch_render_event(state, &proxy.proxy.source, id, &matrix);
}

fn marker_id(node: &NodeRef) -> Option<i32> {
    let source = node.read().unwrap();
    let marker = source.as_any().downcast_ref::<DisplayObject>()?;
    flight_sdk::get_entity_binding_as::<i32, _>(marker).copied()
}

fn dispatch_render_event(state: &mut GlRenderState, node: &NodeRef, id: i32, matrix: &Matrix) {
    let Some(callback) = RENDER_CALLBACK.get() else { return; };
    if RENDER_EVENT_FAILED.get() { return; }
    let cache = RENDER_EVENT_BAKE.get();
    let mut event = matrix.clone();
    let mut projection = create_matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0);
    if cache != 0 {
        let world = get_node_world_matrix(node);
        RENDER_EVENT_SCENE_TRANSFORM.with_borrow(|transform| {
            if let Some(transform) = transform {
                multiply_matrix(&mut event, transform, &world);
            } else {
                event = world;
            }
        });
        // The event reports stage coordinates, while shader projection targets the cache texture.
        let mut inverse = projection.clone();
        if inverse_matrix(&mut inverse, &event) { multiply_matrix(&mut projection, matrix, &inverse); }
    }
    let values = [event.a, event.b, event.c, event.d, event.tx, event.ty,
        projection.a, projection.b, projection.c, projection.d, projection.tx, projection.ty, cache as f64];
    flush_gl_quad_batch_writer(state);
    with_gl_render_state(state, |state| {
        let previous = RENDER_SHADER_STATE.replace(state);
        unsafe {
            match callback {
                RenderDispatch::Direct(callback, context) => callback(context, id, values.as_ptr()),
                RenderDispatch::Cached(callback, context) => {
                    if !callback(context, id, values.as_ptr()) { RENDER_EVENT_FAILED.set(true); }
                }
            }
        }
        RENDER_SHADER_STATE.set(previous);
    });
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_render_shader_program(source: *const u8, length: i32) -> i32 {
    let Some(state) = (unsafe { RENDER_SHADER_STATE.get().as_ref() }) else { return 0; };
    let Some(source) = (unsafe { read_render_shader_json(source, length) }) else { return 0; };
    let (Some(vertex), Some(fragment)) = (source["vertex"].as_str(), source["fragment"].as_str()) else { return 0; };
    let key = (vertex.to_owned(), fragment.to_owned());
    RENDER_PROGRAMS.with_borrow_mut(|programs| {
        let programs = programs.entry(state as *const GlRenderState as usize).or_default();
        if let Some(program) = programs.get(&key) {
            return program.0.get() as i32;
        }
        let program = if state.gl.version().is_embedded {
            create_gl_program(&state.gl, vertex, fragment, Some("OpenFL RenderEvent shader"))
        } else {
            create_gl_program(&state.gl, &native_glsl_source(vertex), &native_glsl_source(fragment), Some("OpenFL RenderEvent shader"))
        };
        let Ok(program) = program.inspect_err(|error| eprintln!("{error}")) else { return 0; };
        programs.insert(key, program);
        program.0.get() as i32
    })
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_render_shader_parameters(program: i32, data: *const u8, length: i32) -> bool {
    let Some(state) = (unsafe { RENDER_SHADER_STATE.get().as_ref() }) else { return false; };
    let Some(program) = NonZeroU32::new(program as u32).map(glow::NativeProgram) else { return false; };
    let Some(data) = (unsafe { read_render_shader_json(data, length) }) else { return false; };
    let gl = &state.gl;
    unsafe {
        gl.use_program(Some(program));
        for index in 0..gl.get_active_uniforms(program) {
            let Some(uniform) = gl.get_active_uniform(program, index) else { continue; };
            let name = uniform.name.strip_suffix("[0]").unwrap_or(&uniform.name);
            let Some(value) = data["uniforms"].get(name) else { continue; };
            let Some(location) = gl.get_uniform_location(program, &uniform.name) else { continue; };
            apply_uniform(gl, &location, uniform.utype, value);
        }
        for attribute in data["attributes"].as_array().into_iter().flatten() {
            let Some(index) = attribute["index"].as_u64().and_then(|index| u32::try_from(index).ok()) else { continue; };
            if let Some(values) = attribute["value"].as_array() {
                let value: [f32; 4] = std::array::from_fn(|component| {
                    values.get(component).and_then(Value::as_f64).map(|value| value as f32)
                        .unwrap_or(if component == 3 { 1.0 } else { 0.0 })
                });
                gl.disable_vertex_attrib_array(index);
                gl.vertex_attrib_4_f32_slice(index, &value);
            } else {
                gl.enable_vertex_attrib_array(index);
            }
        }
    }
    true
}

pub(super) fn apply_uniform(gl: &glow::Context, location: &glow::NativeUniformLocation, kind: u32, value: &Value) {
    let values: Vec<f64> = if let Some(values) = value.as_array() {
        values.iter().filter_map(Value::as_f64).collect()
    } else {
        value.as_f64().into_iter().collect()
    };
    if values.is_empty() { return; }
    let float = || values.iter().map(|value| *value as f32).collect::<Vec<_>>();
    let integer = || values.iter().map(|value| *value as i32).collect::<Vec<_>>();
    let location = Some(location);
    unsafe {
        match kind {
            glow::FLOAT => gl.uniform_1_f32_slice(location, &float()),
            glow::FLOAT_VEC2 => gl.uniform_2_f32_slice(location, &float()),
            glow::FLOAT_VEC3 => gl.uniform_3_f32_slice(location, &float()),
            glow::FLOAT_VEC4 => gl.uniform_4_f32_slice(location, &float()),
            glow::FLOAT_MAT2 => gl.uniform_matrix_2_f32_slice(location, false, &float()),
            glow::FLOAT_MAT3 => gl.uniform_matrix_3_f32_slice(location, false, &float()),
            glow::FLOAT_MAT4 => gl.uniform_matrix_4_f32_slice(location, false, &float()),
            glow::INT | glow::BOOL | glow::SAMPLER_2D | glow::SAMPLER_CUBE => gl.uniform_1_i32_slice(location, &integer()),
            glow::INT_VEC2 | glow::BOOL_VEC2 => gl.uniform_2_i32_slice(location, &integer()),
            glow::INT_VEC3 | glow::BOOL_VEC3 => gl.uniform_3_i32_slice(location, &integer()),
            glow::INT_VEC4 | glow::BOOL_VEC4 => gl.uniform_4_i32_slice(location, &integer()),
            _ => (),
        }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_render_shader_texture(
    bitmap: *const flight_sdk::Ref<flight_sdk::Bitmap>, unit: i32, smooth: bool, repeat: bool,
) -> bool {
    let Some(state) = (unsafe { RENDER_SHADER_STATE.get().as_ref() }) else { return false; };
    let units = unsafe { state.gl.get_parameter_i32(glow::MAX_COMBINED_TEXTURE_IMAGE_UNITS) };
    if unit < 0 || unit >= units { return false; }
    unsafe { state.gl.active_texture(glow::TEXTURE0 + unit as u32); }
    let Some(bitmap) = (unsafe { bitmap.as_ref() }) else {
        bind_gl_texture_realization(state, None);
        return true;
    };
    let Ok(bitmap) = bitmap.read() else { return false; };
    let mut sampler = if smooth { create_clamp_linear_sampler() } else { create_pixel_art_sampler() };
    if repeat {
        sampler.wrap_u = TextureWrap::Repeat;
        sampler.wrap_v = TextureWrap::Repeat;
    }
    // OpenFL's GL shaders sample normalized bitmap bytes without automatic sRGB decoding.
    bind_gl_bitmap_texture(state, &bitmap, Some(&sampler), Some(smooth), true, TextureColorSpace::Linear).is_ok()
}

unsafe fn read_render_shader_json(data: *const u8, length: i32) -> Option<Value> {
    if data.is_null() || length <= 0 { return None; }
    serde_json::from_slice(unsafe { std::slice::from_raw_parts(data, length as usize) }).ok()
}

fn close_render_programs(state: &mut GlRenderState) {
    let programs = RENDER_PROGRAMS.with_borrow_mut(|programs| programs.remove(&(state as *const GlRenderState as usize)));
    if let Some(programs) = programs {
        for program in programs.into_values() {
            unsafe { state.gl.delete_program(program) };
        }
    }
}
