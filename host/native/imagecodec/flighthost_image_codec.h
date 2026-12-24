#ifndef FLIGHTHOST_IMAGE_CODEC_H
#define FLIGHTHOST_IMAGE_CODEC_H

#ifdef __cplusplus
extern "C" {
#endif

/* A decoded image (32-bit RGBA, unpremultiplied, rows packed) or encoded bytes, freed with flighthost_image_codec_free */
typedef struct FlighthostImageCodecResult FlighthostImageCodecResult;

/* `jpeg` is the format: 0 PNG, 1 JPEG, 2 GIF (decoding only) */
FlighthostImageCodecResult *flighthost_image_codec_decode(const unsigned char *bytes, int length, int jpeg, int decode_data);
/* Decodes into `target`, which holds width * height * 4 bytes as a header-only decode gives them; 1 on success */
int flighthost_image_codec_decode_into(const unsigned char *bytes, int length, int jpeg, unsigned char *target, int capacity);
FlighthostImageCodecResult *flighthost_image_codec_encode(const unsigned char *rgba, int width, int height, int stride, int jpeg, int quality);
/* 0 width, 1 height, 2 transparent, 3 the length of the pixels or the encoded bytes */
int flighthost_image_codec_info(FlighthostImageCodecResult *result, int index);
int flighthost_image_codec_copy(FlighthostImageCodecResult *result, unsigned char *target, int capacity);
void flighthost_image_codec_free(FlighthostImageCodecResult *result);

#ifdef __cplusplus
}
#endif
#endif
