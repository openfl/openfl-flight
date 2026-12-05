#ifndef OPENFL_DESKTOP_SCENE_H
#define OPENFL_DESKTOP_SCENE_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

/* The root handle belongs to the caller and is released with flight_free_node. */
FlightNode *openfl_desktop_scene_root(const void *scene);
void *openfl_desktop_scene_clear(uint32_t argb);
void openfl_desktop_scene_clear_free(void *clear);

typedef void (*OpenflRenderEventCallback)(void *context, int32_t id, const double *transform);
FlightNode *openfl_desktop_render_event_create(int32_t id);
bool openfl_desktop_render_event_install(void *state);
void openfl_desktop_render_event_draw(void *state, void *proxies, void *pass, const FlightNode *root, void *transform,
    OpenflRenderEventCallback callback, void *context);

#ifdef __cplusplus
}
#endif

#endif
