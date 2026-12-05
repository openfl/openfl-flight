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
typedef bool (*OpenflCachedRenderEventCallback)(void *context, int32_t id, const double *transform);
FlightNode *openfl_desktop_render_event_create(int32_t id);
bool openfl_desktop_render_event_install(void *state);
void openfl_desktop_render_event_draw(void *state, void *proxies, void *pass, const FlightNode *root, void *transform,
    OpenflRenderEventCallback callback, void *context);
bool openfl_desktop_render_event_draw_cached(void *filters, void *state, void *proxies, void *pass, const FlightNode *root,
    void *transform, OpenflCachedRenderEventCallback callback, void *context);
int32_t openfl_desktop_render_shader_program(const uint8_t *source, int32_t length);
bool openfl_desktop_render_shader_parameters(int32_t program, const uint8_t *data, int32_t length);
bool openfl_desktop_render_shader_texture(const void *bitmap, int32_t unit, bool smooth, bool repeat);

#ifdef __cplusplus
}
#endif

#endif
