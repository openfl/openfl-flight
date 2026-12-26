#include "openfl_desktop_audio_samples.h"

int32_t HL_NAME(openfl_desktop_audio_samples_open)(vbyte *host, int32_t device) {
    return openfl_desktop_audio_samples_open((FlightSdlServiceHost *)host, device);
}
DEFINE_PRIM(_I32, openfl_desktop_audio_samples_open, _BYTES _I32);

bool HL_NAME(openfl_desktop_audio_samples_queue)(vbyte *host, int32_t stream, vbyte *samples, int32_t frames) {
    return openfl_desktop_audio_samples_queue((FlightSdlServiceHost *)host, stream, samples, frames);
}
DEFINE_PRIM(_BOOL, openfl_desktop_audio_samples_queue, _BYTES _I32 _BYTES _I32);

void HL_NAME(openfl_desktop_audio_samples_finish)(vbyte *host, int32_t stream) {
    openfl_desktop_audio_samples_finish((FlightSdlServiceHost *)host, stream);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_samples_finish, _BYTES _I32);

void HL_NAME(openfl_desktop_audio_samples_close)(vbyte *host, int32_t stream) {
    openfl_desktop_audio_samples_close((FlightSdlServiceHost *)host, stream);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_samples_close, _BYTES _I32);

int32_t HL_NAME(openfl_desktop_audio_samples_pending)(vbyte *host, int32_t stream) {
    return openfl_desktop_audio_samples_pending((FlightSdlServiceHost *)host, stream);
}
DEFINE_PRIM(_I32, openfl_desktop_audio_samples_pending, _BYTES _I32);

double HL_NAME(openfl_desktop_audio_samples_position)(vbyte *host, int32_t stream) {
    return openfl_desktop_audio_samples_position((FlightSdlServiceHost *)host, stream);
}
DEFINE_PRIM(_F64, openfl_desktop_audio_samples_position, _BYTES _I32);

void HL_NAME(openfl_desktop_audio_samples_transform)(vbyte *host, int32_t stream, float gain, float pan) {
    openfl_desktop_audio_samples_transform((FlightSdlServiceHost *)host, stream, gain, pan);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_samples_transform, _BYTES _I32 _F32 _F32);

void HL_NAME(openfl_desktop_audio_samples_set_direct_filter)(vbyte *host, int32_t stream, float gain, float gain_lf,
                                                            float gain_hf) {
    openfl_desktop_audio_samples_set_direct_filter((FlightSdlServiceHost *)host, stream, gain, gain_lf, gain_hf);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_samples_set_direct_filter, _BYTES _I32 _F32 _F32 _F32);

int32_t HL_NAME(openfl_desktop_audio_aux_open)(vbyte *host, int32_t device) {
    return openfl_desktop_audio_aux_open((FlightSdlServiceHost *)host, device);
}
DEFINE_PRIM(_I32, openfl_desktop_audio_aux_open, _BYTES _I32);

void HL_NAME(openfl_desktop_audio_aux_close)(vbyte *host, int32_t slot) {
    openfl_desktop_audio_aux_close((FlightSdlServiceHost *)host, slot);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_aux_close, _BYTES _I32);

void HL_NAME(openfl_desktop_audio_aux_configure_echo)(vbyte *host, int32_t slot, bool enabled, float gain,
                                                     float delay, float lr_delay, float damping, float feedback,
                                                     float spread) {
    openfl_desktop_audio_aux_configure_echo((FlightSdlServiceHost *)host, slot, enabled, gain,
                                         delay, lr_delay, damping, feedback, spread);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_aux_configure_echo, _BYTES _I32 _BOOL _F32 _F32 _F32 _F32 _F32 _F32);

void HL_NAME(openfl_desktop_audio_samples_set_sends)(vbyte *host, int32_t stream, int32_t first,
                                                    int32_t second, float gain) {
    openfl_desktop_audio_samples_set_sends((FlightSdlServiceHost *)host, stream, first, second, gain);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_samples_set_sends, _BYTES _I32 _I32 _I32 _F32);

void HL_NAME(openfl_desktop_audio_samples_set_auxiliary_gain)(vbyte *host, int32_t stream, float gain) {
    openfl_desktop_audio_samples_set_auxiliary_gain((FlightSdlServiceHost *)host, stream, gain);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_samples_set_auxiliary_gain, _BYTES _I32 _F32);

void HL_NAME(openfl_desktop_audio_samples_set_auxiliary_send)(vbyte *host, int32_t stream, int32_t index,
                                                            int32_t slot, float gain, float gain_lf, float gain_hf) {
    openfl_desktop_audio_samples_set_auxiliary_send((FlightSdlServiceHost *)host, stream, index, slot, gain, gain_lf, gain_hf);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_samples_set_auxiliary_send, _BYTES _I32 _I32 _I32 _F32 _F32 _F32);
