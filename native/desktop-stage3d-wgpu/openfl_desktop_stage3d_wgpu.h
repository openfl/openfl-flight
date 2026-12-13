#ifndef OPENFL_DESKTOP_STAGE3D_WGPU_H
#define OPENFL_DESKTOP_STAGE3D_WGPU_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

bool openfl_desktop_stage3d_wgpu_draw(const void *state, const uint8_t *commands, int32_t length,
    uint8_t *output, int32_t output_length);

#ifdef __cplusplus
}
#endif

#endif
