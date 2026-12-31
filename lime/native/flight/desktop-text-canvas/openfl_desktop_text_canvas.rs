use std::collections::BTreeMap;
use std::sync::{Arc, Mutex, Weak};

use flight_sdk::host::{Canvas2DContext, Canvas2DGradient, CanvasGradient, CanvasPattern, CanvasRenderingContext2D, CanvasTextMetrics, CanvasTransform, HostImageSource, NativeSurfaceHandle, ProviderRef};
use flight_sdk::image::{HostImageCapability, ImageResource};
use flight_sdk::render_gl::contract::{GlExternalImageSource, GlRenderState, create_gl_external_host_image_source};
use flight_sdk::render_wgpu::contract::{WgpuExternalCopyError, WgpuExternalImageSource, WgpuRenderState, create_wgpu_external_host_image_source};
use flight_sdk::scene2d_gl::contract::{draw_gl_text_input_overlay, draw_rich_text_to_canvas, layout_rich_text};
use flight_sdk::surface::contract::{CanvasSurface, HostCanvasCapability, SurfaceRef, allocate_surface, get_surface_handle};
use flight_sdk::text::contract::{RichText, compute_rich_text_content, get_rich_text_content, get_rich_text_password_character, get_rich_text_runtime};
use flight_sdk::{PathCommand, PathWinding, Ref, ShapedRun, TextDirection, TextFormat, compute_rgba_css_string};
use tiny_skia::{BlendMode, Color, FillRule, Mask, Paint, Path, PathBuilder, Pixmap, Rect, Stroke, Transform};

#[derive(Clone)]
struct CanvasStyle {
    transform: Transform,
    clip: Option<Mask>,
    fill: Color,
    stroke: Color,
    alpha: f32,
    line_width: f32,
    line_cap: tiny_skia::LineCap,
    line_join: tiny_skia::LineJoin,
    miter_limit: f32,
    font: TextFormat,
    align: String,
    baseline: String,
    monochrome_scale: Option<f32>,
}

impl Default for CanvasStyle {
    fn default() -> Self {
        Self {
            transform: Transform::identity(), clip: None, fill: Color::BLACK, stroke: Color::BLACK,
            monochrome_scale: None,
            alpha: 1.0, line_width: 1.0, line_cap: tiny_skia::LineCap::Butt,
            line_join: tiny_skia::LineJoin::Miter, miter_limit: 10.0, font: TextFormat::default(), align: "start".into(), baseline: "alphabetic".into(),
        }
    }
}

struct CanvasState {
    pixmap: Pixmap,
    path: PathBuilder,
    style: CanvasStyle,
    stack: Vec<CanvasStyle>,
    // Set while Flight draws rich text: its only strokes there are text decorations, which this
    // overlay draws itself from the font's underline metrics, as stock OpenFL's Cairo renderer does.
    skip_strokes: bool,
}

struct TextCanvas {
    host: usize,
    width: u32,
    height: u32,
    state: Mutex<CanvasState>,
}

// Canvas contexts this provider made, by address, so the shape rasterizer can reach a context's
// pixels without Flight's Canvas trait carrying `Any`.
static CANVASES: Mutex<BTreeMap<usize, Weak<TextCanvas>>> = Mutex::new(BTreeMap::new());

impl Drop for TextCanvas {
    fn drop(&mut self) {
        if let Ok(mut canvases) = CANVASES.lock() {
            canvases.remove(&(self as *const Self as usize));
        }
    }
}

fn css_color(value: &str) -> Option<Color> {
    if let Some(hex) = value.strip_prefix('#') {
        let channels = u32::from_str_radix(hex, 16).ok()?;
        return match hex.len() {
            6 => Some(Color::from_rgba8((channels >> 16) as u8, (channels >> 8) as u8, channels as u8, 255)),
            8 => Some(Color::from_rgba8((channels >> 24) as u8, (channels >> 16) as u8, (channels >> 8) as u8, channels as u8)),
            _ => None,
        };
    }
    let channels = value.strip_prefix("rgba(").or_else(|| value.strip_prefix("rgb("))?.strip_suffix(')')?;
    let mut channels = channels.split(',').map(str::trim);
    let red = channels.next()?.parse::<u8>().ok()?;
    let green = channels.next()?.parse::<u8>().ok()?;
    let blue = channels.next()?.parse::<u8>().ok()?;
    let alpha = channels.next().unwrap_or("1").parse::<f32>().ok()?.clamp(0.0, 1.0);
    Some(Color::from_rgba8(red, green, blue, (alpha * 255.0).round() as u8))
}

fn rectangle(x: f64, y: f64, width: f64, height: f64) -> Option<Rect> {
    let (left, right) = if width >= 0.0 { (x, x + width) } else { (x + width, x) };
    let (top, bottom) = if height >= 0.0 { (y, y + height) } else { (y + height, y) };
    Rect::from_ltrb(left as f32, top as f32, right as f32, bottom as f32)
}

