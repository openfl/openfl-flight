use std::cell::RefCell;
use std::collections::HashMap;
use std::future::Future;
use std::sync::{Arc, RwLock};
use std::task::{Context, Poll, Waker};

use flight_sdk::materials::color_scale_bias::{create_color_scale_bias, set_color_scale_bias};
use flight_sdk::node::contract::AdjustmentRef;
use flight_sdk::render_gl::*;
use flight_sdk::scene2d::Sprite;
use flight_sdk::scene2d_gl::contract::*;
use flight_sdk::texture::*;
use flight_sdk::{NodeRenderer, RenderProxy2D};
use glow::HasContext;
use serde_json::Value;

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

struct TileShader {
    vertex: String,
    fragment: String,
    uniforms: Value,
    samplers: Vec<String>,
    inputs: RwLock<Vec<Option<Texture2D>>>,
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
    let Some(sprite) = crate::ffi_node_concrete::<Sprite>(node) else { return };
    let mut sprite = sprite.write().unwrap();
    if data.is_null() || length <= 0 {
        if flight_sdk::get_entity_binding_as::<TileShader, _>(&*sprite).is_some() {
            flight_sdk::detach_entity_binding(&mut *sprite);
        }
        return;
    }
    let data = unsafe { std::slice::from_raw_parts(data, length as usize) };
    let Ok(value) = serde_json::from_slice::<Value>(data) else { return };
    let (Some(vertex), Some(fragment)) = (value["vertex"].as_str(), value["fragment"].as_str()) else { return };
    let samplers: Vec<String> = value["samplers"].as_array().into_iter().flatten()
        .filter_map(|name| name.as_str().map(str::to_owned)).collect();
    let inputs = RwLock::new((0..samplers.len()).map(|_| None).collect());
    flight_sdk::attach_entity_binding(&mut *sprite, Box::new(TileShader {
        vertex: vertex.to_owned(), fragment: fragment.to_owned(), uniforms: value["uniforms"].clone(), samplers, inputs,
    }));
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_tile_shader_input(
    node: *const crate::FlightNode, index: i32, bitmap: *const flight_sdk::Ref<flight_sdk::Bitmap>, linear: bool,
) {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return };
    let Some(sprite) = crate::ffi_node_concrete::<Sprite>(node) else { return };
    let sprite = sprite.read().unwrap();
    let Some(shader) = flight_sdk::get_entity_binding_as::<TileShader, _>(&*sprite) else { return };
    let mut inputs = shader.inputs.write().unwrap();
    let Some(input) = inputs.get_mut(index as usize) else { return };
    *input = unsafe { bitmap.as_ref() }.map(|bitmap| {
        let mut texture = create_texture_2d();
        texture.texture_fields_mut().sampler = if linear { create_clamp_linear_sampler() } else { create_pixel_art_sampler() };
        texture.source = Some(bitmap.clone());
        texture
    });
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
    register_gl_render_state_teardown(state, remove_programs);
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
    let Some(shader) = flight_sdk::get_entity_binding_as::<TileShader, _>(sprite) else {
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
    let Some(binding) = get_program(state, shader) else { return };

    flush_gl_quad_batch_writer(state);
    let inputs = shader.inputs.read().unwrap();
    for (unit, input) in inputs.iter().enumerate().skip(1) {
        if unsafe { state.gl.get_uniform_location(binding.program, &shader.samplers[unit]) }.is_none() { continue }
        unsafe { state.gl.active_texture(glow::TEXTURE0 + unit as u32) };
        let realized = input.as_ref().and_then(|texture| {
            resolve_gl_texture(state, texture, Some(false), Some(flight_sdk::SCENE2D_WORKING_COLOR_SPACE))
        });
        if realized.is_none() { bind_gl_texture_realization(state, None); }
    }
    unsafe { state.gl.active_texture(glow::TEXTURE0) };
    if resolve_gl_texture(state, &*texture, Some(false), Some(flight_sdk::SCENE2D_WORKING_COLOR_SPACE)).is_none() {
        return;
    }
    let mut matrix = flight_sdk::create_matrix3();
    get_texture_uv_matrix(&mut matrix, &*texture);
    let uv = matrix.m.map(|value| value as f32);
    let mesh = GlShapeMesh {
        vertices: vec![0.0, 0.0, width, 0.0, 0.0, height, width, height],
        indices: vec![0, 1, 2, 2, 1, 3],
        color: 0xffffffff,
        alpha: 1.0,
    };
    draw_gl_shape_mesh_batch(state, proxy, &[mesh], &binding, Some(&|state| {
        let gl = &state.gl;
        let location = |name| unsafe { gl.get_uniform_location(binding.program, name) };
        unsafe {
            let atlas = shader.samplers.first().map(String::as_str).unwrap_or("openfl_Texture");
            gl.uniform_1_i32(location(atlas).as_ref(), 0);
            for (unit, sampler) in shader.samplers.iter().enumerate().skip(1) {
                gl.uniform_1_i32(location(sampler).as_ref(), unit as i32);
            }
            gl.uniform_2_f32(location("openfl_TextureSize").as_ref(), bitmap_width, bitmap_height);
            gl.uniform_3_f32(location("u_brushX").as_ref(), uv[0] / width, uv[3] / height, uv[6]);
            gl.uniform_3_f32(location("u_brushY").as_ref(), uv[1] / width, uv[4] / height, uv[7]);
            let color = proxy.color_scale_bias.as_ref();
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

fn get_program(state: &GlRenderState, shader: &TileShader) -> Option<GlShapeMeshBinding> {
    PROGRAMS.with_borrow_mut(|programs| {
        let bindings = programs.entry(state as *const GlRenderState as usize).or_default();
        bindings.entry((shader.vertex.clone(), shader.fragment.clone())).or_insert_with(|| {
            let stock = ensure_gl_shape_mesh_program(state);
            let gl = &state.gl;
            let program = create_gl_program(gl, &native_glsl_source(&shader.vertex),
                &native_glsl_source(&shader.fragment), Some("OpenFL tile shader"))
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
