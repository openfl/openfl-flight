#include "openfl_desktop_stage3d_stock.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_stock_render_target)(const vbyte *target) {
    return openfl_desktop_stage3d_stock_render_target(target);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_stock_render_target, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_stock_render_target_free)(vbyte *target) {
    openfl_desktop_stage3d_stock_render_target_free(target);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_stock_render_target_free, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_stock_render_target_texture)(const vbyte *state, const vbyte *target) {
    return openfl_desktop_stage3d_stock_render_target_texture(state, target);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_stock_render_target_texture, _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_stock_read_texture)(const vbyte *state, const vbyte *texture, int x, int y,
    int width, int height, vbyte *output, int length) {
    return openfl_desktop_stage3d_stock_read_texture(state, texture, x, y, width, height, output, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_stock_read_texture, _BYTES _BYTES _I32 _I32 _I32 _I32 _BYTES _I32);
