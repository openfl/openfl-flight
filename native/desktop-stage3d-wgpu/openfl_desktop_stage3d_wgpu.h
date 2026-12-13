#ifndef OPENFL_DESKTOP_STAGE3D_WGPU_H
#define OPENFL_DESKTOP_STAGE3D_WGPU_H

#include <stdbool.h>
#include <stdint.h>

typedef struct FlightWgpuRenderPassHandle FlightWgpuRenderPassHandle;

#ifdef __cplusplus
extern "C" {
#endif

bool openfl_desktop_stage3d_wgpu_draw(const void *state, const uint8_t *commands, int32_t length,
    uint8_t *output, int32_t output_length);
void *openfl_desktop_stage3d_wgpu_program_create(const void *state, const uint8_t *vertex, int32_t vertex_length,
    const uint8_t *fragment, int32_t fragment_length);
void openfl_desktop_stage3d_wgpu_program_destroy(void *program);
int32_t openfl_desktop_stage3d_wgpu_color_limit(const void *state);
void *openfl_desktop_stage3d_wgpu_layer_create(const void *state, int32_t width, int32_t height);
void openfl_desktop_stage3d_wgpu_layer_destroy(void *layer);
bool openfl_desktop_stage3d_wgpu_layer_clear(const void *state, const void *layer,
    double red, double green, double blue, double alpha);
bool openfl_desktop_stage3d_wgpu_layer_read(const void *state, const void *layer, uint8_t *output, int32_t length);
bool openfl_desktop_stage3d_wgpu_layer_read_region(const void *state, const void *layer, int32_t x, int32_t y,
    int32_t width, int32_t height, uint8_t *output, int32_t length);
bool openfl_desktop_stage3d_wgpu_layer_composite(FlightWgpuRenderPassHandle *pass, void *layer,
    int32_t x, int32_t y, int32_t width, int32_t height);

#ifdef __cplusplus
}
#endif

#endif
