#ifndef OPENFL_DESKTOP_TEXT_CANVAS_H
#define OPENFL_DESKTOP_TEXT_CANVAS_H

#include "openfl_desktop_text.h"

#ifdef __cplusplus
extern "C" {
#endif

bool openfl_desktop_text_canvas_install_gl(const void *state, FlightTextHost *host);
bool openfl_desktop_text_canvas_install_wgpu(void *state, FlightTextHost *host);
bool openfl_desktop_text_canvas_rasterize(const FlightNode *node, FlightTextHost *host, uint8_t *pixels,
    int32_t length, int32_t width, int32_t height, double pixel_ratio);
bool openfl_desktop_text_canvas_rasterize_monochrome(const FlightNode *node, FlightTextHost *host, uint8_t *pixels,
    int32_t length, int32_t width, int32_t height, double pixel_ratio);

#ifdef __cplusplus
}
#endif

#endif
