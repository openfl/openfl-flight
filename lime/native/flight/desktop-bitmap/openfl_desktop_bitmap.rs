use std::ffi::c_void;
use std::sync::OnceLock;

use flight_sdk::bitmap::contract::*;
use flight_sdk::image_codec::{DecodedImage, ImageEncodeOptions};
use flight_sdk::texture::{Texture, TextureUvTransform, create_clamp_linear_sampler, create_pixel_art_sampler};
use flight_sdk::Ref;
use serde_json::Value;

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_version(bitmap: *const Ref<Bitmap>) -> u32 {
    let Some(bitmap) = (unsafe { bitmap.as_ref() }) else { return 0; };
    bitmap.read().unwrap_or_else(std::sync::PoisonError::into_inner).version
}

/// Marks a straight bitmap premultiplied without converting its pixels, for one its caller has filled with
/// premultiplied bytes already (BitmapData's fill colour). Flight's convert_bitmap_alpha_type would multiply every
/// pixel; this sets the type and invalidates as that conversion does at its end. False for no bitmap.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_mark_premultiplied(bitmap: *const Ref<Bitmap>) -> bool {
    let Some(bitmap) = (unsafe { bitmap.as_ref() }) else { return false; };
    let mut bitmap = bitmap.write().unwrap_or_else(std::sync::PoisonError::into_inner);
    if bitmap.alpha_type != flight_sdk::texture::AlphaType::Premultiplied {
        bitmap.alpha_type = flight_sdk::texture::AlphaType::Premultiplied;
        invalidate_bitmap(&mut bitmap);
    }
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_texture_smoothing(texture: *const c_void, smoothing: bool) {
    let Some(texture) = (unsafe { texture.cast::<Ref<Texture>>().as_ref() }) else { return };
    let mut texture = texture.write().unwrap_or_else(std::sync::PoisonError::into_inner);
    texture.texture_fields_mut().sampler = if smoothing { create_clamp_linear_sampler() } else { create_pixel_art_sampler() };
}

fn region(bitmap: &Ref<Bitmap>, bounds: &Value) -> BitmapRegion {
    let size = bitmap.read().unwrap();
    let width = bounds[2].as_i64().unwrap_or(size.width as i64).clamp(0, i32::MAX as i64) as i32;
    let height = bounds[3].as_i64().unwrap_or(size.height as i64).clamp(0, i32::MAX as i64) as i32;
    create_bitmap_region(bitmap, bounds[0].as_i64().unwrap_or(0) as i32,
        bounds[1].as_i64().unwrap_or(0) as i32, width, height)
}

fn channel(value: &Value) -> ImageChannel {
    match value.as_i64() {
        Some(1) => ImageChannel::Green,
        Some(2) => ImageChannel::Blue,
        Some(3) => ImageChannel::Alpha,
        _ => ImageChannel::Red,
    }
}

fn blend(value: &Value) -> BitmapCompositeMode {
    match value.as_str() {
        Some("Add") => BitmapCompositeMode::Add,
        Some("Darken") => BitmapCompositeMode::Darken,
        Some("Difference") => BitmapCompositeMode::Difference,
        Some("DestinationOut") => BitmapCompositeMode::DestinationOut,
        Some("HardLight") => BitmapCompositeMode::HardLight,
        Some("Invert") => BitmapCompositeMode::Invert,
        Some("Lighten") => BitmapCompositeMode::Lighten,
        Some("Multiply") => BitmapCompositeMode::Multiply,
        Some("Overlay") => BitmapCompositeMode::Overlay,
        Some("Screen") => BitmapCompositeMode::Screen,
        Some("Subtract") => BitmapCompositeMode::Subtract,
        _ => BitmapCompositeMode::Normal,
    }
}

fn pixel_rows(bitmap: &Bitmap, region: &BitmapRegion, columns: usize, rows: usize) -> Option<(usize, usize, usize)> {
    let x = usize::try_from(region.x).ok()?;
    let y = usize::try_from(region.y).ok()?;
    if x.checked_add(columns)? > bitmap.width as usize || y.checked_add(rows)? > bitmap.height as usize {
        return None;
    }
    let stride = (bitmap.width as usize).checked_mul(4)?;
    let start = y.checked_mul(stride)?.checked_add(x.checked_mul(4)?)?;
    let length = columns.checked_mul(4)?;
    let end = start.checked_add((rows - 1).checked_mul(stride)?)?.checked_add(length)?;
    (end <= bitmap.data.len()).then_some((start, stride, length))
}

