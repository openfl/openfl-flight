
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
