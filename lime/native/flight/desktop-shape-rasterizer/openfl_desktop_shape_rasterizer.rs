use std::any::Any;
use std::sync::Arc;

use flight_sdk::shape::contract::ShapeGeometryEnd;
use flight_sdk::shape::{
    ShapeCommandNumbers, ShapeCommandToken, get_shape_fill_regions, get_shape_stroke_outline_regions, get_shape_stroke_regions,
    write_shape_geometry_command_end,
};
use flight_sdk::texture::{
    AlphaType, PixelFormat, TextureFilter, TextureUvTransform, TextureWrap, get_texture_source,
};
use flight_sdk::{
    Bitmap, CanvasRenderingContext2D, GlRenderState, Matrix, PathCommand, PathWinding, StrokeCap, StrokeJoin,
    WgpuRenderState, create_path, flatten_path, get_bitmap_pixel, transform_path,
};
use tiny_skia::{
    Color, FillRule, FilterQuality, GradientStop, LineCap, LineJoin, LinearGradient, Paint, Pattern,
    PathStroker, Pixmap, PixmapMut, Point, RadialGradient, Shader, SpreadMode, Stroke, Transform,
};

use crate::openfl_desktop_text_canvas::{canvas_path, with_canvas_pixels};

pub(super) fn for_each_shape_triangle(args: &[ShapeCommandToken], mut visit: impl FnMut(&[f64], [usize; 3])) {
    let Some(vertices) = numbers(args, 0) else { return; };
    let indices = numbers(args, 1);
    let culling = args.get(3).and_then(ShapeCommandToken::as_str);
    let count = indices.map_or(vertices.len() / 2, |indices| indices.len());
    let offset = |slot: usize| {
        let vertex = indices.map_or(slot as f64, |indices| indices[slot]);
        (vertex >= 0.0 && vertex.fract() == 0.0 && vertex < (vertices.len() / 2) as f64).then(|| vertex as usize * 2)
    };
    for first in (0..count.saturating_sub(2)).step_by(3) {
        let (Some(a), Some(b), Some(c)) = (offset(first), offset(first + 1), offset(first + 2)) else { continue; };
        let area = (vertices[b] - vertices[a]) * (vertices[c + 1] - vertices[a + 1])
            - (vertices[b + 1] - vertices[a + 1]) * (vertices[c] - vertices[a]);
        if !area.is_finite() || area == 0.0 { continue; }
        if culling == Some("positive") && area > 0.0 || culling == Some("negative") && area < 0.0 { continue; }
        visit(vertices, [a, b, c]);
    }
}

pub(super) fn append_mask_contours(
    commands: &[ShapeCommandToken],
    transform: &Matrix,
    contours: &mut Vec<Vec<f64>>,
) {
    let (groups, _) = collect_paints(commands, Transform::identity());
    let mut transformed = create_path(None);
    for geometry in &groups {
        let fills = get_shape_fill_regions(geometry).into_iter().flatten();
        let strokes = get_shape_stroke_outline_regions(geometry).into_iter().flatten();
        for region in fills.chain(strokes) {
            transform_path(&region.path.read().unwrap(), transform, &mut transformed);
            contours.extend(flatten_path(&transformed, None).into_iter().filter(|contour| contour.len() >= 6));
        }
    }
}

#[derive(Clone)]
enum ShapePaint {
    Color { shader: Shader<'static>, anti_alias: bool },
    Texture {
        pixels: Arc<Pixmap>,
        border: u32,
        spread: SpreadMode,
        quality: FilterQuality,
        transform: Transform,
        anti_alias: bool,
    },
}

impl ShapePaint {
    fn shader(&self) -> Shader<'_> {
        match self {
            Self::Color { shader, .. } => shader.clone(),
            Self::Texture { pixels, spread, quality, transform, .. } => {
                Pattern::new(pixels.as_ref().as_ref(), *spread, *quality, 1.0, *transform)
            }
        }
    }