// Lime 8.4.0's unmultiply: rounded to the nearest, and at most 255
#[inline]
fn straight_channel(value: u8, alpha: u8) -> f32 {
    if alpha == 0 || alpha == 255 {
        f32::from(value)
    } else {
        let alpha = u32::from(alpha);
        ((u32::from(value) * 255 + (alpha >> 1)) / alpha).min(255) as f32
    }
}

// Lime 8.4.0's premultiply: each channel rounded to the nearest
#[inline]
fn premultiply_channel(color: u8, alpha: u8) -> u8 {
    ((u32::from(color) * u32::from(alpha) + 127) / 255) as u8
}

fn straight_channels() -> &'static [[u8; 256]; 256] {
    static CHANNELS: OnceLock<[[u8; 256]; 256]> = OnceLock::new();
    CHANNELS.get_or_init(|| {
        std::array::from_fn(|alpha| std::array::from_fn(|value| straight_channel(value as u8, alpha as u8) as u8))
    })
}

// This is Flight's straight-alpha source-over calculation, with the conversions
// used by BitmapData.getPixel32 and setPixel32 at the boundaries of that operation.
#[inline]
fn composite_pixel(dest: &mut [u8; 4], source: &[u8; 4], opaque: bool) {
    let source_alpha = source[3];
    let dest_alpha = dest[3];
    if source_alpha == 255 {
        *dest = *source;
        return;
    }
    if source_alpha == 0 && dest_alpha == 255 {
        return;
    }
    if dest_alpha == 255 {
        // The straight-alpha result stays opaque. A denominator of 255 has no
        // half-integer ties, so this is the same rounding as the float blend.
        let channels = &straight_channels()[usize::from(source_alpha)];
        let weight = u32::from(source_alpha);
        for (dest, source) in dest[..3].iter_mut().zip(&source[..3]) {
            let sum = u32::from(channels[usize::from(*source)]) * weight + u32::from(*dest) * (255 - weight);
            *dest = ((sum + 127) / 255) as u8;
        }
        return;
    }
    let sa = f32::from(source_alpha) / 255.0;
    let da = f32::from(dest_alpha) / 255.0;
    let output_alpha = sa + da * (1.0 - sa);
    if output_alpha == 0.0 {
        if opaque {
            dest[3] = 255;
        } else {
            dest.fill(0);
        }
        return;
    }
    let alpha = if opaque { 255 } else { (output_alpha * 255.0).round() as u8 };
    for (dest, source) in dest[..3].iter_mut().zip(&source[..3]) {
        let s = straight_channel(*source, source_alpha);
        let d = straight_channel(*dest, dest_alpha);
        let result = ((s * sa + d * da * (1.0 - sa)) / output_alpha).round() as u8;
        *dest = if alpha == 255 { result } else { premultiply_channel(result, alpha) };
    }
    dest[3] = alpha;
}

fn black_over_opaque() -> &'static [[u8; 256]; 256] {
    static CHANNELS: OnceLock<[[u8; 256]; 256]> = OnceLock::new();
    CHANNELS.get_or_init(|| {
        let mut channels = [[0; 256]; 256];
        for (alpha, row) in channels.iter_mut().enumerate() {
            let source = [0, 0, 0, alpha as u8];
            for (channel, result) in row.iter_mut().enumerate() {
                let mut dest = [channel as u8, 0, 0, 255];
                composite_pixel(&mut dest, &source, false);
                *result = dest[0];
            }
        }
        channels
    })
}

fn solid_black_alpha(pixels: &[u8]) -> Option<u8> {
    let [0, 0, 0, alpha] = *pixels.first_chunk::<4>()? else { return None; };
    (alpha > 0 && alpha < 255 && pixels[4..] == pixels[..pixels.len() - 4]).then_some(alpha)
}

fn dim_pixel_tail(dest: &mut [[u8; 4]], source: &[u8; 4], opaque: bool) {
    // Three 16-bit lanes hold the per-channel products and biases.
    // The high-byte correction rounds each product independently when dividing by 255.
    const MASK: u64 = 0x00FF_00FF_00FF;
    const BIAS: u64 = 0x0080_0080_0080;
    let remaining = u64::from(255 - source[3]);
    for pixel in dest {
        let [red, green, blue, alpha] = *pixel;
        if alpha == 255 {
            let lanes = u64::from(red) | (u64::from(green) << 16) | (u64::from(blue) << 32);
            let biased = lanes.wrapping_mul(remaining).wrapping_add(BIAS);
            let dimmed = biased.wrapping_add((biased >> 8) & MASK) >> 8;
            *pixel = [dimmed as u8, (dimmed >> 16) as u8, (dimmed >> 32) as u8, 255];
        } else {
            composite_pixel(pixel, source, opaque);
        }
    }
}

