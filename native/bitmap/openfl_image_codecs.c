#include "openfl_image_codecs.h"

#include <limits.h>
#include "flight_ffi.h"

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) openfl_image_##name
#include <hl.h>
#endif

static void receive_image(void *context, void *image, char *error)
{
    *(void **)context = image;
    if (error)
        flight_free_string(error);
}

void *openfl_image_decode(const unsigned char *bytes, int length, const unsigned char *mime)
{
    if (!bytes || length <= 0)
        return NULL;

    FlightImageCodecsHost *host = flight_create_image_codecs_host(NULL);
    if (!host)
        return NULL;

    void *result = NULL;
    void *decoder = flight_get_image_codecs_host_decode_capabilities(host);
    /* The owned native codec host completes on this thread before returning. */
    if (decoder)
        flight_decode_image(decoder, (void *)bytes, (size_t)length, (const char *)mime, receive_image, &result);
    flight_destroy_image_codecs_host(host);
    return result;
}

int openfl_image_width(void *image)
{
    size_t width = flight_get_decoded_image_width(image);
    return width > INT_MAX ? 0 : (int)width;
}

int openfl_image_height(void *image)
{
    size_t height = flight_get_decoded_image_height(image);
    return height > INT_MAX ? 0 : (int)height;
}

bool openfl_image_read(void *image, unsigned char *out, int length)
{
    if (!image || !out || length <= 0)
        return false;
    size_t actual = 0;
    return flight_get_decoded_image_data(image, out, (size_t)length, &actual) && actual == (size_t)length;
}

void openfl_image_free(void *image)
{
    if (image)
        flight_free_decoded_image(image);
}

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_ABSTRACT(openfl_decoded_image), decode, _BYTES _I32 _BYTES);
DEFINE_PRIM(_I32, width, _ABSTRACT(openfl_decoded_image));
DEFINE_PRIM(_I32, height, _ABSTRACT(openfl_decoded_image));
DEFINE_PRIM(_BOOL, read, _ABSTRACT(openfl_decoded_image) _BYTES _I32);
DEFINE_PRIM(_VOID, free, _ABSTRACT(openfl_decoded_image));
#endif