    fn anti_alias(&self) -> bool {
        match self {
            Self::Color { anti_alias, .. } | Self::Texture { anti_alias, .. } => *anti_alias,
        }
    }
}

pub(super) fn install_gl(state: &mut GlRenderState) {
    flight_sdk::register_gl_shape_rasterizer(
        state,
        Some(Arc::new(|context, commands, _| paint_shape(context, commands))),
    );
}

pub(super) fn install_wgpu(state: &mut WgpuRenderState) {
    flight_sdk::register_wgpu_shape_rasterizer(
        state,
        Some(Arc::new(|context, commands, _| paint_shape(context, commands))),
    );
}

fn paint_shape(context: &CanvasRenderingContext2D, commands: &[ShapeCommandToken]) {
    let _ = with_canvas_pixels(context, |canvas, transform, clip| {
        paint_shape_pixels(&mut canvas.as_mut(), commands, transform, clip);
    });
}

pub(super) fn paint_shape_pixels(
    canvas: &mut PixmapMut<'_>, commands: &[ShapeCommandToken], transform: Transform, clip: Option<&tiny_skia::Mask>,
) {
    // Flash paints in command order: each fill, with the lines drawn while it was open over it, covers what came
    // before, so a later fill covers an earlier line (OpenFL's renderers flush both at each beginFill and endFill)
    let (groups, paints) = collect_paints(commands, transform);
    for geometry in &groups {
        paint_group(canvas, geometry, &paints, transform, clip);
    }
}

fn paint_group(
    canvas: &mut PixmapMut<'_>, geometry: &[ShapeCommandToken], paints: &[Option<ShapePaint>], transform: Transform,
    clip: Option<&tiny_skia::Mask>,
) {
    for region in get_shape_fill_regions(geometry).into_iter().flatten() {
        let Some(Some(paint)) = paints.get(region.color as usize) else {
            continue;
        };
        let path = region.path.read().unwrap();
        if let Some(canvas_path) = canvas_path(&path) {
            let fill = match path.winding {
                PathWinding::EvenOdd => FillRule::EvenOdd,
                PathWinding::NonZero => FillRule::Winding,
            };
            let paint = Paint {
                shader: paint.shader(),
                anti_alias: paint.anti_alias(),
                ..Paint::default()
            };
            canvas.fill_path(&canvas_path, &paint, fill, transform, clip);
        }
    }
    for region in get_shape_stroke_regions(geometry).into_iter().flatten() {
        let Some(Some(paint)) = paints.get(region.color as usize) else {
            continue;
        };
        let Some(path) = canvas_path(&region.path.read().unwrap()) else {
            continue;
        };
        let style = region.style;
        let stroke = Stroke {
            width: style.width.unwrap_or(1.0) as f32,
            miter_limit: style.miter_limit.unwrap_or(3.0) as f32,
            line_cap: match style.cap.unwrap_or(StrokeCap::Butt) {
                StrokeCap::Butt => LineCap::Butt,
                StrokeCap::Round => LineCap::Round,
                StrokeCap::Square => LineCap::Square,
            },
            line_join: match style.join.unwrap_or(StrokeJoin::Miter) {
                StrokeJoin::Miter => LineJoin::Miter,
                StrokeJoin::Round => LineJoin::Round,
                StrokeJoin::Bevel => LineJoin::Bevel,
            },
            ..Stroke::default()
        };
        let paint = Paint {
            shader: paint.shader(),
            ..Paint::default()
        };
        // The hairline scanner can fail on a one-pixel contour at the canvas edge.
        if let Some(outline) = path.stroke(&stroke, PathStroker::compute_resolution_scale(&transform)) {
            canvas.fill_path(&outline, &paint, FillRule::Winding, transform, clip);
        }
    }
}

