/*
 * PNG and JPEG encoding and decoding with the vendored libpng and libjpeg-turbo (native/thirdparty, at the commits
 * Lime 8.4 pins), as Lime 8.4 does them: carried from Lime's project/src/graphics/format/PNG.cpp and JPEG.cpp (MIT),
 * with their settings, so lime-flight decodes and encodes as Lime does, byte for byte. GIF decoding (the first frame)
 * is Lime 8.4's own decoder, project/src/graphics/format/GIF.cpp (MIT), carried to C with the same rules.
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

/* GIF, as Lime 8.4's GIF.cpp decodes it: the first frame, with what it does not cover transparent */

typedef struct {
    const unsigned char *data;
    int length;
    int position;
} GifReader;

static int gif_has(GifReader *r, int count) { return r->position + count <= r->length; }
/* Gives 0 past the end, which the checks below treat as the end */
static int gif_byte(GifReader *r) { return r->position < r->length ? r->data[r->position++] : 0; }
static int gif_short(GifReader *r) { int low = gif_byte(r); return low | (gif_byte(r) << 8); }
static void gif_skip(GifReader *r, int count) { r->position += count; }

/* Skips data sub-blocks, each a length then its bytes, up to an empty one */
static void gif_skip_blocks(GifReader *r)
{
    while (gif_has(r, 1)) {
        int size = gif_byte(r);
        if (size == 0) break;
        gif_skip(r, size);
    }
}

#define GIF_MAX_CODES 4096

/* The LZW codes of the image's data sub-blocks, decoded to colour indices */
static int gif_decode_lzw(GifReader *r, int minimum_code_size, unsigned char *indices, int count)
{
    if (minimum_code_size < 1 || minimum_code_size > 11) return 0;
    unsigned short prefix[GIF_MAX_CODES];
    unsigned char suffix[GIF_MAX_CODES];
    unsigned char stack[GIF_MAX_CODES + 1];
    const int clear_code = 1 << minimum_code_size;
    const int end_code = clear_code + 1;
    int code_size = minimum_code_size + 1;
    int next_code = end_code + 1;
    int previous = -1;
    int first = 0;
    for (int i = 0; i < clear_code && i < GIF_MAX_CODES; i++) {
        prefix[i] = 0;
        suffix[i] = (unsigned char)i;
    }
    int written = 0;
    unsigned int bits = 0;
    int bit_count = 0;
    int block_left = 0;
    int ended = 0;
    while (written < count && !ended) {
        /* The next code, least significant bit first, across sub-blocks */
        while (bit_count < code_size) {
            if (block_left == 0) {
                if (!gif_has(r, 1)) { ended = 1; break; }
                block_left = gif_byte(r);
                if (block_left == 0) { ended = 1; break; }
            }
            if (!gif_has(r, 1)) { ended = 1; break; }
            bits |= (unsigned int)gif_byte(r) << bit_count;
            bit_count += 8;
            block_left--;
        }
        if (ended) break;
        int code = bits & ((1 << code_size) - 1);
        bits >>= code_size;
        bit_count -= code_size;
        if (code == clear_code) {
            code_size = minimum_code_size + 1;
            next_code = end_code + 1;
            previous = -1;
            continue;
        }
        if (code == end_code) break;
        if (previous == -1) {
            if (code >= clear_code) return 0;
            indices[written++] = suffix[code];
            first = code;
            previous = code;
            continue;
        }
        if (code > next_code) return 0;
        int current = code;
        int depth = 0;
        if (code == next_code) {
            /* The code being made: the previous string and its own first byte */
            stack[depth++] = (unsigned char)first;
            code = previous;
        }
        while (code >= clear_code) {
            if (depth >= GIF_MAX_CODES) return 0;
            stack[depth++] = suffix[code];
            code = prefix[code];
        }
        first = suffix[code];
        stack[depth++] = (unsigned char)first;
        while (depth > 0 && written < count) indices[written++] = stack[--depth];
        if (next_code < GIF_MAX_CODES) {
            prefix[next_code] = (unsigned short)previous;
            suffix[next_code] = (unsigned char)first;
            next_code++;
            if (next_code == (1 << code_size) && code_size < 12) code_size++;
        }
        previous = current;
    }
    /* A frame whose data ends early keeps what was decoded, as browsers draw it */
    return written > 0;
}

