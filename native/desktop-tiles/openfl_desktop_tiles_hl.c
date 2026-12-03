
#include "openfl_desktop_tiles.h"

HL_PRIM void HL_NAME(openfl_desktop_tile_color)(vbyte *node, bool present, float red, float green, float blue, float alpha,
    float red_offset, float green_offset, float blue_offset, float alpha_offset) {
    openfl_desktop_tile_color((const FlightNode *)node, present, red, green, blue, alpha, red_offset, green_offset, blue_offset, alpha_offset);
}
DEFINE_PRIM(_VOID, openfl_desktop_tile_color, _BYTES _BOOL _F32 _F32 _F32 _F32 _F32 _F32 _F32 _F32);

HL_PRIM void HL_NAME(openfl_desktop_tile_subtract)(vbyte *node) {
    openfl_desktop_tile_subtract((const FlightNode *)node);
}
DEFINE_PRIM(_VOID, openfl_desktop_tile_subtract, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_tile_shader)(vbyte *node, vbyte *data, int length) {
    openfl_desktop_tile_shader((const FlightNode *)node, data, length);
}
DEFINE_PRIM(_VOID, openfl_desktop_tile_shader, _BYTES _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_tiles_install_gl)(vbyte *state) {
    openfl_desktop_tiles_install_gl(state);
}
DEFINE_PRIM(_VOID, openfl_desktop_tiles_install_gl, _BYTES);
