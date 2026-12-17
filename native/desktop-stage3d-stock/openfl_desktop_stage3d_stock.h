#ifndef OPENFL_DESKTOP_STAGE3D_STOCK_H
#define OPENFL_DESKTOP_STAGE3D_STOCK_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_desktop_stage3d_stock_render_target(const void *target);
void openfl_desktop_stage3d_stock_render_target_free(void *target);
void *openfl_desktop_stage3d_stock_render_target_texture(const void *state, const void *target);
bool openfl_desktop_stage3d_stock_read_texture(const void *state, const void *texture, int32_t x, int32_t y,
    int32_t width, int32_t height, uint8_t *output, int32_t length);

#ifdef __cplusplus
}
#endif

#endif