fn paint(color: Color, alpha: f32) -> Paint<'static> {
    let mut paint = Paint::default();
    let mut color = color;
    color.apply_opacity(alpha);
    paint.set_color(color);
    paint
}

impl TextCanvas {
    fn new(host: usize, width: f64, height: f64) -> Option<Arc<Self>> {
        let width = width.ceil() as u32;
        let height = height.ceil() as u32;
        if width.checked_mul(height)? > 16 * 1024 * 1024 {
            return None;
        }
        let canvas = Arc::new(Self {
            host, width, height,
            state: Mutex::new(CanvasState { pixmap: Pixmap::new(width, height)?, path: PathBuilder::new(), style: CanvasStyle::default(), stack: Vec::new(), skip_strokes: false }),
        });
        CANVASES.lock().ok()?.insert(Arc::as_ptr(&canvas) as usize, Arc::downgrade(&canvas));
        Some(canvas)
    }

    fn shape(&self, text: &str, format: &TextFormat) -> Option<Ref<ShapedRun>> {
        let host = std::ptr::with_exposed_provenance_mut(self.host);
        let run = crate::ffi_with_text_host(host, |entry| flight_host_text::shape_text_with_text_host(&entry.host, text, format, None)).flatten()?;
        crate::openfl_desktop_text::round_desktop_text_advances(&run, format);
        Some(run)
    }

    fn pixels(&self, premultiplied: bool) -> Vec<u8> {
        let mut pixels = self.state.lock().unwrap().pixmap.data().to_vec();
        if !premultiplied {
            for pixel in pixels.chunks_exact_mut(4) {
                let alpha = u32::from(pixel[3]);
                if alpha > 0 && alpha < 255 {
                    for component in &mut pixel[..3] {
                        *component = ((u32::from(*component) * 255 + alpha / 2) / alpha).min(255) as u8;
                    }
                }
            }
        }
        pixels
    }
}

/// The run's glyph outlines from the face `format` selects, in font units, with the face's units per
/// em, ascent and descent.
fn glyph_paths(host: usize, format: &TextFormat, run: &ShapedRun) -> Option<(Vec<Option<Path>>, f32, f32, f32)> {
    let host = std::ptr::with_exposed_provenance_mut(host);
    crate::ffi_with_text_host(host, |entry| {
        let metrics = flight_host_text::measure_font_with_text_host(&entry.host, format)?;
        let paths = run.glyphs.iter().take(run.glyph_count).map(|glyph| {
            let mut source = flight_sdk::create_path(Some(PathWinding::NonZero));
            if !flight_host_text::get_glyph_outline_with_text_host(&entry.host, &mut source, format, glyph.glyph_id) { return None }
            canvas_path(&source)
        }).collect();
        Some((paths, metrics.units_per_em, metrics.ascent, metrics.descent))
    }).flatten()
}

pub(super) fn canvas_path(source: &flight_sdk::Path) -> Option<Path> {
    let mut path = PathBuilder::new();
    let mut coords = source.data.iter().map(|coordinate| *coordinate as f32);
    for &command in &source.commands {
        match command {
            value if value == PathCommand::MOVE_TO as u8 => path.move_to(coords.next()?, coords.next()?),
            value if value == PathCommand::LINE_TO as u8 => path.line_to(coords.next()?, coords.next()?),
            value if value == PathCommand::WIDE_MOVE_TO as u8 => {
                let x = coords.nth(2)?;
                path.move_to(x, coords.next()?);
            }
            value if value == PathCommand::WIDE_LINE_TO as u8 => {
                let x = coords.nth(2)?;
                path.line_to(x, coords.next()?);
            }
            value if value == PathCommand::QUADRATIC_CURVE_TO as u8 => path.quad_to(coords.next()?, coords.next()?, coords.next()?, coords.next()?),
            value if value == PathCommand::CUBIC_CURVE_TO as u8 => path.cubic_to(coords.next()?, coords.next()?, coords.next()?, coords.next()?, coords.next()?, coords.next()?),
            value if value == PathCommand::CLOSE as u8 => path.close(),
            _ => {}
        }
    }
    path.finish()
}

/// Borrows the current desktop surface for Flight's shape rasterizer callback.
pub(super) fn with_canvas_pixels<R>(
    context: &CanvasRenderingContext2D,
    draw: impl FnOnce(&mut Pixmap, Transform, Option<&Mask>) -> R,
) -> Option<R> {
    let address = Arc::as_ptr(&context.handle) as *const () as usize;
    let canvas = CANVASES.lock().ok()?.get(&address)?.upgrade()?;
    let mut state = canvas.state.lock().ok()?;
    let CanvasState { pixmap, style, .. } = &mut *state;
    Some(draw(pixmap, style.transform, style.clip.as_ref()))
}

