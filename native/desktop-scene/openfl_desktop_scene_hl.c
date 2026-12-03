
#include "openfl_desktop_scene.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_scene_root)(vbyte *scene) {
    return (vbyte *)openfl_desktop_scene_root(scene);
}
DEFINE_PRIM(_BYTES, openfl_desktop_scene_root, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_scene_free)(vbyte *scene) {
    flight_free_scene2_d_ref(scene);
}
DEFINE_PRIM(_VOID, openfl_desktop_scene_free, _BYTES);
