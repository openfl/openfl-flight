#include "openfl_vorbis.h"

#include <limits.h>
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>
#endif

#define OV_EXCLUDE_STATIC_CALLBACKS
#include "vorbis/vorbisfile.h"

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) openfl_vorbis_##name
#include <hl.h>
#endif

typedef struct OpenflVorbis {
#ifdef OPENFL_HASHLINK
    void (*finalize)(void *);
#endif
    OggVorbis_File decoder;
    FILE *file;
    unsigned char *bytes;
    int length;
    int offset;
    int bitstream;
    int max_channels;
    bool opened;
} OpenflVorbis;

/* The files opened and not yet closed, as Lime's binding counts them for its tests */
static int live_files = 0;

static void count_live(int change)
{
#ifdef _MSC_VER
    InterlockedExchangeAdd((volatile LONG *)&live_files, change);
#else
    __atomic_add_fetch(&live_files, change, __ATOMIC_SEQ_CST);
#endif
}

int openfl_vorbis_live_count(void)
{
#ifdef _MSC_VER
    return (int)InterlockedCompareExchange((volatile LONG *)&live_files, 0, 0);
#else
    return __atomic_load_n(&live_files, __ATOMIC_SEQ_CST);
#endif
}

void openfl_vorbis_close(void *handle)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    if (!reader) return;
    if (reader->opened)
    {
        ov_clear(&reader->decoder);
        count_live(-1);
    }
    if (reader->file) fclose(reader->file);
    free(reader->bytes);
#ifdef OPENFL_HASHLINK
    reader->opened = false;
    reader->file = NULL;
    reader->bytes = NULL;
#else
    free(reader);
#endif
}

static OpenflVorbis *create_reader(void)
{
#ifdef OPENFL_HASHLINK
    OpenflVorbis *reader = (OpenflVorbis *)hl_gc_alloc_finalizer(sizeof(OpenflVorbis));
    if (!reader) return NULL;
    memset(reader, 0, sizeof(*reader));
    reader->finalize = openfl_vorbis_close;
#else
    OpenflVorbis *reader = (OpenflVorbis *)calloc(1, sizeof(OpenflVorbis));
    if (!reader) return NULL;
#endif
    return reader;
}

static size_t read_bytes(void *output, size_t size, size_t count, void *source)
{
    OpenflVorbis *reader = (OpenflVorbis *)source;
    if (size == 0) return 0;
    const size_t available = (size_t)(reader->length - reader->offset) / size;
    if (count > available) count = available;
    memcpy(output, reader->bytes + reader->offset, count * size);
    reader->offset += (int)(count * size);
    return count;
}

static int seek_bytes(void *source, ogg_int64_t offset, int origin)
{
    OpenflVorbis *reader = (OpenflVorbis *)source;
    const int base = origin == SEEK_CUR ? reader->offset : origin == SEEK_END ? reader->length : 0;
    if (offset < -base || offset > reader->length - base) return -1;
    reader->offset = base + (int)offset;
    return 0;
}

static long tell_bytes(void *source)
{
    return ((OpenflVorbis *)source)->offset;
}

static bool open_stream(OpenflVorbis *reader, void *source, ov_callbacks callbacks)
{
    reader->opened = ov_open_callbacks(source, &reader->decoder, NULL, 0, callbacks) == 0;
    if (!reader->opened) return false;
    count_live(1);
    const long streams = ov_streams(&reader->decoder);
    for (int link = 0; link < streams; ++link)
    {
        const vorbis_info *info = ov_info(&reader->decoder, link);
        if (info && info->channels > reader->max_channels) reader->max_channels = info->channels;
    }
    return reader->max_channels > 0;
}

void *openfl_vorbis_open_bytes(const unsigned char *bytes, int length)
{
    if (!bytes || length <= 0) return NULL;
    OpenflVorbis *reader = create_reader();
    if (!reader) return NULL;
    reader->bytes = (unsigned char *)malloc((size_t)length);
    if (reader->bytes)
    {
        memcpy(reader->bytes, bytes, (size_t)length);
        reader->length = length;
        const ov_callbacks callbacks = {read_bytes, seek_bytes, NULL, tell_bytes};
        if (open_stream(reader, reader, callbacks)) return reader;
    }
    openfl_vorbis_close(reader);
    return NULL;
}

static size_t read_file(void *output, size_t size, size_t count, void *source)
{
    return fread(output, size, count, (FILE *)source);
}

static int seek_file(void *source, ogg_int64_t offset, int origin)
{
#ifdef _WIN32
    return _fseeki64((FILE *)source, offset, origin);
#else
    if (offset < LONG_MIN || offset > LONG_MAX) return -1;
    return fseek((FILE *)source, (long)offset, origin);
#endif
}

static long tell_file(void *source)
{
    return ftell((FILE *)source);
}

