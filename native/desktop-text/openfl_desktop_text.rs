use std::sync::{Arc, RwLock};
use std::sync::atomic::{AtomicBool, Ordering};
use std::task::{Context, Poll, Waker};

use flight_sdk::{InputKeyboardData, Ref, RichText, ShapedRun, TextDirection, TextFormat, TextFormatAlign, TextInputOptions};
use serde_json::Value;

fn text_node(node: *const crate::FlightNode) -> Option<Ref<RichText>> {
    crate::ffi_node_concrete(unsafe { crate::ffi_node_handle(node) }?)
}

unsafe fn utf8<'a>(bytes: *const u8, length: i32) -> Option<&'a str> {
    if length == 0 {
        return Some("");
    }
    if length < 0 || bytes.is_null() {
        return None;
    }
    std::str::from_utf8(unsafe { std::slice::from_raw_parts(bytes, length as usize) }).ok()
}

fn decode_format(json: &Value) -> TextFormat {
    let number = |key: &str| json[key].as_f64().map(|value| value as f32);
    let string = |key: &str| json[key].as_str().map(str::to_owned);
    TextFormat {
        align: match json["align"].as_str() {
            Some("center") => Some(TextFormatAlign::Center),
            Some("end") => Some(TextFormatAlign::End),
            Some("justify") => Some(TextFormatAlign::Justify),
            Some("left") => Some(TextFormatAlign::Left),
            Some("right") => Some(TextFormatAlign::Right),
            Some("start") => Some(TextFormatAlign::Start),
            _ => None,
        },
        block_indent: number("blockIndent"),
        bold: json["bold"].as_bool(),
        bullet: json["bullet"].as_bool(),
        color: json["color"].as_f64().map(|value| value as u32),
        font: string("font"),
        indent: number("indent"),
        italic: json["italic"].as_bool(),
        kerning: json["kerning"].as_bool(),
        leading: number("leading"),
        left_margin: number("leftMargin"),
        letter_spacing: number("letterSpacing"),
        retain_wrapped_trailing_space: json["retainWrappedTrailingSpace"].as_bool(),
        right_margin: number("rightMargin"),
        size: number("size"),
        strikethrough: json["strikethrough"].as_bool(),
        tab_stops: json["tabStops"].as_array().map(|stops| {
            stops.iter().filter_map(|stop| stop.as_f64().map(|value| value as f32)).collect()
        }),
        target: string("target"),
        underline: json["underline"].as_bool(),
        url: string("url"),
        ..TextFormat::default()
    }
}

