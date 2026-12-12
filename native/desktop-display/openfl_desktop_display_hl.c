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

HL_PRIM bool HL_NAME(openfl_desktop_display_retain_video)(void) {
    return openfl_desktop_display_retain_video();
}
DEFINE_PRIM(_BOOL, openfl_desktop_display_retain_video, _NO_ARG);

HL_PRIM void HL_NAME(openfl_desktop_display_release_video)(void) {
    openfl_desktop_display_release_video();
}
DEFINE_PRIM(_VOID, openfl_desktop_display_release_video, _NO_ARG);

HL_PRIM bool HL_NAME(openfl_desktop_display_get_screen_timeout)(void) {
    return openfl_desktop_display_get_screen_timeout();
}
DEFINE_PRIM(_BOOL, openfl_desktop_display_get_screen_timeout, _NO_ARG);

HL_PRIM void HL_NAME(openfl_desktop_display_set_screen_timeout)(bool allowed) {
    openfl_desktop_display_set_screen_timeout(allowed);
}
DEFINE_PRIM(_VOID, openfl_desktop_display_set_screen_timeout, _BOOL);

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
