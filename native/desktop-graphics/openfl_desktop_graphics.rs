use std::any::Any;
use std::ffi::c_void;
use std::collections::HashSet;
use std::sync::{Arc, Mutex, RwLock};

use flight_sdk::{
    Bitmap, ClipRegion, Matrix, NodeRef, PathWinding, Rectangle, Ref, Texture, append_path_polygon,
    append_path_rectangle, as_node2d_ref, create_clip_region_from_contours, create_matrix,
    create_path, equals_clip_region, flatten_path, get_node_children,
    get_node_local_bounds_rectangle, get_node_world_matrix, get_path_bounds, intersect_paths, inverse_matrix,
    martinez_path_boolean_kernel, multiply_matrix, set_node2d_clip, transform_path,
};
use flight_sdk::shape::{Shape, ShapeCommandNumbers, ShapeCommandToken, ShapeScale9Mapper, append_shape_elliptical_arc_to,
    append_shape_rounded_rectangle_with_corner_radii, clear_shape_commands, copy_shape_commands, map_scale9_shape_commands,
    read_shape_command_buffer, register_default_shape_bounds_commands, write_shape_command_buffer};
use flight_sdk::scene2d::RasterScaleMode;
use flight_sdk::shape::contract::{ShapeBoundsCommand, append_shape_geometry_command, get_path_command_operand_count,
    map_scale9_shape_draw_triangles, register_scale9_shape_command, register_shape_bounds_command};
use flight_sdk::texture::{TextureFilter, TextureUvTransform, TextureWrap, create_texture_2d, get_texture_source};
use flight_sdk::trianglebatch::{create_triangle_batch, resize_triangle_batch};

use crate::openfl_desktop_shape_rasterizer::{append_mask_contours, for_each_shape_triangle, paint_shape_pixels};

// Scale9 targets keep OpenFL's pixel-snapped raster instead of tessellated meshes, so their mapped
// corners land on whole pixels.
static SCALE9_RASTERS: Mutex<Option<HashSet<u64>>> = Mutex::new(None);

pub(crate) fn uses_scale9_raster(node: &dyn flight_sdk::Node) -> bool {
    SCALE9_RASTERS.lock().unwrap().as_ref().is_some_and(|rasters| rasters.contains(&flight_sdk::get_entity_id(node)))
}

/// Picks the raster scale for an OpenFL shape about to rasterize and reports whether it has area to
/// draw. Vector graphics follow each axis's on-screen scale so magnified shapes stay sharp; scale9
/// targets keep the display ratio, so their mapped corners stay on whole pixels.
pub(crate) fn prepare_graphics_raster(source: &NodeRef, pixel_aligned: bool) -> bool {
    let bounds = get_node_local_bounds_rectangle(source);
    let mut node = source.write().unwrap();
    if let Some(shape) = node.as_any_mut().downcast_mut::<Shape>() {
        shape.data.raster_scale_mode = if pixel_aligned { RasterScaleMode::Display } else { RasterScaleMode::Screen };
    }
    bounds.width > 0.0 && bounds.height > 0.0
}

#[derive(Clone)]
pub(crate) struct ShapeTriangleBatch {
    pub node: NodeRef,
    pub alpha: f32,
}

fn triangle_batch(tokens: &[ShapeCommandToken]) -> Option<ShapeTriangleBatch> {
    let [positions, _, ShapeCommandToken::Null, _, solid] = tokens else { return None; };
    let &[color, alpha] = solid.as_numbers()?.as_slice() else { return None; };
    let positions = positions.as_numbers()?;
    let vertex_count = positions.len() / 2;
    let mut faces = Vec::new();
    for_each_shape_triangle(tokens, |_, offsets| faces.extend(offsets.map(|offset| (offset / 2) as u32)));
    if faces.is_empty() { return None; }
    let node = create_triangle_batch();
    {
        let mut batch = node.write().unwrap();
        resize_triangle_batch(&mut batch, vertex_count, faces.len());
        for (out, value) in batch.data.positions.iter_mut().zip(positions) {
            *out = *value as f32;
        }
        batch.data.indices[..faces.len()].copy_from_slice(&faces);
        batch.data.colors = Some(vec![color as u32; vertex_count]);
    }
    Some(ShapeTriangleBatch { node, alpha: alpha as f32 })
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_graphics_rasterize(
    node: *const crate::FlightNode, pixels: *mut u8, length: i32, width: i32, height: i32,
    a: f64, b: f64, c: f64, d: f64, tx: f64, ty: f64,
) -> bool {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return false };
    if pixels.is_null() || width <= 0 || height <= 0
        || width.checked_mul(height).and_then(|count| count.checked_mul(4)) != Some(length) {
        return false;
    }
    let matrix = [a as f32, b as f32, c as f32, d as f32, tx as f32, ty as f32];
    if !matrix.iter().all(|value| value.is_finite()) {
        return false;
    }
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let pixel_data = unsafe { std::slice::from_raw_parts_mut(pixels, length as usize) };
        let Some(mut canvas) = tiny_skia::PixmapMut::from_bytes(pixel_data, width as u32, height as u32) else { return false };
        let Ok(node) = node.node.read() else { return false };
        let Some(shape) = node.as_any().downcast_ref::<Shape>() else { return false };
        let [a, b, c, d, tx, ty] = matrix;
        let transform = tiny_skia::Transform::from_row(a, b, c, d, tx, ty);
        paint_shape_pixels(&mut canvas, &shape.data.commands, transform, None);
        true
    })).unwrap_or(false)
}

