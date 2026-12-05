use std::sync::{Arc, Mutex};

use flight_sdk::host::{Canvas2DContext, CanvasRenderingContext2D, CanvasTextMetrics, HostImageSource, NativeSurfaceHandle, ProviderRef};
use flight_sdk::image::{HostImageCapability, ImageResource};
use flight_sdk::render_gl::contract::{GlImageSourceToken, GlLiveImageSource, GlRenderState};
use flight_sdk::render_wgpu::contract::{WgpuExternalCopyError, WgpuExternalImageSource, WgpuRenderState, create_wgpu_external_host_image_source};
use flight_sdk::scene2d_gl::contract::{draw_gl_text_input_overlay, draw_rich_text_to_canvas, layout_rich_text};
use flight_sdk::surface::contract::{CanvasSurface, HostCanvasCapability, SurfaceRef, allocate_surface, get_surface_handle};
use flight_sdk::text::contract::{RichText, compute_rich_text_content, get_rich_text_content, get_rich_text_password_character, get_rich_text_runtime};
use flight_sdk::{GlyphOutlineSource, PathCommand, PathWinding, Ref, ShapedRun, TextDirection, TextFormat, compute_rgba_css_string};
use tiny_skia::{BlendMode, Color, FillRule, Mask, Paint, Path, PathBuilder, Pixmap, Rect, Stroke, Transform};

#[derive(Clone)]
struct CanvasStyle {
    transform: Transform,
    clip: Option<Mask>,
    fill: Color,
    stroke: Color,
    alpha: f32,
    line_width: f32,
    font: TextFormat,
    align: String,
    baseline: String,
}

impl Default for CanvasStyle {
    fn default() -> Self {
        Self {
            transform: Transform::identity(), clip: None, fill: Color::BLACK, stroke: Color::BLACK,
            alpha: 1.0, line_width: 1.0, font: TextFormat::default(), align: "start".into(), baseline: "alphabetic".into(),
        }
    }
}

struct CanvasState {
    pixmap: Pixmap,
    path: PathBuilder,
    style: CanvasStyle,
    stack: Vec<CanvasStyle>,
}

