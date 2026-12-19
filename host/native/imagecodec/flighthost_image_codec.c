/*
 * PNG and JPEG encoding and decoding with the vendored libpng and libjpeg-turbo (native/thirdparty, at the commits
 * Lime 8.4 pins), as Lime 8.4 does them: carried from Lime's project/src/graphics/format/PNG.cpp and JPEG.cpp (MIT),
 * with their settings, so lime-flight decodes and encodes as Lime does, byte for byte.
 */
#include "flighthost_image_codec.h"

#include <setjmp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <png.h>
#include <jpeglib.h>

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_image_codec_##name
#include <hl.h>
#endif

#define PNG_SIG_SIZE 8

struct FlighthostImageCodecResult {
    int width;
    int height;
    int transparent;
    unsigned char *data;
    size_t length;
    size_t capacity;
};

static FlighthostImageCodecResult *make_result(void)
{
    return (FlighthostImageCodecResult *)calloc(1, sizeof(FlighthostImageCodecResult));
}

void flighthost_image_codec_free(FlighthostImageCodecResult *result)
{
    if (!result) return;
    free(result->data);
    free(result);
}

static int append(FlighthostImageCodecResult *result, const unsigned char *bytes, size_t length)
{
    if (length == 0) return 1;
    if (result->length + length > result->capacity) {
        size_t capacity = result->capacity ? result->capacity : 4096;
        while (capacity < result->length + length) capacity *= 2;
        unsigned char *data = (unsigned char *)realloc(result->data, capacity);
        if (!data) return 0;
        result->data = data;
        result->capacity = capacity;
    }
    memcpy(result->data + result->length, bytes, length);
    result->length += length;
    return 1;
}

/* PNG */

typedef struct {
    const unsigned char *data;
    size_t length;
    size_t position;
} PngReadBuffer;

static void png_read_from_buffer(png_structp png, png_bytep out, png_size_t count)
{
    PngReadBuffer *buffer = (PngReadBuffer *)png_get_io_ptr(png);
    if (buffer->position > buffer->length || count > buffer->length - buffer->position) {
        png_error(png, "Read Error");
        return;
    }
    if (count == 0) return;
    memcpy(out, buffer->data + buffer->position, count);
    buffer->position += count;
}

static void png_error_jump(png_structp png, png_const_charp message)
{
    (void)message;
    png_longjmp(png, 1);
}

static void png_warning_ignored(png_structp png, png_const_charp message)
{
    (void)png;
    (void)message;
}

static void png_write_to_result(png_structp png, png_bytep data, png_size_t length)
{
    FlighthostImageCodecResult *result = (FlighthostImageCodecResult *)png_get_io_ptr(png);
    if (!append(result, data, length)) png_error(png, "Out of memory");
}

static void png_flush_nothing(png_structp png) { (void)png; }

static FlighthostImageCodecResult *decode_png(const unsigned char *bytes, int length, int decode_data, unsigned char *target, size_t capacity)
{
    if (length < PNG_SIG_SIZE || png_sig_cmp(bytes, 0, PNG_SIG_SIZE)) return NULL;
    png_structp png = png_create_read_struct(PNG_LIBPNG_VER_STRING, NULL, png_error_jump, png_warning_ignored);
    if (!png) return NULL;
    png_infop info = png_create_info_struct(png);
    if (!info) {
        png_destroy_read_struct(&png, NULL, NULL);
        return NULL;
    }
    FlighthostImageCodecResult *volatile result = make_result();
    if (!result || setjmp(png_jmpbuf(png))) {
        png_destroy_read_struct(&png, &info, NULL);
        flighthost_image_codec_free(result);
        return NULL;
    }
    PngReadBuffer buffer = {bytes, (size_t)length, 0};
    png_set_read_fn(png, &buffer, png_read_from_buffer);
    png_read_info(png, info);
    png_uint_32 width, height;
    int bit_depth, color_type, interlace_type;
    png_get_IHDR(png, info, &width, &height, &bit_depth, &color_type, &interlace_type, NULL, NULL);
    // Only the colour types with alpha, or any with a tRNS chunk, can be transparent
    result->transparent = (color_type & PNG_COLOR_MASK_ALPHA) != 0 || png_get_valid(png, info, PNG_INFO_tRNS) != 0;
    result->width = (int)width;
    result->height = (int)height;
    if (decode_data) {
        png_set_expand(png);
        png_set_filler(png, 0xff, PNG_FILLER_AFTER);
        png_set_palette_to_rgb(png);
        png_set_gray_to_rgb(png);
        if (bit_depth < 8) png_set_packing(png);
        else if (bit_depth == 16) png_set_scale_16(png);
        size_t stride = (size_t)width * 4;
        if (width == 0 || height == 0 || stride / 4 != width || (size_t)height > ((size_t)0x7fffffff) / stride)
            png_error(png, "image too large");
        // Into the caller's buffer where one is given, as Lime decodes into the image's own buffer
        unsigned char *pixels = target;
        if (pixels) {
            if (capacity < (size_t)height * stride) png_error(png, "buffer too small");
        } else {
            result->data = (unsigned char *)calloc((size_t)height, stride);
            if (!result->data) png_error(png, "image too large");
            result->length = result->capacity = (size_t)height * stride;
            pixels = result->data;
        }
        int passes = png_set_interlace_handling(png);
        for (int pass = 0; pass < passes; pass++) {
            for (png_uint_32 row = 0; row < height; row++) {
                png_bytep address = (png_bytep)(pixels + row * stride);
                png_read_rows(png, &address, NULL, 1);
            }
        }
        png_read_end(png, NULL);
    }
    png_destroy_read_struct(&png, &info, NULL);
    return result;
}

