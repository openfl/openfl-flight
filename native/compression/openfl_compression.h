#ifndef OPENFL_COMPRESSION_H
#define OPENFL_COMPRESSION_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_compression_decode_raw_deflate(const uint8_t *input, int32_t length);
void *openfl_compression_decode_zlib_member(const uint8_t *input, int32_t length);
void *openfl_compression_decode_lime_zlib(const uint8_t *input, int32_t length);
int32_t openfl_compression_member_length(const void *member);
bool openfl_compression_copy_member(const void *member, uint8_t *output, int32_t length);
void openfl_compression_free_member(void *member);

#ifdef __cplusplus
}
#endif

#endif