// Reuse Flight's fill and stroke splitting for geometry. A color slot in this temporary
// command stream identifies the authored paint. The stream attached to the Shape is untouched.
//
// The stream is split into the groups Flash paints one after another: a new group at each authored beginFill and
// endFill, which starts with the line style still in effect and a move to the pen, so its lines carry on from there.
fn collect_paints(commands: &[ShapeCommandToken], raster: Transform) -> (Vec<Vec<ShapeCommandToken>>, Vec<Option<ShapePaint>>) {
    use ShapeCommandToken::{Number, String as Name};
    let mut groups = Vec::new();
    let mut geometry = Vec::new();
    let mut paints = Vec::new();
    let mut fill = None;
    let mut line_style: Option<Vec<ShapeCommandToken>> = None;
    let mut pen = ShapeGeometryEnd::default();
    // The length of the carried line style and move a group starts with: a group with nothing after it is dropped
    let mut carried = 0;
    let mut remaining = commands;
    while let [Name(name), Number(length), payload @ ..] = remaining {
        let Some(args) = payload.get(..*length as usize) else {
            break;
        };
        let record = &remaining[..2 + args.len()];
        let paint_index = Number(paints.len() as f64);
        if matches!(name.as_str(), "beginFill" | "beginGradientFill" | "beginTextureFill") {
            next_group(&mut groups, &mut geometry, &mut carried, &line_style, &pen);
        }
        let (x, y) = (pen.x, pen.y);
        write_shape_geometry_command_end(&mut pen, x, y, name, record, 2);
        match name.as_str() {
            "beginFill" | "beginGradientFill" | "beginTextureFill" => {
                let paint = match name.as_str() {
                    "beginFill" => Some(solid(number(args, 0))),
                    "beginGradientFill" => gradient(args),
                    _ => texture(args, false),
                };
                fill = Some(paints.len());
                begin_fill(&mut geometry, paints.len());
                paints.push(paint);
            }
            "endFill" => {
                fill = None;
                geometry.extend_from_slice(record);
                next_group(&mut groups, &mut geometry, &mut carried, &line_style, &pen);
            }
            // lineStyle is thickness, packed color, then the five line options; the color slot carries the paint.
            "lineStyle" if args.len() == 7 => {
                let mut style = record.to_vec();
                style[3] = paint_index;
                geometry.extend_from_slice(&style);
                line_style = Some(style);
                paints.push(Some(solid(number(args, 1))));
            }
            "endStroke" => {
                line_style = None;
                geometry.extend_from_slice(record);
            }
            // A gradient stroke is complete in itself: thickness, the gradient, then the five line options.
            "lineGradientStyle" if args.len() == 13 => {
                let mut style = vec![Name("lineStyle".into()), Number(7.0), args[0].clone(), paint_index];
                style.extend_from_slice(&args[8..13]);
                geometry.extend_from_slice(&style);
                line_style = Some(style);
                paints.push(gradient(&args[1..]));
            }
            "lineTextureStyle" => {
                if let Some(style) = &mut line_style {
                    style[3] = paint_index;
                    geometry.extend_from_slice(style);
                    paints.push(texture(args, true));
                }
            }
            "drawTriangles" => {
                if let Some(index) = fill {
                    let appended = if let Some(uvt) = numbers(args, 2) {
                        append_textured_triangles(&mut geometry, &mut paints, index, args, uvt, raster)
                    } else {
                        append_triangles(&mut geometry, &mut paints, index, args)
                    };
                    if appended {
                        begin_fill(&mut geometry, index);
                    }
                } else if numbers(args, 2).is_none() {
                    for_each_shape_triangle(args, |vertices, [a, b, c]| {
                        append_triangle(&mut geometry, [
                            vertices[a], vertices[a + 1],
                            vertices[b], vertices[b + 1],
                            vertices[c], vertices[c + 1],
                        ]);
                    });
                }
            }
            "drawPath" if args.len() == 4 => {
                if let Some(index) = fill && append_atlas_quad(&mut geometry, &mut paints, index, args) {
                    begin_fill(&mut geometry, index);
                } else {
                    geometry.extend_from_slice(record);
                }
            }
            _ => geometry.extend_from_slice(record),
        }
        remaining = &remaining[record.len()..];
    }
    if geometry.len() > carried {
        groups.push(geometry);
    }
    (groups, paints)
}

