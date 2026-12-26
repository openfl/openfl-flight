#ifndef OPENFL_AUDIO_CODECS_H
#define OPENFL_AUDIO_CODECS_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

void *openfl_audio_decode(const unsigned char *bytes, int offset, int length);
/* Narrows the decoded samples to 16 bits: rounded, as libvorbis gives them, or with floor, the arithmetic shift dr_flac uses */
bool openfl_audio_read_pcm16(void *resource, unsigned char *pcm, int length, bool floor);

#ifdef __cplusplus
}
#endif

#endif