fn collect_mask_contours(source: &NodeRef, inverse: &Matrix, contours: &mut Vec<Vec<f64>>) {
    let mut transform = create_matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0);
    multiply_matrix(&mut transform, inverse, &get_node_world_matrix(source));
    let has_bounds = {
        let source = source.read().unwrap();
        if let Some(shape) = source.as_any().downcast_ref::<Shape>() {
            append_mask_contours(&shape.data.commands, &transform, contours);
            false
        } else {
            source.as_bounds_node().is_some()
        }
    };
    if has_bounds {
        let bounds = get_node_local_bounds_rectangle(source);
        if bounds.width > 0.0 && bounds.height > 0.0 {
            let mut path = create_path(None);
            append_path_rectangle(&mut path, bounds.x, bounds.y, bounds.width, bounds.height);
            let mut transformed = create_path(None);
            transform_path(&path, &transform, &mut transformed);
            contours.extend(flatten_path(&transformed, None));
        }
    }
    let mut children = Vec::new();
    get_node_children(&mut children, source);
    for child in children {
        collect_mask_contours(&child, inverse, contours);
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_graphics_apply_mask(
    target: *const crate::FlightNode, mask: *const crate::FlightNode, scroll: *const c_void, detached: bool,
) -> bool {
    let Some(target) = (unsafe { crate::ffi_node_handle(target) }) else { return false };
    let Some(mask) = (unsafe { crate::ffi_node_handle(mask) }) else { return false };
    let Some(target_2d) = as_node2d_ref(&target.node) else { return false };
    let scroll = unsafe { scroll.cast::<Ref<ClipRegion>>().as_ref() };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let mut inverse = create_matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0);
        let mut contours = Vec::new();
        if detached || inverse_matrix(&mut inverse, &get_node_world_matrix(&target.node)) {
            collect_mask_contours(&mask.node, &inverse, &mut contours);
        }
        if let Some(scroll) = scroll {
            let rect = scroll.read().unwrap().rect.clone();
            let mut mask_path = create_path(Some(PathWinding::NonZero));
            for contour in &contours {
                append_path_polygon(&mut mask_path, contour);
            }
            let mut viewport = create_path(None);
            append_path_rectangle(&mut viewport, rect.x, rect.y, rect.width, rect.height);
            let mut intersection = create_path(None);
            intersect_paths(&mut intersection, martinez_path_boolean_kernel(), &mask_path, &viewport, None);
            contours = flatten_path(&intersection, None);
        }
        let clip = create_clip_region_from_contours(&contours, PathWinding::NonZero);
        let previous = target_2d.read().unwrap().node2d_fields().clip.clone();
        if !previous.is_some_and(|previous| equals_clip_region(&previous, &clip)) {
            set_node2d_clip(&target_2d, Some(clip));
        }
    })).is_ok()
}

fn bitmap_stroke_origin(mut commands: &mut [ShapeCommandToken], origin: [f64; 2]) -> bool {
    use ShapeCommandToken::{Null, Number, Numbers, String as Name};
    let mut changed = false;
    while let [Name(name), Number(count), payload @ ..] = commands {
        let Some((args, rest)) = payload.split_at_mut_checked(*count as usize) else { break; };
        if name == "lineTextureStyle" && args.len() == 3 {
            let slot = &mut args[2];
            let previous = slot.as_numbers().map(Vec::as_slice).unwrap_or(&[0.0, 0.0]);
            if previous != origin {
                *slot = if origin == [0.0, 0.0] { Null } else { Numbers(ShapeCommandNumbers { values: origin.into() }) };
                changed = true;
            }
        }
        commands = rest;
    }
    changed
}

