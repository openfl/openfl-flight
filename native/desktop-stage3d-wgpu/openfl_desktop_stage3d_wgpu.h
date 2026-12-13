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
void *openfl_desktop_stage3d_wgpu_batch_create(const void *state);
void openfl_desktop_stage3d_wgpu_batch_flush(void *batch);
void openfl_desktop_stage3d_wgpu_batch_destroy(void *batch);
void openfl_desktop_stage3d_wgpu_batch_stats(const void *batch, uint8_t *output);
int32_t openfl_desktop_stage3d_wgpu_batch_frame_count(const void *batch);
bool openfl_desktop_stage3d_wgpu_batch_prepend(FlightWgpuRenderPassHandle *pass, void *batch);
bool openfl_desktop_stage3d_wgpu_batch_draw(const void *state, void *batch, const void *target, void *program, const void *draw,
    const uint8_t *vertex, int32_t vertex_length, const uint8_t *fragment, int32_t fragment_length, int32_t source, int32_t destination);
bool openfl_desktop_stage3d_wgpu_batch_clear(const void *state, void *batch, const void *layer,
    double red, double green, double blue, double alpha, double depth, int32_t stencil, int32_t mask);
bool openfl_desktop_stage3d_wgpu_batch_read(const void *state, void *batch, const void *layer, int32_t x, int32_t y, int32_t width, int32_t height,
    uint8_t *output, int32_t length);
void *openfl_desktop_stage3d_wgpu_program_create(const void *state, const uint8_t *vertex, int32_t vertex_length,
    const uint8_t *fragment, int32_t fragment_length);
void *openfl_desktop_stage3d_wgpu_program_create_glsl(const void *state, const uint8_t *vertex, int32_t vertex_length,
    const uint8_t *fragment, int32_t fragment_length);
int32_t openfl_desktop_stage3d_wgpu_program_reflect(const void *program, uint8_t *output, int32_t length);
void openfl_desktop_stage3d_wgpu_program_destroy(void *program);
void *openfl_desktop_stage3d_wgpu_buffer_create(const void *state, int32_t capacity, bool index);
bool openfl_desktop_stage3d_wgpu_buffer_upload(void *buffer, const uint8_t *data, int32_t length);
void openfl_desktop_stage3d_wgpu_buffer_destroy(void *buffer);
void *openfl_desktop_stage3d_wgpu_texture_create(const void *state, int32_t width, int32_t height);
void *openfl_desktop_stage3d_wgpu_texture_create_storage(const void *state, int32_t width, int32_t height, bool cube, bool mipmaps);
bool openfl_desktop_stage3d_wgpu_texture_upload(const void *texture, const uint8_t *rgba, int32_t length);
bool openfl_desktop_stage3d_wgpu_texture_upload_level(const void *texture, const uint8_t *bytes, int32_t length,
    int32_t side, int32_t level, bool bgra);
bool openfl_desktop_stage3d_wgpu_texture_mipmaps(void *state, const void *texture);
bool openfl_desktop_stage3d_wgpu_texture_bc_supported(const void *state, bool alpha);
bool openfl_desktop_stage3d_wgpu_texture_upload_bc(const void *state, void *texture, const uint8_t *bytes, int32_t length,
    int32_t mip_count, bool alpha);
void openfl_desktop_stage3d_wgpu_texture_destroy(void *texture);
void *openfl_desktop_stage3d_wgpu_draw_create(const void *index, int32_t first, int32_t count);
bool openfl_desktop_stage3d_wgpu_draw_raster(void *draw, int32_t color_mask, int32_t cull, bool scissor,
    int32_t x, int32_t y, int32_t width, int32_t height);
bool openfl_desktop_stage3d_wgpu_draw_depth_stencil(void *draw, bool depth_write, int32_t depth_compare, int32_t stencil_compare,
    int32_t reference, int32_t read_mask, int32_t write_mask, int32_t front_actions, int32_t back_actions);
bool openfl_desktop_stage3d_wgpu_draw_vertex(void *draw, const void *buffer, int32_t location,
    int32_t offset, int32_t stride, int32_t format);
bool openfl_desktop_stage3d_wgpu_draw_texture(void *draw, const void *texture, bool repeat_u, bool repeat_v, bool linear);
bool openfl_desktop_stage3d_wgpu_draw_texture_sampler(void *draw, const void *texture, bool repeat_u, bool repeat_v,
    bool linear, int32_t mip_filter, int32_t anisotropy);
bool openfl_desktop_stage3d_wgpu_draw_submit(const void *state, const void *target, void *program, const void *draw,
    const uint8_t *vertex, int32_t vertex_length, const uint8_t *fragment, int32_t fragment_length, int32_t source, int32_t destination);
void openfl_desktop_stage3d_wgpu_draw_destroy(void *draw);
int32_t openfl_desktop_stage3d_wgpu_color_limit(const void *state);
void *openfl_desktop_stage3d_wgpu_layer_create(const void *state, int32_t width, int32_t height);
void *openfl_desktop_stage3d_wgpu_layer_create_configured(const void *state, int32_t width, int32_t height, int32_t anti_alias, bool depth_stencil);
void *openfl_desktop_stage3d_wgpu_layer_create_texture(const void *state, void *texture, int32_t side, bool depth_stencil);
void openfl_desktop_stage3d_wgpu_layer_destroy(void *layer);
bool openfl_desktop_stage3d_wgpu_layer_clear(const void *state, const void *layer,
    double red, double green, double blue, double alpha);
bool openfl_desktop_stage3d_wgpu_layer_clear_masked(const void *state, const void *layer,
    double red, double green, double blue, double alpha, double depth, int32_t stencil, int32_t mask);
bool openfl_desktop_stage3d_wgpu_layer_read(const void *state, const void *layer, uint8_t *output, int32_t length);
bool openfl_desktop_stage3d_wgpu_layer_read_region(const void *state, const void *layer, int32_t x, int32_t y,
    int32_t width, int32_t height, uint8_t *output, int32_t length);
bool openfl_desktop_stage3d_wgpu_layer_composite(FlightWgpuRenderPassHandle *pass, void *layer,
    int32_t x, int32_t y, int32_t width, int32_t height);

#ifdef __cplusplus
}
#endif

#endif