// Ends the current group, unless it holds nothing but what it carried, and starts the next with the line style in
// effect and the pen where it is.
fn next_group(
    groups: &mut Vec<Vec<ShapeCommandToken>>, geometry: &mut Vec<ShapeCommandToken>, carried: &mut usize,
    line_style: &Option<Vec<ShapeCommandToken>>, pen: &ShapeGeometryEnd,
) {
    use ShapeCommandToken::{Number, String as Name};
    if geometry.len() <= *carried {
        geometry.clear();
    } else {
        groups.push(std::mem::take(geometry));
    }
    if let Some(style) = line_style {
        geometry.extend_from_slice(style);
    }
    if pen.x.is_finite() && pen.y.is_finite() {
        geometry.extend([Name("moveTo".into()), Number(2.0), Number(pen.x), Number(pen.y)]);
    }
    *carried = geometry.len();
}

fn begin_fill(commands: &mut Vec<ShapeCommandToken>, paint: usize) {
    use ShapeCommandToken::{Number, String as Name};
    commands.extend([Name("beginFill".into()), Number(1.0), Number(paint as f64)]);
}

fn append_triangle(commands: &mut Vec<ShapeCommandToken>, points: [f64; 6]) {
    use ShapeCommandToken::{Number, Numbers, String as Name};
    // Flight sends condensed triangles to the rasterizer and skips them when resolving solid fills.
    let verbs = [PathCommand::MOVE_TO, PathCommand::LINE_TO, PathCommand::LINE_TO, PathCommand::CLOSE];
    commands.extend([
        Name("drawPath".into()),
        Number(3.0),
        Numbers(ShapeCommandNumbers { values: verbs.map(|verb| verb as u8 as f64).into() }),
        Numbers(ShapeCommandNumbers { values: points.into() }),
        Name("nonZero".into()),
    ]);
}

fn append_triangles(commands: &mut Vec<ShapeCommandToken>, paints: &mut Vec<Option<ShapePaint>>, fill: usize,
    args: &[ShapeCommandToken]) -> bool {
    let Some(Some(mut paint)) = paints.get(fill).cloned() else { return false; };
    // Cairo composites each face at pixel centers. A shared fill path can cancel overlapping faces.
    match &mut paint {
        ShapePaint::Color { anti_alias, .. } | ShapePaint::Texture { anti_alias, .. } => *anti_alias = false,
    }
    let paint_index = paints.len();
    let start = commands.len();
    for_each_shape_triangle(args, |vertices, [a, b, c]| {
        begin_fill(commands, paint_index);
        append_triangle(commands, [vertices[a], vertices[a + 1], vertices[b], vertices[b + 1], vertices[c], vertices[c + 1]]);
    });
    if commands.len() == start { return false; }
    paints.push(Some(paint));
    true
}

