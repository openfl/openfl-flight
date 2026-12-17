#ifndef OPENFL_DESKTOP_GRAPHICS_H
#define OPENFL_DESKTOP_GRAPHICS_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

bool openfl_desktop_graphics_command(const FlightNode *node, const uint8_t *bytes, uint32_t length, const void *bitmap);
bool openfl_desktop_graphics_copy(const FlightNode *target, const FlightNode *source);
bool openfl_desktop_graphics_map_scale9_geometry(const FlightNode *target, const FlightNode *source, const void *grid, const void *bounds,
    double scale_x, double scale_y);
bool openfl_desktop_graphics_texture_token_size(const void *token, double *out);
bool openfl_desktop_graphics_map_scale9(const FlightNode *target, const FlightNode *source, const void *grid, const void *bounds,
    double scale_x, double scale_y, double stroke_x, double stroke_y);
bool openfl_desktop_graphics_copy_styles(const FlightNode *target, const FlightNode *source, bool copy_fill);
bool openfl_desktop_graphics_apply_mask(const FlightNode *target, const FlightNode *mask, const void *scroll, bool detached);
bool openfl_desktop_graphics_rasterize(const FlightNode *node, uint8_t *pixels, int32_t length, int32_t width, int32_t height,
    double a, double b, double c, double d, double tx, double ty);

#ifdef __cplusplus
}
#endif

#endif
