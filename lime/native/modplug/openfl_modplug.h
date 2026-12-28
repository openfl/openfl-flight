#ifndef OPENFL_MODPLUG_H
#define OPENFL_MODPLUG_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/* A tracker module loaded as SDL_sound 2's ModPlug decoder loads it for Lime 8.4.0: 16-bit stereo at 44,100 Hz */
void *openfl_modplug_load(const unsigned char *bytes, int length);
/* The next samples rendered, up to `length` bytes; 0 at the end */
int openfl_modplug_read(void *module, unsigned char *buffer, int length);
void openfl_modplug_unload(void *module);

#ifdef __cplusplus
}
#endif

#endif