#[unsafe(no_mangle)]
/// Applies one drawing command given in Flight's flat shape command buffer format (`read_shape_command_buffer`):
/// the command name, its argument count and the arguments. A texture token refers to `bitmap`, sampled with
/// `smooth` and `repeat`. The bytes are little-endian f64 values and need not be aligned.
pub unsafe extern "C" fn openfl_desktop_graphics_command(
    node: *const crate::FlightNode, bytes: *const u8, length: u32, bitmap: *const c_void, smooth: bool, repeat: bool,
) -> bool {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return false };
    let Some(shape) = crate::ffi_node_concrete::<Shape>(node) else { return false };
    if bytes.is_null() || length % 8 != 0 { return false; }
    let values: Vec<f64> = unsafe { std::slice::from_raw_parts(bytes, length as usize) }
        .chunks_exact(8).map(|chunk| f64::from_le_bytes(chunk.try_into().unwrap())).collect();
    let bitmap = unsafe { bitmap.cast::<Ref<Bitmap>>().as_ref() };
    let textures: Vec<Ref<Texture>> = bitmap.map(|bitmap| {
        let mut texture = create_texture_2d();
        texture.source = Some(bitmap.clone());
        let sampler = &mut texture.texture_fields_mut().sampler;
        if !smooth {
            sampler.mag_filter = TextureFilter::Nearest;
            sampler.min_filter = TextureFilter::Nearest;
        }
        if repeat {
            sampler.wrap_u = TextureWrap::Repeat;
            sampler.wrap_v = TextureWrap::Repeat;
        }
        sampler.mipmaps = false;
        Arc::new(RwLock::new(Texture::Texture2D(texture)))
    }).into_iter().collect();
    let mut record = Vec::new();
    if !read_shape_command_buffer(&mut record, &values, &textures) { return false; }
    let [ShapeCommandToken::String(command), ShapeCommandToken::Number(_), ..] = record.as_slice() else { return false; };
    let command = command.clone();
    let mut tokens = record.split_off(2);
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        if command == "initialize" {
            let state = shape.read().unwrap().data.bounds_state.clone();
            register_default_shape_bounds_commands(&state);
            register_scale9_shape_command(&state, "drawTriangles", Arc::new(map_scale9_shape_draw_triangles));
            register_shape_bounds_command(&state, ShapeBoundsCommand {
                key: "drawTriangles".to_owned(),
                fill_bounds: Some(Arc::new(|context, command| {
                    // OpenFL bounds include authored vertices, including unused or culled ones.
                    if let Some(positions) = command.get_argument(0).and_then(ShapeCommandToken::as_numbers) {
                        for point in positions.chunks_exact(2) {
                            context.expand_point(point[0], point[1]);
                        }
                    }
                })),
                stroke_bounds: Some(Arc::new(|context, _| context.flush_path())),
            });
        } else if command == "clear" {
            clear_shape_commands(&shape);
            let mut shape = shape.write().unwrap();
            if flight_sdk::get_entity_binding_as::<ShapeTriangleBatch, _>(&*shape).is_some() {
                flight_sdk::detach_entity_binding(&mut *shape);
            }
        } else if command == "bitmapStrokeOrigin" {
            let [x, y] = tokens.as_slice() else { return false; };
            let Some((x, y)) = x.as_number().zip(y.as_number()) else { return false; };
            let changed = bitmap_stroke_origin(&mut shape.write().unwrap().data.commands, [x, y]);
            if changed { flight_sdk::node::contract::invalidate_content(&node.node); }
        } else if command == "ellipticalArcTo" {
            if tokens.len() != 7 { return false; }
            let number = |index: usize| tokens[index].as_number().unwrap_or(0.0);
            let flag = |index: usize| matches!(tokens[index], ShapeCommandToken::Boolean(true));
            append_shape_elliptical_arc_to(&shape, number(0), number(1), number(2), flag(3), flag(4), number(5), number(6));
        } else if command == "roundedCorners" {
            if tokens.len() != 8 { return false; }
            let n = |index: usize| tokens[index].as_number().unwrap_or(0.0);
            append_shape_rounded_rectangle_with_corner_radii(&shape, n(0), n(1), n(2), n(3), n(4), n(5), n(6), n(7));
        } else {
            let batch = if command == "drawTriangles" && tokens.len() == 5 {
                let batch = triangle_batch(&tokens);
                tokens.pop();
                batch
            } else { None };
            let mut shape = shape.write().unwrap();
            if let Some(batch) = batch {
                flight_sdk::attach_entity_binding(&mut *shape, Box::new(batch));
            }
            shape.data.commands.push(ShapeCommandToken::String(command));
            shape.data.commands.push(ShapeCommandToken::Number(tokens.len() as f64));
            shape.data.commands.extend(tokens);
            drop(shape);
            flight_sdk::node::contract::invalidate_content(&node.node);
        }
        return true;
    })).unwrap_or(false);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_graphics_copy_styles(out: *const crate::FlightNode, source: *const crate::FlightNode, copy_fill: bool) -> bool {
    let Some(out) = (unsafe { crate::ffi_node_handle(out) }) else { return false; };
    let Some(source) = (unsafe { crate::ffi_node_handle(source) }) else { return false; };
    let Some(target) = crate::ffi_node_concrete::<Shape>(out) else { return false; };
    let Some(source) = crate::ffi_node_concrete::<Shape>(source) else { return false; };
    let styles = {
        let source = source.read().unwrap();
        let commands = &source.data.commands;
        let mut fill = None;
        let mut stroke = None;
        let mut paint = None;
        let mut index = 0;
        while let [ShapeCommandToken::String(name), ShapeCommandToken::Number(count), ..] = &commands[index..] {
            let end = index + 2 + *count as usize;
            if end > commands.len() { return false; }
            let command = index..end;
            match name.as_str() {
                "beginFill" | "beginTextureFill" | "beginGradientFill" if copy_fill => fill = Some(command),
                "endFill" => fill = None,
                "lineStyle" => { stroke = Some(command); paint = None; }
                "endStroke" => { stroke = None; paint = None; }
                "lineGradientStyle" | "lineTextureStyle" => paint = Some(command),
                _ => {}
            }
            index = end;
        }
        let mut active: Vec<_> = [fill, stroke, paint].into_iter().flatten().collect();
        active.sort_by_key(|range| range.start);
        active.into_iter().flat_map(|range| commands[range].iter().cloned()).collect::<Vec<_>>()
    };
    target.write().unwrap().data.commands.extend(styles);
    flight_sdk::node::contract::invalidate_content(&out.node);
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_graphics_copy(out: *const crate::FlightNode, source: *const crate::FlightNode) -> bool {
    let Some(out) = (unsafe { crate::ffi_node_handle(out) }) else { return false; };
    let Some(source) = (unsafe { crate::ffi_node_handle(source) }) else { return false; };
    let Some(out) = crate::ffi_node_concrete::<Shape>(out) else { return false; };
    return std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let source = source.node.read().unwrap();
        copy_shape_commands(&out, &*source);
        let mut out = out.write().unwrap();
        if let Some(batch) = flight_sdk::get_entity_binding_as::<ShapeTriangleBatch, _>(&*source) {
            flight_sdk::attach_entity_binding(&mut *out, Box::new(batch.clone()));
        } else if flight_sdk::get_entity_binding_as::<ShapeTriangleBatch, _>(&*out).is_some() {
            flight_sdk::detach_entity_binding(&mut *out);
        }
    })).is_ok();
}

