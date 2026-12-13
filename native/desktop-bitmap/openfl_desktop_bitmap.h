#ifndef OPENFL_DESKTOP_BITMAP_H
#define OPENFL_DESKTOP_BITMAP_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

void openfl_desktop_bitmap_texture_smoothing(const void *texture, bool smoothing);
uint32_t openfl_desktop_bitmap_version(const void *bitmap);
bool openfl_desktop_bitmap_copy_region(const void *source, const void *dest,
    int32_t source_x, int32_t source_y, int32_t dest_x, int32_t dest_y, int32_t width, int32_t height);
int32_t openfl_desktop_bitmap_operation(const void *source, const void *dest, const void *map,
    const uint8_t *data, int32_t length, uint8_t *output, int32_t output_length);
void *openfl_desktop_bitmap_encode(const void *bitmap, bool jpeg, float quality);
int32_t openfl_desktop_bitmap_encoded_length(const void *bytes);
bool openfl_desktop_bitmap_read_encoded(const void *bytes, uint8_t *output, int32_t length);
void openfl_desktop_bitmap_free_encoded(void *bytes);

#ifdef __cplusplus
}
#endif
#endif
