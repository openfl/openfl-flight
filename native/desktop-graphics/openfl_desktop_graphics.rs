use std::any::Any;
use std::ffi::c_void;
use std::collections::HashSet;
use std::sync::{Arc, Mutex, RwLock};

use flight_sdk::{
    Bitmap, ClipRegion, Matrix, NodeRef, PathWinding, Rectangle, Ref, Texture, append_path_polygon,
    append_path_rectangle, as_node2d_ref, create_clip_region_from_contours, create_matrix,
    create_path, create_rectangle, equals_clip_region, flatten_path, get_node_children,
    get_node_local_bounds_rectangle, get_node_world_matrix, get_path_bounds, intersect_paths, inverse_matrix,
    martinez_path_boolean_kernel, multiply_matrix, set_node2d_clip, transform_path,
};
use flight_sdk::shape::{Shape, ShapeCommandNumbers, ShapeCommandToken, ShapeScale9Mapper, append_shape_elliptical_arc_to,
    append_shape_rounded_rectangle_with_corner_radii, clear_shape_commands, copy_shape_commands, map_scale9_shape_commands,
    register_default_shape_bounds_commands};
use flight_sdk::shape::contract::{ShapeBoundsCommand, ShapeRasterCache, ShapeRasterLayout, append_shape_geometry_command, get_path_command_operand_count,
    map_scale9_shape_draw_triangles, register_scale9_shape_command, register_shape_bounds_command};
use flight_sdk::texture::{TextureFilter, TextureUvTransform, TextureWrap, create_texture_2d, get_texture_source};
use flight_sdk::trianglebatch::{create_triangle_batch, resize_triangle_batch};
use serde_json::Value;

use crate::openfl_desktop_shape_rasterizer::{append_mask_contours, for_each_shape_triangle, paint_shape_pixels};

// Scale9 targets keep OpenFL's pixel-snapped raster instead of tessellated meshes, so their mapped
// corners land on whole pixels.
static SCALE9_RASTERS: Mutex<Option<HashSet<u64>>> = Mutex::new(None);

pub(crate) fn uses_scale9_raster(node: &dyn flight_sdk::Node) -> bool {
    SCALE9_RASTERS.lock().unwrap().as_ref().is_some_and(|rasters| rasters.contains(&flight_sdk::get_entity_id(node)))
}

pub(crate) fn graphics_raster_layout<'a>(
    source: &NodeRef, target: &'a Matrix, texture_limit: u32,
) -> impl Fn(&Rectangle, Option<[f64; 2]>) -> Option<ShapeRasterLayout> + 'a {
    let world = get_node_world_matrix(source);
    move |bounds, previous| retained_raster_layout(bounds, &world, target, texture_limit, previous)
}

fn retained_raster_layout(
    bounds: &Rectangle, world: &Matrix, target: &Matrix, texture_limit: u32,
    previous: Option<[f64; 2]>,
) -> Option<ShapeRasterLayout> {
    let mut inverse = world.clone();
    if !inverse_matrix(&mut inverse, world) { return None; }
    let mut display = target.clone();
    multiply_matrix(&mut display, target, &inverse);

    // OpenFL measures the world and display axes independently.
    let axis_scale = |a: f64, b: f64| if b == 0.0 { a.abs() } else { (a * a + b * b).sqrt() };
    let width = (bounds.width * axis_scale(world.a, world.b) * axis_scale(display.a, display.b)).abs();
    let height = (bounds.height * axis_scale(world.d, world.c) * axis_scale(display.d, display.c)).abs();
    if !width.is_finite() || !height.is_finite() || width < 1.0 || height < 1.0 || texture_limit == 0 { return None; }
    let limit = f64::from(texture_limit);
    let sx = width.min(limit) / bounds.width;
    let sy = height.min(limit) / bounds.height;

    // Replay the fractional offset inside the surface and submit it at the snapped device origin.
    let screen_x = target.a * bounds.x + target.c * bounds.y + target.tx;
    let screen_y = target.b * bounds.x + target.d * bounds.y + target.ty;
    let dx = (screen_x + 0.5).floor() - screen_x;
    let dy = (screen_y + 0.5).floor() - screen_y;
    let mut inverse_target = target.clone();
    if !inverse_matrix(&mut inverse_target, target) { return None; }
    let x = bounds.x + inverse_target.a * dx + inverse_target.c * dy;
    let y = bounds.y + inverse_target.b * dx + inverse_target.d * dy;

    let required = [(width + 1.0).ceil().min(limit), (height + 1.0).ceil().min(limit)];
    let backing_size = match previous {
        Some(size) if size[0] >= required[0] && size[1] >= required[1] => size,
        Some(_) => required.map(|size| (size * 1.25).floor().min(limit)),
        None => required,
    };
    Some(ShapeRasterLayout {
        bounds: create_rectangle(x, y, backing_size[0] / sx, backing_size[1] / sy),
        scale: [sx, sy],
        cache: ShapeRasterCache {
            backing_size,
            redraw_key: [required[0], required[1], 0.0],
        },
    })
}

