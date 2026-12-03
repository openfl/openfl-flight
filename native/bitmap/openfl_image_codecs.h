#ifndef OPENFL_IMAGE_CODECS_H
#define OPENFL_IMAGE_CODECS_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_image_decode(const unsigned char *bytes, int length, const unsigned char *mime);
int openfl_image_width(void *image);
int openfl_image_height(void *image);
bool openfl_image_read(void *image, unsigned char *out, int length);
void openfl_image_free(void *image);

#ifdef __cplusplus
}
#endif
#endif