fn scale9_axis(start: f64, center: f64, size: f64, scale: f64) -> impl Fn(f64) -> f64 {
    let border = size - center;
    let room = size * scale - border;
    move |position| {
        if position <= start {
            if room < 0.0 { position * size * scale / border } else { position }
        } else if position >= start + center {
            let edge = position - center;
            if room < 0.0 { edge * size * scale / border } else { edge + room }
        } else if room < 0.0 {
            start * size * scale / border
        } else {
            start + room * (position - start) / center
        }
    }
}

fn append_graphics_geometry(path: &mut flight_sdk::Path, name: &str, command: &[ShapeCommandToken]) {
    if name == "drawTriangles" {
        for_each_shape_triangle(&command[2..], |vertices, [a, b, c]| {
            append_path_polygon(path, &[vertices[a], vertices[a + 1], vertices[b], vertices[b + 1], vertices[c], vertices[c + 1]]);
        });
    } else {
        append_shape_geometry_command(path, name, command, 2);
    }
}

fn scale9_fill_bounds(mut commands: &[ShapeCommandToken]) -> Option<Rectangle> {
    let mut path = create_path(None);
    while let [ShapeCommandToken::String(name), ShapeCommandToken::Number(count), ..] = commands {
        let end = 2 + *count as usize;
        if end > commands.len() { return None; }
        append_graphics_geometry(&mut path, name, &commands[..end]);
        commands = &commands[end..];
    }
    let mut bounds = Rectangle::default();
    (get_path_bounds(&path, &mut bounds) && bounds.width > 0.0 && bounds.height > 0.0).then_some(bounds)
}

fn texture_size(token: &ShapeCommandToken) -> Option<(f64, f64)> {
    let ShapeCommandToken::Texture(texture) = token else { return None; };
    let bitmap_source = get_texture_source(&*texture.read().ok()?)?;
    let pixels = bitmap_source.read().ok()?;
    let bitmap = (&*pixels as &dyn Any).downcast_ref::<Bitmap>()?;
    let (width, height) = (f64::from(bitmap.width), f64::from(bitmap.height));
    (width > 0.0 && height > 0.0).then_some((width, height))
}

