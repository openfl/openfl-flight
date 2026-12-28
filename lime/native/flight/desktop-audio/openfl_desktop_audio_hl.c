#include "openfl_desktop_audio.h"

int32_t HL_NAME(openfl_desktop_audio_open)(vbyte *host, float sample_rate) {
    return openfl_desktop_audio_open((FlightSdlServiceHost *)host, sample_rate);
}
DEFINE_PRIM(_I32, openfl_desktop_audio_open, _BYTES _F32);

void HL_NAME(openfl_desktop_audio_close)(vbyte *host, int32_t device) {
    openfl_desktop_audio_close((FlightSdlServiceHost *)host, device);
}
DEFINE_PRIM(_VOID, openfl_desktop_audio_close, _BYTES _I32);

int32_t HL_NAME(openfl_desktop_audio_status)(vbyte *host, int32_t device) {
    return openfl_desktop_audio_status((FlightSdlServiceHost *)host, device);
}
DEFINE_PRIM(_I32, openfl_desktop_audio_status, _BYTES _I32);

bool HL_NAME(openfl_desktop_audio_set_suspended)(vbyte *host, int32_t device, bool suspended) {
    return openfl_desktop_audio_set_suspended((FlightSdlServiceHost *)host, device, suspended);
}
DEFINE_PRIM(_BOOL, openfl_desktop_audio_set_suspended, _BYTES _I32 _BOOL);

vbyte *HL_NAME(openfl_desktop_audio_play)(vbyte *host, int32_t device, vbyte *source,
                                         float position, float gain, float pan, int32_t loops) {
    return (vbyte *)openfl_desktop_audio_play((FlightSdlServiceHost *)host, device, source, position, gain, pan, loops);
}
DEFINE_PRIM(_BYTES, openfl_desktop_audio_play, _BYTES _I32 _BYTES _F32 _F32 _F32 _I32);