fn append_atlas_quad(commands: &mut Vec<ShapeCommandToken>, paints: &mut Vec<Option<ShapePaint>>, fill: usize,
    args: &[ShapeCommandToken]) -> bool {
    use ShapeCommandToken::{Number, Numbers, String as Name};
    let Some(Some(ShapePaint::Texture { pixels, border, quality, .. })) = paints.get(fill) else { return false; };
    let Some([sx, sy, width, height, a, b, c, d, tx, ty, ..]) = numbers(args, 3) else { return false; };
    // Clip the source window to the bitmap and apply the same affine transform to the remaining quad.
    let left = sx.max(0.0);
    let top = sy.max(0.0);
    let right = (sx + width).min(f64::from(pixels.width() - border * 2));
    let bottom = (sy + height).min(f64::from(pixels.height() - border * 2));
    if left >= right || top >= bottom { return true; }
    let origin_x = tx - a * sx - c * sy;
    let origin_y = ty - b * sx - d * sy;
    let mut points = Vec::with_capacity(10);
    for (x, y) in [(left, top), (right, top), (right, bottom), (left, bottom), (left, top)] {
        points.extend([a * x + c * y + origin_x, b * x + d * y + origin_y]);
    }
    let transform = Transform::from_row(*a as f32, *b as f32, *c as f32, *d as f32, origin_x as f32, origin_y as f32)
        .pre_translate(-(*border as f32), -(*border as f32));
    begin_fill(commands, paints.len());
    paints.push(Some(ShapePaint::Texture { pixels: pixels.clone(), border: *border, spread: SpreadMode::Pad, quality: *quality,
        transform, anti_alias: true }));
    commands.extend([Name("drawPath".into()), Number(3.0), args[0].clone(), Numbers(ShapeCommandNumbers { values: points }), args[2].clone()]);
    true
}

fn nearest_texel_bias(origin: f64, first_delta: f64, second_delta: f64, period: f64, fixed: bool) -> f64 {
    let magnitude = origin.abs().max((origin + first_delta).abs()).max((origin + second_delta).abs());
    let rounding = (magnitude + period) * f64::from(f32::EPSILON);
    if fixed {
        // A half-step above the exact tie is already rounded up by the fixed-point sampler.
        (rounding * 0.5).max(0.25 * CAIRO_FIXED_STEP)
    } else {
        rounding.max(CAIRO_FIXED_STEP)
    }
}

const CAIRO_FIXED_STEP: f64 = 1.0 / 65536.0;

fn fixed_16_16(value: f64) -> f64 {
    (value / CAIRO_FIXED_STEP).round_ties_even() * CAIRO_FIXED_STEP
}

fn nearest_raster_offset([ux, uy, u0]: [f64; 3], [vx, vy, v0]: [f64; 3]) -> [f64; 2] {
    // Cairo keeps the translation small by shifting the integer sample origin.
    let mut offset = [0.0, 0.0];
    let mut best = u0.abs().max(v0.abs());
    for u_sign in [-1.0, 1.0] {
        for v_sign in [-1.0, 1.0] {
            let determinant = (ux + u_sign) * (vy + v_sign) - uy * vx;
            if determinant.abs() < f64::EPSILON { continue; }
            let x = (uy * v0 - (vy + v_sign) * u0) / determinant;
            let y = (vx * u0 - (ux + u_sign) * v0) / determinant;
            let size = x.abs().max(y.abs());
            if size < best {
                best = size;
                offset = [x.floor(), y.floor()];
            }
        }
    }
    offset
}