fn map_scale9_bitmap_fill(source: &[ShapeCommandToken], mapped: &mut [ShapeCommandToken], bounds: &Rectangle) -> Option<Matrix> {
    let (width, height) = texture_size(source.get(2)?)?;
    map_scale9_triangle_uvs(&mut mapped[4..], bounds.width.trunc() / width, bounds.height.trunc() / height);
    let before = scale9_fill_bounds(&source[4..])?;
    let after = scale9_fill_bounds(&mapped[4..])?;
    let sx = after.width / before.width;
    let sy = after.height / before.height;
    // Keep the texture phase at the start of the fill when its extent changes.
    let dx = after.x % (width * sx) - (before.x % width) * sx;
    let dy = after.y % (height * sy) - (before.y % height) * sy;
    Some(match &source[3] {
        ShapeCommandToken::Matrix(matrix) => create_matrix(matrix.a * sx, matrix.b * sy, matrix.c * sx, matrix.d * sy,
            matrix.tx * sx + dx, matrix.ty * sy + dy),
        _ => create_matrix(sx, 0.0, 0.0, sy, dx, dy),
    })
}

fn map_scale9_triangle_uvs(mut commands: &mut [ShapeCommandToken], scale_u: f64, scale_v: f64) {
    use ShapeCommandToken::{Number, Numbers, String as Name};
    while let [Name(name), Number(count), ..] = commands {
        let end = 2 + *count as usize;
        if end > commands.len() { return; }
        if let [Name(name), _, Numbers(vertices), _, Numbers(uvt), _] = &mut commands[..end]
            && name == "drawTriangles"
        {
            let stride = if vertices.values.len() == uvt.values.len() { 2 } else { 3 };
            // Cairo uses the original graphics bounds as the texture coordinate basis when any U or V exceeds one.
            if uvt.values.chunks(stride).any(|uv| uv.iter().take(2).any(|value| *value > 1.0)) {
                for uv in uvt.values.chunks_mut(stride) {
                    if let [u, v, ..] = uv {
                        *u *= scale_u;
                        *v *= scale_v;
                    }
                }
            }
        }
        commands = &mut commands[end..];
    }
}

fn map_scale9_linear_gradient(matrix: &ShapeCommandToken, mapper: &ShapeScale9Mapper) -> Matrix {
    const HALF_BOX: f64 = 819.2;
    let (a, b, tx, ty) = match matrix {
        ShapeCommandToken::Matrix(matrix) => (matrix.a, matrix.b, matrix.tx, matrix.ty),
        _ => (1.0, 0.0, 0.0, 0.0),
    };
    let start_x = (mapper.map_x)(tx - a * HALF_BOX);
    let start_y = (mapper.map_y)(ty - b * HALF_BOX);
    let end_x = (mapper.map_x)(tx + a * HALF_BOX);
    let end_y = (mapper.map_y)(ty + b * HALF_BOX);
    let a = (end_x - start_x) / (2.0 * HALF_BOX);
    let b = (end_y - start_y) / (2.0 * HALF_BOX);
    create_matrix(a, b, -b, a, (start_x + end_x) / 2.0, (start_y + end_y) / 2.0)
}

fn map_scale9_radial_gradient(matrix: &ShapeCommandToken, focal: f64, mapper: &ShapeScale9Mapper) -> (Matrix, f64) {
    const HALF_BOX: f64 = 819.2;
    let (a, b, x, y) = match matrix {
        ShapeCommandToken::Matrix(matrix) => (matrix.a, matrix.b, matrix.tx, matrix.ty),
        _ => (1.0, 0.0, 0.0, 0.0),
    };
    let center_x = (mapper.map_x)(x);
    let center_y = (mapper.map_y)(y);
    let dx = a * HALF_BOX;
    let dy = b * HALF_BOX;
    let radius = ((mapper.map_x)(x + dx) - center_x).hypot((mapper.map_y)(y + dy) - center_y);
    let focal = focal.clamp(-1.0, 1.0);
    let focus_x = (mapper.map_x)(x + dx * focal) - center_x;
    let focus_y = (mapper.map_y)(y + dy * focal) - center_y;
    let distance = focus_x.hypot(focus_y);
    // The reference uses a circle. Its axis points toward the remapped focus, which can
    // differ from the remapped radius endpoint when they straddle different grid bands.
    let radius_scale = radius / HALF_BOX;
    let (a, b) = if distance > 0.0 {
        (focus_x / distance * radius_scale, focus_y / distance * radius_scale)
    } else {
        (radius_scale, 0.0)
    };
    let ratio = if radius > 0.0 { distance / radius } else { 0.0 };
    (create_matrix(a, b, -b, a, center_x, center_y), ratio)
}

