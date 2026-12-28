#ifndef OPENFL_DESKTOP_AUDIO_H
#define OPENFL_DESKTOP_AUDIO_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct FlightSdlServiceHost FlightSdlServiceHost;

int32_t openfl_desktop_audio_open(FlightSdlServiceHost *host, float sample_rate);
void openfl_desktop_audio_close(FlightSdlServiceHost *host, int32_t device);
int32_t openfl_desktop_audio_status(FlightSdlServiceHost *host, int32_t device);
bool openfl_desktop_audio_set_suspended(FlightSdlServiceHost *host, int32_t device, bool suspended);
void *openfl_desktop_audio_play(FlightSdlServiceHost *host, int32_t device, const void *source,
                               float position, float gain, float pan, int32_t loops);

#ifdef __cplusplus
}
#endif

#endif