fn repeating_triangle_texels(points: [[f64; 2]; 3], texels: [[f64; 2]; 3], raster: Transform) -> Option<[[f64; 2]; 3]> {
    let pixels = points.map(|[x, y]| [f64::from(raster.sx) * x + f64::from(raster.kx) * y + f64::from(raster.tx),
        f64::from(raster.ky) * x + f64::from(raster.sy) * y + f64::from(raster.ty)]);
    let [[x, y], [x1, y1], [x2, y2]] = pixels;
    let (dx1, dy1, dx2, dy2) = (x1 - x, y1 - y, x2 - x, y2 - y);
    let determinant = dx1 * dy2 - dx2 * dy1;
    if !determinant.is_finite() || determinant == 0.0 { return None; }
    let mapping = |axis: usize| {
        let start = texels[0][axis];
        let first = texels[1][axis] - start;
        let second = texels[2][axis] - start;
        let a = (first * dy2 - second * dy1) / determinant;
        let b = (second * dx1 - first * dx2) / determinant;
        [a, b, start - a * x - b * y]
    };
    let u = mapping(0);
    let v = mapping(1);
    let [ox, oy] = nearest_raster_offset(u, v);
    let cx = (x.min(x1).min(x2).floor() + x.max(x1).max(x2).ceil()) * 0.5;
    let cy = (y.min(y1).min(y2).floor() + y.max(y1).max(y2).ceil()) * 0.5;
    let [ux, uy, _] = u;
    let [vx, vy, _] = v;
    let area_scale = ux * vy - uy * vx;
    const UNITY_EPSILON: f64 = 1.0 / 256.0;
    let small = |a: f64, b: f64| a.abs() < UNITY_EPSILON && b.abs() < UNITY_EPSILON;
    let unity = (area_scale * area_scale - 1.0).abs() < UNITY_EPSILON && (small(uy, vx) || small(ux, vy));
    let fit = |[a, b, origin]: [f64; 3]| {
        let qa = fixed_16_16(a);
        let qb = fixed_16_16(b);
        let shifted_origin = origin + a * ox + b * oy;
        let mut translation = fixed_16_16(shifted_origin);
        if !unity {
            // Cairo corrects the quantized source transform at the composite bounds' center.
            let center = ((qa * cx + qb * cy + translation) / CAIRO_FIXED_STEP + 0.5).floor() * CAIRO_FIXED_STEP;
            translation += fixed_16_16(a * cx + b * cy + shifted_origin - center);
        }
        [qa, qb, translation - qa * ox - qb * oy]
    };
    let [ux, uy, u0] = fit(u);
    let [vx, vy, v0] = fit(v);
    let determinant = ux * vy - vx * uy;
    if !determinant.is_finite() || determinant == 0.0 { return None; }
    Some(pixels.map(|[x, y]| [ux * x + uy * y + u0, vx * x + vy * y + v0]))
}

fn append_textured_triangles(
    commands: &mut Vec<ShapeCommandToken>,
    paints: &mut Vec<Option<ShapePaint>>,
    fill: usize,
    args: &[ShapeCommandToken],
    uvt: &[f64],
    raster: Transform,
) -> bool {
    let Some(Some(ShapePaint::Texture { pixels, border, spread, quality, .. })) = paints.get(fill) else {
        return false;
    };
    let (pixels, border, spread, quality) = (pixels.clone(), *border, *spread, *quality);
    let width = f64::from(pixels.width() - border * 2);
    let height = f64::from(pixels.height() - border * 2);
    let repeating = quality == FilterQuality::Nearest && spread == SpreadMode::Repeat;
    let start = commands.len();
    for_each_shape_triangle(args, |vertices, offsets| {
        let stride = if uvt.len() == vertices.len() { 2 } else { 3 };
        let uv = offsets.map(|i| uvt.get(i / 2 * stride..i / 2 * stride + 2));
        let [Some(first), Some(second), Some(third)] = uv else { return; };
        let [x, y, x1, y1, x2, y2] = [
            vertices[offsets[0]], vertices[offsets[0] + 1],
            vertices[offsets[1]], vertices[offsets[1] + 1],
            vertices[offsets[2]], vertices[offsets[2] + 1],
        ];
        let texels = [first, second, third].map(|uv| [uv[0] * width, uv[1] * height]);
        let [[u, v], [u1, v1], [u2, v2]] = texels;
        let extent = (u1 - u) * (v2 - v) - (u2 - u) * (v1 - v);
        if !extent.is_finite() || extent == 0.0 { return; }
        let fixed = if repeating {
            repeating_triangle_texels([[x, y], [x1, y1], [x2, y2]], texels, raster)
        } else { None };
        let [[u, v], [u1, v1], [u2, v2]] = fixed.unwrap_or(texels);
        let (du1, dv1, du2, dv2) = (u1 - u, v1 - v, u2 - u, v2 - v);
        let determinant = du1 * dv2 - du2 * dv1;
        if !determinant.is_finite() || determinant == 0.0 { return; }
        let a = ((x1 - x) * dv2 - (x2 - x) * dv1) / determinant;
        let b = ((y1 - y) * dv2 - (y2 - y) * dv1) / determinant;
        let c = ((x2 - x) * du1 - (x1 - x) * du2) / determinant;
        let d = ((y2 - y) * du1 - (y1 - y) * du2) / determinant;
        let mut texel_u = if repeating { u.rem_euclid(width) } else { u + f64::from(border) };
        let mut texel_v = if repeating { v.rem_euclid(height) } else { v + f64::from(border) };
        if quality == FilterQuality::Nearest {
            texel_u -= nearest_texel_bias(texel_u, du1, du2, if repeating { width } else { 0.0 }, fixed.is_some());
            texel_v -= nearest_texel_bias(texel_v, dv1, dv2, if repeating { height } else { 0.0 }, fixed.is_some());
        }
        let transform = Transform::from_row(
            a as f32, b as f32, c as f32, d as f32,
            (x - a * texel_u - c * texel_v) as f32, (y - b * texel_u - d * texel_v) as f32,
        );
        begin_fill(commands, paints.len());
        // Cairo paints textured faces with pixel-center coverage, including the shared edge once.
        paints.push(Some(ShapePaint::Texture { pixels: pixels.clone(), border, spread, quality, transform, anti_alias: false }));
        append_triangle(commands, [x, y, x1, y1, x2, y2]);
    });
    commands.len() != start
}

