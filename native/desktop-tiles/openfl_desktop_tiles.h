#ifndef OPENFL_DESKTOP_TILES_H
#define OPENFL_DESKTOP_TILES_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

void openfl_desktop_tile_color(const FlightNode *node, bool present, float red, float green, float blue, float alpha,
    float red_offset, float green_offset, float blue_offset, float alpha_offset);
void openfl_desktop_tile_subtract(const FlightNode *node);
void openfl_desktop_graphics_begin_frame(void);
bool openfl_desktop_graphics_was_drawn(const FlightNode *node);
int32_t openfl_desktop_graphics_render_paths(const FlightNode *node);
void openfl_desktop_graphics_end_frame(void);
int32_t openfl_desktop_tile_shader_sources(const uint8_t *data, int32_t length);
void openfl_desktop_tile_shader(const FlightNode *node, int32_t sources, const uint8_t *data, int32_t length);
void openfl_desktop_tile_shader_values(const FlightNode *node, int32_t sources, const double *data, int32_t count);
void openfl_desktop_tile_shader_input(const FlightNode *node, int32_t index, const void *bitmap, bool linear);
void openfl_desktop_copy_shape_shader(const FlightNode *source, const FlightNode *target);
void openfl_desktop_tiles_install_gl(void *state);
bool openfl_desktop_tiles_install_wgpu(void *state);
bool openfl_desktop_tile_enable_capture(const void *target);
void *openfl_desktop_tile_capture(const void *target);

#ifdef __cplusplus
}
#endif

#endif
