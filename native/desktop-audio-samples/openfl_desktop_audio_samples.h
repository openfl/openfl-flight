#ifndef OPENFL_DESKTOP_AUDIO_SAMPLES_H
#define OPENFL_DESKTOP_AUDIO_SAMPLES_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct FlightSdlServiceHost FlightSdlServiceHost;

int32_t openfl_desktop_audio_samples_open(FlightSdlServiceHost *host, int32_t device);
bool openfl_desktop_audio_samples_queue(FlightSdlServiceHost *host, int32_t stream, const uint8_t *samples, int32_t frames);
void openfl_desktop_audio_samples_finish(FlightSdlServiceHost *host, int32_t stream);
void openfl_desktop_audio_samples_close(FlightSdlServiceHost *host, int32_t stream);
int32_t openfl_desktop_audio_samples_pending(FlightSdlServiceHost *host, int32_t stream);
double openfl_desktop_audio_samples_position(FlightSdlServiceHost *host, int32_t stream);
void openfl_desktop_audio_samples_transform(FlightSdlServiceHost *host, int32_t stream, float gain, float pan);
void openfl_desktop_audio_samples_set_direct_filter(FlightSdlServiceHost *host, int32_t stream, float gain,
                                                  float gain_lf, float gain_hf);
int32_t openfl_desktop_audio_aux_open(FlightSdlServiceHost *host, int32_t device);
void openfl_desktop_audio_aux_close(FlightSdlServiceHost *host, int32_t slot);
void openfl_desktop_audio_aux_configure_echo(FlightSdlServiceHost *host, int32_t slot, bool enabled, float gain,
                                            float delay, float lr_delay, float damping, float feedback, float spread);
void openfl_desktop_audio_samples_set_sends(FlightSdlServiceHost *host, int32_t stream, int32_t first,
                                           int32_t second, float gain);
void openfl_desktop_audio_samples_set_auxiliary_gain(FlightSdlServiceHost *host, int32_t stream, float gain);
void openfl_desktop_audio_samples_set_auxiliary_send(FlightSdlServiceHost *host, int32_t stream, int32_t index,
                                                    int32_t slot, float gain, float gain_lf, float gain_hf);

#ifdef __cplusplus
}
#endif

#endif