const RGBA_ALPHA_BITS: u128 = 0xff00_0000_ff00_0000_ff00_0000_ff00_0000;

fn dim_pixels(dest: &mut [u8], source: &[u8; 4], opaque: bool) {
    const CHANNELS: u128 = 0x00ff_00ff_00ff_00ff_00ff_00ff_00ff_00ff;
    const BIAS: u128 = 0x0080_0080_0080_0080_0080_0080_0080_0080;
    let remaining = u128::from(255 - source[3]);
    let (groups, tail) = dest.as_chunks_mut::<16>();
    for dest in groups {
        let pixels = u128::from_le_bytes(*dest);
        if pixels & RGBA_ALPHA_BITS != RGBA_ALPHA_BITS {
            dim_pixel_tail(dest.as_chunks_mut::<4>().0, source, opaque);
            continue;
        }
        // Even and odd bytes occupy independent 16-bit lanes during rounding.
        let even = (pixels & CHANNELS).wrapping_mul(remaining).wrapping_add(BIAS);
        let odd = ((pixels >> 8) & CHANNELS).wrapping_mul(remaining).wrapping_add(BIAS);
        let even = (even.wrapping_add((even >> 8) & CHANNELS) >> 8) & CHANNELS;
        let odd = odd.wrapping_add((odd >> 8) & CHANNELS) & (CHANNELS << 8);
        *dest = (even | odd | RGBA_ALPHA_BITS).to_le_bytes();
    }
    dim_pixel_tail(tail.as_chunks_mut::<4>().0, source, opaque);
}

fn composite_pixels(dest: &mut [u8], source: &[u8], opaque: bool, black: &[[u8; 256]; 256]) {
    for (dest, source) in dest.as_chunks_mut::<4>().0.iter_mut().zip(source.as_chunks::<4>().0) {
        match *source {
            [0, 0, 0, alpha] if dest[3] == 255 && alpha > 0 && alpha < 255 => {
                let channels = &black[usize::from(alpha)];
                dest[0] = channels[usize::from(dest[0])];
                dest[1] = channels[usize::from(dest[1])];
                dest[2] = channels[usize::from(dest[2])];
            }
            _ => composite_pixel(dest, source, opaque),
        }
    }
}

fn composite_row(dest: &mut [u8], source: &[u8], opaque: bool, black: &[[u8; 256]; 256]) {
    // Inspect four RGBA alpha bytes together before compositing mixed pixels.
    let (dest_groups, dest_tail) = dest.as_chunks_mut::<16>();
    let (source_groups, source_tail) = source.as_chunks::<16>();
    for (dest, source) in dest_groups.iter_mut().zip(source_groups) {
        let alpha = u128::from_le_bytes(*source) & RGBA_ALPHA_BITS;
        if alpha == RGBA_ALPHA_BITS {
            *dest = *source;
            continue;
        }
        if alpha == 0 {
            let pixels = u128::from_le_bytes(*dest);
            if pixels & RGBA_ALPHA_BITS == RGBA_ALPHA_BITS || (!opaque && pixels == 0) {
                continue;
            }
        }
        composite_pixels(dest, source, opaque, black);
    }
    composite_pixels(dest_tail, source_tail, opaque, black);
}

#[derive(Clone, Copy)]
enum BitmapTransfer {
    Raw,
    Composite(bool),
    Straight,
    Premultiplied,
    Opaque,
}

fn transfer_row(dest: &mut [u8], source: &[u8], transfer: BitmapTransfer) {
    dest.copy_from_slice(source);
    match transfer {
        BitmapTransfer::Straight => {
            let channels = straight_channels();
            for [red, green, blue, alpha] in dest.as_chunks_mut::<4>().0 {
                let straight = &channels[usize::from(*alpha)];
                *red = straight[usize::from(*red)];
                *green = straight[usize::from(*green)];
                *blue = straight[usize::from(*blue)];
            }
        }
        BitmapTransfer::Premultiplied => {
            for [red, green, blue, alpha] in dest.as_chunks_mut::<4>().0 {
                if *alpha == 255 { continue; }
                *red = premultiply_channel(*red, *alpha);
                *green = premultiply_channel(*green, *alpha);
                *blue = premultiply_channel(*blue, *alpha);
            }
        }
        BitmapTransfer::Opaque => {
            for pixel in dest.as_chunks_mut::<4>().0 {
                pixel[3] = 255;
            }
        }
        _ => {}
    }
}