pub(crate) fn round_desktop_text_advances(run: &Ref<ShapedRun>, format: &TextFormat) -> f32 {
    let mut run = run.write().unwrap();
    let glyph_count = run.glyph_count;
    let vertical = run.direction == TextDirection::TopToBottom;
    let spacing = format.letter_spacing.unwrap_or(0.0);
    // The native OpenFL layout uses hinted pixel advances and adds tracking afterwards.
    run.advance_width = run.glyphs.iter_mut().take(glyph_count).map(|glyph| {
        let advance = if vertical { &mut glyph.y_advance } else { &mut glyph.x_advance };
        *advance = (*advance - spacing).round() + spacing;
        *advance
    }).sum();
    run.advance_width
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_text_create(host: *mut crate::FfiTextHostHandle) -> *mut crate::FlightNode {
    crate::ffi_with_text_host(host, |entry| {
        let capabilities = flight_host_text::get_text_host_shaper_capabilities(&entry.host);
        let mut shaper = capabilities.shaper.clone();
        if let Some(shaper) = &mut shaper {
            if let Some(shape_run) = shaper.shape_run.clone() {
                shaper.measure_text = Arc::new(move |text, format| {
                    round_desktop_text_advances(&shape_run(text, format, None), format)
                });
            }
        }
        let metrics = shaper.as_ref().and_then(|shaper| shaper.get_font_metrics.clone());
        let context = flight_sdk::text::contract::create_text_layout_context(shaper);
        if let Some(metrics) = metrics {
            context.write().unwrap().vertical_metrics = Some(Arc::new(move |format| {
                let metrics = metrics(format)?;
                if metrics.units_per_em <= 0.0 {
                    return None;
                }
                // Flight's fallback ascent is the requested font size in pixels.
                let scale = flight_sdk::get_text_format_ascent(format) / metrics.units_per_em;
                Some((metrics.ascent * scale, metrics.descent * scale))
            }));
        }
        Box::into_raw(Box::new(crate::ffi_node_from_concrete_2d(flight_sdk::create_rich_text(Some(context)))))
    })
    .unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_formats(node: *const crate::FlightNode, bytes: *const u8, length: i32) -> bool {
    let Some(source) = text_node(node) else { return false };
    let Some(json) = (unsafe { utf8(bytes, length) }) else { return false };
    let Ok(formats) = serde_json::from_str::<Value>(json) else { return false };
    let Some(ranges) = formats["ranges"].as_array() else { return false };
    flight_sdk::set_rich_text_default_text_format(&source, Arc::new(RwLock::new(decode_format(&formats["base"]))));
    flight_sdk::clear_rich_text_format_ranges(&source);
    for range in ranges {
        let Some(begin) = range[0].as_u64() else { continue };
        let Some(end) = range[1].as_u64() else { continue };
        let format = Arc::new(RwLock::new(decode_format(&range[2])));
        flight_sdk::set_rich_text_format_range(&source, format, Some(begin as usize), Some(end as usize));
    }
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_options(node: *const crate::FlightNode, bytes: *const u8, length: i32) -> bool {
    let Some(source) = text_node(node) else { return false };
    let Some(json) = (unsafe { utf8(bytes, length) }) else { return false };
    let Ok(options) = serde_json::from_str::<Value>(json) else { return false };
    flight_sdk::enable_text_input(&source, Some(&TextInputOptions {
        display_as_password: options["displayAsPassword"].as_bool(),
        password_character: options["passwordCharacter"].as_str().map(str::to_owned),
        restrict: options["restrict"].as_str().map(str::to_owned),
        ..TextInputOptions::default()
    }));
    let node: flight_sdk::NodeRef = source;
    flight_sdk::invalidate_node_local_content(&node);
    true
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_text_focus(node: *const crate::FlightNode, focused: bool) {
    let Some(source) = text_node(node) else { return };
    let Some(input) = flight_sdk::get_text_input_state(&source) else { return };
    input.write().unwrap().focused = focused;
    let node: flight_sdk::NodeRef = source;
    flight_sdk::invalidate_node_appearance(&node);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_key(node: *const crate::FlightNode, bytes: *const u8, length: i32) -> bool {
    let Some(source) = text_node(node) else { return false };
    let Some(json) = (unsafe { utf8(bytes, length) }) else { return false };
    let Ok(key) = serde_json::from_str::<Value>(json) else { return false };
    let data = InputKeyboardData {
        key: key["key"].as_str().unwrap_or_default().to_owned(),
        key_code: key["keyCode"].as_i64().unwrap_or_default() as i32,
        shift_key: key["shift"].as_bool().unwrap_or(false),
        ctrl_key: key["control"].as_bool().unwrap_or(false),
        alt_key: key["alt"].as_bool().unwrap_or(false),
        meta_key: key["command"].as_bool().unwrap_or(false),
        ..InputKeyboardData::default()
    };
    let reference: flight_sdk::NodeRef = source.clone();
    let options = flight_sdk::HandleTextInputKeyboardOptions { layout: flight_sdk::get_text_layout(&reference), ..Default::default() };
    flight_sdk::handle_text_input_keyboard(&source, &data, Some(&options))
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_text_layout(node: *const crate::FlightNode) -> *mut std::ffi::c_void {
    let Some(source) = text_node(node) else { return std::ptr::null_mut() };
    let reference: flight_sdk::NodeRef = source.clone();
    let Some(mut layout) = flight_sdk::get_text_layout(&reference) else { return std::ptr::null_mut() };
    let runtime = flight_sdk::text::contract::get_rich_text_runtime(&source.read().unwrap());
    let content = runtime.read().unwrap().rich_text_content.clone();
    if let Some(content) = content {
        let content = content.read().unwrap();
        if content.text.chars().any(|character| character.len_utf16() == 2) {
            let units: Vec<u16> = content.text.encode_utf16().collect();
            // Keep the renderer's shaped layout intact. Its advances are indexed
            // by scalar, while the TextField query and caret APIs use UTF-16.
            let mut queries = layout.read().unwrap().clone();
            for group in &mut queries.groups {
                let Some(span) = units.get(group.start_index..group.end_index) else { continue };
                let trailing_unit = |index: usize| {
                    index > 0 && (0xD800..=0xDBFF).contains(&span[index - 1])
                        && (0xDC00..=0xDFFF).contains(&span[index])
                };
                if (0..span.len()).any(trailing_unit) {
                    let mut advances = group.positions.iter().copied();
                    group.positions = (0..span.len())
                        .map(|index| if trailing_unit(index) { 0.0 } else { advances.next().unwrap_or(0.0) })
                        .collect();
                }
            }
            layout = Arc::new(RwLock::new(queries));
        }
    }
    Box::into_raw(Box::new(layout)).cast()
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_text_line_height(layout: *const std::ffi::c_void, index: i32) -> f64 {
    let Some(layout) = (unsafe { layout.cast::<Ref<flight_sdk::TextLayoutResult>>().as_ref() }) else { return 0.0 };
    let layout = layout.read().unwrap();
    layout.line_heights.get(index as usize).copied().map_or(0.0, f64::from)
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_set_string(node: *const crate::FlightNode, bytes: *const u8, length: i32) -> bool {
    let Some(source) = text_node(node) else { return false };
    let Some(value) = (unsafe { utf8(bytes, length) }) else { return false };
    flight_sdk::set_rich_text_string(&source, value);
    true
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_insert(node: *const crate::FlightNode, bytes: *const u8, length: i32) {
    let Some(source) = text_node(node) else { return };
    let Some(value) = (unsafe { utf8(bytes, length) }) else { return };
    flight_sdk::replace_selected_text_input(&source, value, None);
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_string(node: *const crate::FlightNode, bytes: *mut u8, capacity: i32) -> i32 {
    let Some(source) = text_node(node) else { return 0 };
    copy_text(&source.read().unwrap().data.text, bytes, capacity)
}

fn copy_text(value: &str, bytes: *mut u8, capacity: i32) -> i32 {
    let Ok(length) = i32::try_from(value.len()) else { return 0 };
    if length > 0 && capacity >= length && !bytes.is_null() {
        unsafe { std::ptr::copy_nonoverlapping(value.as_ptr(), bytes, value.len()) };
    }
    length
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_restrict(node: *const crate::FlightNode, input: *const u8, length: i32,
    replacing: i32, output: *mut u8, capacity: i32) -> i32 {
    let Some(source) = text_node(node) else { return 0 };
    let Some(input) = (unsafe { utf8(input, length) }) else { return 0 };
    let filtered = flight_sdk::apply_text_input_restriction(&source, input, replacing.max(0) as usize);
    copy_text(&filtered, output, capacity)
}

#[unsafe(no_mangle)]
pub extern "C" fn openfl_desktop_text_scroll(node: *const crate::FlightNode, vertical: bool) -> f64 {
    let Some(source) = text_node(node) else { return if vertical { 1.0 } else { 0.0 } };
    let source = source.read().unwrap();
    if vertical { source.data.scroll_v } else { source.data.scroll_h }
}

fn clipboard(host: *mut crate::FfiSdlServiceHostHandle) -> Option<flight_sdk::HostClipboardTextCapability> {
    crate::ffi_resolve_sdl_service_clipboard_text(unsafe { crate::flight_get_sdl_service_host_clipboard_text(host) })
}

pub struct DesktopClipboardWatch {
    changed: Arc<AtomicBool>,
    release: flight_sdk::ClipboardUnsubscribe,
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_clipboard_watch(host: *mut crate::FfiSdlServiceHostHandle) -> *mut DesktopClipboardWatch {
    std::panic::catch_unwind(|| {
        let handle = unsafe { crate::flight_get_sdl_service_host_clipboard_change(host) };
        let subscribe = crate::ffi_resolve_sdl_service_clipboard_change(handle)?.subscribe?;
        let changed = Arc::new(AtomicBool::new(false));
        let pending = changed.clone();
        let release = subscribe(Arc::new(move || pending.store(true, Ordering::Release)));
        Some(Box::into_raw(Box::new(DesktopClipboardWatch { changed, release })))
    }).ok().flatten().unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_clipboard_watch_take(watch: *const DesktopClipboardWatch) -> bool {
    (unsafe { watch.as_ref() }).is_some_and(|watch| watch.changed.swap(false, Ordering::AcqRel))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_clipboard_watch_free(watch: *mut DesktopClipboardWatch) {
    if !watch.is_null() {
        let watch = unsafe { Box::from_raw(watch) };
        let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| (watch.release)()));
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_read_clipboard(host: *mut crate::FfiSdlServiceHostHandle, bytes: *mut u8, capacity: i32) -> i32 {
    let Some(clipboard) = clipboard(host) else { return 0 };
    let mut result = (clipboard.read_text)();
    if !unsafe { crate::flight_pump_sdl_service_host(host) } { return 0 }
    let mut context = Context::from_waker(Waker::noop());
    match result.as_mut().poll(&mut context) {
        Poll::Ready(Ok(value)) => copy_text(&value, bytes, capacity),
        _ => 0,
    }
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn openfl_desktop_text_write_clipboard(host: *mut crate::FfiSdlServiceHostHandle, bytes: *const u8, length: i32) -> bool {
    let Some(clipboard) = clipboard(host) else { return false };
    let Some(value) = (unsafe { utf8(bytes, length) }) else { return false };
    let mut result = (clipboard.write_text)(value.to_owned());
    if !unsafe { crate::flight_pump_sdl_service_host(host) } { return false }
    let mut context = Context::from_waker(Waker::noop());
    matches!(result.as_mut().poll(&mut context), Poll::Ready(Ok(true)))
}