fn number(args: &[ShapeCommandToken], index: usize) -> f64 {
    match args.get(index) {
        Some(ShapeCommandToken::Number(value)) => *value,
        _ => 0.0,
    }
}

fn numbers(args: &[ShapeCommandToken], index: usize) -> Option<&[f64]> {
    match args.get(index) {
        Some(ShapeCommandToken::Numbers(values)) => Some(&values.values),
        _ => None,
    }
}

fn string(args: &[ShapeCommandToken], index: usize) -> Option<&str> {
    match args.get(index) {
        Some(ShapeCommandToken::String(value)) => Some(value),
        _ => None,
    }
}

fn paint_transform(args: &[ShapeCommandToken], index: usize) -> Transform {
    match args.get(index) {
        Some(ShapeCommandToken::Matrix(value)) => Transform::from_row(
            value.a as f32,
            value.b as f32,
            value.c as f32,
            value.d as f32,
            value.tx as f32,
            value.ty as f32,
        ),
        _ => Transform::identity(),
    }
}

// Shape colors are packed 0xRRGGBBAA with the opacity in the low byte.
fn rgba(color: f64) -> Color {
    let [r, g, b, a] = (color as u32).to_be_bytes();
    Color::from_rgba8(r, g, b, a)
}

fn solid(color: f64) -> ShapePaint {
    ShapePaint::Color { shader: Shader::SolidColor(rgba(color)), anti_alias: true }
}