static FlighthostImageCodecResult *encode_png(const unsigned char *rgba, int width, int height, int stride)
{
    png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, NULL, png_error_jump, png_warning_ignored);
    if (!png) return NULL;
    png_infop info = png_create_info_struct(png);
    if (!info) {
        png_destroy_write_struct(&png, NULL);
        return NULL;
    }
    FlighthostImageCodecResult *volatile result = make_result();
    unsigned char *volatile row = (unsigned char *)malloc((size_t)(width > 0 ? width : 1) * 4);
    if (!result || !row || setjmp(png_jmpbuf(png))) {
        png_destroy_write_struct(&png, &info);
        flighthost_image_codec_free(result);
        free(row);
        return NULL;
    }
    png_set_write_fn(png, result, png_write_to_result, png_flush_nothing);
    png_set_IHDR(png, info, (png_uint_32)width, (png_uint_32)height, 8, PNG_COLOR_TYPE_RGB_ALPHA, PNG_INTERLACE_NONE,
        PNG_COMPRESSION_TYPE_BASE, PNG_FILTER_TYPE_BASE);
    png_write_info(png, info);
    for (int y = 0; y < height; y++) {
        memcpy(row, rgba + (size_t)stride * y, (size_t)width * 4);
        png_bytep pointer = row;
        png_write_rows(png, &pointer, 1);
    }
    png_write_end(png, NULL);
    png_destroy_write_struct(&png, &info);
    free(row);
    result->width = width;
    result->height = height;
    return result;
}

/* JPEG */

typedef struct {
    struct jpeg_error_mgr base;
    jmp_buf on_error;
} JpegError;

static void jpeg_on_error(j_common_ptr info)
{
    longjmp(((JpegError *)info->err)->on_error, 1);
}

static void jpeg_on_output(j_common_ptr info) { (void)info; }

/* The whole file is one buffer; past its end, and on a skip beyond it, only an end of image marker is left, so a
   truncated file decodes as far as it goes, as Lime's source manager does. */
typedef struct {
    struct jpeg_source_mgr pub;
    const JOCTET *data;
    size_t length;
    int used;
    unsigned char eoi[2];
} JpegSource;

static void jpeg_source_init(j_decompress_ptr info) { ((JpegSource *)info->src)->used = 0; }

static boolean jpeg_source_fill(j_decompress_ptr info)
{
    JpegSource *source = (JpegSource *)info->src;
    if (source->used) {
        source->pub.next_input_byte = source->eoi;
        source->pub.bytes_in_buffer = 2;
    } else {
        source->pub.next_input_byte = source->data;
        source->pub.bytes_in_buffer = source->length;
        source->used = 1;
    }
    return TRUE;
}

static void jpeg_source_skip(j_decompress_ptr info, long count)
{
    JpegSource *source = (JpegSource *)info->src;
    if (count <= 0) return;
    if ((size_t)count >= source->pub.bytes_in_buffer) {
        source->used = 1;
        source->pub.next_input_byte = source->eoi;
        source->pub.bytes_in_buffer = 2;
    } else {
        source->pub.next_input_byte += count;
        source->pub.bytes_in_buffer -= (size_t)count;
    }
}

static boolean jpeg_source_resync(j_decompress_ptr info, int desired)
{
    (void)desired;
    ((JpegSource *)info->src)->used = 0;
    return TRUE;
}

static void jpeg_source_term(j_decompress_ptr info) { (void)info; }

