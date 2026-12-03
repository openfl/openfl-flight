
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

HL_PRIM void HL_NAME(openfl_desktop_tile_shader)(vbyte *node, vbyte *data, int length) {
    openfl_desktop_tile_shader((const FlightNode *)node, data, length);
}
DEFINE_PRIM(_VOID, openfl_desktop_tile_shader, _BYTES _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_tiles_install_gl)(vbyte *state) {
    openfl_desktop_tiles_install_gl(state);
}
DEFINE_PRIM(_VOID, openfl_desktop_tiles_install_gl, _BYTES);
