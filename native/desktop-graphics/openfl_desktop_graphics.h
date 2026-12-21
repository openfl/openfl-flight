#ifndef OPENFL_DESKTOP_GRAPHICS_H
#define OPENFL_DESKTOP_GRAPHICS_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

bool openfl_desktop_graphics_command(const FlightNode *node, const uint8_t *bytes, uint32_t length, const void *bitmap, bool smooth,
    bool repeat);
bool openfl_desktop_graphics_copy(const FlightNode *target, const FlightNode *source);
bool openfl_desktop_graphics_map_scale9(const FlightNode *target, const FlightNode *source, const void *grid, const void *bounds,
    double scale_x, double scale_y, double stroke_x, double stroke_y);
uint32_t openfl_desktop_graphics_scale9_export(const FlightNode *target, const FlightNode *source, const void *grid,
    const void *bounds, double scale_x, double scale_y, uint8_t *out, uint32_t capacity);
bool openfl_desktop_graphics_scale9_import(const FlightNode *target, const FlightNode *source, const uint8_t *bytes, uint32_t length);
bool openfl_desktop_graphics_copy_styles(const FlightNode *target, const FlightNode *source, bool copy_fill);
bool openfl_desktop_graphics_apply_mask(const FlightNode *target, const FlightNode *mask, const void *scroll, bool detached);
bool openfl_desktop_graphics_rasterize(const FlightNode *node, uint8_t *pixels, int32_t length, int32_t width, int32_t height,
    double a, double b, double c, double d, double tx, double ty);

#ifdef __cplusplus
}
#endif

#endif
