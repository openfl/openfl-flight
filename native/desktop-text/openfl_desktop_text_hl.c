#include "openfl_desktop_text.h"

vbyte *HL_NAME(openfl_desktop_text_create)(vbyte *host) {
    return (vbyte *)openfl_desktop_text_create((FlightTextHost *)host);
}
DEFINE_PRIM(_BYTES, openfl_desktop_text_create, _BYTES);

bool HL_NAME(openfl_desktop_text_formats)(vbyte *node, vbyte *bytes, int32_t length) {
    return openfl_desktop_text_formats((const FlightNode *)node, (const uint8_t *)bytes, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_formats, _BYTES _BYTES _I32);

bool HL_NAME(openfl_desktop_text_options)(vbyte *node, vbyte *bytes, int32_t length) {
    return openfl_desktop_text_options((const FlightNode *)node, (const uint8_t *)bytes, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_options, _BYTES _BYTES _I32);

void HL_NAME(openfl_desktop_text_focus)(vbyte *node, bool focused) {
    openfl_desktop_text_focus((const FlightNode *)node, focused);
}
DEFINE_PRIM(_VOID, openfl_desktop_text_focus, _BYTES _BOOL);

bool HL_NAME(openfl_desktop_text_key)(vbyte *node, vbyte *bytes, int32_t length) {
    return openfl_desktop_text_key((const FlightNode *)node, (const uint8_t *)bytes, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_key, _BYTES _BYTES _I32);

double HL_NAME(openfl_desktop_text_line_height)(vbyte *layout, int32_t index) {
    return openfl_desktop_text_line_height((const void *)layout, index);
}
DEFINE_PRIM(_F64, openfl_desktop_text_line_height, _BYTES _I32);

bool HL_NAME(openfl_desktop_text_set_string)(vbyte *node, vbyte *bytes, int32_t length) {
    return openfl_desktop_text_set_string((const FlightNode *)node, (const uint8_t *)bytes, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_set_string, _BYTES _BYTES _I32);

void HL_NAME(openfl_desktop_text_insert)(vbyte *node, vbyte *bytes, int32_t length) {
    openfl_desktop_text_insert((const FlightNode *)node, bytes, length);
}
DEFINE_PRIM(_VOID, openfl_desktop_text_insert, _BYTES _BYTES _I32);

int32_t HL_NAME(openfl_desktop_text_string)(vbyte *node, vbyte *bytes, int32_t capacity) {
    return openfl_desktop_text_string((const FlightNode *)node, (uint8_t *)bytes, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_text_string, _BYTES _BYTES _I32);

int32_t HL_NAME(openfl_desktop_text_restrict)(vbyte *node, vbyte *input, int32_t length, int32_t replacing, vbyte *output, int32_t capacity) {
    return openfl_desktop_text_restrict((const FlightNode *)node, (const uint8_t *)input, length, replacing, (uint8_t *)output, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_text_restrict, _BYTES _BYTES _I32 _I32 _BYTES _I32);

double HL_NAME(openfl_desktop_text_scroll)(vbyte *node, bool vertical) {
    return openfl_desktop_text_scroll((const FlightNode *)node, vertical);
}
DEFINE_PRIM(_F64, openfl_desktop_text_scroll, _BYTES _BOOL);

vbyte *HL_NAME(openfl_desktop_text_layout)(vbyte *node) {
    return (vbyte *)openfl_desktop_text_layout((const FlightNode *)node);
}
DEFINE_PRIM(_BYTES, openfl_desktop_text_layout, _BYTES);

int32_t HL_NAME(openfl_desktop_text_read_clipboard)(vbyte *host, vbyte *bytes, int32_t capacity) {
    return openfl_desktop_text_read_clipboard((FlightSdlServiceHost *)host, bytes, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_text_read_clipboard, _BYTES _BYTES _I32);

bool HL_NAME(openfl_desktop_text_write_clipboard)(vbyte *host, vbyte *bytes, int32_t length) {
    return openfl_desktop_text_write_clipboard((FlightSdlServiceHost *)host, bytes, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_write_clipboard, _BYTES _BYTES _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_clipboard_watch)(vbyte *host) {
    return (vbyte *)openfl_desktop_clipboard_watch((FlightSdlServiceHost *)host);
}
DEFINE_PRIM(_BYTES, openfl_desktop_clipboard_watch, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_clipboard_watch_take)(const vbyte *watch) {
    return openfl_desktop_clipboard_watch_take((const DesktopClipboardWatch *)watch);
}
DEFINE_PRIM(_BOOL, openfl_desktop_clipboard_watch_take, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_clipboard_watch_free)(vbyte *watch) {
    openfl_desktop_clipboard_watch_free((DesktopClipboardWatch *)watch);
}
DEFINE_PRIM(_VOID, openfl_desktop_clipboard_watch_free, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_clipboard_set_items)(const vbyte *data, int32_t length) {
    return openfl_desktop_clipboard_set_items(data, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_clipboard_set_items, _BYTES _I32);

HL_PRIM int32_t HL_NAME(openfl_desktop_clipboard_get_data)(const vbyte *mime_type, int32_t mime_length, vbyte *destination, int32_t capacity) {
    return openfl_desktop_clipboard_get_data(mime_type, mime_length, destination, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_clipboard_get_data, _BYTES _I32 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_clipboard_has_data)(const vbyte *mime_type, int32_t mime_length) {
    return openfl_desktop_clipboard_has_data(mime_type, mime_length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_clipboard_has_data, _BYTES _I32);