fn snapshot_packed_region(source: &BitmapRegion, columns: usize, rows: usize) -> Option<Vec<u8>> {
    let bitmap = source.bitmap.read().unwrap_or_else(std::sync::PoisonError::into_inner);
    let (start, stride, length) = pixel_rows(&bitmap, source, columns, rows)?;
    let mut snapshot = Vec::with_capacity(length.checked_mul(rows)?);
    for row in 0..rows {
        let offset = start + row * stride;
        snapshot.extend_from_slice(&bitmap.data[offset..offset + length]);
    }
    Some(snapshot)
}

fn copy_packed_region(dest: &BitmapRegion, source: &BitmapRegion, transfer: BitmapTransfer) -> Option<()> {
    let columns = source.width.min(dest.width).max(0) as usize;
    let rows = source.height.min(dest.height).max(0) as usize;
    if columns == 0 || rows == 0 { return Some(()); }
    // Snapshot only the source rectangle so overlapping copies use the original pixels.
    let snapshot = snapshot_packed_region(source, columns, rows)?;
    let mut bitmap = dest.bitmap.write().unwrap_or_else(std::sync::PoisonError::into_inner);
    let (start, stride, length) = pixel_rows(&bitmap, dest, columns, rows)?;
    let composite = match transfer {
        BitmapTransfer::Composite(opaque) => Some((opaque, black_over_opaque(), solid_black_alpha(&snapshot))),
        _ => None,
    };
    for (row, source) in snapshot.chunks_exact(length).enumerate() {
        let offset = start + row * stride;
        let dest = &mut bitmap.data[offset..offset + length];
        if let Some((opaque, black, solid)) = composite {
            if let Some(alpha) = solid {
                dim_pixels(dest, &[0, 0, 0, alpha], opaque);
            } else {
                composite_row(dest, source, opaque, black);
            }
        } else {
            transfer_row(dest, source, transfer);
        }
    }
    invalidate_bitmap(&mut bitmap);
    Some(())
}

#[inline]
fn round_byte(value: f32) -> u8 {
    // Add the half in f64 so a value just below a half-integer cannot round up early.
    (f64::from(value) + 0.5) as u8
}

#[inline]
fn premultiply_sampled(color: u8, alpha: u8) -> u8 {
    premultiply_channel(color, alpha)
}

#[inline]
fn blend_sampled_pixel(
    dest: [u8; 4], source: [u8; 4], opaque: bool, straight: &[[u8; 256]; 256],
) -> [u8; 4] {
    let [red, green, blue, source_alpha] = source;
    let [dest_red, dest_green, dest_blue, dest_alpha] = dest;
    if source_alpha == 255 {
        return source;
    }
    if dest_alpha == 255 {
        if source_alpha == 0 { return dest; }
        // With an opaque destination, the RGB rounding has no half-integer ties.
        let weight = u32::from(source_alpha);
        let blend = |source: u8, dest: u8| {
            ((u32::from(source) * weight + u32::from(dest) * (255 - weight) + 127) / 255) as u8
        };
        return [blend(red, dest_red), blend(green, dest_green), blend(blue, dest_blue), 255];
    }
    if dest_alpha == 0 {
        let alpha = if opaque { 255 } else { source_alpha };
        return [premultiply_sampled(red, alpha), premultiply_sampled(green, alpha),
            premultiply_sampled(blue, alpha), alpha];
    }
    let dest_colors = &straight[usize::from(dest_alpha)];
    if source_alpha == 0 {
        // The original straight destination is written back through the fixed-point conversion.
        let alpha = if opaque { 255 } else { dest_alpha };
        return [premultiply_sampled(dest_colors[usize::from(dest_red)], alpha),
            premultiply_sampled(dest_colors[usize::from(dest_green)], alpha),
            premultiply_sampled(dest_colors[usize::from(dest_blue)], alpha), alpha];
    }
    let sa = f32::from(source_alpha) / 255.0;
    let da = f32::from(dest_alpha) / 255.0;
    let dest_weight = (1.0 - sa) * da;
    let output_alpha = sa + dest_weight;
    let alpha = if opaque { 255 } else { round_byte(output_alpha * 255.0) };
    let blend = |source: u8, dest: u8| {
        let source = f32::from(source);
        let dest = f32::from(dest_colors[usize::from(dest)]);
        // Keep Flight's normal straight-alpha blend and BitmapData's byte
        // quantization, including both terms even when the source color is equal.
        let source = (1.0 - da) * source + da * source;
        let value = round_byte((sa * source + dest_weight * dest) / output_alpha);
        premultiply_sampled(value, alpha)
    };
    [blend(red, dest_red), blend(green, dest_green), blend(blue, dest_blue), alpha]
}

