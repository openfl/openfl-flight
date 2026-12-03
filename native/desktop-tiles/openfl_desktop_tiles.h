#ifndef OPENFL_DESKTOP_TILES_H
#define OPENFL_DESKTOP_TILES_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

void openfl_desktop_tile_color(const FlightNode *node, bool present, float red, float green, float blue, float alpha,
    float red_offset, float green_offset, float blue_offset, float alpha_offset);
void openfl_desktop_tile_subtract(const FlightNode *node);
void openfl_desktop_tile_shader(const FlightNode *node, const uint8_t *data, int32_t length);
void openfl_desktop_tiles_install_gl(void *state);

#ifdef __cplusplus
}
#endif

#endif
