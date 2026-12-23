/*
 * OpenAL capture for lime.media.AudioInput and ALC's capture calls, as Lime 8.4.0-rc.1 (MIT) binds them in
 * project/src/media/openal/OpenALBindings.cpp (lime_alc_capture_*, lime_alc_get_string_list,
 * lime_alc_is_extension_present), written in C over OpenAL Soft at the commit Lime pins, vendored and linked
 * statically as stock links it (native/thirdparty/openal). OpenAL Soft opens its PulseAudio, ALSA and OSS backends
 * at run time, as in stock. Only capture is used; playback stays on Flight's mixer. Recorded in agents/flight-gaps.md.
 */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include "flighthost_audio_capture.h"

#include <stddef.h>
#include <string.h>

#include <AL/alc.h>

#ifndef ALC_ALL_DEVICES_SPECIFIER
#define ALC_ALL_DEVICES_SPECIFIER 0x1013
#endif

int flighthost_audio_capture_is_supported(void)
{
    return 1;
}

// Without a device, the device specifiers name every device, each ending in a null character, and an empty name
// ends the list, as Lime's CountALCStrings reads them
int flighthost_audio_capture_get_string(void *device, int param, unsigned char *data, int length)
{
    const char *result = alcGetString((ALCdevice *)device, param);
    if (!result) return -1;

    size_t total;
    if (!device && (param == ALC_DEVICE_SPECIFIER || param == ALC_CAPTURE_DEVICE_SPECIFIER || param == ALC_ALL_DEVICES_SPECIFIER))
    {
        const char *name = result;
        while (*name) name += strlen(name) + 1;
        total = (size_t)(name - result) + 1;
    }
    else
    {
        total = strlen(result);
    }

    if (total > 0x7FFFFFFF) return -1;
    if (data && length > 0) memcpy(data, result, total < (size_t)length ? total : (size_t)length);
    return (int)total;
}

void *flighthost_audio_capture_open(const unsigned char *name, int frequency, int format, int bufferSize)
{
    if (frequency < 0) return NULL;
    return alcCaptureOpenDevice((const char *)name, (ALCuint)frequency, format, bufferSize);
}

int flighthost_audio_capture_close(void *device)
{
    if (!device) return 0;
    return alcCaptureCloseDevice((ALCdevice *)device) != 0;
}

void flighthost_audio_capture_start(void *device)
{
    if (device) alcCaptureStart((ALCdevice *)device);
}

void flighthost_audio_capture_stop(void *device)
{
    if (device) alcCaptureStop((ALCdevice *)device);
}

void flighthost_audio_capture_samples(void *device, unsigned char *data, int samples)
{
    if (device) alcCaptureSamples((ALCdevice *)device, data, samples);
}

int flighthost_audio_capture_get_integer(void *device, int param)
{
    ALCint value = 0;
    alcGetIntegerv((ALCdevice *)device, param, 1, &value);
    return value;
}

int flighthost_audio_capture_get_error(void *device)
{
    return alcGetError((ALCdevice *)device);
}

int flighthost_audio_capture_is_extension_present(void *device, const unsigned char *name)
{
    if (!name) return 0;
    return alcIsExtensionPresent((ALCdevice *)device, (const char *)name) != 0;
}

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_audio_capture_##name
#include <hl.h>

// Opening a device, closing it and listing them can wait on the sound server, during which the collector may run
HL_PRIM bool HL_NAME(is_supported_hl)(void)
{
    hl_blocking(true);
    int result = flighthost_audio_capture_is_supported();
    hl_blocking(false);
    return result != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, is_supported_hl, _NO_ARG, is_supported);
HL_PRIM int HL_NAME(get_string_hl)(vbyte *device, int param, vbyte *data, int length)
{
    hl_blocking(true);
    int result = flighthost_audio_capture_get_string(device, param, data, length);
    hl_blocking(false);
    return result;
}
DEFINE_PRIM_WITH_NAME(_I32, get_string_hl, _BYTES _I32 _BYTES _I32, get_string);
HL_PRIM vbyte *HL_NAME(open_hl)(vbyte *name, int frequency, int format, int bufferSize)
{
    hl_blocking(true);
    void *result = flighthost_audio_capture_open(name, frequency, format, bufferSize);
    hl_blocking(false);
    return (vbyte *)result;
}
DEFINE_PRIM_WITH_NAME(_BYTES, open_hl, _BYTES _I32 _I32 _I32, open);
HL_PRIM bool HL_NAME(close_hl)(vbyte *device)
{
    hl_blocking(true);
    int result = flighthost_audio_capture_close(device);
    hl_blocking(false);
    return result != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, close_hl, _BYTES, close);
HL_PRIM void HL_NAME(start_hl)(vbyte *device) { flighthost_audio_capture_start(device); }
DEFINE_PRIM_WITH_NAME(_VOID, start_hl, _BYTES, start);
HL_PRIM void HL_NAME(stop_hl)(vbyte *device) { flighthost_audio_capture_stop(device); }
DEFINE_PRIM_WITH_NAME(_VOID, stop_hl, _BYTES, stop);
HL_PRIM void HL_NAME(samples_hl)(vbyte *device, vbyte *data, int samples) { flighthost_audio_capture_samples(device, data, samples); }
DEFINE_PRIM_WITH_NAME(_VOID, samples_hl, _BYTES _BYTES _I32, samples);
HL_PRIM int HL_NAME(get_integer_hl)(vbyte *device, int param) { return flighthost_audio_capture_get_integer(device, param); }
DEFINE_PRIM_WITH_NAME(_I32, get_integer_hl, _BYTES _I32, get_integer);
HL_PRIM int HL_NAME(get_error_hl)(vbyte *device) { return flighthost_audio_capture_get_error(device); }
DEFINE_PRIM_WITH_NAME(_I32, get_error_hl, _BYTES, get_error);
HL_PRIM bool HL_NAME(is_extension_present_hl)(vbyte *device, vbyte *name)
{
    return flighthost_audio_capture_is_extension_present(device, name) != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, is_extension_present_hl, _BYTES _BYTES, is_extension_present);
#endif
