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

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_BYTES, decode, _BYTES _I32 _I32);
#endif
