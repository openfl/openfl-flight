#ifndef OPENFL_DESKTOP_VIDEO_H
#define OPENFL_DESKTOP_VIDEO_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_desktop_video_surface_create(void);
void openfl_desktop_video_surface_destroy(void *surface);
void *openfl_desktop_video_surface_texture(const void *surface);
bool openfl_desktop_video_surface_linear(const void *surface);
bool openfl_desktop_video_surface_update(void *surface, void *source);

void *openfl_desktop_video_playback_create(bool wgpu, const uint8_t *address, int32_t length, bool paused, double seek);
void openfl_desktop_video_playback_destroy(void *source);
void openfl_desktop_video_playback_pause(void *source, bool paused);
void openfl_desktop_video_playback_seek(void *source, double time);
double openfl_desktop_video_playback_time(const void *source);

#ifdef __cplusplus
}
#endif

#endif