static FlighthostImageCodecResult *decode_gif(const unsigned char *bytes, int length, int decode_data, unsigned char *target, size_t capacity)
{
    GifReader reader = {bytes, length, 0};
    GifReader *r = &reader;
    if (!gif_has(r, 13) || memcmp(bytes, "GIF8", 4) != 0 || (bytes[4] != '7' && bytes[4] != '9') || bytes[5] != 'a')
        return NULL;
    FlighthostImageCodecResult *result = make_result();
    if (!result) return NULL;
    gif_skip(r, 6);
    int width = gif_short(r);
    int height = gif_short(r);
    int flags = gif_byte(r);
    gif_skip(r, 2);
    const unsigned char *global_palette = NULL;
    int global_colors = 0;
    if (flags & 0x80) {
        global_colors = 2 << (flags & 0x07);
        global_palette = bytes + r->position;
        gif_skip(r, global_colors * 3);
    }
    int transparent_index = -1;
    int decoded = 0;
    int failed = 0;
    while (gif_has(r, 1) && !decoded && !failed) {
        int block = gif_byte(r);
        if (block == 0x21) {
            int label = gif_byte(r);
            if (label == 0xF9 && gif_has(r, 6)) {
                /* Graphic control: whether a colour index is transparent */
                int size = gif_byte(r);
                int packed = gif_byte(r);
                gif_skip(r, 2);
                int index = gif_byte(r);
                if (packed & 0x01) transparent_index = index;
                gif_skip(r, size - 4);
            }
            gif_skip_blocks(r);
        } else if (block == 0x2C) {
            if (!gif_has(r, 9)) { failed = 1; break; }
            int left = gif_short(r);
            int top = gif_short(r);
            int frame_width = gif_short(r);
            int frame_height = gif_short(r);
            int frame_flags = gif_byte(r);
            const unsigned char *palette = global_palette;
            int colors = global_colors;
            if (frame_flags & 0x80) {
                colors = 2 << (frame_flags & 0x07);
                palette = bytes + r->position;
                gif_skip(r, colors * 3);
            }
            /* A screen with no size is the first frame's */
            if (width == 0 || height == 0) {
                width = left + frame_width;
                height = top + frame_height;
            }
            /* A palette that runs past the end of the data leaves the position past it */
            if (r->position > r->length || !palette || frame_width == 0 || frame_height == 0 || width <= 0 || height <= 0) {
                failed = 1;
                break;
            }
            result->transparent = transparent_index >= 0 || left > 0 || top > 0 || left + frame_width < width
                || top + frame_height < height;
            result->width = width;
            result->height = height;
            if (!decode_data) {
                decoded = 1;
                break;
            }
            int minimum_code_size = gif_byte(r);
            long long frame_size = (long long)frame_width * frame_height;
            size_t stride = (size_t)width * 4;
            /* Too large for its size to be held, so nothing is decoded, as Lime (#2564) */
            if (frame_size > 0x7FFFFFFF || (size_t)height > ((size_t)0x7fffffff) / stride) { failed = 1; break; }
            unsigned char *pixels = target;
            if (pixels) {
                if (capacity < (size_t)height * stride) { failed = 1; break; }
            } else {
                result->data = (unsigned char *)malloc((size_t)height * stride);
                if (!result->data) { failed = 1; break; }
                result->length = result->capacity = (size_t)height * stride;
                pixels = result->data;
            }
            unsigned char *indices = (unsigned char *)malloc((size_t)frame_size);
            if (!indices) { failed = 1; break; }
            memset(indices, transparent_index >= 0 ? transparent_index : 0, (size_t)frame_size);
            if (!gif_decode_lzw(r, minimum_code_size, indices, (int)frame_size)) {
                free(indices);
                failed = 1;
                break;
            }
            /* What the frame doesn't cover is transparent, as Flash shows it */
            memset(pixels, 0, (size_t)height * stride);
            int interlaced = (frame_flags & 0x40) != 0;
            int row = 0;
            int pass = 0;
            static const int pass_start[] = {0, 4, 2, 1};
            static const int pass_step[] = {8, 8, 4, 2};
            for (int i = 0; i < frame_height; i++) {
                /* Interlaced rows come every 8th from 0, every 8th from 4, every 4th from 2, then every 2nd from 1 */
                int y = i;
                if (interlaced) {
                    while (pass < 4 && row >= frame_height) {
                        pass++;
                        if (pass < 4) row = pass_start[pass];
                    }
                    y = row;
                    row += pass_step[pass < 4 ? pass : 3];
                }
                int target_y = top + y;
                if (target_y < 0 || target_y >= height) continue;
                const unsigned char *source = indices + (size_t)i * frame_width;
                unsigned char *out = pixels + (size_t)target_y * stride;
                for (int x = 0; x < frame_width; x++) {
                    int target_x = left + x;
                    if (target_x >= width) break;
                    int index = source[x];
                    if (index == transparent_index || index >= colors) continue;
                    unsigned char *pixel = out + target_x * 4;
                    pixel[0] = palette[index * 3];
                    pixel[1] = palette[index * 3 + 1];
                    pixel[2] = palette[index * 3 + 2];
                    pixel[3] = 0xFF;
                }
            }
            free(indices);
            decoded = 1;
        } else if (block == 0x3B) {
            break;
        }
        /* Other bytes between blocks, as a 0 some encoders leave after the palette, are skipped, as browsers and
         * other decoders skip them */
    }
    if (!decoded || failed) {
        flighthost_image_codec_free(result);
        return NULL;
    }
    return result;
}

FlighthostImageCodecResult *flighthost_image_codec_decode(const unsigned char *bytes, int length, int jpeg, int decode_data)
{
    if (!bytes || length <= 0) return NULL;
    if (jpeg == 2) return decode_gif(bytes, length, decode_data, NULL, 0);
    return jpeg ? decode_jpeg(bytes, length, decode_data, NULL, 0) : decode_png(bytes, length, decode_data, NULL, 0);
}

int flighthost_image_codec_decode_into(const unsigned char *bytes, int length, int jpeg, unsigned char *target, int capacity)
{
    if (!bytes || length <= 0 || !target || capacity <= 0) return 0;
    FlighthostImageCodecResult *result = jpeg == 2 ? decode_gif(bytes, length, 1, target, (size_t)capacity)
        : jpeg ? decode_jpeg(bytes, length, 1, target, (size_t)capacity)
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