static FlighthostImageCodecResult *decode_jpeg(const unsigned char *bytes, int length, int decode_data, unsigned char *target, size_t capacity)
{
    struct jpeg_decompress_struct info;
    JpegError error;
    info.err = jpeg_std_error(&error.base);
    error.base.error_exit = jpeg_on_error;
    error.base.output_message = jpeg_on_output;
    FlighthostImageCodecResult *volatile result = make_result();
    unsigned char *volatile scanline = NULL;
    JpegSource source;
    memset(&source, 0, sizeof(source));
    source.pub.init_source = jpeg_source_init;
    source.pub.fill_input_buffer = jpeg_source_fill;
    source.pub.skip_input_data = jpeg_source_skip;
    source.pub.resync_to_restart = jpeg_source_resync;
    source.pub.term_source = jpeg_source_term;
    source.data = bytes;
    source.length = (size_t)length;
    source.eoi[0] = 0xff;
    source.eoi[1] = JPEG_EOI;
    if (!result) return NULL;
    jpeg_create_decompress(&info);
    if (setjmp(error.on_error)) {
        jpeg_destroy_decompress(&info);
        flighthost_image_codec_free(result);
        free(scanline);
        return NULL;
    }
    jpeg_save_markers(&info, JPEG_APP0 + 14, 0xFF);
    info.src = &source.pub;
    if (jpeg_read_header(&info, TRUE) != JPEG_HEADER_OK) {
        jpeg_destroy_decompress(&info);
        flighthost_image_codec_free(result);
        return NULL;
    }
    switch (info.jpeg_color_space) {
        case JCS_CMYK:
        case JCS_YCCK:
            info.out_color_space = JCS_CMYK;
            break;
        default:
            info.out_color_space = JCS_EXT_RGBA;
            break;
    }
    result->transparent = 0;
    if (decode_data) {
        jpeg_start_decompress(&info);
        size_t stride = (size_t)info.output_width * 4;
        if (info.output_width == 0 || info.output_height == 0 || (size_t)info.output_height > ((size_t)0x7fffffff) / stride)
            longjmp(error.on_error, 1);
        // Into the caller's buffer where one is given, as Lime decodes into the image's own buffer
        unsigned char *pixels = target;
        if (pixels) {
            if (capacity < (size_t)info.output_height * stride) longjmp(error.on_error, 1);
        } else {
            result->data = (unsigned char *)calloc(info.output_height, stride);
            if (!result->data) longjmp(error.on_error, 1);
            result->length = result->capacity = (size_t)info.output_height * stride;
            pixels = result->data;
        }
        result->width = (int)info.output_width;
        result->height = (int)info.output_height;
        unsigned char *out = pixels;
        if (info.out_color_space == JCS_CMYK) {
            int components = info.output_components;
            scanline = (unsigned char *)malloc((size_t)info.output_width * components);
            if (!scanline) longjmp(error.on_error, 1);
            int invert = 0;
            for (jpeg_saved_marker_ptr marker = info.marker_list; marker; marker = marker->next) {
                if (marker->marker == JPEG_APP0 + 14 && marker->data_length >= 12 && !strncmp((const char *)marker->data, "Adobe", 5))
                    invert = 1;
            }
            while (info.output_scanline < info.output_height) {
                JSAMPROW row = scanline;
                jpeg_read_scanlines(&info, &row, 1);
                const unsigned char *line = scanline;
                const unsigned char *end = line + (size_t)info.output_width * components;
                while (line < end) {
                    unsigned char c, m, y, k;
                    if (invert) {
                        c = 0xFF - *line++; m = 0xFF - *line++; y = 0xFF - *line++; k = 0xFF - *line++;
                    } else {
                        c = *line++; m = *line++; y = *line++; k = *line++;
                    }
                    *out++ = (unsigned char)((0xFF - c) * (0xFF - k) / 0xFF);
                    *out++ = (unsigned char)((0xFF - m) * (0xFF - k) / 0xFF);
                    *out++ = (unsigned char)((0xFF - y) * (0xFF - k) / 0xFF);
                    *out++ = 0xFF;
                }
            }
            free(scanline);
            scanline = NULL;
        } else {
            while (info.output_scanline < info.output_height) {
                JSAMPROW row = pixels + (size_t)info.output_scanline * stride;
                jpeg_read_scanlines(&info, &row, 1);
            }
        }
        jpeg_finish_decompress(&info);
    } else {
        result->width = (int)info.image_width;
        result->height = (int)info.image_height;
    }
    jpeg_destroy_decompress(&info);
    return result;
}

typedef struct {
    struct jpeg_destination_mgr pub;
    FlighthostImageCodecResult *result;
    JOCTET buffer[4096];
} JpegDestination;

static void jpeg_destination_init(j_compress_ptr info)
{
    JpegDestination *destination = (JpegDestination *)info->dest;
    destination->pub.next_output_byte = destination->buffer;
    destination->pub.free_in_buffer = sizeof(destination->buffer);
}

static boolean jpeg_destination_empty(j_compress_ptr info)
{
    JpegDestination *destination = (JpegDestination *)info->dest;
    if (!append(destination->result, destination->buffer, sizeof(destination->buffer))) return FALSE;
    destination->pub.next_output_byte = destination->buffer;
    destination->pub.free_in_buffer = sizeof(destination->buffer);
    return TRUE;
}

