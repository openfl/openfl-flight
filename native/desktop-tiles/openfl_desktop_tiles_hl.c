
#include "openfl_desktop_tiles.h"
#include <string.h>

HL_PRIM void HL_NAME(openfl_desktop_tile_color)(vbyte *node, bool present, const vbyte *channels) {
    float values[8];
    memcpy(values, channels, sizeof(values));
    openfl_desktop_tile_color((const FlightNode *)node, present, values[0], values[1], values[2], values[3],
        values[4], values[5], values[6], values[7]);
}
DEFINE_PRIM(_VOID, openfl_desktop_tile_color, _BYTES _BOOL _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_tile_subtract)(vbyte *node) {
    openfl_desktop_tile_subtract((const FlightNode *)node);
}
DEFINE_PRIM(_VOID, openfl_desktop_tile_subtract, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_graphics_begin_frame)(void) {
    openfl_desktop_graphics_begin_frame();
}
DEFINE_PRIM(_VOID, openfl_desktop_graphics_begin_frame, _NO_ARG);

HL_PRIM bool HL_NAME(openfl_desktop_graphics_was_drawn)(const vbyte *node) {
    return openfl_desktop_graphics_was_drawn((const FlightNode *)node);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_was_drawn, _BYTES);

HL_PRIM int32_t HL_NAME(openfl_desktop_graphics_render_paths)(const vbyte *node) {
    return openfl_desktop_graphics_render_paths((const FlightNode *)node);
}
DEFINE_PRIM(_I32, openfl_desktop_graphics_render_paths, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_graphics_end_frame)(void) {
    openfl_desktop_graphics_end_frame();
}
DEFINE_PRIM(_VOID, openfl_desktop_graphics_end_frame, _NO_ARG);

HL_PRIM int HL_NAME(openfl_desktop_tile_shader_sources)(vbyte *data, int length) {
    return openfl_desktop_tile_shader_sources(data, length);
}
DEFINE_PRIM(_I32, openfl_desktop_tile_shader_sources, _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_tile_shader)(vbyte *node, int sources, vbyte *data, int length) {
    openfl_desktop_tile_shader((const FlightNode *)node, sources, data, length);
}
DEFINE_PRIM(_VOID, openfl_desktop_tile_shader, _BYTES _I32 _BYTES _I32);
HL_PRIM void HL_NAME(openfl_desktop_tile_shader_values)(vbyte *node, int sources, vbyte *data, int count) {
    openfl_desktop_tile_shader_values((const FlightNode *)node, sources, (const double *)data, count);
}
DEFINE_PRIM(_VOID, openfl_desktop_tile_shader_values, _BYTES _I32 _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_tile_shader_input)(vbyte *node, int index, const vbyte *bitmap, bool linear) {
    openfl_desktop_tile_shader_input((const FlightNode *)node, index, bitmap, linear);
}
DEFINE_PRIM(_VOID, openfl_desktop_tile_shader_input, _BYTES _I32 _BYTES _BOOL);

HL_PRIM void HL_NAME(openfl_desktop_copy_shape_shader)(const vbyte *source, const vbyte *target) {
    openfl_desktop_copy_shape_shader((const FlightNode *)source, (const FlightNode *)target);
}
DEFINE_PRIM(_VOID, openfl_desktop_copy_shape_shader, _BYTES _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_tiles_install_gl)(vbyte *state) {
    openfl_desktop_tiles_install_gl(state);
}
DEFINE_PRIM(_VOID, openfl_desktop_tiles_install_gl, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_tiles_install_wgpu)(vbyte *state) {
    return openfl_desktop_tiles_install_wgpu(state);
}
DEFINE_PRIM(_BOOL, openfl_desktop_tiles_install_wgpu, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_tile_enable_capture)(const vbyte *target) {
    return openfl_desktop_tile_enable_capture(target);
}
DEFINE_PRIM(_BOOL, openfl_desktop_tile_enable_capture, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_tile_capture)(const vbyte *target) {
    return (vbyte *)openfl_desktop_tile_capture(target);
}
DEFINE_PRIM(_BYTES, openfl_desktop_tile_capture, _BYTES);
