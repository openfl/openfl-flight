#include "openfl_desktop_video.h"

typedef struct {
    void (*finalize)(void *);
    void *handle;
    void (*destroy)(void *);
} OpenflVideoHandle;

static void openfl_video_release(void *value) {
    OpenflVideoHandle *owner = value;
    if (!owner || !owner->handle) return;
    owner->destroy(owner->handle);
    owner->handle = NULL;
}

static vbyte *openfl_video_adopt(void *handle, void (*destroy)(void *)) {
    if (!handle) return NULL;
    OpenflVideoHandle *owner = hl_gc_alloc_finalizer(sizeof(OpenflVideoHandle));
    owner->finalize = openfl_video_release;
    owner->handle = handle;
    owner->destroy = destroy;
    return (vbyte *)owner;
}

static void *openfl_video_borrow(vbyte *owner) {
    return owner ? ((OpenflVideoHandle *)owner)->handle : NULL;
}

HL_PRIM vbyte *HL_NAME(openfl_desktop_video_surface_create)(void) {
    return openfl_video_adopt(openfl_desktop_video_surface_create(), openfl_desktop_video_surface_destroy);
}
DEFINE_PRIM(_BYTES, openfl_desktop_video_surface_create, _NO_ARG);

HL_PRIM vbyte *HL_NAME(openfl_desktop_video_surface_texture)(vbyte *surface) {
    return (vbyte *)openfl_desktop_video_surface_texture(openfl_video_borrow(surface));
}
DEFINE_PRIM(_BYTES, openfl_desktop_video_surface_texture, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_video_surface_linear)(vbyte *surface) {
    return openfl_desktop_video_surface_linear(openfl_video_borrow(surface));
}
DEFINE_PRIM(_BOOL, openfl_desktop_video_surface_linear, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_video_surface_update)(vbyte *surface, vbyte *source) {
    return openfl_desktop_video_surface_update(openfl_video_borrow(surface), openfl_video_borrow(source));
}
DEFINE_PRIM(_BOOL, openfl_desktop_video_surface_update, _BYTES _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_video_playback_create)(bool wgpu, vbyte *address, int length, bool paused, double seek) {
    return openfl_video_adopt(openfl_desktop_video_playback_create(wgpu, address, length, paused, seek),
        openfl_desktop_video_playback_destroy);
}
DEFINE_PRIM(_BYTES, openfl_desktop_video_playback_create, _BOOL _BYTES _I32 _BOOL _F64);

HL_PRIM void HL_NAME(openfl_desktop_video_playback_destroy)(vbyte *source) {
    openfl_video_release(source);
}
DEFINE_PRIM(_VOID, openfl_desktop_video_playback_destroy, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_video_playback_pause)(vbyte *source, bool paused) {
    openfl_desktop_video_playback_pause(openfl_video_borrow(source), paused);
}
DEFINE_PRIM(_VOID, openfl_desktop_video_playback_pause, _BYTES _BOOL);

HL_PRIM void HL_NAME(openfl_desktop_video_playback_seek)(vbyte *source, double time) {
    openfl_desktop_video_playback_seek(openfl_video_borrow(source), time);
}
DEFINE_PRIM(_VOID, openfl_desktop_video_playback_seek, _BYTES _F64);

HL_PRIM double HL_NAME(openfl_desktop_video_playback_time)(vbyte *source) {
    return openfl_desktop_video_playback_time(openfl_video_borrow(source));
}
DEFINE_PRIM(_F64, openfl_desktop_video_playback_time, _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_video_playback_info)(vbyte *source, vbyte *output) {
    return openfl_desktop_video_playback_info(openfl_video_borrow(source), output);
}
DEFINE_PRIM(_I32, openfl_desktop_video_playback_info, _BYTES _BYTES);