fn map_scale9_bitmap_stroke(matrix: &ShapeCommandToken, mut commands: &[ShapeCommandToken], mapper: &ShapeScale9Mapper) -> Option<Matrix> {
    let mut path = create_path(None);
    while let [ShapeCommandToken::String(name), ShapeCommandToken::Number(count), ..] = commands {
        if matches!(name.as_str(), "lineStyle" | "endStroke" | "lineTextureStyle" | "lineGradientStyle") { break; }
        let end = 2 + *count as usize;
        append_graphics_geometry(&mut path, name, commands.get(..end)?);
        commands = &commands[end..];
    }
    // The reference tracks stroke endpoints when it measures the texture scale.
    let (mut left, mut top) = (f64::INFINITY, f64::INFINITY);
    let (mut right, mut bottom) = (f64::NEG_INFINITY, f64::NEG_INFINITY);
    let mut offset = 0;
    for verb in path.commands {
        let count = get_path_command_operand_count(verb);
        offset += count;
        if count == 0 { continue; }
        let x = path.data[offset - 2];
        let y = path.data[offset - 1];
        left = left.min(x);
        top = top.min(y);
        right = right.max(x);
        bottom = bottom.max(y);
    }
    let sx = if left < right { ((mapper.map_x)(right) - (mapper.map_x)(left)) / (right - left) } else { 1.0 };
    let sy = if top < bottom { ((mapper.map_y)(bottom) - (mapper.map_y)(top)) / (bottom - top) } else { 1.0 };
    if !(sx > 0.0 && sy > 0.0) { return None; }
    Some(match matrix {
        ShapeCommandToken::Matrix(m) => create_matrix(m.a * sx, m.b * sy, m.c * sx, m.d * sy, m.tx * sx, m.ty * sy),
        _ => create_matrix(sx, 0.0, 0.0, sy, 0.0, 0.0),
    })
}