fn sample_alpha_scaled_bitmap<const COMPOSITE: bool>(
    dest: &BitmapRegion, source: &BitmapRegion, x: f64, y: f64, scale: f32, opaque_dest: bool,
) -> Option<()> {
    let columns = usize::try_from(dest.width).ok()?;
    let rows = usize::try_from(dest.height).ok()?;
    let source_columns = usize::try_from(source.width).ok()?;
    let source_rows = usize::try_from(source.height).ok()?;
    if columns == 0 || rows == 0 { return Some(()); }
    if source_columns == 0 || source_rows == 0 { return None; }
    let source = snapshot_packed_region(source, source_columns, source_rows)?;
    let mut bitmap = dest.bitmap.write().unwrap_or_else(std::sync::PoisonError::into_inner);
    let (start, stride, length) = pixel_rows(&bitmap, dest, columns, rows)?;
    let sample = |index: usize, offset: f64, limit: usize| {
        let pixel = (index as f64 + offset).round() as i32;
        usize::try_from(pixel).ok().filter(|pixel| *pixel < limit)
    };
    let x_samples: Vec<_> = (0..columns).map(|column| sample(column, x, source_columns)).collect();
    let alphas: [u8; 256] = std::array::from_fn(|alpha| round_byte(alpha as f32 * scale));
    let straight = straight_channels();
    let opaque = alphas[255];
    let opaque_colors: [u8; 256] = std::array::from_fn(|color| {
        straight[usize::from(opaque)][usize::from(premultiply_sampled(color as u8, opaque))]
    });
    let source = source.as_chunks::<4>().0;
    let sample_pixel = |[red, green, blue, alpha]: [u8; 4]| {
        let scaled = alphas[usize::from(alpha)];
        if scaled == 0 { return [0; 4]; }
        let channel = |component: u8| {
            if alpha == 255 {
                return opaque_colors[usize::from(component)];
            }
            // Preserve both straight-to-premultiplied round trips from BitmapData.draw.
            let values = &straight[usize::from(alpha)];
            let first = values[usize::from(component)];
            let quantized = values[usize::from(premultiply_sampled(first, alpha))];
            straight[usize::from(scaled)][usize::from(premultiply_sampled(quantized, scaled))]
        };
        [channel(red), channel(green), channel(blue), scaled]
    };
    for row in 0..rows {
        let offset = start + row * stride;
        let output = &mut bitmap.data[offset..offset + length];
        let input_offset = sample(row, y, source_rows).map(|row| row * source_columns);
        for (pixel, column) in output.as_chunks_mut::<4>().0.iter_mut().zip(&x_samples) {
            let sampled = match (input_offset, column) {
                (Some(offset), Some(column)) => sample_pixel(source[offset + column]),
                _ => [0; 4],
            };
            *pixel = if COMPOSITE { blend_sampled_pixel(*pixel, sampled, opaque_dest, straight) } else { sampled };
        }
    }
    invalidate_bitmap(&mut bitmap);
    Some(())
}

// BitmapData.draw of a bitmap through an affine inverse with nearest sampling and no color transform, in one pass:
// the same pixels as unpremultiplying the source, Flight's transform_bitmap (Nearest, Transparent edges), Flight's
// normal composite on straight pixels and the write back, which the general draw path runs as separate bitmaps.
// `offset` is the destination region's position in the transformed raster the matrix maps from.
fn draw_affine_bitmap(
    dest: &BitmapRegion, source: &BitmapRegion, matrix: &[f64; 6], offset: (i64, i64), opaque_dest: bool,
) -> Option<()> {
    let columns = usize::try_from(dest.width).ok()?;
    let rows = usize::try_from(dest.height).ok()?;
    let source_columns = usize::try_from(source.width).ok()?;
    let source_rows = usize::try_from(source.height).ok()?;
    if columns == 0 || rows == 0 { return Some(()); }
    if source_columns == 0 || source_rows == 0 { return None; }
    let source = snapshot_packed_region(source, source_columns, source_rows)?;
    let mut bitmap = dest.bitmap.write().unwrap_or_else(std::sync::PoisonError::into_inner);
    let (start, stride, length) = pixel_rows(&bitmap, dest, columns, rows)?;
    let straight = straight_channels();
    let source = source.as_chunks::<4>().0;
    let [a, b, c, d, e, f] = *matrix;
    let (width, height) = (source_columns as i32, source_rows as i32);
    for row in 0..rows {
        let y = (row as i64 + offset.1) as f64 + 0.5;
        let line = start + row * stride;
        let output = &mut bitmap.data[line..line + length];
        for (column, pixel) in output.as_chunks_mut::<4>().0.iter_mut().enumerate() {
            let x = (column as i64 + offset.0) as f64 + 0.5;
            // transform_bitmap's nearest sample: the containing cell of the mapped pixel centre
            let ix = (a * x + c * y + e).floor() as i32;
            let iy = (b * x + d * y + f).floor() as i32;
            let sampled = if ix >= 0 && ix < width && iy >= 0 && iy < height {
                let [red, green, blue, alpha] = source[iy as usize * source_columns + ix as usize];
                if alpha == 0 { [0; 4] } else {
                    let values = &straight[usize::from(alpha)];
                    [values[usize::from(red)], values[usize::from(green)], values[usize::from(blue)], alpha]
                }
            } else { [0; 4] };
            *pixel = blend_sampled_pixel(*pixel, sampled, opaque_dest, straight);
        }
    }
    invalidate_bitmap(&mut bitmap);
    Some(())
}