static void jpeg_destination_term(j_compress_ptr info)
{
    JpegDestination *destination = (JpegDestination *)info->dest;
    append(destination->result, destination->buffer, sizeof(destination->buffer) - destination->pub.free_in_buffer);
}

static FlighthostImageCodecResult *encode_jpeg(const unsigned char *rgba, int width, int height, int stride, int quality)
{
    struct jpeg_compress_struct info;
    JpegError error;
    info.err = jpeg_std_error(&error.base);
    error.base.error_exit = jpeg_on_error;
    error.base.output_message = jpeg_on_output;
    FlighthostImageCodecResult *volatile result = make_result();
    unsigned char *volatile row = (unsigned char *)malloc((size_t)(width > 0 ? width : 1) * 3);
    JpegDestination *volatile destination = (JpegDestination *)calloc(1, sizeof(JpegDestination));
    if (!result || !row || !destination) {
        flighthost_image_codec_free(result);
        free(row);
        free(destination);
        return NULL;
    }
    jpeg_create_compress(&info);
    if (setjmp(error.on_error)) {
        jpeg_destroy_compress(&info);
        flighthost_image_codec_free(result);
        free(row);
        free(destination);
        return NULL;
    }
    destination->result = result;
    destination->pub.init_destination = jpeg_destination_init;
    destination->pub.empty_output_buffer = jpeg_destination_empty;
    destination->pub.term_destination = jpeg_destination_term;
    info.dest = &destination->pub;
    info.image_width = (JDIMENSION)width;
    info.image_height = (JDIMENSION)height;
    info.input_components = 3;
    info.in_color_space = JCS_RGB;
    jpeg_set_defaults(&info);
    jpeg_set_quality(&info, quality, TRUE);
    jpeg_start_compress(&info, TRUE);
    while (info.next_scanline < info.image_height) {
        const unsigned char *source = rgba + (size_t)stride * info.next_scanline;
        unsigned char *target = row;
        for (int x = 0; x < width; x++) {
            target[0] = source[0];
            target[1] = source[1];
            target[2] = source[2];
            target += 3;
            source += 4;
        }
        JSAMPROW pointer = row;
        jpeg_write_scanlines(&info, &pointer, 1);
    }
    jpeg_finish_compress(&info);
    jpeg_destroy_compress(&info);
    free(row);
    free(destination);
    result->width = width;
    result->height = height;
    return result;
}

/* The ABI */

FlighthostImageCodecResult *flighthost_image_codec_decode(const unsigned char *bytes, int length, int jpeg, int decode_data)
{
    if (!bytes || length <= 0) return NULL;
    return jpeg ? decode_jpeg(bytes, length, decode_data, NULL, 0) : decode_png(bytes, length, decode_data, NULL, 0);
}

int flighthost_image_codec_decode_into(const unsigned char *bytes, int length, int jpeg, unsigned char *target, int capacity)
{
    if (!bytes || length <= 0 || !target || capacity <= 0) return 0;
    FlighthostImageCodecResult *result = jpeg ? decode_jpeg(bytes, length, 1, target, (size_t)capacity)
        : decode_png(bytes, length, 1, target, (size_t)capacity);
    if (!result) return 0;
    flighthost_image_codec_free(result);
    return 1;
}

FlighthostImageCodecResult *flighthost_image_codec_encode(const unsigned char *rgba, int width, int height, int stride, int jpeg, int quality)
{
    if (!rgba || width <= 0 || height <= 0 || stride < width * 4) return NULL;
    return jpeg ? encode_jpeg(rgba, width, height, stride, quality) : encode_png(rgba, width, height, stride);
}

int flighthost_image_codec_info(FlighthostImageCodecResult *result, int index)
{
    if (!result) return -1;
    switch (index) {
        case 0: return result->width;
        case 1: return result->height;
        case 2: return result->transparent;
        case 3: return result->length > 0x7fffffff ? -1 : (int)result->length;
        default: return -1;
    }
}

int flighthost_image_codec_copy(FlighthostImageCodecResult *result, unsigned char *target, int capacity)
{
    if (!result || !target || capacity < 0 || (size_t)capacity < result->length) return -1;
    if (result->length > 0) memcpy(target, result->data, result->length);
    return (int)result->length;
}

#ifdef OPENFL_HASHLINK
#define RESULT _ABSTRACT(flighthost_image_codec_result)
DEFINE_PRIM(RESULT, decode, _BYTES _I32 _I32 _I32);
DEFINE_PRIM(RESULT, encode, _BYTES _I32 _I32 _I32 _I32 _I32);
DEFINE_PRIM(_I32, decode_into, _BYTES _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_I32, info, RESULT _I32);
DEFINE_PRIM(_I32, copy, RESULT _BYTES _I32);
DEFINE_PRIM(_VOID, free, RESULT);
#endif
