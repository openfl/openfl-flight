#include "openfl_audio_codecs.h"

#include "flight_ffi.h"

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) openfl_audio_##name
#include <hl.h>
#endif

static void receive_audio(void *context, void *resource, char *error)
{
    *(void **)context = resource;
    if (error)
        flight_free_string(error);
}

void *openfl_audio_decode(const unsigned char *bytes, int offset, int length)
{
    if (!bytes || offset < 0 || length <= 0)
        return NULL;

    FlightAudioCodecsHost *host = flight_create_audio_codecs_host(NULL);
    if (!host)
        return NULL;

    void *resource = NULL;
    void *decoder = flight_get_audio_codecs_host_decode_capabilities(host);
    void *input = flight_create_uint8_array_ref((void *)(bytes + offset), (size_t)length);
    /* The native codec callback completes before the Flight FFI call returns. */
    if (decoder && input)
        flight_load_audio_resource_from_bytes(decoder, input, NULL, NULL, NULL, receive_audio, &resource);
    if (input)
        flight_free_uint8_array_ref(input);
    flight_dispose_audio_codecs_host(host);
    return resource;
}

bool openfl_audio_read_pcm16(void *resource, unsigned char *pcm, int length, bool floor)
{
    if (!resource || !pcm || length <= 0 || (size_t)length != flight_get_audio_resource_byte_size(resource) / 2)
        return false;

    const size_t channels = flight_get_audio_resource_channel_count(resource);
    if (channels == 0 || (size_t)length / 2 % channels != 0)
        return false;
    const size_t frames = (size_t)length / 2 / channels;
    float samples[256];
    const size_t capacity = sizeof(samples) / sizeof(samples[0]);
    for (size_t channel = 0; channel < channels; ++channel)
    {
        void *data = flight_get_audio_resource_channel_data(resource, (int32_t)channel);
        if (!data)
            return false;
        for (size_t start = 0; start < frames;)
        {
            const size_t count = frames - start < capacity ? frames - start : capacity;
            if (flight_read_float32_array_ref(data, start, samples, count) != count)
            {
                flight_free_float32_array_ref(data);
                return false;
            }
            for (size_t i = 0; i < count; ++i)
            {
                const float sample = samples[i] * 32768.0f;
                int value = 0;
                if (sample <= -32768.0f) value = -32768;
                else if (sample >= 32767.0f) value = 32767;
                else if (sample == sample && floor) value = (int)sample - (sample < (float)(int)sample ? 1 : 0);
                else if (sample == sample) value = (int)(sample + (sample < 0.0f ? -0.5f : 0.5f));
                const uint16_t packed = (uint16_t)value;
                const size_t offset = ((start + i) * channels + channel) * 2;
                pcm[offset] = (unsigned char)packed;
                pcm[offset + 1] = (unsigned char)(packed >> 8);
            }
            start += count;
        }
        flight_free_float32_array_ref(data);
    }
    return true;
}

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_BYTES, decode, _BYTES _I32 _I32);
DEFINE_PRIM(_BOOL, read_pcm16, _BYTES _BYTES _I32 _BOOL);
#endif