fn map_scale9_paints(mapped: &mut Vec<ShapeCommandToken>, source: &[ShapeCommandToken], mapper: &ShapeScale9Mapper, bounds: &Rectangle,
    stroke_origin: (f64, f64)) {
    let mut start: Option<(usize, bool)> = None;
    let mut fills = Vec::new();
    let mut index = 0;
    while let [ShapeCommandToken::String(name), ShapeCommandToken::Number(count), ..] = &source[index..] {
        let end = index + 2 + *count as usize;
        if end > source.len() { return; }
        if matches!(name.as_str(), "beginFill" | "beginTextureFill" | "beginGradientFill" | "endFill") {
            if let Some((begin, shader)) = start.take() { fills.push((begin..index, shader)); }
            if name == "beginTextureFill" && *count == 2.0 { start = Some((index, false)); }
        }
        if name == "beginFill" && *count == 2.0 {
            // Shader fills use their captured first bitmap input on the software path. The edge flag the texture
            // fill takes is inserted with the fills below, last first, so the indices here stay the source's.
            let fallback = &source[index + 3];
            if let ShapeCommandToken::Texture(texture) = fallback {
                mapped[index] = ShapeCommandToken::String("beginTextureFill".into());
                mapped[index + 2] = ShapeCommandToken::Texture(texture.clone());
                mapped[index + 3] = ShapeCommandToken::Null;
                start = Some((index, true));
            } else {
                // Opaque or clear black, packed 0xRRGGBBAA; Flight reads the color alone.
                let opaque = matches!(fallback, ShapeCommandToken::Boolean(true));
                mapped[index + 2] = ShapeCommandToken::Number(if opaque { 255.0 } else { 0.0 });
                mapped[index + 3] = ShapeCommandToken::Null;
            }
        }
        if name == "lineTextureStyle" && (*count == 2.0 || *count == 3.0) {
            let matrix = &source[index + 3];
            let mut paint = map_scale9_bitmap_stroke(matrix, &source[end..], mapper).unwrap_or_else(|| match matrix {
                ShapeCommandToken::Matrix(value) => value.clone(),
                _ => create_matrix(1.0, 0.0, 0.0, 1.0, 0.0, 0.0),
            });
            paint.tx += stroke_origin.0;
            paint.ty += stroke_origin.1;
            mapped[index + 3] = ShapeCommandToken::Matrix(paint);
            if *count == 3.0 { mapped[index + 4] = ShapeCommandToken::Null; }
        }
        if name == "drawPath" && *count == 4.0 && start.is_some_and(|(_, shader)| shader) {
            if let Some([_, _, width, height, a, b, c, d, tx, ty, x, y, ..]) = source[index + 5].as_numbers().map(Vec::as_slice) {
                let tx = tx + (mapper.map_x)(*x);
                let ty = ty + (mapper.map_y)(*y);
                let (dx, dy, ex, ey) = (a * width, b * width, c * height, d * height);
                mapped[index + 3] = ShapeCommandToken::Numbers(ShapeCommandNumbers { values: vec![tx, ty, tx + dx, ty + dy,
                    tx + dx + ex, ty + dy + ey, tx + ex, ty + ey, tx, ty] });
                if let ShapeCommandToken::Numbers(quad) = &mut mapped[index + 5] {
                    quad.values[8] = tx;
                    quad.values[9] = ty;
                    quad.values.truncate(10);
                }
            }
        }
        // A gradient fill is type, colors, ratios, matrix, spread, interpolation and focal point; a gradient
        // stroke leads with its thickness and ends with the five line options.
        let gradient = match (name.as_str(), *count) {
            ("beginGradientFill", 7.0) => Some(index + 2),
            ("lineGradientStyle", 13.0) => Some(index + 3),
            _ => None,
        };
        if let Some(at) = gradient {
            // OpenFL's Cairo shape renderer pads linear and radial gradients
            // for scale9 fills and strokes.
            mapped[at + 4] = ShapeCommandToken::String("pad".into());
            match &source[at] {
                ShapeCommandToken::String(kind) if kind == "radial" => {
                    let focal = match source[at + 6] { ShapeCommandToken::Number(value) => value, _ => 0.0 };
                    let (matrix, focal) = map_scale9_radial_gradient(&source[at + 3], focal, mapper);
                    mapped[at + 3] = ShapeCommandToken::Matrix(matrix);
                    mapped[at + 6] = ShapeCommandToken::Number(focal);
                }
                ShapeCommandToken::String(kind) if kind == "linear" => {
                    mapped[at + 3] = ShapeCommandToken::Matrix(map_scale9_linear_gradient(&source[at + 3], mapper));
                }
                _ => {}
            }
        }
        index = end;
    }
    if let Some((begin, shader)) = start { fills.push((begin..index, shader)); }
    for (fill, shader) in fills.into_iter().rev() {
        if shader {
            if let Some((width, height)) = texture_size(&source[fill.start + 3]) {
                map_scale9_triangle_uvs(&mut mapped[fill.start + 4..fill.end], bounds.width.trunc() / width, bounds.height.trunc() / height);
            }
            mapped[fill.start + 1] = ShapeCommandToken::Number(3.0);
            mapped.insert(fill.start + 4, ShapeCommandToken::Boolean(true));
        } else if let Some(matrix) = map_scale9_bitmap_fill(&source[fill.clone()], &mut mapped[fill.clone()], bounds) {
            mapped[fill.start + 1] = ShapeCommandToken::Number(3.0);
            mapped[fill.start + 3] = ShapeCommandToken::Matrix(matrix);
            // The native reference extends a nonrepeating scale9 paint at the edge.
            mapped.insert(fill.start + 4, ShapeCommandToken::Boolean(true));
        }
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_graphics_map_scale9(
    out: *const crate::FlightNode, source: *const crate::FlightNode, grid: *const Rectangle, bounds: *const Rectangle, scale_x: f64, scale_y: f64,
    stroke_x: f64, stroke_y: f64,
) -> bool {
    let Some(out) = (unsafe { crate::ffi_node_handle(out) }) else { return false; };
    let Some(source) = (unsafe { crate::ffi_node_handle(source) }) else { return false; };
    let Some(target) = crate::ffi_node_concrete::<Shape>(out) else { return false; };
    let Some(source) = crate::ffi_node_concrete::<Shape>(source) else { return false; };
    let Some(grid) = (unsafe { grid.as_ref() }) else { return false; };
    let Some(bounds) = (unsafe { bounds.as_ref() }) else { return false; };
    if Arc::ptr_eq(&target, &source) { return false; }
    let mapper = ShapeScale9Mapper {
        map_x: Arc::new(scale9_axis(grid.x, grid.width, bounds.width, scale_x)),
        map_y: Arc::new(scale9_axis(grid.y, grid.height, bounds.height, scale_y)),
    };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        {
            let source = source.read().unwrap();
            let mut target = target.write().unwrap();
            map_scale9_shape_commands(
                &mut target.data.commands,
                &source.data.commands,
                &mapper,
                Some(&source.data.bounds_state),
            );
            map_scale9_paints(&mut target.data.commands, &source.data.commands, &mapper, bounds, (stroke_x, stroke_y));
        }
        SCALE9_RASTERS.lock().unwrap().get_or_insert_with(HashSet::new).insert(flight_sdk::get_entity_id(&*target.read().unwrap()));
        flight_sdk::node::contract::invalidate_content(&out.node);
    })).is_ok()
}

// The textures a command list refers to, in first-use order: the texture table of Flight's flat command buffer.
fn shape_command_textures(commands: &[ShapeCommandToken]) -> Vec<Ref<Texture>> {
    let mut textures: Vec<Ref<Texture>> = Vec::new();
    for token in commands {
        if let ShapeCommandToken::Texture(texture) = token
            && !textures.iter().any(|known| Arc::ptr_eq(known, texture))
        {
            textures.push(texture.clone());
        }
    }
    textures
}

fn write_le_values(out: &mut [u8], at: &mut usize, values: &[f64]) {
    for value in values {
        out[*at..*at + 8].copy_from_slice(&value.to_le_bytes());
        *at += 8;
    }
}