fn gradient(args: &[ShapeCommandToken]) -> Option<ShapePaint> {
    const HALF_BOX: f32 = 819.2;
    // The gradient is type, packed colors, ratios, matrix, spread, interpolation and focal point.
    let mut stops: Vec<_> = numbers(args, 1)?.iter().zip(numbers(args, 2)?)
        .map(|(&color, &ratio)| ((ratio / 255.0).clamp(0.0, 1.0) as f32, rgba(color)))
        .collect();
    stops.sort_by(|left, right| left.0.total_cmp(&right.0));
    let mut interpolated = Vec::new();
    if string(args, 5) == Some("linearRGB") {
        let linearize = |value: f32| if value <= 0.04045 { value / 12.92 } else { ((value + 0.055) / 1.055).powf(2.4) };
        let encode = |value: f32| if value <= 0.0031308 { value * 12.92 } else { 1.055 * value.powf(1.0 / 2.4) - 0.055 };
        for pair in stops.windows(2) {
            let [(start, first), (end, last)] = pair else { continue };
            interpolated.push(GradientStop::new(*start, *first));
            for step in 1..16 {
                let t = step as f32 / 16.0;
                let mix = |a, b| a + (b - a) * t;
                let channel = |a, b| encode(mix(linearize(a), linearize(b))).clamp(0.0, 1.0);
                let color = Color::from_rgba(channel(first.red(), last.red()), channel(first.green(), last.green()),
                    channel(first.blue(), last.blue()), mix(first.alpha(), last.alpha())).unwrap();
                interpolated.push(GradientStop::new(mix(*start, *end), color));
            }
        }
        if let Some((position, color)) = stops.last() {
            interpolated.push(GradientStop::new(*position, *color));
        }
    } else {
        interpolated.extend(stops.into_iter().map(|(position, color)| GradientStop::new(position, color)));
    }
    let spread = match string(args, 4) {
        Some("reflect") => SpreadMode::Reflect,
        Some("repeat") => SpreadMode::Repeat,
        _ => SpreadMode::Pad,
    };
    let transform = paint_transform(args, 3);
    let shader = if string(args, 0) == Some("radial") {
        let focal = number(args, 6).clamp(-1.0, 1.0) as f32 * HALF_BOX;
        RadialGradient::new(Point::from_xy(focal, 0.0), Point::from_xy(0.0, 0.0), HALF_BOX, interpolated, spread, transform)
    } else {
        LinearGradient::new(Point::from_xy(-HALF_BOX, 0.0), Point::from_xy(HALF_BOX, 0.0), interpolated, spread, transform)
    }?;
    Some(ShapePaint::Color { shader, anti_alias: true })
}

fn texture(args: &[ShapeCommandToken], pad_edges: bool) -> Option<ShapePaint> {
    let ShapeCommandToken::Texture(texture) = args.first()? else { return None };
    let texture = texture.read().ok()?;
    let sampler = &texture.texture_fields().sampler;
    let repeat = sampler.wrap_u == TextureWrap::Repeat && sampler.wrap_v == TextureWrap::Repeat;
    let quality = if sampler.mag_filter == TextureFilter::Nearest { FilterQuality::Nearest } else { FilterQuality::Bilinear };
    let source = get_texture_source(&*texture)?;
    let source = source.read().ok()?;
    let bitmap = (&*source as &dyn Any).downcast_ref::<Bitmap>()?;
    let pad = pad_edges || matches!(args.get(2), Some(ShapeCommandToken::Boolean(true)));
    let border = u32::from(!repeat && !pad);
    let mut pixels = Pixmap::new(bitmap.width.checked_add(border * 2)?, bitmap.height.checked_add(border * 2)?)?;
    let stride = pixels.width() as usize * 4;
    for y in 0..bitmap.height {
        for x in 0..bitmap.width {
            let [first, g, third, a] = get_bitmap_pixel(bitmap, x, y).to_be_bytes();
            let (r, b) = if bitmap.format == PixelFormat::Bgra8Unorm { (third, first) } else { (first, third) };
            let alpha = if bitmap.alpha_type == AlphaType::Opaque { 255 } else { a };
            let premultiply = |channel| if bitmap.alpha_type == AlphaType::Straight {
                ((channel as u16 * alpha as u16 + 127) / 255) as u8
            } else { channel };
            let offset = (y + border) as usize * stride + (x + border) as usize * 4;
            pixels.data_mut()[offset..offset + 4].copy_from_slice(&[premultiply(r), premultiply(g), premultiply(b), alpha]);
        }
    }
    let spread = if repeat { SpreadMode::Repeat } else { SpreadMode::Pad };
    let mut transform = paint_transform(args, 1).pre_translate(-(border as f32), -(border as f32));
    if pad_edges && let Some([x, y]) = numbers(args, 2) {
        transform = transform.post_translate(*x as f32, *y as f32);
    }
    Some(ShapePaint::Texture { pixels: Arc::new(pixels), border, spread, quality, transform, anti_alias: true })
}
