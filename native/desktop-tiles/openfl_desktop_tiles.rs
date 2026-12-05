use std::cell::RefCell;
use std::collections::HashMap;
use std::future::Future;
use std::sync::{Arc, OnceLock, RwLock};
use std::task::{Context, Poll, Waker};

use flight_sdk::materials::color_scale_bias::{create_color_scale_bias, set_color_scale_bias};
use flight_sdk::node::contract::AdjustmentRef;
use flight_sdk::render_gl::*;
use flight_sdk::render_wgpu::{
    WgpuRenderState, get_wgpu_render_pass_viewport, get_wgpu_render_state_runtime, get_wgpu_sampler,
    register_wgpu_render_state_teardown, resolve_wgpu_texture, set_wgpu_matrix_from_transform,
};
use flight_sdk::scene2d::Sprite;
use flight_sdk::scene2d_gl::contract::*;
use flight_sdk::scene2d_wgpu::contract::{WGPU_SPRITE_RENDERER, draw_wgpu_sprite};
use flight_sdk::shape::{get_shape_fill_regions, get_shape_stroke_outline_regions, Shape, ShapeFillRegion};
use flight_sdk::shape::contract::SHAPE_KIND;
use flight_sdk::texture::*;
use flight_sdk::{Entity, NodeRenderer, RenderProxy2D};
use glow::HasContext;
use serde_json::Value;

use crate::openfl_desktop_wgpu_display::{DisplaySource, clear_programs as clear_wgpu_programs, get_pipeline};
use crate::openfl_desktop_wgpu_filter::uniform_number;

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

struct DisplayShader {
    vertex: String,
    fragment: String,
    wgpu: Option<Arc<DisplaySource>>,
    uniforms: Value,
    samplers: Vec<String>,
    inputs: RwLock<Vec<Option<Texture2D>>>,
    paint: Option<ShapeShaderPaint>,
}

struct ShapeShaderPaint {
    inverse: [f32; 6],
    meshes: RwLock<Option<Arc<ShapeShaderMeshes>>>,
}

struct ShapeShaderMeshes {
    revision: u32,
    fills: Vec<GlShapeMesh>,
    strokes: Vec<GlShapeMesh>,
}

struct BrushCoordinates {
    width: f32,
    height: f32,
    x: [f32; 3],
    y: [f32; 3],
}