#[cfg(test)]
mod graphics_raster_layout_tests {
    use super::{create_matrix, create_rectangle, multiply_matrix, retained_raster_layout};

    #[test]
    fn fractional_raster_snaps_grows_and_reuses_backing() {
        let bounds = create_rectangle(2.25, 3.375, 13.25, 10.5);
        let initial = create_matrix(1.5, 0.0, 0.0, 1.25, 8.25, 5.5);
        let layout = retained_raster_layout(&bounds, &initial, &initial, 16384, None).unwrap();
        assert_eq!(layout.cache.redraw_key, [21.0, 15.0, 0.0]);
        assert_eq!(layout.cache.backing_size, [21.0, 15.0]);
        assert!(((bounds.x - layout.bounds.x) * layout.scale[0] + 0.375).abs() < 1e-12);
        assert!(((bounds.y - layout.bounds.y) * layout.scale[1] + 0.28125).abs() < 1e-12);

        let grown = create_matrix(2.01, 0.0, 0.0, 1.25, 8.65, 5.5);
        let layout = retained_raster_layout(&bounds, &grown, &grown, 16384, Some(layout.cache.backing_size)).unwrap();
        assert_eq!(layout.cache.redraw_key, [28.0, 15.0, 0.0]);
        assert_eq!(layout.cache.backing_size, [35.0, 18.0]);

        let previous = Some(layout.cache.backing_size);
        let smaller = retained_raster_layout(&bounds, &initial, &initial, 16384, previous).unwrap();
        assert_eq!(smaller.cache.redraw_key, [21.0, 15.0, 0.0]);
        assert_eq!(smaller.cache.backing_size, [35.0, 18.0]);
        let tiny = create_matrix(0.05, 0.0, 0.0, 1.25, 8.25, 5.5);
        assert!(retained_raster_layout(&bounds, &tiny, &tiny, 16384, previous).is_none());

        let (sin, cos) = 27_f64.to_radians().sin_cos();
        let parent = create_matrix(1.4 * cos, 1.4 * sin, -0.85 * sin, 0.85 * cos, 15.25, 36.5);
        let child = create_matrix(1.9, 0.0, 0.0, 1.3, 0.0, 0.0);
        let mut nested = parent.clone();
        multiply_matrix(&mut nested, &parent, &child);
        let nested_layout = retained_raster_layout(&bounds, &nested, &nested, 16384, None).unwrap();
        assert_eq!(nested_layout.cache.backing_size, [37.0, 13.0]);
    }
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

fn token(value: &Value, texture: Option<&Ref<Texture>>) -> Option<ShapeCommandToken> {
    return Some(match value {
        Value::Null => ShapeCommandToken::Null,
        Value::Bool(value) => ShapeCommandToken::Boolean(*value),
        Value::Number(value) => ShapeCommandToken::Number(value.as_f64()?),
        Value::String(value) => ShapeCommandToken::String(value.clone()),
        Value::Array(values) => ShapeCommandToken::Numbers(ShapeCommandNumbers {
            values: values.iter().map(|value| value.as_f64().unwrap_or(f64::NAN)).collect(),
        }),
        Value::Object(value) if value.contains_key("texture") => ShapeCommandToken::Texture(texture?.clone()),
        Value::Object(value) if value.contains_key("matrix") => {
            let matrix = value.get("matrix")?.as_array()?;
            let channel = |index: usize| matrix.get(index)?.as_f64();
            ShapeCommandToken::Matrix(create_matrix(channel(0)?, channel(1)?, channel(2)?, channel(3)?, channel(4)?, channel(5)?))
        }
        Value::Object(value) if value.contains_key("nan") => ShapeCommandToken::Number(f64::NAN),
        _ => return None,
    });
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
pub unsafe extern "C" fn openfl_desktop_graphics_command(
    node: *const crate::FlightNode, bytes: *const u8, length: u32, bitmap: *const c_void,
) -> bool {
    let Some(node) = (unsafe { crate::ffi_node_handle(node) }) else { return false };
    let Some(shape) = crate::ffi_node_concrete::<Shape>(node) else { return false };
    if bytes.is_null() { return false; }
    let Ok(record) = serde_json::from_slice::<Value>(unsafe { std::slice::from_raw_parts(bytes, length as usize) }) else { return false; };
    let (Some(command), Some(arguments)) = (record[0].as_str(), record[1].as_array()) else { return false; };
    let bitmap = unsafe { bitmap.cast::<Ref<Bitmap>>().as_ref() };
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
            let [x, y] = arguments.as_slice() else { return false; };
            let Some((x, y)) = x.as_f64().zip(y.as_f64()) else { return false; };
            let changed = bitmap_stroke_origin(&mut shape.write().unwrap().data.commands, [x, y]);
            if changed { flight_sdk::node::contract::invalidate_content(&node.node); }
        } else if command == "ellipticalArcTo" {
            if arguments.len() != 7 { return false; }
            let number = |index: usize| arguments[index].as_f64().unwrap_or(0.0);
            append_shape_elliptical_arc_to(&shape, number(0), number(1), number(2),
                arguments[3].as_bool().unwrap_or(false), arguments[4].as_bool().unwrap_or(false), number(5), number(6));
        } else if command == "roundedCorners" {
            if arguments.len() != 8 { return false; }
            let n = |index: usize| arguments[index].as_f64().unwrap_or(0.0);
            append_shape_rounded_rectangle_with_corner_radii(&shape, n(0), n(1), n(2), n(3), n(4), n(5), n(6), n(7));
        } else {
            let texture = bitmap.map(|bitmap| {
                let mut texture = create_texture_2d();
                texture.source = Some(bitmap.clone());
                let sampler = &mut texture.texture_fields_mut().sampler;
                if record[2].as_bool() == Some(false) {
                    sampler.mag_filter = TextureFilter::Nearest;
                    sampler.min_filter = TextureFilter::Nearest;
                }
                if record[3].as_bool() == Some(true) {
                    sampler.wrap_u = TextureWrap::Repeat;
                    sampler.wrap_v = TextureWrap::Repeat;
                }
                sampler.mipmaps = false;
                Arc::new(RwLock::new(Texture::Texture2D(texture)))
            });
            let Some(mut tokens) = arguments.iter().map(|value| token(value, texture.as_ref())).collect::<Option<Vec<_>>>() else { return false; };
            let batch = if command == "drawTriangles" && tokens.len() == 5 {
                let batch = triangle_batch(&tokens);
                tokens.pop();
                batch
            } else { None };
            let mut shape = shape.write().unwrap();
            if let Some(batch) = batch {
                flight_sdk::attach_entity_binding(&mut *shape, Box::new(batch));
            }
            shape.data.commands.push(ShapeCommandToken::String(command.to_owned()));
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
        if matches!(name.as_str(), "lineStyle" | "lineTextureStyle" | "lineGradientStyle") { break; }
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
        if name == "beginFill" && *count == 3.0 {
            // Shader fills use their captured first bitmap input on the software path.
            let fallback = &source[index + 4];
            if let ShapeCommandToken::Texture(texture) = fallback {
                mapped[index] = ShapeCommandToken::String("beginTextureFill".into());
                mapped[index + 2] = ShapeCommandToken::Texture(texture.clone());
                mapped[index + 3] = ShapeCommandToken::Null;
                mapped[index + 4] = ShapeCommandToken::Boolean(true);
                start = Some((index, true));
            } else {
                mapped[index + 2] = ShapeCommandToken::Number(255.0);
                let opaque = matches!(fallback, ShapeCommandToken::Boolean(true));
                mapped[index + 3] = ShapeCommandToken::Number(if opaque { 1.0 } else { 0.0 });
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
        if matches!(name.as_str(), "beginGradientFill" | "lineGradientStyle") && *count == 8.0 {
            // OpenFL's Cairo shape renderer pads linear and radial gradients
            // for scale9 fills and strokes.
            mapped[index + 7] = ShapeCommandToken::String("pad".into());
            match &source[index + 2] {
                ShapeCommandToken::String(kind) if kind == "radial" => {
                    let focal = match source[index + 9] { ShapeCommandToken::Number(value) => value, _ => 0.0 };
                    let (matrix, focal) = map_scale9_radial_gradient(&source[index + 6], focal, mapper);
                    mapped[index + 6] = ShapeCommandToken::Matrix(matrix);
                    mapped[index + 9] = ShapeCommandToken::Number(focal);
                }
                ShapeCommandToken::String(kind) if kind == "linear" => {
                    mapped[index + 6] = ShapeCommandToken::Matrix(map_scale9_linear_gradient(&source[index + 6], mapper));
                }
                _ => {}
            }
        }
        index = end;
    }
    if let Some((begin, shader)) = start { fills.push((begin..index, shader)); }
    for (fill, shader) in fills.into_iter().rev() {
        if shader {
            if let Some((width, height)) = texture_size(&source[fill.start + 4]) {
                map_scale9_triangle_uvs(&mut mapped[fill.start + 5..fill.end], bounds.width.trunc() / width, bounds.height.trunc() / height);
            }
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
