#ifndef OPENFL_DESKTOP_BITMAP_H
#define OPENFL_DESKTOP_BITMAP_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

void openfl_desktop_bitmap_texture_smoothing(const void *texture, bool smoothing);
uint32_t openfl_desktop_bitmap_version(const void *bitmap);
bool openfl_desktop_bitmap_mark_premultiplied(const void *bitmap);
int32_t openfl_desktop_bitmap_operation(const void *source, const void *dest, const void *map,
    const uint8_t *data, int32_t length, uint8_t *output, int32_t output_length);
void *openfl_desktop_bitmap_encode(const void *bitmap, bool jpeg, float quality);
int32_t openfl_desktop_bitmap_encoded_length(const void *bytes);
bool openfl_desktop_bitmap_read_encoded(const void *bytes, uint8_t *output, int32_t length);
void openfl_desktop_bitmap_free_encoded(void *bytes);
bool openfl_desktop_bitmap_to_cairo(const void *bitmap, uint8_t *target, int32_t stride, int32_t width, int32_t height);
int32_t openfl_desktop_bitmap_from_cairo(const void *bitmap, const uint8_t *source, int32_t stride, int32_t width, int32_t height);

#ifdef __cplusplus
}
#endif
#endif