// This internal canvas backs text and OpenFL's shape rasterizer. General-purpose
// Canvas 2D surfaces use Flight's native canvas provider.
struct TextCanvasGradient;

impl Canvas2DGradient for TextCanvasGradient {
    fn add_color_stop(&self, _offset: f64, _color: &str) {}
}

impl Canvas2DContext for TextCanvas {
    fn arc(&self, _x: f64, _y: f64, _radius: f64, _start: f64, _end: f64, _counterclockwise: bool) {}

    fn bezier_curve_to(&self, cp1x: f64, cp1y: f64, cp2x: f64, cp2y: f64, x: f64, y: f64) {
        self.state.lock().unwrap().path.cubic_to(cp1x as f32, cp1y as f32, cp2x as f32, cp2y as f32, x as f32, y as f32);
    }

    fn close_path(&self) { self.state.lock().unwrap().path.close(); }

    fn create_linear_gradient(&self, _x0: f64, _y0: f64, _x1: f64, _y1: f64) -> CanvasGradient {
        CanvasGradient { provider: Arc::new(()), handle: Arc::new(TextCanvasGradient) }
    }

    fn create_radial_gradient(&self, _x0: f64, _y0: f64, _r0: f64, _x1: f64, _y1: f64, _r1: f64) -> CanvasGradient {
        self.create_linear_gradient(_x0, _y0, _x1, _y1)
    }

    fn create_pattern(&self, _image: &HostImageSource, _repetition: &str) -> Option<CanvasPattern> { None }
    fn draw_image(&self, _image: &HostImageSource, _dx: f64, _dy: f64) {}
    fn draw_image_region(&self, _image: &HostImageSource, _sx: f64, _sy: f64, _sw: f64, _sh: f64, _dx: f64, _dy: f64, _dw: f64, _dh: f64) {}
    fn ellipse(&self, _x: f64, _y: f64, _rx: f64, _ry: f64, _rotation: f64, _start: f64, _end: f64, _counterclockwise: bool) {}

    fn fill(&self, rule: &str) {
        let mut state = self.state.lock().unwrap();
        let CanvasState { pixmap, style, path, .. } = &mut *state;
        let Some(path) = path.clone().finish() else { return };
        let rule = if rule == "evenodd" { FillRule::EvenOdd } else { FillRule::Winding };
        pixmap.fill_path(&path, &paint(style.fill, style.alpha), rule, style.transform, style.clip.as_ref());
    }

    fn get_canvas_height(&self) -> u32 { self.height }
    fn get_canvas_width(&self) -> u32 { self.width }

    fn get_image_data(&self, out: &mut Vec<u8>, sx: i32, sy: i32, sw: u32, sh: u32) -> bool {
        out.clear();
        let Some(size) = sw.checked_mul(sh).filter(|&n| n > 0 && n <= 16 * 1024 * 1024) else { return false };
        out.resize(size as usize * 4, 0);
        let pixels = self.pixels(false);
        for y in 0..sh {
            let source_y = i64::from(sy) + i64::from(y);
            if !(0..i64::from(self.height)).contains(&source_y) { continue; }
            for x in 0..sw {
                let source_x = i64::from(sx) + i64::from(x);
                if !(0..i64::from(self.width)).contains(&source_x) { continue; }
                let source = (source_y as usize * self.width as usize + source_x as usize) * 4;
                let destination = (y * sw + x) as usize * 4;
                out[destination..destination + 4].copy_from_slice(&pixels[source..source + 4]);
            }
        }
        true
    }

    fn get_transform(&self) -> CanvasTransform {
        let matrix = self.state.lock().unwrap().style.transform;
        CanvasTransform { a: matrix.sx as f64, b: matrix.ky as f64, c: matrix.kx as f64, d: matrix.sy as f64, e: matrix.tx as f64, f: matrix.ty as f64 }
    }

    fn put_image_data(&self, data: &[u8], width: u32, height: u32, dx: i32, dy: i32) {
        if width.checked_mul(height).and_then(|size| size.checked_mul(4)).map(|size| size as usize) != Some(data.len()) { return; }
        let mut state = self.state.lock().unwrap();
        let pixels = state.pixmap.data_mut();
        for y in 0..height {
            let target_y = i64::from(dy) + i64::from(y);
            if !(0..i64::from(self.height)).contains(&target_y) { continue; }
            for x in 0..width {
                let target_x = i64::from(dx) + i64::from(x);
                if !(0..i64::from(self.width)).contains(&target_x) { continue; }
                let source = (y * width + x) as usize * 4;
                let destination = (target_y as usize * self.width as usize + target_x as usize) * 4;
                let alpha = u32::from(data[source + 3]);
                for channel in 0..3 {
                    pixels[destination + channel] = ((u32::from(data[source + channel]) * alpha + 127) / 255) as u8;
                }
                pixels[destination + 3] = data[source + 3];
            }
        }
    }