// BitmapData.colorTransform on premultiplied pixels, as its Haxe loop does it: unpremultiply (alpha 0 reads as 0), one
// rounded and clamped table per straight channel, then premultiply by the new alpha. `scale` and `bias` are the
// ColorTransform's multipliers and offsets in red, green, blue, alpha order.
fn color_transform_premultiplied(dest: &BitmapRegion, scale: &[f64; 4], bias: &[f64; 4]) -> Option<()> {
    let columns = usize::try_from(dest.width).ok()?;
    let rows = usize::try_from(dest.height).ok()?;
    if columns == 0 || rows == 0 { return Some(()); }
    // Haxe's Math.round is floor(x + 0.5); the table clamps to 0..255 after it
    let tables: [[u8; 256]; 4] = std::array::from_fn(|channel| std::array::from_fn(|value| {
        ((value as f64 * scale[channel] + bias[channel]) + 0.5).floor().clamp(0.0, 255.0) as u8
    }));
    let mut bitmap = dest.bitmap.write().unwrap_or_else(std::sync::PoisonError::into_inner);
    let (start, stride, length) = pixel_rows(&bitmap, dest, columns, rows)?;
    let straight = straight_channels();
    for row in 0..rows {
        let line = start + row * stride;
        for pixel in bitmap.data[line..line + length].as_chunks_mut::<4>().0.iter_mut() {
            let [red, green, blue, alpha] = *pixel;
            let next_alpha = tables[3][usize::from(alpha)];
            if next_alpha == 0 {
                *pixel = [0; 4];
                continue;
            }
            let unmultiplied = if alpha == 0 { [0, 0, 0] } else {
                let values = &straight[usize::from(alpha)];
                [values[usize::from(red)], values[usize::from(green)], values[usize::from(blue)]]
            };
            let mut next: [u8; 3] = std::array::from_fn(|channel| tables[channel][usize::from(unmultiplied[channel])]);
            if next_alpha != 255 {
                for value in &mut next { *value = premultiply_channel(*value, next_alpha); }
            }
            *pixel = [next[0], next[1], next[2], next_alpha];
        }
    }
    invalidate_bitmap(&mut bitmap);
    Some(())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_operation(
    source: *const Ref<Bitmap>, dest: *const Ref<Bitmap>, map: *const Ref<Bitmap>,
    data: *const u8, length: i32, output: *mut u8, output_length: i32,
) -> i32 {
    if data.is_null() || length <= 0 { return -1; }
    let Ok(request) = serde_json::from_slice::<Value>(unsafe { std::slice::from_raw_parts(data, length as usize) }) else { return -1; };
    let Some(source) = (unsafe { source.as_ref() }) else { return -1; };
    let source = region(source, &request["source"]);
    let args = &request["args"];
    let integer = |index: usize| args[index].as_i64().unwrap_or(0) as u32;
    let real = |index: usize| args[index].as_f64().unwrap_or(0.0);
    let write_words = |words: &[u32]| {
        let length = words.len() * 4;
        if output.is_null() || output_length < length as i32 { return false; }
        let output = unsafe { std::slice::from_raw_parts_mut(output, length) };
        for (word, bytes) in words.iter().zip(output.chunks_exact_mut(4)) {
            bytes.copy_from_slice(&word.to_le_bytes());
        }
        true
    };

    let operation = request["operation"].as_str();
    if operation == Some("bounds") {
        let Some(bounds) = get_bitmap_color_bounds_rectangle(&source, integer(0), integer(1), args[2].as_bool().unwrap_or(true))
            else { return 0; };
        return if write_words(&[bounds.x as i32 as u32, bounds.y as i32 as u32, bounds.width as u32, bounds.height as u32]) { 1 } else { -1 };
    }
    if operation == Some("histogram") {
        let bins = get_bitmap_histogram(&source);
        let words: Vec<u32> = bins.red.into_iter().chain(bins.green).chain(bins.blue).chain(bins.alpha).collect();
        return if write_words(&words) { 0 } else { -1 };
    }

    let Some(dest) = (unsafe { dest.as_ref() }) else { return -1; };
    let mut dest = region(dest, &request["dest"]);
    match operation {
        Some("copy") => {
            let composite = args[0].as_bool().unwrap_or(false);
            if composite || copy_packed_region(&dest, &source, BitmapTransfer::Raw).is_none() {
                copy_bitmap_pixels(&mut dest, &source, composite);
            }
        }
        Some("compositePremultiplied") => {
            let transfer = BitmapTransfer::Composite(args[0].as_bool().unwrap_or(false));
            if copy_packed_region(&dest, &source, transfer).is_none() { return -1; }
        }
        Some("transfer") => {
            let transfer = match args[0].as_str() {
                Some("straight") => BitmapTransfer::Straight,
                Some("premultiplied") => BitmapTransfer::Premultiplied,
                Some("opaque") => BitmapTransfer::Opaque,
                _ => return -1,
            };
            if copy_packed_region(&dest, &source, transfer).is_none() { return -1; }
        }
        Some("sampleAlpha") => {
            if sample_alpha_scaled_bitmap::<false>(&dest, &source, real(0), real(1), real(2) as f32, false).is_none() { return -1; }
        }
        Some("drawAlpha") => {
            if sample_alpha_scaled_bitmap::<true>(&dest, &source, real(0), real(1), real(2) as f32,
                args[3].as_bool().unwrap_or(false)).is_none() { return -1; }
        }
        Some("drawAffine") => {
            let matrix: [f64; 6] = std::array::from_fn(real);
            let offset = (args[6].as_i64().unwrap_or(0), args[7].as_i64().unwrap_or(0));
            if draw_affine_bitmap(&dest, &source, &matrix, offset, args[8].as_bool().unwrap_or(false)).is_none() { return -1; }
        }
        Some("colorTransform") => {
            // Each value as the two 32-bit halves of its IEEE bits, so the tables round exactly as the Haxe loop's do
            let value = |index: usize| f64::from_bits((u64::from(integer(index * 2)) << 32) | u64::from(integer(index * 2 + 1)));
            let scale: [f64; 4] = std::array::from_fn(value);
            let bias: [f64; 4] = std::array::from_fn(|index| value(index + 4));
            if color_transform_premultiplied(&dest, &scale, &bias).is_none() { return -1; }
        }
        Some("channel") => copy_bitmap_channel(&mut dest, channel(&args[0]), &source, channel(&args[1])),
        Some("transform") => {
            let matrix: [f64; 6] = std::array::from_fn(real);
            let sample = if args[6].as_bool() == Some(true) { BitmapResizeMode::Bilinear } else { BitmapResizeMode::Nearest };
            transform_bitmap(&mut dest, &source, &matrix, BitmapEdgeMode::Transparent, sample);
        }
        Some("composite") => composite_bitmap_region(&mut dest, &source, blend(&args[0])),
        Some("merge") => merge_bitmap(&mut dest, &source, real(0) as f32, real(1) as f32, real(2) as f32, real(3) as f32),
        _ => return -1,
    }
    0
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_encode(
    bitmap: *const Ref<Bitmap>, jpeg: bool, quality: f32,
) -> *mut Box<[u8]> {
    let Some(bitmap) = (unsafe { bitmap.as_ref() }) else { return std::ptr::null_mut(); };
    let bitmap = bitmap.read().unwrap();
    let image = DecodedImage {
        data: bitmap.data.to_vec().into_boxed_slice(), width: bitmap.width as usize, height: bitmap.height as usize,
    };
    let mime = if jpeg { "image/jpeg" } else { "image/png" };
    let host = flight_host_image_codecs::create_image_codecs_host(None);
    flight_host_image_codecs::encode_image_with_image_codecs_host(&host, &image, mime,
        Some(&ImageEncodeOptions { quality: Some(quality) }))
        .map_or(std::ptr::null_mut(), |bytes| Box::into_raw(Box::new(bytes)))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_encoded_length(bytes: *const Box<[u8]>) -> i32 {
    unsafe { bytes.as_ref() }.and_then(|bytes| i32::try_from(bytes.len()).ok()).unwrap_or(0)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_read_encoded(bytes: *const Box<[u8]>, output: *mut u8, length: i32) -> bool {
    let Some(bytes) = (unsafe { bytes.as_ref() }) else { return false; };
    if output.is_null() || length < 0 || bytes.len() != length as usize { return false; }
    unsafe { std::ptr::copy_nonoverlapping(bytes.as_ptr(), output, bytes.len()); }
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_free_encoded(bytes: *mut Box<[u8]>) {
    if !bytes.is_null() { drop(unsafe { Box::from_raw(bytes) }); }
}

// BitmapData.draw through Cairo: a bitmap's pixels go straight into a Cairo ARGB32 surface's memory and back, with no
// copies between them. Cairo stores a premultiplied pixel as a native-endian 32-bit word, alpha high, as
// openfl_cairo_replace_pixels and openfl_cairo_copy_pixels convert it.
fn cairo_rows(bitmap: &Bitmap, stride: i32, width: i32, height: i32) -> Option<(usize, usize, usize)> {
    if width <= 0 || height <= 0 || width as u32 != bitmap.width || height as u32 != bitmap.height { return None; }
    let width = width as usize;
    let height = height as usize;
    let stride = usize::try_from(stride).ok()?;
    if stride < width.checked_mul(4)? || bitmap.data.len() != width.checked_mul(height)?.checked_mul(4)? { return None; }
    Some((width, height, stride))
}

#[inline]
fn rgba_order(format: flight_sdk::texture::PixelFormat) -> [usize; 4] {
    match format {
        flight_sdk::texture::PixelFormat::Bgra8Unorm => [2, 1, 0, 3],
        _ => [0, 1, 2, 3],
    }
}

/// Fills the Cairo surface memory at `target` with the bitmap's premultiplied pixels. False when the sizes differ.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_to_cairo(bitmap: *const Ref<Bitmap>, target: *mut u8, stride: i32, width: i32, height: i32) -> bool {
    let Some(bitmap) = (unsafe { bitmap.as_ref() }) else { return false; };
    if target.is_null() { return false; }
    let bitmap = bitmap.read().unwrap_or_else(std::sync::PoisonError::into_inner);
    let Some((width, height, stride)) = cairo_rows(&bitmap, stride, width, height) else { return false; };
    let [r, g, b, a] = rgba_order(bitmap.format);
    let surface = unsafe { std::slice::from_raw_parts_mut(target, (height - 1) * stride + width * 4) };
    for row in 0..height {
        let input = &bitmap.data[row * width * 4..(row + 1) * width * 4];
        let output = &mut surface[row * stride..row * stride + width * 4];
        for (pixel, word) in input.as_chunks::<4>().0.iter().zip(output.as_chunks_mut::<4>().0) {
            let argb = (u32::from(pixel[a]) << 24) | (u32::from(pixel[r]) << 16) | (u32::from(pixel[g]) << 8) | u32::from(pixel[b]);
            *word = argb.to_ne_bytes();
        }
    }
    true
}

/// Writes the Cairo surface memory at `source` back into the bitmap, which is marked changed only when a pixel differs.
/// 1 when it changed, 0 when it did not, -1 when the sizes differ.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_bitmap_from_cairo(bitmap: *const Ref<Bitmap>, source: *const u8, stride: i32, width: i32, height: i32) -> i32 {
    let Some(bitmap) = (unsafe { bitmap.as_ref() }) else { return -1; };
    if source.is_null() { return -1; }
    let mut bitmap = bitmap.write().unwrap_or_else(std::sync::PoisonError::into_inner);
    let Some((width, height, stride)) = cairo_rows(&bitmap, stride, width, height) else { return -1; };
    let [r, g, b, a] = rgba_order(bitmap.format);
    let surface = unsafe { std::slice::from_raw_parts(source, (height - 1) * stride + width * 4) };
    let mut changed = false;
    for row in 0..height {
        let input = &surface[row * stride..row * stride + width * 4];
        let output = &mut bitmap.data[row * width * 4..(row + 1) * width * 4];
        for (word, pixel) in input.as_chunks::<4>().0.iter().zip(output.as_chunks_mut::<4>().0) {
            let argb = u32::from_ne_bytes(*word);
            let mut drawn = [0u8; 4];
            drawn[r] = (argb >> 16) as u8;
            drawn[g] = (argb >> 8) as u8;
            drawn[b] = argb as u8;
            drawn[a] = (argb >> 24) as u8;
            if *pixel != drawn {
                *pixel = drawn;
                changed = true;
            }
        }
    }
    if changed { invalidate_bitmap(&mut bitmap); }
    i32::from(changed)
}
