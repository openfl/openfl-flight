
#include "openfl_desktop_window.h"

HL_PRIM bool HL_NAME(openfl_desktop_open_url)(vbyte *url, int length) {
    return length > 0 && openfl_desktop_open_url(url, (uint32_t)length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_open_url, _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_window_request_sdl_stencil)(vbyte *options) {
    openfl_desktop_window_request_sdl_stencil(options);
}
DEFINE_PRIM(_VOID, openfl_desktop_window_request_sdl_stencil, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_window_request_sdl_without_renderer)(vbyte *options) {
    openfl_desktop_window_request_sdl_without_renderer(options);
}
DEFINE_PRIM(_VOID, openfl_desktop_window_request_sdl_without_renderer, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_window_request_sdl_antialias)(vbyte *options, bool antialias) {
    openfl_desktop_window_request_sdl_antialias(options, antialias);
}
DEFINE_PRIM(_VOID, openfl_desktop_window_request_sdl_antialias, _BYTES _BOOL);

// The wait blocks the main thread, so it is marked blocking for the collector, which would otherwise wait for it
HL_PRIM bool HL_NAME(openfl_desktop_wait_events)(int timeout_ms) {
    hl_blocking(true);
    bool result = openfl_desktop_wait_events(timeout_ms);
    hl_blocking(false);
    return result;
}
DEFINE_PRIM(_BOOL, openfl_desktop_wait_events, _I32);

HL_PRIM bool HL_NAME(openfl_desktop_wait_winit_host)(vbyte *host, int timeout_ms) {
    hl_blocking(true);
    bool result = openfl_desktop_wait_winit_host(host, timeout_ms);
    hl_blocking(false);
    return result;
}
DEFINE_PRIM(_BOOL, openfl_desktop_wait_winit_host, _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_wake_events)(void) {
    openfl_desktop_wake_events();
}
DEFINE_PRIM(_VOID, openfl_desktop_wake_events, _NO_ARG);

HL_PRIM void HL_NAME(openfl_desktop_window_request_sdl_transparent)(vbyte *options) {
    openfl_desktop_window_request_sdl_transparent(options);
}
DEFINE_PRIM(_VOID, openfl_desktop_window_request_sdl_transparent, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_window_geometry)(vbyte *window, bool winit) {
    return (vbyte *)openfl_desktop_window_geometry(window, winit);
}
DEFINE_PRIM(_BYTES, openfl_desktop_window_geometry, _BYTES _BOOL);

HL_PRIM void HL_NAME(openfl_desktop_window_watch_wgpu_loss)(const vbyte *geometry, const vbyte *state) {
    openfl_desktop_window_watch_wgpu_loss((const DesktopWindowGeometry *)geometry, state);
}
DEFINE_PRIM(_VOID, openfl_desktop_window_watch_wgpu_loss, _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_window_poll_context_loss)(const vbyte *geometry) {
    return openfl_desktop_window_poll_context_loss((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_poll_context_loss, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_window_restore_gl)(const vbyte *geometry) {
    return openfl_desktop_window_restore_gl((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_restore_gl, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_window_force_context_loss)(const vbyte *geometry) {
    return openfl_desktop_window_force_context_loss((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_force_context_loss, _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_window_take_notification)(const vbyte *geometry) {
    return openfl_desktop_window_take_notification((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_I32, openfl_desktop_window_take_notification, _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_window_take_drop)(const vbyte *geometry, vbyte *destination, int capacity) {
    return openfl_desktop_window_take_drop((const DesktopWindowGeometry *)geometry, destination, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_window_take_drop, _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_read)(vbyte *geometry, vbyte *destination) {
    return openfl_desktop_window_read((const DesktopWindowGeometry *)geometry, destination);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_read, _BYTES _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_window_screens)(const vbyte *geometry, vbyte *destination, int capacity) {
    return openfl_desktop_window_screens((const DesktopWindowGeometry *)geometry, destination, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_window_screens, _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_resize)(vbyte *geometry, int width, int height) {
    return openfl_desktop_window_resize((const DesktopWindowGeometry *)geometry, width, height);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_resize, _BYTES _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_active)(vbyte *geometry) {
    return openfl_desktop_window_active((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_active, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_window_fullscreen)(const vbyte *geometry) {
    return openfl_desktop_window_fullscreen((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_fullscreen, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_window_text_input_rect)(const vbyte *geometry, int x, int y, int width, int height) {
    openfl_desktop_window_text_input_rect((const DesktopWindowGeometry *)geometry, x, y, width, height);
}
DEFINE_PRIM(_VOID, openfl_desktop_window_text_input_rect, _BYTES _I32 _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_title)(vbyte *geometry, vbyte *title, int length) {
    return openfl_desktop_window_title((const DesktopWindowGeometry *)geometry, title, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_title, _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_enable_presentation_capture)(const vbyte *geometry) {
    return openfl_desktop_window_enable_presentation_capture((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_enable_presentation_capture, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_window_enable_screen_copy)(const vbyte *geometry) {
    return openfl_desktop_window_enable_screen_copy((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_enable_screen_copy, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_window_presentation_size)(const vbyte *geometry, vbyte *output) {
    return openfl_desktop_window_presentation_size((const DesktopWindowGeometry *)geometry, output);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_presentation_size, _BYTES _BYTES);
HL_PRIM bool HL_NAME(openfl_desktop_window_native_handles)(const vbyte *geometry, vbyte *output) {
    return openfl_desktop_window_native_handles((const DesktopWindowGeometry *)geometry, output);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_native_handles, _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_window_read_presentation_pixels)(const vbyte *geometry,
    int x, int y, int width, int height, vbyte *output, int length) {
    return openfl_desktop_window_read_presentation_pixels((const DesktopWindowGeometry *)geometry,
        x, y, width, height, output, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_read_presentation_pixels, _BYTES _I32 _I32 _I32 _I32 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_set_icon)(const vbyte *geometry, const vbyte *pixels, int length, int width, int height) {
    return openfl_desktop_window_set_icon((const DesktopWindowGeometry *)geometry, pixels, length, width, height);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_set_icon, _BYTES _BYTES _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_present_pixels)(const vbyte *geometry, const vbyte *pixels, int length, int width, int height) {
    return openfl_desktop_window_present_pixels((const DesktopWindowGeometry *)geometry, pixels, length, width, height);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_present_pixels, _BYTES _BYTES _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_mouse_lock)(const vbyte *geometry) {
    return openfl_desktop_window_mouse_lock((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_mouse_lock, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_window_set_mouse_lock)(const vbyte *geometry, bool enabled) {
    return openfl_desktop_window_set_mouse_lock((const DesktopWindowGeometry *)geometry, enabled);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_set_mouse_lock, _BYTES _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_window_text_input_area)(const vbyte *geometry, int x, int y, int width, int height) {
    return openfl_desktop_window_text_input_area((const DesktopWindowGeometry *)geometry, x, y, width, height);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_text_input_area, _BYTES _I32 _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_alert)(const vbyte *geometry, const vbyte *text, int length) {
    return openfl_desktop_window_alert((const DesktopWindowGeometry *)geometry, text, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_alert, _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_order)(vbyte *geometry, vbyte *other, bool above) {
    return openfl_desktop_window_order((const DesktopWindowGeometry *)geometry, (const DesktopWindowGeometry *)other, above);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_order, _BYTES _BYTES _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_window_move_resize)(vbyte *geometry, int edges) {
    return openfl_desktop_window_move_resize((const DesktopWindowGeometry *)geometry, edges);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_move_resize, _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_mouse_rect)(vbyte *geometry, int x, int y, int width, int height) {
    return openfl_desktop_window_mouse_rect((const DesktopWindowGeometry *)geometry, x, y, width, height);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_mouse_rect, _BYTES _I32 _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_push_event)(vbyte *geometry, int event_type, int start, int length, vbyte *text, int text_length) {
    return openfl_desktop_window_push_event((const DesktopWindowGeometry *)geometry, event_type, start, length, text, text_length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_push_event, _BYTES _I32 _I32 _I32 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_custom_cursor)(vbyte *geometry, vbyte *pixels, int width, int height, int stride, int hot_x, int hot_y) {
    return openfl_desktop_window_custom_cursor((const DesktopWindowGeometry *)geometry, pixels, width, height, stride, hot_x, hot_y);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_custom_cursor, _BYTES _BYTES _I32 _I32 _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_minimize_on_focus_loss)(vbyte *geometry, int value) {
    return openfl_desktop_window_minimize_on_focus_loss((const DesktopWindowGeometry *)geometry, value);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_minimize_on_focus_loss, _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_keyboard_grab)(vbyte *geometry, bool grab) {
    return openfl_desktop_window_keyboard_grab((const DesktopWindowGeometry *)geometry, grab);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_keyboard_grab, _BYTES _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_window_set_appearance)(vbyte *geometry, int appearance) {
    return openfl_desktop_window_set_appearance((const DesktopWindowGeometry *)geometry, appearance);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_set_appearance, _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_set_bypass_compositor)(vbyte *geometry, int bypass) {
    return openfl_desktop_window_set_bypass_compositor((const DesktopWindowGeometry *)geometry, bypass);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_set_bypass_compositor, _BYTES _I32);

HL_PRIM int HL_NAME(openfl_desktop_window_query)(vbyte *geometry, int query, vbyte *out, int capacity) {
    return openfl_desktop_window_query((const DesktopWindowGeometry *)geometry, (uint32_t)query, out, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_window_query, _BYTES _I32 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_command)(vbyte *geometry, int command, int first, int second) {
    return openfl_desktop_window_command((const DesktopWindowGeometry *)geometry, command, first, second);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_command, _BYTES _I32 _I32 _I32);

HL_PRIM void HL_NAME(openfl_desktop_window_geometry_free)(vbyte *geometry) {
    openfl_desktop_window_geometry_free((DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_VOID, openfl_desktop_window_geometry_free, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_create_sdl_host)(vbyte *options) {
    return (vbyte *)openfl_desktop_create_sdl_host(options);
}
DEFINE_PRIM(_BYTES, openfl_desktop_create_sdl_host, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_destroy_sdl_host)(vbyte *host) {
    openfl_desktop_destroy_sdl_host(host);
}
DEFINE_PRIM(_VOID, openfl_desktop_destroy_sdl_host, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_create_winit_host)(vbyte *title, int width, int height, bool visible, bool transparent, int power_preference) {
    return (vbyte *)openfl_desktop_create_winit_host((const char *)title, (uint32_t)width, (uint32_t)height, visible, transparent, (uint32_t)power_preference);
}
DEFINE_PRIM(_BYTES, openfl_desktop_create_winit_host, _BYTES _I32 _I32 _BOOL _BOOL _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_create_winit_host_without_surface)(vbyte *title, int width, int height, bool visible, bool transparent, int power_preference) {
    return (vbyte *)openfl_desktop_create_winit_host_without_surface((const char *)title, (uint32_t)width, (uint32_t)height, visible, transparent, (uint32_t)power_preference);
}
DEFINE_PRIM(_BYTES, openfl_desktop_create_winit_host_without_surface, _BYTES _I32 _I32 _BOOL _BOOL _I32);

HL_PRIM int HL_NAME(openfl_desktop_pump_winit_host)(vbyte *host) {
    return (int)openfl_desktop_pump_winit_host(host);
}
DEFINE_PRIM(_I32, openfl_desktop_pump_winit_host, _BYTES);
