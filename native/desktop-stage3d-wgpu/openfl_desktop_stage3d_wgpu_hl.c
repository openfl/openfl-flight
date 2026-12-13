#include "openfl_desktop_stage3d_wgpu.h"

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_draw)(const vbyte *state, const vbyte *commands, int length,
    vbyte *output, int output_length) {
    return openfl_desktop_stage3d_wgpu_draw(state, commands, length, output, output_length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_draw, _BYTES _BYTES _I32 _BYTES _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_batch_create)(const vbyte *state) {
    return openfl_desktop_stage3d_wgpu_batch_create(state);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_batch_create, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_batch_flush)(vbyte *batch) {
    openfl_desktop_stage3d_wgpu_batch_flush(batch);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_batch_flush, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_batch_destroy)(vbyte *batch) {
    openfl_desktop_stage3d_wgpu_batch_destroy(batch);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_batch_destroy, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_batch_stats)(const vbyte *batch, vbyte *output) {
    openfl_desktop_stage3d_wgpu_batch_stats(batch, output);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_batch_stats, _BYTES _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_stage3d_wgpu_batch_frame_count)(const vbyte *batch) {
    return openfl_desktop_stage3d_wgpu_batch_frame_count(batch);
}
DEFINE_PRIM(_I32, openfl_desktop_stage3d_wgpu_batch_frame_count, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_batch_prepend)(vbyte *pass, vbyte *batch) {
    return openfl_desktop_stage3d_wgpu_batch_prepend((FlightWgpuRenderPassHandle *)pass, batch);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_batch_prepend, _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_batch_draw)(const vbyte *state, vbyte *batch, const vbyte *target, vbyte *program,
    const vbyte *draw, const vbyte *vertex, int vertex_length, const vbyte *fragment, int fragment_length, int source, int destination) {
    return openfl_desktop_stage3d_wgpu_batch_draw(state, batch, target, program, draw, vertex, vertex_length, fragment, fragment_length,
        source, destination);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_batch_draw, _BYTES _BYTES _BYTES _BYTES _BYTES _BYTES _I32 _BYTES _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_batch_clear)(const vbyte *state, vbyte *batch, const vbyte *layer,
    double red, double green, double blue, double alpha, double depth, int stencil, int mask) {
    return openfl_desktop_stage3d_wgpu_batch_clear(state, batch, layer, red, green, blue, alpha, depth, stencil, mask);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_batch_clear, _BYTES _BYTES _BYTES _F64 _F64 _F64 _F64 _F64 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_batch_read)(const vbyte *state, vbyte *batch, const vbyte *layer,
    int x, int y, int width, int height, vbyte *output, int length) {
    return openfl_desktop_stage3d_wgpu_batch_read(state, batch, layer, x, y, width, height, output, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_batch_read, _BYTES _BYTES _BYTES _I32 _I32 _I32 _I32 _BYTES _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_program_create)(const vbyte *state, const vbyte *vertex, int vertex_length,
    const vbyte *fragment, int fragment_length) {
    return openfl_desktop_stage3d_wgpu_program_create(state, vertex, vertex_length, fragment, fragment_length);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_program_create, _BYTES _BYTES _I32 _BYTES _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_program_create_glsl)(const vbyte *state, const vbyte *vertex, int vertex_length,
    const vbyte *fragment, int fragment_length) {
    return openfl_desktop_stage3d_wgpu_program_create_glsl(state, vertex, vertex_length, fragment, fragment_length);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_program_create_glsl, _BYTES _BYTES _I32 _BYTES _I32);

HL_PRIM int HL_NAME(openfl_desktop_stage3d_wgpu_program_reflect)(const vbyte *program, vbyte *output, int length) {
    return openfl_desktop_stage3d_wgpu_program_reflect(program, output, length);
}
DEFINE_PRIM(_I32, openfl_desktop_stage3d_wgpu_program_reflect, _BYTES _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_program_destroy)(vbyte *program) {
    openfl_desktop_stage3d_wgpu_program_destroy(program);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_program_destroy, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_buffer_create)(const vbyte *state, int capacity, bool index) {
    return openfl_desktop_stage3d_wgpu_buffer_create(state, capacity, index);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_buffer_create, _BYTES _I32 _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_buffer_upload)(vbyte *buffer, const vbyte *data, int length) {
    return openfl_desktop_stage3d_wgpu_buffer_upload(buffer, data, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_buffer_upload, _BYTES _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_buffer_destroy)(vbyte *buffer) {
    openfl_desktop_stage3d_wgpu_buffer_destroy(buffer);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_buffer_destroy, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_texture_create)(const vbyte *state, int width, int height) {
    return openfl_desktop_stage3d_wgpu_texture_create(state, width, height);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_texture_create, _BYTES _I32 _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_texture_create_storage)(const vbyte *state, int width, int height, bool cube, bool mipmaps) {
    return openfl_desktop_stage3d_wgpu_texture_create_storage(state, width, height, cube, mipmaps);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_texture_create_storage, _BYTES _I32 _I32 _BOOL _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_texture_upload)(const vbyte *texture, const vbyte *rgba, int length) {
    return openfl_desktop_stage3d_wgpu_texture_upload(texture, rgba, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_texture_upload, _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_texture_upload_level)(const vbyte *texture, const vbyte *bytes, int length,
    int side, int level, bool bgra) {
    return openfl_desktop_stage3d_wgpu_texture_upload_level(texture, bytes, length, side, level, bgra);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_texture_upload_level, _BYTES _BYTES _I32 _I32 _I32 _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_texture_mipmaps)(vbyte *state, const vbyte *texture) {
    return openfl_desktop_stage3d_wgpu_texture_mipmaps(state, texture);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_texture_mipmaps, _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_texture_bc_supported)(const vbyte *state, bool alpha) {
    return openfl_desktop_stage3d_wgpu_texture_bc_supported(state, alpha);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_texture_bc_supported, _BYTES _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_texture_upload_bc)(const vbyte *state, vbyte *texture, const vbyte *bytes, int length,
    int mip_count, bool alpha) {
    return openfl_desktop_stage3d_wgpu_texture_upload_bc(state, texture, bytes, length, mip_count, alpha);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_texture_upload_bc, _BYTES _BYTES _BYTES _I32 _I32 _BOOL);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_texture_destroy)(vbyte *texture) {
    openfl_desktop_stage3d_wgpu_texture_destroy(texture);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_texture_destroy, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_draw_create)(const vbyte *index, int first, int count) {
    return openfl_desktop_stage3d_wgpu_draw_create(index, first, count);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_draw_create, _BYTES _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_draw_raster)(vbyte *draw, int color_mask, int cull, bool scissor,
    int x, int y, int width, int height) {
    return openfl_desktop_stage3d_wgpu_draw_raster(draw, color_mask, cull, scissor, x, y, width, height);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_draw_raster, _BYTES _I32 _I32 _BOOL _I32 _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_draw_depth_stencil)(vbyte *draw, bool depth_write, int depth_compare,
    int stencil_compare, int reference, int read_mask, int write_mask, int front_actions, int back_actions) {
    return openfl_desktop_stage3d_wgpu_draw_depth_stencil(draw, depth_write, depth_compare, stencil_compare,
        reference, read_mask, write_mask, front_actions, back_actions);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_draw_depth_stencil, _BYTES _BOOL _I32 _I32 _I32 _I32 _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_draw_vertex)(vbyte *draw, const vbyte *buffer, int location,
    int offset, int stride, int format) {
    return openfl_desktop_stage3d_wgpu_draw_vertex(draw, buffer, location, offset, stride, format);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_draw_vertex, _BYTES _BYTES _I32 _I32 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_draw_texture)(vbyte *draw, const vbyte *texture, bool repeat_u, bool repeat_v, bool linear) {
    return openfl_desktop_stage3d_wgpu_draw_texture(draw, texture, repeat_u, repeat_v, linear);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_draw_texture, _BYTES _BYTES _BOOL _BOOL _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_draw_texture_sampler)(vbyte *draw, const vbyte *texture, bool repeat_u, bool repeat_v,
    bool linear, int mip_filter, int anisotropy) {
    return openfl_desktop_stage3d_wgpu_draw_texture_sampler(draw, texture, repeat_u, repeat_v, linear, mip_filter, anisotropy);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_draw_texture_sampler, _BYTES _BYTES _BOOL _BOOL _BOOL _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_draw_submit)(const vbyte *state, const vbyte *target, vbyte *program, const vbyte *draw,
    const vbyte *vertex, int vertex_length, const vbyte *fragment, int fragment_length, int source, int destination) {
    return openfl_desktop_stage3d_wgpu_draw_submit(state, target, program, draw, vertex, vertex_length, fragment, fragment_length,
        source, destination);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_draw_submit, _BYTES _BYTES _BYTES _BYTES _BYTES _I32 _BYTES _I32 _I32 _I32);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_draw_destroy)(vbyte *draw) {
    openfl_desktop_stage3d_wgpu_draw_destroy(draw);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_draw_destroy, _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_stage3d_wgpu_color_limit)(const vbyte *state) {
    return openfl_desktop_stage3d_wgpu_color_limit(state);
}
DEFINE_PRIM(_I32, openfl_desktop_stage3d_wgpu_color_limit, _BYTES);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_layer_create)(const vbyte *state, int width, int height) {
    return openfl_desktop_stage3d_wgpu_layer_create(state, width, height);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_layer_create, _BYTES _I32 _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_layer_create_configured)(const vbyte *state, int width, int height,
    int anti_alias, bool depth_stencil) {
    return openfl_desktop_stage3d_wgpu_layer_create_configured(state, width, height, anti_alias, depth_stencil);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_layer_create_configured, _BYTES _I32 _I32 _I32 _BOOL);

HL_PRIM vbyte *HL_NAME(openfl_desktop_stage3d_wgpu_layer_create_texture)(const vbyte *state, vbyte *texture, int side, bool depth_stencil) {
    return openfl_desktop_stage3d_wgpu_layer_create_texture(state, texture, side, depth_stencil);
}
DEFINE_PRIM(_BYTES, openfl_desktop_stage3d_wgpu_layer_create_texture, _BYTES _BYTES _I32 _BOOL);

HL_PRIM void HL_NAME(openfl_desktop_stage3d_wgpu_layer_destroy)(vbyte *layer) {
    openfl_desktop_stage3d_wgpu_layer_destroy(layer);
}
DEFINE_PRIM(_VOID, openfl_desktop_stage3d_wgpu_layer_destroy, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_layer_clear)(const vbyte *state, const vbyte *layer,
    double red, double green, double blue, double alpha) {
    return openfl_desktop_stage3d_wgpu_layer_clear(state, layer, red, green, blue, alpha);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_layer_clear, _BYTES _BYTES _F64 _F64 _F64 _F64);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_layer_clear_masked)(const vbyte *state, const vbyte *layer,
    double red, double green, double blue, double alpha, double depth, int stencil, int mask) {
    return openfl_desktop_stage3d_wgpu_layer_clear_masked(state, layer, red, green, blue, alpha, depth, stencil, mask);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_layer_clear_masked, _BYTES _BYTES _F64 _F64 _F64 _F64 _F64 _I32 _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_layer_read)(const vbyte *state, const vbyte *layer, vbyte *output, int length) {
    return openfl_desktop_stage3d_wgpu_layer_read(state, layer, output, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_layer_read, _BYTES _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_layer_read_region)(const vbyte *state, const vbyte *layer,
    int x, int y, int width, int height, vbyte *output, int length) {
    return openfl_desktop_stage3d_wgpu_layer_read_region(state, layer, x, y, width, height, output, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_layer_read_region, _BYTES _BYTES _I32 _I32 _I32 _I32 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_stage3d_wgpu_layer_composite)(vbyte *pass, vbyte *layer,
    int x, int y, int width, int height) {
    return openfl_desktop_stage3d_wgpu_layer_composite((FlightWgpuRenderPassHandle *)pass, layer, x, y, width, height);
}
DEFINE_PRIM(_BOOL, openfl_desktop_stage3d_wgpu_layer_composite, _BYTES _BYTES _I32 _I32 _I32 _I32);
