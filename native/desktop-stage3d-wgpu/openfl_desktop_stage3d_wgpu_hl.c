#include "openfl_desktop_stage3d_wgpu.h"

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_draw)(const vbyte *state, const vbyte *commands, int length,
    vbyte *output, int output_length) {
    return openfl_desktop_stage3d_wgpu_draw(state, commands, length, output, output_length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_draw, _BYTES _BYTES _I32 _BYTES _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_program_create)(const vbyte *state, const vbyte *vertex, int vertex_length,
    const vbyte *fragment, int fragment_length) {
    return openfl_desktop_stage3d_wgpu_program_create(state, vertex, vertex_length, fragment, fragment_length);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_program_create, _BYTES _BYTES _I32 _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_program_destroy)(vbyte *program) {
    openfl_desktop_stage3d_wgpu_program_destroy(program);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_program_destroy, _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_stage3d_wgpu_color_limit)(const vbyte *state) {
    return openfl_desktop_stage3d_wgpu_color_limit(state);
}
DEFINE_PRIM(_I32, openfl_desktop_stage3d_wgpu_color_limit, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_layer_create)(const vbyte *state, int width, int height) {
    return openfl_desktop_stage3d_wgpu_layer_create(state, width, height);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_layer_create, _BYTES _I32 _I32);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_layer_destroy)(vbyte *layer) {
    openfl_desktop_stage3d_wgpu_layer_destroy(layer);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_layer_destroy, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_layer_clear)(const vbyte *state, const vbyte *layer,
    double red, double green, double blue, double alpha) {
    return openfl_desktop_stage3d_wgpu_layer_clear(state, layer, red, green, blue, alpha);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_layer_clear, _BYTES _BYTES _F64 _F64 _F64 _F64);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_layer_read)(const vbyte *state, const vbyte *layer, vbyte *output, int length) {
    return openfl_desktop_stage3d_wgpu_layer_read(state, layer, output, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_layer_read, _BYTES _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_layer_read_region)(const vbyte *state, const vbyte *layer,
    int x, int y, int width, int height, vbyte *output, int length) {
    return openfl_desktop_stage3d_wgpu_layer_read_region(state, layer, x, y, width, height, output, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_layer_read_region, _BYTES _BYTES _I32 _I32 _I32 _I32 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_layer_composite)(vbyte *pass, vbyte *layer,
    int x, int y, int width, int height) {
    return openfl_desktop_stage3d_wgpu_layer_composite((FlightWgpuRenderPassHandle *)pass, layer, x, y, width, height);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_layer_composite, _BYTES _BYTES _I32 _I32 _I32 _I32);
