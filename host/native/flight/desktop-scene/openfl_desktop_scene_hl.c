
#include "openfl_desktop_scene.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_scene_root)(vbyte *scene) {
    return (vbyte *)openfl_desktop_scene_root(scene);
}
DEFINE_PRIM(_BYTES, openfl_desktop_scene_root, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_scene_free)(vbyte *scene) {
    flight_free_scene2_d_ref(scene);
}
DEFINE_PRIM(_VOID, openfl_desktop_scene_free, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_scene_clear)(int argb) {
    return (vbyte *)openfl_desktop_scene_clear((uint32_t)argb);
}
DEFINE_PRIM(_BYTES, openfl_desktop_scene_clear, _I32);

HL_PRIM void HL_NAME(openfl_desktop_scene_clear_free)(vbyte *clear) {
    openfl_desktop_scene_clear_free(clear);
}
DEFINE_PRIM(_VOID, openfl_desktop_scene_clear_free, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_render_event_create)(int id) {
    return (vbyte *)openfl_desktop_render_event_create(id);
}
DEFINE_PRIM(_BYTES, openfl_desktop_render_event_create, _I32);

HL_PRIM bool HL_NAME(openfl_desktop_render_event_install)(vbyte *state) {
    return openfl_desktop_render_event_install(state);
}
DEFINE_PRIM(_BOOL, openfl_desktop_render_event_install, _BYTES);

static void openfl_render_event_callback(void *context, int32_t id, const double *transform) {
    vclosure *callback = context;
    hl_call2(void, callback, int, id, vbyte *, (vbyte *)transform);
}

HL_PRIM void HL_NAME(openfl_desktop_render_event_draw)(vbyte *state, vbyte *proxies, vbyte *pass, vbyte *root,
        vbyte *transform, vclosure *callback) {
    hl_add_root(&callback);
    openfl_desktop_render_event_draw(state, proxies, pass, (const FlightNode *)root, transform, openfl_render_event_callback, callback);
    hl_remove_root(&callback);
}
DEFINE_PRIM(_VOID, openfl_desktop_render_event_draw, _BYTES _BYTES _BYTES _BYTES _BYTES _FUN(_VOID, _I32 _BYTES));

static bool openfl_cached_render_event_callback(void *context, int32_t id, const double *transform) {
    vclosure *callback = context;
    return hl_call2(bool, callback, int, id, vbyte *, (vbyte *)transform);
}

HL_PRIM bool HL_NAME(openfl_desktop_render_event_draw_cached)(vbyte *filters, vbyte *state, vbyte *proxies, vbyte *pass,
        vbyte *root, vbyte *transform, vclosure *callback) {
    hl_add_root(&callback);
    bool rendered = openfl_desktop_render_event_draw_cached(filters, state, proxies, pass, (const FlightNode *)root,
        transform, openfl_cached_render_event_callback, callback);
    hl_remove_root(&callback);
    return rendered;
}
DEFINE_PRIM(_BOOL, openfl_desktop_render_event_draw_cached, _BYTES _BYTES _BYTES _BYTES _BYTES _BYTES _FUN(_BOOL, _I32 _BYTES));

HL_PRIM int HL_NAME(openfl_desktop_render_shader_program)(vbyte *source, int length) {
    return openfl_desktop_render_shader_program((const uint8_t *)source, length);
}
DEFINE_PRIM(_I32, openfl_desktop_render_shader_program, _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_render_shader_parameters)(int program, vbyte *data, int length) {
    return openfl_desktop_render_shader_parameters(program, (const uint8_t *)data, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_render_shader_parameters, _I32 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_render_shader_texture)(vbyte *bitmap, int unit, bool smooth, bool repeat) {
    return openfl_desktop_render_shader_texture(bitmap, unit, smooth, repeat);
}
DEFINE_PRIM(_BOOL, openfl_desktop_render_shader_texture, _BYTES _I32 _BOOL _BOOL);

typedef struct {
    void (*finalize)(void *);
    FlightNode *node;
} OpenflNodeOwner;

static void openfl_release_node(void *value) {
    OpenflNodeOwner *owner = value;
    if (owner->node == NULL) return;
    flight_free_node(owner->node);
    owner->node = NULL;
}

HL_PRIM vbyte *HL_NAME(openfl_desktop_node_adopt)(vbyte *node) {
    OpenflNodeOwner *owner = hl_gc_alloc_finalizer(sizeof(OpenflNodeOwner));
    owner->finalize = openfl_release_node;
    owner->node = (FlightNode *)node;
    return (vbyte *)owner;
}
DEFINE_PRIM(_BYTES, openfl_desktop_node_adopt, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_node_release)(vbyte *owner) {
    openfl_release_node(owner);
}
DEFINE_PRIM(_VOID, openfl_desktop_node_release, _BYTES);
