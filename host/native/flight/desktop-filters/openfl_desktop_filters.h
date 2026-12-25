#ifndef OPENFL_DESKTOP_FILTERS_H
#define OPENFL_DESKTOP_FILTERS_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_desktop_filters_create(void);
void openfl_desktop_filters_bitmap(void *filters, const void *bitmap);
void openfl_desktop_filters_effect(void *filters, const void *effect);
void openfl_desktop_filters_mask(void *filters, const FlightNode *node, bool detached);
void openfl_desktop_filters_add(void *filters, const FlightNode *node, const uint8_t *data, int32_t length);
bool openfl_desktop_filters_prepare_gl(void *filters, void *state, void *proxies);
bool openfl_desktop_filters_prepare_wgpu(void *filters, void *state, void *proxies);
void openfl_desktop_filters_close_gl(void *filters, void *state);
void openfl_desktop_filters_close_wgpu(void *filters, void *state);

#ifdef __cplusplus
}
#endif

#endif
