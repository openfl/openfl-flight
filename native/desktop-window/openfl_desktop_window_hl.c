
#include "openfl_desktop_window.h"

HL_PRIM bool HL_NAME(openfl_desktop_open_url)(vbyte *url, int length) {
    return length > 0 && openfl_desktop_open_url(url, (uint32_t)length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_open_url, _BYTES _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_window_geometry)(vbyte *window, bool winit) {
    return (vbyte *)openfl_desktop_window_geometry(window, winit);
}
DEFINE_PRIM(_BYTES, openfl_desktop_window_geometry, _BYTES _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_window_read)(vbyte *geometry, vbyte *destination) {
    return openfl_desktop_window_read((const DesktopWindowGeometry *)geometry, destination);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_read, _BYTES _BYTES);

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

HL_PRIM bool HL_NAME(openfl_desktop_window_title)(vbyte *geometry, vbyte *title, int length) {
    return openfl_desktop_window_title((const DesktopWindowGeometry *)geometry, title, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_title, _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_window_command)(vbyte *geometry, int command, int first, int second) {
    return openfl_desktop_window_command((const DesktopWindowGeometry *)geometry, command, first, second);
}
DEFINE_PRIM(_BOOL, openfl_desktop_window_command, _BYTES _I32 _I32 _I32);

HL_PRIM void HL_NAME(openfl_desktop_window_geometry_free)(vbyte *geometry) {
    openfl_desktop_window_geometry_free((DesktopWindowGeometry *)geometry);
}
DEFINE_PRIM(_VOID, openfl_desktop_window_geometry_free, _BYTES);