    fn quadratic_curve_to(&self, cpx: f64, cpy: f64, x: f64, y: f64) {
        self.state.lock().unwrap().path.quad_to(cpx as f32, cpy as f32, x as f32, y as f32);
    }

    fn round_rect(&self, x: f64, y: f64, width: f64, height: f64, _radius: f64) { self.rect(x, y, width, height); }

    fn set_direction(&self, _direction: &str) {}
    fn set_fill_style_gradient(&self, _gradient: &CanvasGradient) {}
    fn set_fill_style_pattern(&self, _pattern: &CanvasPattern) {}
    fn set_filter(&self, _filter: &str) {}
    fn set_global_composite_operation(&self, _operation: &str) {}
    fn set_image_smoothing_enabled(&self, _enabled: bool) {}
    fn set_image_smoothing_quality(&self, _quality: &str) {}
    fn set_letter_spacing(&self, spacing: &str) {
        if let Some(pixels) = spacing.strip_suffix("px").and_then(|value| value.parse::<f32>().ok()).filter(|value| value.is_finite()) {
            self.state.lock().unwrap().style.font.letter_spacing = Some(pixels);
        }
    }

    fn set_line_cap(&self, cap: &str) {
        let value = match cap {
            "butt" => tiny_skia::LineCap::Butt,
            "round" => tiny_skia::LineCap::Round,
            "square" => tiny_skia::LineCap::Square,
            _ => return,
        };
        self.state.lock().unwrap().style.line_cap = value;
    }

    fn set_line_join(&self, join: &str) {
        let value = match join {
            "miter" => tiny_skia::LineJoin::Miter,
            "round" => tiny_skia::LineJoin::Round,
            "bevel" => tiny_skia::LineJoin::Bevel,
            _ => return,
        };
        self.state.lock().unwrap().style.line_join = value;
    }

    fn set_miter_limit(&self, limit: f64) {
        if limit.is_finite() && limit > 0.0 { self.state.lock().unwrap().style.miter_limit = limit as f32; }
    }

    fn set_stroke_style_gradient(&self, _gradient: &CanvasGradient) {}
    fn set_stroke_style_pattern(&self, _pattern: &CanvasPattern) {}
    fn set_word_spacing(&self, _spacing: &str) {}

    fn transform(&self, a: f64, b: f64, c: f64, d: f64, e: f64, f: f64) {
        let mut state = self.state.lock().unwrap();
        state.style.transform = state.style.transform.pre_concat(Transform::from_row(a as f32, b as f32, c as f32, d as f32, e as f32, f as f32));
    }

    fn begin_path(&self) { self.state.lock().unwrap().path = PathBuilder::new(); }

    fn clear_rect(&self, x: f64, y: f64, width: f64, height: f64) {
        let Some(rect) = rectangle(x, y, width, height) else { return };
        let mut state = self.state.lock().unwrap();
        let CanvasState { pixmap, style, .. } = &mut *state;
        let paint = Paint { blend_mode: BlendMode::Clear, ..Paint::default() };
        pixmap.fill_rect(rect, &paint, style.transform, style.clip.as_ref());
    }

    fn clip(&self, rule: &str) {
        let mut state = self.state.lock().unwrap();
        let CanvasState { path, style, .. } = &mut *state;
        let Some(path) = path.clone().finish() else { return };
        let rule = if rule == "evenodd" { FillRule::EvenOdd } else { FillRule::Winding };
        if let Some(mask) = style.clip.as_mut() {
            mask.intersect_path(&path, rule, true, style.transform);
        } else if let Some(mut mask) = Mask::new(self.width, self.height) {
            mask.fill_path(&path, rule, true, style.transform);
            style.clip = Some(mask);
        }
    }

    fn fill_rect(&self, x: f64, y: f64, width: f64, height: f64) {
        let Some(rect) = rectangle(x, y, width, height) else { return };
        let mut state = self.state.lock().unwrap();
        let CanvasState { pixmap, style, .. } = &mut *state;
        // The tiny-skia rectangle fast path asserts on fractional one-pixel carets.
        pixmap.fill_path(&PathBuilder::from_rect(rect), &paint(style.fill, style.alpha), FillRule::Winding,
            style.transform, style.clip.as_ref());
    }

