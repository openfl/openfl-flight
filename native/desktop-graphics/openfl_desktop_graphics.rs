use std::ffi::c_void;
use std::sync::{Arc, RwLock};

use flight_sdk::{Bitmap, Ref, Texture, create_matrix};
use flight_sdk::shape::{Shape, ShapeCommandNumbers, ShapeCommandToken, append_shape_elliptical_arc_to,
    append_shape_rounded_rectangle_with_corner_radii, clear_shape_commands, copy_shape_commands, register_default_shape_bounds_commands};
use flight_sdk::texture::{TextureFilter, TextureUvTransform, TextureWrap, create_texture_2d};
use serde_json::Value;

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
        } else if command == "clear" {
            clear_shape_commands(&shape);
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
            let Some(tokens) = arguments.iter().map(|value| token(value, texture.as_ref())).collect::<Option<Vec<_>>>() else { return false; };
            let mut shape = shape.write().unwrap();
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
    })).is_ok();
}