thread_local! {
    static PROGRAMS: RefCell<HashMap<usize, HashMap<(String, String), Option<GlShapeMeshBinding>>>> =
        RefCell::new(HashMap::new());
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
    view.write().unwrap().node2d_fields_mut().blend_mode = Some("subtract".to_owned());
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_shader(node: *const crate::FlightNode, data: *const u8, length: i32) {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return };
    if data.is_null() || length <= 0 {
        update_shader_binding(node, None);
        return;
    }
    let data = unsafe { std::slice::from_raw_parts(data, length as usize) };
    let Ok(value) = serde_json::from_slice::<Value>(data) else { return };
    let (Some(vertex), Some(fragment)) = (value["vertex"].as_str(), value["fragment"].as_str()) else { return };
    let samplers: Vec<String> = value["samplers"].as_array().into_iter().flatten()
        .filter_map(|name| name.as_str().map(str::to_owned)).collect();
    let inputs = RwLock::new((0..samplers.len()).map(|_| None).collect());
    let paint = value["inverse"].as_array().filter(|values| values.len() == 6).map(|values| ShapeShaderPaint {
        inverse: std::array::from_fn(|i| values[i].as_f64().unwrap_or(0.0) as f32),
        meshes: RwLock::new(None),
    });
    update_shader_binding(node, Some(DisplayShader {
        vertex: vertex.to_owned(), fragment: fragment.to_owned(), wgpu: DisplaySource::from_json(&value["wgpu"]).map(Arc::new),
        uniforms: value["uniforms"].clone(), samplers, inputs, paint,
    }));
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
                paint: Some(ShapeShaderPaint { inverse: paint.inverse, meshes: RwLock::new(None) }),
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
    enable_gl_clip_support(state);
    register_gl_blend_mode(state, "subtract".to_owned(), GlBlendRealization {
        src: GlBlendFactor::One,
        dst: GlBlendFactor::One,
        equation: Some(GlBlendEquation::FuncReverseSubtract),
    });
    register_gl_color_adjustment_material_feature(state);
    flight_sdk::register_node_renderer(state, flight_sdk::scene2d::SPRITE_KIND.to_owned(), &TILE_SPRITE_RENDERER);
    flight_sdk::register_node_renderer(state, SHAPE_KIND.to_owned(), &PAINTED_SHAPE_RENDERER);
    register_gl_render_state_teardown(state, remove_programs);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tiles_install_wgpu(state: *mut WgpuRenderState) -> bool {
    let Some(_claim) = crate::ffi_claim_wgpu_render_state(state, true) else { return false };
    let state = unsafe { &mut *state };
    flight_sdk::register_node_renderer(state, flight_sdk::scene2d::SPRITE_KIND.to_owned(), &WGPU_TILE_SPRITE_RENDERER);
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
    draw_wgpu_sprite(state, proxy);
}

fn draw_wgpu_tile_shader(state: &mut WgpuRenderState, proxy: &RenderProxy2D<WgpuRenderState>) -> bool {
    let source = proxy.source.read().unwrap();
    let Some(sprite) = source.as_any().downcast_ref::<Sprite>() else { return false; };
    let Some(shader) = flight_sdk::get_entity_binding_as::<DisplayShader, _>(sprite) else { return false; };
    let Some(display) = &shader.wgpu else { return false; };
    let Some(texture) = &sprite.data.texture else { return false; };
    let texture = texture.read().unwrap();
    let mut size = flight_sdk::create_vector2(0.0, 0.0);
    get_texture_view_size(&mut size, &*texture);
    if size.x <= 0.0 || size.y <= 0.0 { return false; }
    let Some(pipeline) = get_pipeline(state, display, proxy.blend_mode.as_ref()) else { return false; };
    let inputs = shader.inputs.read().unwrap();
    let Some(textures) = display.textures.iter().map(|name| {
        let input = shader.samplers.iter().position(|sampler| sampler == name);
        if input == Some(0) {
            sampled_wgpu_texture(state, &*texture)
        } else if let Some(input) = input.and_then(|index| inputs[index].as_ref()) {
            sampled_wgpu_texture(state, input)
        } else {
            static TRANSPARENT: OnceLock<Texture2D> = OnceLock::new();
            let transparent = TRANSPARENT.get_or_init(|| {
                let mut texture = create_texture_2d();
                texture.source = Some(Arc::new(RwLock::new(flight_sdk::create_bitmap(1, 1, Some(0)))));
                texture
            });
            sampled_wgpu_texture(state, transparent)
        }
    }).collect::<Option<Vec<_>>>() else { return false; };

    let mut projection = [0.0_f32; 9];
    set_wgpu_matrix_from_transform(&mut projection, &proxy.transform_2d, &get_wgpu_render_pass_viewport(state));
    let mut uv = flight_sdk::create_matrix3();
    get_texture_uv_matrix(&mut uv, &*texture);
    let brush_x = [uv.m[0] / size.x, uv.m[3] / size.y, uv.m[6]];
    let brush_y = [uv.m[1] / size.x, uv.m[4] / size.y, uv.m[7]];
    let texture_size = [get_texture_width(&*texture) as f64, get_texture_height(&*texture) as f64];
    let color = proxy.color_scale_bias.as_ref();
    let (scale, bias) = color.map_or(([1.0; 4], [0.0; 4]), |color| (
        [color.red_scale, color.green_scale, color.blue_scale, color.alpha_scale],
        [color.red_bias, color.green_bias, color.blue_bias, color.alpha_bias],
    ));
    pipeline.draw(state, size.x as f32, size.y as f32, &textures, |name, index| match name {
        "u_matrix" => f64::from(projection[index]),
        "u_brushX" => brush_x[index],
        "u_brushY" => brush_y[index],
        "u_color" => if index == 3 { f64::from(proxy.alpha) } else { 1.0 },
        "openfl_TextureSize" => texture_size[index],
        "openfl_HasColorTransform" => if color.is_some() { 1.0 } else { 0.0 },
        "openfl_ColorMultiplier" | "openfl_ColorMultiplierv" => f64::from(scale[index]),
        "openfl_ColorOffset" => f64::from(bias[index]) * 255.0,
        "openfl_ColorOffsetv" => f64::from(bias[index]),
        _ => uniform_number(&shader.uniforms, name, index),
    });
    true
}

fn sampled_wgpu_texture(state: &mut WgpuRenderState, texture: &dyn TextureVariant) -> Option<(wgpu::TextureView, wgpu::Sampler)> {
    let entry = resolve_wgpu_texture(state, texture, Some(true), Some(flight_sdk::SCENE2D_WORKING_COLOR_SPACE))?;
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
    draw_shader_meshes(state, proxy, &[mesh], shader, &inputs, Some(&*texture), &brush);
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
    let Some(shader) = flight_sdk::get_entity_binding_as::<DisplayShader, _>(shape) else {
        drop(source);
        draw_gl_shape(state, proxy);
        return;
    };
    let Some(paint) = &shader.paint else { return };
    let revision = flight_sdk::get_node_local_content_revision(shape);
    let mut cached = paint.meshes.write().unwrap();
    if cached.as_ref().is_none_or(|previous| previous.revision != revision) {
        let fills = get_shape_fill_regions(&shape.data.commands).unwrap_or_default();
        let strokes = get_shape_stroke_outline_regions(&shape.data.commands).unwrap_or_default();
        *cached = Some(Arc::new(ShapeShaderMeshes {
            revision,
            fills: fills.into_iter().filter_map(|mut region| {
                // The shader supplies the fill alpha. The shape command carries its contour.
                region.alpha = 1.0;
                tessellate_region(region)
            }).collect(),
            strokes: strokes.into_iter().filter_map(tessellate_region).collect(),
        }));
    }
    let meshes = cached.as_ref().unwrap().clone();
    drop(cached);
    let inputs = shader.inputs.read().unwrap();
    let texture = inputs.first().and_then(Option::as_ref);
    let (width, height) = texture.map_or((1.0, 1.0), |texture| (
        (get_texture_width(texture) as f32).max(1.0),
        (get_texture_height(texture) as f32).max(1.0),
    ));
    let [a, b, c, d, tx, ty] = paint.inverse;
    let brush = BrushCoordinates { width, height, x: [a / width, c / width, tx / width], y: [b / height, d / height, ty / height] };
    draw_shader_meshes(state, proxy, &meshes.fills, shader, &inputs, texture.map(|texture| texture as &dyn TextureVariant), &brush);
    drop(inputs);
    drop(source);
    draw_gl_shape_meshes(state, proxy, &meshes.strokes);
}

fn tessellate_region(region: ShapeFillRegion) -> Option<GlShapeMesh> {
    let mesh = flight_sdk::path::tessellate_path(&region.path.read().unwrap(), None);
    Some(GlShapeMesh {
        vertices: mesh.vertices.iter().map(|value| *value as f32).collect(),
        indices: mesh.indices.iter().map(|&index| u16::try_from(index)).collect::<Result<_, _>>().ok()?,
        color: region.color,
        alpha: region.alpha,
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
) {
    if meshes.is_empty() { return }
    let Some(binding) = get_program(state, shader) else { return };
    flush_gl_quad_batch_writer(state);
    for (unit, input) in inputs.iter().enumerate().skip(1) {
        if unsafe { state.gl.get_uniform_location(binding.program, &shader.samplers[unit]) }.is_none() { continue }
        unsafe { state.gl.active_texture(glow::TEXTURE0 + unit as u32) };
        bind_shader_texture(state, input.as_ref().map(|texture| texture as &dyn TextureVariant));
    }
    unsafe { state.gl.active_texture(glow::TEXTURE0) };
    if !bind_shader_texture(state, texture) && shader.paint.is_none() { return }
    draw_gl_shape_mesh_batch(state, proxy, meshes, &binding, Some(&|state| {
        let gl = &state.gl;
        let location = |name| unsafe { gl.get_uniform_location(binding.program, name) };
        unsafe {
            let atlas = shader.samplers.first().map(String::as_str).unwrap_or("openfl_Texture");
            gl.uniform_1_i32(location(atlas).as_ref(), 0);
            for (unit, sampler) in shader.samplers.iter().enumerate().skip(1) {
                gl.uniform_1_i32(location(sampler).as_ref(), unit as i32);
            }
            gl.uniform_2_f32(location("openfl_TextureSize").as_ref(), brush.width, brush.height);
            gl.uniform_3_f32_slice(location("u_brushX").as_ref(), &brush.x);
            gl.uniform_3_f32_slice(location("u_brushY").as_ref(), &brush.y);
            let color = if shader.paint.is_none() { proxy.color_scale_bias.as_ref() } else { None };
            gl.uniform_1_i32(location("openfl_HasColorTransform").as_ref(), i32::from(color.is_some()));
            let (scale, bias) = color.map_or(([1.0; 4], [0.0; 4]), |color| (
                [color.red_scale, color.green_scale, color.blue_scale, color.alpha_scale],
                [color.red_bias, color.green_bias, color.blue_bias, color.alpha_bias],
            ));
            gl.uniform_4_f32_slice(location("openfl_ColorMultiplierv").as_ref(), &scale);
            gl.uniform_4_f32_slice(location("openfl_ColorOffsetv").as_ref(), &bias);
            gl.uniform_4_f32_slice(location("openfl_ColorMultiplier").as_ref(), &scale);
            gl.uniform_4_f32_slice(location("openfl_ColorOffset").as_ref(), &bias.map(|channel| channel * 255.0));
            if let Some(uniforms) = shader.uniforms.as_object() {
                for (name, value) in uniforms {
                    if name == "openfl_TextureSize" { continue }
                    let Some(uniform) = location(name) else { continue };
                    if let Some(value) = value.as_f64() {
                        gl.uniform_1_f32(Some(&uniform), value as f32);
                    } else if let Some(values) = value.as_array() {
                        let values: Vec<_> = values.iter().filter_map(|value| value.as_f64().map(|n| n as f32)).collect();
                        match values.len() {
                            2 => gl.uniform_2_f32_slice(Some(&uniform), &values),
                            3 => gl.uniform_3_f32_slice(Some(&uniform), &values),
                            4 => gl.uniform_4_f32_slice(Some(&uniform), &values),
                            _ => gl.uniform_1_f32_slice(Some(&uniform), &values),
                        }
                    }
                }
            }
        }
    }));
}

fn bind_shader_texture(state: &mut GlRenderState, texture: Option<&dyn TextureVariant>) -> bool {
    if let Some(texture) = texture
        && resolve_gl_texture(state, texture, Some(false), Some(flight_sdk::SCENE2D_WORKING_COLOR_SPACE)).is_some() {
        return true;
    }
    bind_gl_texture_realization(state, None);
    false
}

fn get_program(state: &GlRenderState, shader: &DisplayShader) -> Option<GlShapeMeshBinding> {
    PROGRAMS.with_borrow_mut(|programs| {
        let bindings = programs.entry(state as *const GlRenderState as usize).or_default();
        bindings.entry((shader.vertex.clone(), shader.fragment.clone())).or_insert_with(|| {
            let stock = ensure_gl_shape_mesh_program(state);
            let gl = &state.gl;
            let program = create_gl_program(gl, &native_glsl_source(&shader.vertex),
                &native_glsl_source(&shader.fragment), Some("OpenFL display shader"))
                .inspect_err(|message| eprintln!("{message}")).ok()?;
            Some(unsafe { GlShapeMeshBinding {
                program,
                position_location: gl.get_attrib_location(program, "a_position").unwrap_or(0),
                matrix_location: gl.get_uniform_location(program, "u_matrix"),
                color_location: gl.get_uniform_location(program, "u_color"),
                ..stock
            } })
        }).clone()
    })
}

fn remove_programs(state: &mut GlRenderState) {
    let bindings = PROGRAMS.with_borrow_mut(|programs| programs.remove(&(state as *const GlRenderState as usize)));
    if let Some(bindings) = bindings {
        for binding in bindings.into_values().flatten() {
            unsafe { state.gl.delete_program(binding.program) };
        }
    }
}