    fn fill_text(&self, text: &str, x: f64, y: f64) {
        let mut state = self.state.lock().unwrap();
        let CanvasState { pixmap, style, .. } = &mut *state;
        if style.font.font.is_none() { return }
        let Some(run) = self.shape(text, &style.font) else { return };
        let run = run.read().unwrap();
        let Some((paths, units_per_em, ascent, descent)) = glyph_paths(self.host, &style.font, &run) else { return };
        if units_per_em <= 0.0 { return }
        let scale = style.font.size.unwrap_or(12.0) / units_per_em;
        let shift_x = match style.align.as_str() {
            "left" => 0.0,
            "right" => run.advance_width,
            "center" => run.advance_width * 0.5,
            "start" if run.direction == TextDirection::RightToLeft => run.advance_width,
            "end" if run.direction != TextDirection::RightToLeft => run.advance_width,
            _ => 0.0,
        };
        let shift_y = match style.baseline.as_str() {
            "top" | "hanging" => ascent * scale,
            "middle" => (ascent - descent) * scale * 0.5,
            "bottom" | "ideographic" => -descent * scale,
            _ => 0.0,
        };
        let mut pen_x = x as f32 - shift_x;
        let mut pen_y = y as f32 + shift_y;
        let mut paint = paint(style.fill, style.alpha);
        paint.anti_alias = style.monochrome_scale.is_none();
        for (glyph, path) in run.glyphs.iter().take(run.glyph_count).zip(&paths) {
            if let Some(path) = path {
                let mut x = pen_x + glyph.x_offset;
                let mut y = pen_y + glyph.y_offset;
                if let Some(ratio) = style.monochrome_scale {
                    // Match Cairo's whole-pixel glyph placement at the device pixel center.
                    x = ((x * ratio + 0.5).floor() + 0.5) / ratio;
                    y = ((y * ratio + 0.5).floor() + 0.5) / ratio;
                } else if let Some((snapped_x, snapped_y)) = snap_glyph_origin(&style.transform, x, y) {
                    x = snapped_x;
                    y = snapped_y;
                }
                let transform = style.transform.pre_translate(x, y).pre_scale(scale, scale);
                pixmap.fill_path(path, &paint, FillRule::Winding, transform, style.clip.as_ref());
            }
            pen_x += glyph.x_advance;
            pen_y += glyph.y_advance;
        }
    }

    fn line_to(&self, x: f64, y: f64) { self.state.lock().unwrap().path.line_to(x as f32, y as f32); }

    fn measure_text(&self, text: &str) -> CanvasTextMetrics {
        let state = self.state.lock().unwrap();
        let width = self.shape(text, &state.style.font).map_or(0.0, |run| run.read().unwrap().advance_width);
        CanvasTextMetrics { width, ..CanvasTextMetrics::default() }
    }

    fn move_to(&self, x: f64, y: f64) { self.state.lock().unwrap().path.move_to(x as f32, y as f32); }

    fn rect(&self, x: f64, y: f64, width: f64, height: f64) {
        if let Some(rect) = rectangle(x, y, width, height) { self.state.lock().unwrap().path.push_rect(rect); }
    }

    fn restore(&self) {
        let mut state = self.state.lock().unwrap();
        if let Some(style) = state.stack.pop() { state.style = style; }
    }

    fn save(&self) {
        let mut state = self.state.lock().unwrap();
        let style = state.style.clone();
        state.stack.push(style);
    }

    fn set_fill_style(&self, value: &str) {
        if let Some(color) = css_color(value) { self.state.lock().unwrap().style.fill = color; }
    }

    fn set_font(&self, font: &str) {
        let mut parts = font.splitn(4, ' ');
        let (Some(style), Some(weight), Some(size), Some(family)) = (parts.next(), parts.next(), parts.next(), parts.next()) else { return };
        let Some(size) = size.strip_suffix("px").and_then(|size| size.parse::<f32>().ok()) else { return };
        self.state.lock().unwrap().style.font = TextFormat {
            font: Some(family.to_owned()), size: Some(size), bold: Some(weight == "bold"), italic: Some(style == "italic"), ..TextFormat::default()
        };
    }

    fn set_global_alpha(&self, alpha: f32) { self.state.lock().unwrap().style.alpha = alpha.clamp(0.0, 1.0); }
    fn set_line_width(&self, width: f64) { self.state.lock().unwrap().style.line_width = width as f32; }
    fn set_stroke_style(&self, value: &str) {
        if let Some(color) = css_color(value) { self.state.lock().unwrap().style.stroke = color; }
    }
    fn set_text_align(&self, align: &str) { self.state.lock().unwrap().style.align = align.to_owned(); }
    fn set_text_baseline(&self, baseline: &str) { self.state.lock().unwrap().style.baseline = baseline.to_owned(); }

    fn set_transform(&self, a: f64, b: f64, c: f64, d: f64, e: f64, f: f64) {
        self.state.lock().unwrap().style.transform = Transform::from_row(a as f32, b as f32, c as f32, d as f32, e as f32, f as f32);
    }