struct TextCanvas {
    host: usize,
    width: u32,
    height: u32,
    state: Mutex<CanvasState>,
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
        Some(Arc::new(Self {
            host, width, height,
            state: Mutex::new(CanvasState { pixmap: Pixmap::new(width, height)?, path: PathBuilder::new(), style: CanvasStyle::default(), stack: Vec::new() }),
        }))
    }

    fn shape(&self, text: &str, format: &TextFormat) -> Option<Ref<ShapedRun>> {
        let host = std::ptr::with_exposed_provenance_mut(self.host);
        crate::ffi_with_text_host(host, |entry| flight_host_text::shape_text_with_text_host(&entry.host, text, format, None)).flatten()
    }

    fn outlines(&self, family: &str) -> Option<Arc<GlyphOutlineSource>> {
        let host = std::ptr::with_exposed_provenance_mut(self.host);
        crate::ffi_with_text_host(host, |entry| flight_host_text::contract::get_text_host_font_outlines(&entry.host, family)).flatten()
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

fn glyph_path(outlines: &GlyphOutlineSource, glyph: i32) -> Option<Path> {
    let mut source = flight_sdk::create_path(Some(PathWinding::NonZero));
    if !(outlines.get_glyph_outline)(&mut source, glyph) { return None }
    canvas_path(&source)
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
    let canvas = (&*context.handle as &dyn std::any::Any).downcast_ref::<TextCanvas>()?;
    let mut state = canvas.state.lock().ok()?;
    let CanvasState { pixmap, style, .. } = &mut *state;
    Some(draw(pixmap, style.transform, style.clip.as_ref()))
}

impl Canvas2DContext for TextCanvas {
    fn begin_path(&self) { self.state.lock().unwrap().path = PathBuilder::new(); }

    fn clear_rect(&self, x: f64, y: f64, width: f64, height: f64) {
        let Some(rect) = rectangle(x, y, width, height) else { return };
        let mut state = self.state.lock().unwrap();
        let CanvasState { pixmap, style, .. } = &mut *state;
        let paint = Paint { blend_mode: BlendMode::Clear, ..Paint::default() };
        pixmap.fill_rect(rect, &paint, style.transform, style.clip.as_ref());
    }

    fn clip(&self) {
        let mut state = self.state.lock().unwrap();
        let CanvasState { path, style, .. } = &mut *state;
        let Some(path) = path.clone().finish() else { return };
        if let Some(mask) = style.clip.as_mut() {
            mask.intersect_path(&path, FillRule::Winding, true, style.transform);
        } else if let Some(mut mask) = Mask::new(self.width, self.height) {
            mask.fill_path(&path, FillRule::Winding, true, style.transform);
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
        let Some(family) = style.font.font.as_deref() else { return };
        let Some(run) = self.shape(text, &style.font) else { return };
        let Some(outlines) = self.outlines(family) else { return };
        let run = run.read().unwrap();
        let metrics = (outlines.get_glyph_outline_metrics)();
        if metrics.units_per_em <= 0.0 { return }
        let scale = style.font.size.unwrap_or(12.0) / metrics.units_per_em;
        let shift_x = match style.align.as_str() {
            "left" => 0.0,
            "right" => run.advance_width,
            "center" => run.advance_width * 0.5,
            "start" if run.direction == TextDirection::RightToLeft => run.advance_width,
            "end" if run.direction != TextDirection::RightToLeft => run.advance_width,
            _ => 0.0,
        };
        let shift_y = match style.baseline.as_str() {
            "top" | "hanging" => metrics.ascent * scale,
            "middle" => (metrics.ascent - metrics.descent) * scale * 0.5,
            "bottom" | "ideographic" => -metrics.descent * scale,
            _ => 0.0,
        };
        let mut pen_x = x as f32 - shift_x;
        let mut pen_y = y as f32 + shift_y;
        let paint = paint(style.fill, style.alpha);
        for glyph in run.glyphs.iter().take(run.glyph_count) {
            if let Some(path) = glyph_path(&outlines, glyph.glyph_id) {
                let transform = style.transform.pre_translate(pen_x + glyph.x_offset, pen_y + glyph.y_offset).pre_scale(scale, scale);
                pixmap.fill_path(&path, &paint, FillRule::Winding, transform, style.clip.as_ref());
            }
            pen_x += glyph.x_advance;
            pen_y += glyph.y_advance;
        }
    }

    fn line_to(&self, x: f64, y: f64) { self.state.lock().unwrap().path.line_to(x as f32, y as f32); }

    fn measure_text(&self, text: &str) -> CanvasTextMetrics {
        let state = self.state.lock().unwrap();
        let width = self.shape(text, &state.style.font).map_or(0.0, |run| run.read().unwrap().advance_width);
        CanvasTextMetrics { width }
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
    let stroke = Stroke { width: style.line_width, ..Stroke::default() };
    pixmap.stroke_path(path, &paint(style.stroke, style.alpha), &stroke, style.transform, style.clip.as_ref());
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
    }
}

fn image_for_surface(canvas: Arc<TextCanvas>, provider: &ProviderRef, wgpu: bool) -> Ref<ImageResource> {
    let (width, height) = (canvas.width, canvas.height);
    let source = if wgpu {
        create_wgpu_external_host_image_source(provider.clone(), canvas)
    } else {
        let handle = GlLiveImageSource(Arc::new(move || GlImageSourceToken {
            width, height, ready: true, pixels: Arc::new(canvas.pixels(false)),
        }));
        HostImageSource { provider: provider.clone(), handle: Arc::new(handle) }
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
    draw_rich_text_to_canvas(&*canvas, &field, &layout, content_width, content_height, &text);
    drop(field);
    draw_gl_text_input_overlay(&context, &source, &layout, content_width, content_height, &text);

    let state = canvas.state.lock().unwrap();
    unsafe { std::slice::from_raw_parts_mut(pixels, length as usize) }.copy_from_slice(state.pixmap.data());
    true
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
