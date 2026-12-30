#include "openfl_desktop_display.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_display_watch_orientation)() {
    return (vbyte *)openfl_desktop_display_watch_orientation();
}
DEFINE_PRIM(_BYTES, openfl_desktop_display_watch_orientation, _NO_ARG);

HL_PRIM bool HL_NAME(openfl_desktop_display_take_orientation)(const vbyte *pending, vbyte *destination) {
    return openfl_desktop_display_take_orientation((const DisplayOrientationEvents *)pending, destination);
}
DEFINE_PRIM(_BOOL, openfl_desktop_display_take_orientation, _BYTES _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_display_unwatch_orientation)(vbyte *pending) {
    openfl_desktop_display_unwatch_orientation((DisplayOrientationEvents *)pending);
}
DEFINE_PRIM(_VOID, openfl_desktop_display_unwatch_orientation, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_display_get_screen_timeout)(vbyte *host) {
    return openfl_desktop_display_get_screen_timeout((FlightSdlServiceHost *)host);
}
DEFINE_PRIM(_BOOL, openfl_desktop_display_get_screen_timeout, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_display_set_screen_timeout)(vbyte *host, bool allowed) {
    return openfl_desktop_display_set_screen_timeout((FlightSdlServiceHost *)host, allowed);
}
DEFINE_PRIM(_BOOL, openfl_desktop_display_set_screen_timeout, _BYTES _BOOL);

HL_PRIM int HL_NAME(openfl_desktop_display_count)(const vbyte *geometry) {
    return openfl_desktop_display_count((const DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_I32, openfl_desktop_display_count, _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_display_read)(const vbyte *geometry, int index, vbyte *destination, int capacity) {
    return openfl_desktop_display_read((const DesktopWindowGeometry *)geometry, index, destination, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_display_read, _BYTES _I32 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_display_mode)(const vbyte *geometry, vbyte *destination) {
    return openfl_desktop_display_mode((const DesktopWindowGeometry *)geometry, destination);
}
DEFINE_PRIM(_BOOL, openfl_desktop_display_mode, _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_display_set_mode)(const vbyte *geometry, int width, int height, int refresh_rate, int pixel_format) {
    return openfl_desktop_display_set_mode((const DesktopWindowGeometry *)geometry, width, height, refresh_rate, pixel_format);
}
DEFINE_PRIM(_BOOL, openfl_desktop_display_set_mode, _BYTES _I32 _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_display_push_event)(int kind, int display, int data) {
    return openfl_desktop_display_push_event(kind, display, data);
}
DEFINE_PRIM(_BOOL, openfl_desktop_display_push_event, _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_display_push_sdl_event)(int kind, int display, int data) {
    return openfl_desktop_display_push_sdl_event(kind, (uint32_t)display, data);
}
DEFINE_PRIM(_BOOL, openfl_desktop_display_push_sdl_event, _I32 _I32 _I32);