static FILE *open_file(const unsigned char *path)
{
#ifdef _WIN32
    const int length = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)path, -1, NULL, 0);
    if (length <= 0) return NULL;
    wchar_t *wide = (wchar_t *)malloc((size_t)length * sizeof(wchar_t));
    if (!wide) return NULL;
    FILE *file = NULL;
    if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)path, -1, wide, length))
        file = _wfopen(wide, L"rb");
    free(wide);
    return file;
#else
    return fopen((const char *)path, "rb");
#endif
}

void *openfl_vorbis_open_file(const unsigned char *path)
{
    if (!path) return NULL;
    OpenflVorbis *reader = create_reader();
    if (!reader) return NULL;
    reader->file = open_file(path);
    if (reader->file)
    {
        const ov_callbacks callbacks = {read_file, seek_file, NULL, tell_file};
        if (open_stream(reader, reader->file, callbacks)) return reader;
    }
    openfl_vorbis_close(reader);
    return NULL;
}

int openfl_vorbis_query(void *handle, int operation, int stream)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    switch (operation)
    {
        case 0: return (int)ov_bitrate(&reader->decoder, stream);
        case 1: return (int)ov_bitrate_instant(&reader->decoder);
        case 2: return (int)ov_seekable(&reader->decoder);
        case 3: return (int)ov_serialnumber(&reader->decoder, stream);
        case 4: return (int)ov_streams(&reader->decoder);
        default: return OV_EINVAL;
    }
}

static void write_integer(unsigned char *output, uint64_t value, int bytes)
{
    for (int i = 0; i < bytes; ++i)
    {
        output[i] = (unsigned char)value;
        value >>= 8;
    }
}

void openfl_vorbis_position(void *handle, int operation, int stream, unsigned char *result)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    ogg_int64_t position;
    switch (operation)
    {
        case 0: position = ov_pcm_tell(&reader->decoder); break;
        case 1: position = ov_pcm_total(&reader->decoder, stream); break;
        case 2: position = ov_raw_tell(&reader->decoder); break;
        case 3: position = ov_raw_total(&reader->decoder, stream); break;
        default: position = OV_EINVAL; break;
    }
    write_integer(result, (uint64_t)position, 8);
}

double openfl_vorbis_time(void *handle, bool total, int stream)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    return total ? ov_time_total(&reader->decoder, stream) : ov_time_tell(&reader->decoder);
}

int openfl_vorbis_seek(void *handle, int operation, int low, int high)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    const ogg_int64_t position = (ogg_int64_t)high * INT64_C(4294967296) + (uint32_t)low;
    switch (operation)
    {
        case 0: return ov_pcm_seek(&reader->decoder, position);
        case 1: return ov_pcm_seek_lap(&reader->decoder, position);
        case 2: return ov_pcm_seek_page(&reader->decoder, position);
        case 3: return ov_pcm_seek_page_lap(&reader->decoder, position);
        case 4: return ov_raw_seek(&reader->decoder, position);
        case 5: return ov_raw_seek_lap(&reader->decoder, position);
        default: return OV_EINVAL;
    }
}

int openfl_vorbis_seek_time(void *handle, int operation, double seconds)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    switch (operation)
    {
        case 0: return ov_time_seek(&reader->decoder, seconds);
        case 1: return ov_time_seek_lap(&reader->decoder, seconds);
        case 2: return ov_time_seek_page(&reader->decoder, seconds);
        case 3: return ov_time_seek_page_lap(&reader->decoder, seconds);
        default: return OV_EINVAL;
    }
}

int openfl_vorbis_crosslap(void *handle, void *other)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    OpenflVorbis *destination = (OpenflVorbis *)other;
    return ov_crosslap(&reader->decoder, &destination->decoder);
}

bool openfl_vorbis_info(void *handle, int stream, unsigned char *result)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    const vorbis_info *info = ov_info(&reader->decoder, stream);
    if (!info) return false;
    const long values[] = {info->bitrate_lower, info->bitrate_nominal, info->bitrate_upper, info->channels, info->rate, info->version};
    for (int i = 0; i < 6; ++i) write_integer(result + i * 4, (uint32_t)values[i], 4);
    return true;
}

int openfl_vorbis_comment(void *handle, int stream, int index, unsigned char *result, int length)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    const vorbis_comment *info = ov_comment(&reader->decoder, stream);
    if (!info) return -1;
    if (index == -2) return info->comments;
    const char *text;
    size_t size;
    if (index == -1)
    {
        text = info->vendor;
        if (!text) return -1;
        size = strlen(text);
    }
    else
    {
        if (index < 0 || index >= info->comments || !info->user_comments[index] || info->comment_lengths[index] < 0) return -1;
        text = info->user_comments[index];
        size = (size_t)info->comment_lengths[index];
    }
    if (size > INT_MAX) return -1;
    if (result && length >= 0 && (size_t)length >= size) memcpy(result, text, size);
    return (int)size;
}