    fn stroke(&self) {
        let mut state = self.state.lock().unwrap();
        if state.skip_strokes { return }
        let CanvasState { pixmap, path, style, .. } = &mut *state;
        if let Some(path) = path.clone().finish() { stroke_path(pixmap, style, &path); }
    }

    fn stroke_rect(&self, x: f64, y: f64, width: f64, height: f64) {
        let Some(rect) = rectangle(x, y, width, height) else { return };
        let mut state = self.state.lock().unwrap();
        let CanvasState { pixmap, style, .. } = &mut *state;
        stroke_path(pixmap, style, &PathBuilder::from_rect(rect));
    }
}

fn stroke_path(pixmap: &mut Pixmap, style: &CanvasStyle, path: &Path) {
    let stroke = Stroke { width: style.line_width, line_cap: style.line_cap, line_join: style.line_join, miter_limit: style.miter_limit, ..Stroke::default() };
    pixmap.stroke_path(path, &paint(style.stroke, style.alpha), &stroke, style.transform, style.clip.as_ref());
}

impl GlExternalImageSource for TextCanvas {
    fn with_current_rgba8_frame(&self, visitor: &mut dyn FnMut(u32, u32, &[u8])) -> bool {
        visitor(self.width, self.height, &self.pixels(false));
        true
    }
}

impl WgpuExternalImageSource for TextCanvas {
    fn copy_to_texture(&self, queue: &wgpu::Queue, texture: &wgpu::Texture, origin: wgpu::Origin3d,
        premultiplied_alpha: bool, width: u32, height: u32) -> Result<(), WgpuExternalCopyError> {
        if !self.is_ready(width, height) { return Err(WgpuExternalCopyError::NotReady) }
        queue.write_texture(
            wgpu::TexelCopyTextureInfo { texture, mip_level: 0, origin, aspect: wgpu::TextureAspect::All },
            &self.pixels(premultiplied_alpha),
            wgpu::TexelCopyBufferLayout { offset: 0, bytes_per_row: Some(self.width * 4), rows_per_image: Some(self.height) },
            wgpu::Extent3d { width, height, depth_or_array_layers: 1 },
        );
        Ok(())
    }
    fn height(&self) -> u32 { self.height }
    fn width(&self) -> u32 { self.width }
    fn is_ready(&self, width: u32, height: u32) -> bool { width <= self.width && height <= self.height }
}

fn canvas_from_surface(surface: &SurfaceRef) -> Option<Arc<TextCanvas>> {
    get_surface_handle(&*surface.read().unwrap())?.handle.downcast().ok()
}

fn allocate_canvas(host: usize, provider: &ProviderRef, width: f64, height: f64) -> Option<NativeSurfaceHandle> {
    let canvas = TextCanvas::new(host, width, height)?;
    Some(NativeSurfaceHandle { provider: provider.clone(), handle: canvas })
}

fn canvas_capability(host: usize, provider: &ProviderRef) -> HostCanvasCapability {
    let allocation_provider = provider.clone();
    let offscreen_provider = provider.clone();
    HostCanvasCapability {
        provider: provider.clone(),
        create: Arc::new(move |_, width, height, _| allocate_canvas(host, &allocation_provider, width, height)),
        acquire: Arc::new(move |surface, _| {
            let handle = get_surface_handle(&*surface.read().unwrap())?;
            Some(CanvasRenderingContext2D { provider: handle.provider, handle: handle.handle.downcast::<TextCanvas>().ok()? })
        }),
        create_surface: Arc::new(move |width, height| {
            let handle = allocate_canvas(host, &offscreen_provider, width, height)?;
            let drawable: Arc<TextCanvas> = handle.handle.clone().downcast().ok()?;
            let surface: Ref<CanvasSurface> = allocate_surface(Some(handle));
            surface.write().unwrap().context = CanvasRenderingContext2D { provider: offscreen_provider.clone(), handle: drawable };
            Some(surface)
        }),
        destroy_surface: Arc::new(|_| {}),
        release: Arc::new(|_| {}),
        set_text_raster: None,
    }
}

fn image_for_surface(canvas: Arc<TextCanvas>, provider: &ProviderRef, wgpu: bool) -> Ref<ImageResource> {
    let (width, height) = (canvas.width, canvas.height);
    let source = if wgpu {
        create_wgpu_external_host_image_source(provider.clone(), canvas)
    } else {
        create_gl_external_host_image_source(provider.clone(), canvas)
    };
    let mut dimensions = flight_sdk::create_image_resolver_state();
    flight_sdk::image::contract::register_host_image_dimension_resolver(&mut dimensions, Arc::new(move |_, out| {
        out.width = width;
        out.height = height;
        true
    }));
    flight_sdk::create_image_resource(Arc::new(source), &dimensions)
}

