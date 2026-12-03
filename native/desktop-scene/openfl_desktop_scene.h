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

#ifdef __cplusplus
}
#endif

#endif