int openfl_vorbis_read(void *handle, unsigned char *output, int offset, int length, bool big_endian, int word, bool is_signed)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    return (int)ov_read(&reader->decoder, (char *)output + offset, length, big_endian, word, is_signed, &reader->bitstream);
}

int openfl_vorbis_read_float(void *handle, unsigned char *output, int length, int samples)
{
    /* As Lime 8.4's ReadFloat: up to samples frames as interleaved floats, as many as fit in length, sized by
       the channels of the link being read, which ov_read_float may change to; room for less than a frame reads 0. */
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    const vorbis_info *info = ov_info(&reader->decoder, -1);
    if (!info || info->channels <= 0) return OV_EINVAL;
    const int capacity = length / (int)(sizeof(float) * (size_t)info->channels);
    if (samples > capacity) samples = capacity;
    if (samples <= 0) return 0;
    float **channels_data = NULL;
    long frames = ov_read_float(&reader->decoder, &channels_data, samples, &reader->bitstream);
    if (frames <= 0) return (int)frames;
    info = ov_info(&reader->decoder, -1);
    const int channels = info ? info->channels : 0;
    if (channels <= 0) return OV_EINVAL;
    const long fit = length / (long)(sizeof(float) * (size_t)channels);
    if (frames > fit) frames = fit;
    for (long frame = 0; frame < frames; ++frame)
        for (int channel = 0; channel < channels; ++channel)
        {
            uint32_t sample;
            memcpy(&sample, &channels_data[channel][frame], sizeof(sample));
            write_integer(output + ((size_t)frame * (size_t)channels + (size_t)channel) * sizeof(sample), sample, sizeof(sample));
        }
    return (int)frames;
}

int openfl_vorbis_bitstream(void *handle)
{
    return ((OpenflVorbis *)handle)->bitstream;
}

int openfl_vorbis_render_stereo(void *handle, unsigned char *output, int frames, double start, double step)
{
    if (!handle || !output || frames <= 0 || frames > 8192 || !isfinite(start) || start < 0 || !isfinite(step) || step <= 0)
        return 0;
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    OggVorbis_File *decoder = &reader->decoder;
    if (ov_time_seek(decoder, start) != 0) return 0;

    int written = 0;
    while (written < frames)
    {
        float **data = NULL;
        const int count = (int)ov_read_float(decoder, &data, 4096, &reader->bitstream);
        if (count == OV_HOLE) continue;
        if (count <= 0) break;
        const vorbis_info *info = ov_info(decoder, reader->bitstream);
        if (!info || info->rate <= 0 || info->channels < 1 || info->channels > 2) break;
        const double end = ov_time_tell(decoder);
        const double first = end - (double)count / info->rate;
        while (written < frames)
        {
            const double position = (start + written * step - first) * info->rate;
            if (position >= count) break;
            const int index = position > 0 ? (int)position : 0;
            const int next = index + 1 < count ? index + 1 : index;
            const float ratio = position > 0 ? (float)(position - index) : 0;
            for (int channel = 0; channel < 2; ++channel)
            {
                const float *samples = data[info->channels == 1 ? 0 : channel];
                const float sample = samples[index] + (samples[next] - samples[index]) * ratio;
                memcpy(output + (written * 2 + channel) * sizeof(float), &sample, sizeof(float));
            }
            ++written;
        }
    }
    return written;
}

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_I32, live_count, _NO_ARG);
DEFINE_PRIM(_BYTES, open_bytes, _BYTES _I32);
DEFINE_PRIM(_BYTES, open_file, _BYTES);
DEFINE_PRIM(_VOID, close, _BYTES);
DEFINE_PRIM(_I32, query, _BYTES _I32 _I32);
DEFINE_PRIM(_VOID, position, _BYTES _I32 _I32 _BYTES);
DEFINE_PRIM(_F64, time, _BYTES _BOOL _I32);
DEFINE_PRIM(_I32, seek, _BYTES _I32 _I32 _I32);
DEFINE_PRIM(_I32, seek_time, _BYTES _I32 _F64);
DEFINE_PRIM(_I32, crosslap, _BYTES _BYTES);
DEFINE_PRIM(_BOOL, info, _BYTES _I32 _BYTES);
DEFINE_PRIM(_I32, comment, _BYTES _I32 _I32 _BYTES _I32);
DEFINE_PRIM(_I32, read, _BYTES _BYTES _I32 _I32 _BOOL _I32 _BOOL);
DEFINE_PRIM(_I32, read_float, _BYTES _BYTES _I32 _I32);
DEFINE_PRIM(_I32, bitstream, _BYTES);
DEFINE_PRIM(_I32, render_stereo, _BYTES _BYTES _I32 _F64 _F64);
#endif
