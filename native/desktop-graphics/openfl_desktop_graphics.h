#ifndef OPENFL_DESKTOP_GRAPHICS_H
#define OPENFL_DESKTOP_GRAPHICS_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

bool openfl_desktop_graphics_command(const FlightNode *node, const uint8_t *bytes, uint32_t length, const void *bitmap);
bool openfl_desktop_graphics_copy(const FlightNode *target, const FlightNode *source);
bool openfl_desktop_graphics_map_scale9(const FlightNode *target, const FlightNode *source, double x, double y, double width, double height,
    double bounds_width, double bounds_height, double scale_x, double scale_y);
bool openfl_desktop_graphics_copy_styles(const FlightNode *target, const FlightNode *source, bool copy_fill);
bool openfl_desktop_graphics_apply_mask(const FlightNode *target, const FlightNode *mask, const void *scroll, bool detached);

#ifdef __cplusplus
}
#endif

#endif
