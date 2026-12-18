#ifndef OPENFL_AUDIO_CODECS_H
#define OPENFL_AUDIO_CODECS_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_audio_decode(const unsigned char *bytes, int offset, int length);
bool openfl_audio_read_pcm16(void *resource, unsigned char *pcm, int length);

#ifdef __cplusplus
}
#endif

#endif