/// The Haxe scale9 remap's first half. Flight maps the geometry of `source` into `target` through
/// OpenFL's grid (without the registered drawTriangles rule, which the Haxe remap applies), then writes
/// into `out`, as little-endian doubles: the source's flat command buffer length and buffer, the
/// target's length and buffer, and the width and height of each texture in the shared texture table.
/// Returns the byte size needed, which is written only when `capacity` holds it, or 0 when Flight
/// cannot write either list.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_graphics_scale9_export(
    target: *const crate::FlightNode, source: *const crate::FlightNode, grid: *const Rectangle, bounds: *const Rectangle,
    scale_x: f64, scale_y: f64, out: *mut u8, capacity: u32,
) -> u32 {
    let Some(target_node) = (unsafe { crate::ffi_node_handle(target) }) else { return 0; };
    let Some(source_node) = (unsafe { crate::ffi_node_handle(source) }) else { return 0; };
    let Some(target) = crate::ffi_node_concrete::<Shape>(target_node) else { return 0; };
    let Some(source) = crate::ffi_node_concrete::<Shape>(source_node) else { return 0; };
    let Some(grid) = (unsafe { grid.as_ref() }) else { return 0; };
    let Some(bounds) = (unsafe { bounds.as_ref() }) else { return 0; };
    if Arc::ptr_eq(&target, &source) { return 0; }
    let mapper = ShapeScale9Mapper {
        map_x: Arc::new(scale9_axis(grid.x, grid.width, bounds.width, scale_x)),
        map_y: Arc::new(scale9_axis(grid.y, grid.height, bounds.height, scale_y)),
    };
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let source = source.read().unwrap();
        let mut target = target.write().unwrap();
        map_scale9_shape_commands(&mut target.data.commands, &source.data.commands, &mapper, None);
        let textures = shape_command_textures(&source.data.commands);
        let source_slots = write_shape_command_buffer(&mut [], &source.data.commands, &textures);
        let target_slots = write_shape_command_buffer(&mut [], &target.data.commands, &textures);
        if source_slots == 0 || target_slots == 0 { return 0; }
        let sizes: Vec<f64> = textures.iter().flat_map(|texture| {
            let (width, height) = texture_size(&ShapeCommandToken::Texture(texture.clone())).unwrap_or((0.0, 0.0));
            [width, height]
        }).collect();
        let slots = 2 + source_slots + target_slots + 1 + sizes.len();
        let Ok(size) = u32::try_from(slots * 8) else { return 0; };
        if out.is_null() || capacity < size { return size; }
        let out = unsafe { std::slice::from_raw_parts_mut(out, size as usize) };
        let mut values = vec![0.0; source_slots.max(target_slots)];
        let mut at = 0;
        write_le_values(out, &mut at, &[source_slots as f64]);
        write_shape_command_buffer(&mut values[..source_slots], &source.data.commands, &textures);
        write_le_values(out, &mut at, &values[..source_slots]);
        write_le_values(out, &mut at, &[target_slots as f64]);
        write_shape_command_buffer(&mut values[..target_slots], &target.data.commands, &textures);
        write_le_values(out, &mut at, &values[..target_slots]);
        write_le_values(out, &mut at, &[textures.len() as f64]);
        write_le_values(out, &mut at, &sizes);
        size
    })).unwrap_or(0)
}

/// The Haxe scale9 remap's second half: replaces `target`'s commands with the flat command buffer in
/// `bytes` (little-endian doubles, unaligned), whose texture indices refer to `source`'s texture table,
/// and keeps the target's pixel-snapped scale9 raster.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_graphics_scale9_import(
    target: *const crate::FlightNode, source: *const crate::FlightNode, bytes: *const u8, length: u32,
) -> bool {
    let Some(out) = (unsafe { crate::ffi_node_handle(target) }) else { return false; };
    let Some(source_node) = (unsafe { crate::ffi_node_handle(source) }) else { return false; };
    let Some(target) = crate::ffi_node_concrete::<Shape>(out) else { return false; };
    let Some(source) = crate::ffi_node_concrete::<Shape>(source_node) else { return false; };
    if bytes.is_null() || length % 8 != 0 || Arc::ptr_eq(&target, &source) { return false; }
    let values: Vec<f64> = unsafe { std::slice::from_raw_parts(bytes, length as usize) }
        .chunks_exact(8).map(|chunk| f64::from_le_bytes(chunk.try_into().unwrap())).collect();
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let textures = shape_command_textures(&source.read().unwrap().data.commands);
        let mut commands = Vec::new();
        if !read_shape_command_buffer(&mut commands, &values, &textures) { return false; }
        let mut shape = target.write().unwrap();
        shape.data.commands = commands;
        SCALE9_RASTERS.lock().unwrap().get_or_insert_with(HashSet::new).insert(flight_sdk::get_entity_id(&*shape));
        drop(shape);
        flight_sdk::node::contract::invalidate_content(&out.node);
        true
    })).unwrap_or(false)
}