fn image_capability(provider: &ProviderRef, wgpu: bool, existing: Option<&HostImageCapability>) -> HostImageCapability {
    let surface_provider = provider.clone();
    let load_image_from_url = existing.map(|capability| capability.load_image_from_url.clone()).unwrap_or_else(|| {
        Arc::new(|_, _, _| Box::pin(async { flight_sdk::throw_error("This canvas provider only supplies local raster surfaces.") }))
    });
    HostImageCapability {
        provider: provider.clone(),
        create_image_from_bitmap: existing.and_then(|capability| capability.create_image_from_bitmap.clone()),
        create_image_from_surface: Some(Arc::new(move |surface| {
            let canvas = canvas_from_surface(surface).expect("Flight text surface belongs to its canvas provider");
            image_for_surface(canvas, &surface_provider, wgpu)
        })),
        load_image_from_url,
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_canvas_rasterize(
    node: *const crate::FlightNode, host: *mut crate::FfiTextHostHandle, pixels: *mut u8,
    length: i32, width: i32, height: i32, pixel_ratio: f64,
) -> bool {
    unsafe { rasterize_text(node, host, pixels, length, width, height, pixel_ratio, false) }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_canvas_rasterize_monochrome(
    node: *const crate::FlightNode, host: *mut crate::FfiTextHostHandle, pixels: *mut u8,
    length: i32, width: i32, height: i32, pixel_ratio: f64,
) -> bool {
    unsafe { rasterize_text(node, host, pixels, length, width, height, pixel_ratio, true) }
}

// OpenFL's native TextField (CairoTextField) gives Cairo each glyph at its layout position plus half a pixel, and
// Cairo's image backend draws a glyph from a whole device pixel, its origin rounded (floor(x + 0.5)). Under an
// axis-aligned scale an anti-aliased glyph is drawn from the same pixel; otherwise it keeps its exact position.
fn snap_glyph_origin(transform: &Transform, x: f32, y: f32) -> Option<(f32, f32)> {
    if transform.kx != 0.0 || transform.ky != 0.0 || transform.sx <= 0.0 || transform.sy <= 0.0 {
        return None;
    }
    let column = (transform.sx * (x + 0.5) + transform.tx + 0.5).floor();
    let row = (transform.sy * (y + 0.5) + transform.ty + 0.5).floor();
    Some(((column - transform.tx) / transform.sx, (row - transform.ty) / transform.sy))
}

unsafe fn rasterize_text(
    node: *const crate::FlightNode, host: *mut crate::FfiTextHostHandle, pixels: *mut u8,
    length: i32, width: i32, height: i32, pixel_ratio: f64, monochrome: bool,
) -> bool {
    if width <= 0 || height <= 0 || pixels.is_null() || !pixel_ratio.is_finite() || pixel_ratio <= 0.0
        || width.checked_mul(height).and_then(|area| area.checked_mul(4)) != Some(length) {
        return false;
    }
    let Some(handle) = (unsafe { crate::ffi_node_handle(node) }) else { return false };
    let Some(source) = crate::ffi_node_concrete::<RichText>(handle) else { return false };
    let Some(canvas) = TextCanvas::new(host.expose_provenance(), f64::from(width), f64::from(height)) else { return false };
    let context = CanvasRenderingContext2D { provider: Arc::new(()), handle: canvas.clone() };

    let field = source.read().unwrap();
    let data = &field.data;
    let runtime = get_rich_text_runtime(&field);
    let content = get_rich_text_content(&mut runtime.write().unwrap());
    compute_rich_text_content(&mut content.write().unwrap(), data, get_rich_text_password_character(&field).as_deref());
    let (text, ranges) = {
        let content = content.read().unwrap();
        (content.text.clone(), content.format_ranges.clone())
    };
    let result = layout_rich_text(&field, &runtime.read().unwrap(), &text, ranges, &context.handle);
    let layout = result.read().unwrap();
    let (field_width, field_height) = (data.width, data.height);
    canvas.set_transform(pixel_ratio, 0.0, 0.0, pixel_ratio, 0.0, 0.0);
    if monochrome {
        canvas.state.lock().unwrap().style.monochrome_scale = Some(pixel_ratio as f32);
    }
    if data.background {
        canvas.set_fill_style(&compute_rgba_css_string(data.background_color));
        canvas.fill_rect(0.0, 0.0, field_width, field_height);
    }
    if data.border {
        canvas.set_stroke_style(&compute_rgba_css_string(data.border_color));
        canvas.stroke_rect(0.5, 0.5, (field_width - 1.0).max(0.0), (field_height - 1.0).max(0.0));
    }
    let inset = if data.border { 1.0 } else { 0.0 };
    let content_width = (field_width - inset).max(0.0) as f32;
    let content_height = (field_height - inset).max(0.0) as f32;
    canvas.state.lock().unwrap().skip_strokes = true;
    draw_rich_text_to_canvas(&*canvas, &field, &layout, content_width, content_height, &text);
    canvas.state.lock().unwrap().skip_strokes = false;
    draw_underlines(&canvas, &field, &layout, content_width, content_height);
    drop(field);
    draw_gl_text_input_overlay(&context, &source, &layout, content_width, content_height, &text);

    let state = canvas.state.lock().unwrap();
    unsafe { std::slice::from_raw_parts_mut(pixels, length as usize) }.copy_from_slice(state.pixmap.data());
    true
}

/// Underlines as stock OpenFL 9.5.2's CairoTextField draws them: from the font's own underline
/// position (FreeType's centre value) and thickness, falling back to `floor(ascent * 0.185) + 0.5` below the baseline and
/// `max(1, 0.05 * size)` thick when the font has none. Flight places them at the baseline plus the
/// group descent with a size / 16 line, about 3 px lower at 20 px (agents/flight-gaps.md).
fn draw_underlines(canvas: &TextCanvas, field: &RichText, layout: &flight_sdk::TextLayoutResult, field_w: f32, field_h: f32) {
    let data = &field.data;
    let first_visible_line = data.scroll_v - 1.0;
    let scroll_y = if first_visible_line > 0.0 {
        layout.line_heights.iter().take(first_visible_line as usize).map(|height| f64::from(*height)).sum::<f64>()
    } else { 0.0 };
    let mut drawn = false;
    for group in &layout.groups {
        if (group.line_index as f64) < first_visible_line { continue }
        let format = group.format.read().unwrap();
        if !format.underline.unwrap_or(false) { continue }
        if !drawn {
            canvas.save();
            canvas.begin_path();
            canvas.rect(0.0, 0.0, f64::from(field_w), f64::from(field_h));
            canvas.clip("nonzero");
            drawn = true;
        }
        let size = f64::from(format.size.unwrap_or(12.0));
        let host = std::ptr::with_exposed_provenance_mut(canvas.host);
        let metrics = crate::ffi_with_text_host(host, |entry| flight_host_text::measure_font_with_text_host(&entry.host, &format)).flatten();
        let units = metrics.map_or(0.0, |metrics| f64::from(metrics.units_per_em));
        let thickness = match metrics {
            Some(metrics) if units > 0.0 && metrics.underline_thickness != 0.0 => f64::from(metrics.underline_thickness) / units * size,
            _ => (0.05 * size).max(1.0),
        };
        let position = match metrics {
            // The post table gives the top of the line; stock reads it through FreeType, whose
            // face underline_position is the centre, the post value less half the thickness.
            Some(metrics) if units > 0.0 && metrics.underline_position != 0.0 => {
                -(f64::from(metrics.underline_position) - f64::from(metrics.underline_thickness) / 2.0) / units * size
            }
            _ => (f64::from(group.ascent) * 0.185).floor() + 0.5,
        };
        let x = f64::from(group.offset_x) - data.scroll_h;
        let y = f64::from(group.offset_y) + f64::from(group.ascent) - scroll_y + position;
        canvas.set_stroke_style(&compute_rgba_css_string(format.color.unwrap_or(data.text_color)));
        canvas.set_line_width(thickness);
        canvas.begin_path();
        canvas.move_to(x, y);
        canvas.line_to(x + f64::from(group.width), y);
        canvas.stroke();
    }
    if drawn { canvas.restore() }
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_text_canvas_install_gl(state: *const GlRenderState, host: *mut crate::FfiTextHostHandle) -> bool {
    let Some(state) = crate::ffi_resolve_sdl_gl_render_state(state) else { return false };
    let state = unsafe { &mut *state };
    let provider: ProviderRef = Arc::new(());
    state.canvas_host = Some(canvas_capability(host.expose_provenance(), &provider));
    state.image_host = Some(image_capability(&provider, false, state.image_host.as_ref()));
    flight_sdk::scene2d_gl::contract::enable_gl_text_input(state);
    crate::openfl_desktop_shape_rasterizer::install_gl(state);
    true
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_text_canvas_install_wgpu(state: *mut WgpuRenderState, host: *mut crate::FfiTextHostHandle) -> bool {
    let Some(_claim) = crate::ffi_claim_wgpu_render_state(state, true) else { return false };
    let state = unsafe { &mut *state };
    let provider: ProviderRef = Arc::new(());
    state.canvas_host = Some(canvas_capability(host.expose_provenance(), &provider));
    state.image_host = Some(image_capability(&provider, true, state.image_host.as_ref()));
    flight_sdk::scene2d_wgpu::contract::enable_wgpu_text_input(state);
    crate::openfl_desktop_shape_rasterizer::install_wgpu(state);
    true
}
