
#include "openfl_desktop_graphics.h"

HL_PRIM bool HL_NAME(openfl_desktop_graphics_command)(vbyte *node, vbyte *bytes, int length, vbyte *bitmap, bool smooth, bool repeat) {
    return openfl_desktop_graphics_command((const FlightNode *)node, bytes, length, bitmap, smooth, repeat);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_command, _BYTES _BYTES _I32 _BYTES _BOOL _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_graphics_copy)(vbyte *target, vbyte *source) {
    return openfl_desktop_graphics_copy((const FlightNode *)target, (const FlightNode *)source);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_copy, _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_graphics_map_scale9)(vbyte *target, vbyte *source, vbyte *grid, vbyte *bounds,
    double scale_x, double scale_y, double stroke_x, double stroke_y) {
    return openfl_desktop_graphics_map_scale9((const FlightNode *)target, (const FlightNode *)source, grid, bounds,
        scale_x, scale_y, stroke_x, stroke_y);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_map_scale9, _BYTES _BYTES _BYTES _BYTES _F64 _F64 _F64 _F64);

HL_PRIM int HL_NAME(openfl_desktop_graphics_scale9_export)(vbyte *target, vbyte *source, vbyte *grid, vbyte *bounds,
    double scale_x, double scale_y, vbyte *out, int capacity) {
    return (int)openfl_desktop_graphics_scale9_export((const FlightNode *)target, (const FlightNode *)source, grid, bounds,
        scale_x, scale_y, out, (uint32_t)capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_graphics_scale9_export, _BYTES _BYTES _BYTES _BYTES _F64 _F64 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_graphics_scale9_import)(vbyte *target, vbyte *source, vbyte *bytes, int length) {
    return openfl_desktop_graphics_scale9_import((const FlightNode *)target, (const FlightNode *)source, bytes, (uint32_t)length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_scale9_import, _BYTES _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_graphics_copy_styles)(vbyte *target, vbyte *source, bool fill) {
    return openfl_desktop_graphics_copy_styles((const FlightNode *)target, (const FlightNode *)source, fill);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_copy_styles, _BYTES _BYTES _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_graphics_apply_mask)(vbyte *target, vbyte *mask, vbyte *scroll, bool detached) {
    return openfl_desktop_graphics_apply_mask((const FlightNode *)target, (const FlightNode *)mask, scroll, detached);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_apply_mask, _BYTES _BYTES _BYTES _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_graphics_rasterize)(vbyte *node, vbyte *pixels, int length, int width, int height,
    double a, double b, double c, double d, double tx, double ty) {
    return openfl_desktop_graphics_rasterize((const FlightNode *)node, pixels, length, width, height, a, b, c, d, tx, ty);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_rasterize, _BYTES _BYTES _I32 _I32 _I32 _F64 _F64 _F64 _F64 _F64 _F64);
