#include "openfl_desktop_stage3d_wgpu.h"

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_draw)(const vbyte *state, const vbyte *commands, int length,
    vbyte *output, int output_length) {
    return openfl_desktop_stage3d_wgpu_draw(state, commands, length, output, output_length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_draw, _BYTES _BYTES _I32 _BYTES _I32);
