#include "openfl_vorbis.h"

#include <limits.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

#define OV_EXCLUDE_STATIC_CALLBACKS
#include "vorbis/vorbisfile.h"

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) openfl_vorbis_##name
#include <hl.h>
#endif

#define VORBIS_FUNCTIONS(X) \
    X(int, open_callbacks, (void *, OggVorbis_File *, const char *, long, ov_callbacks)) \
    X(int, clear, (OggVorbis_File *)) \
    X(long, bitrate, (OggVorbis_File *, int)) \
    X(long, bitrate_instant, (OggVorbis_File *)) \
    X(long, seekable, (OggVorbis_File *)) \
    X(long, serialnumber, (OggVorbis_File *, int)) \
    X(long, streams, (OggVorbis_File *)) \
    X(ogg_int64_t, pcm_tell, (OggVorbis_File *)) \
    X(ogg_int64_t, pcm_total, (OggVorbis_File *, int)) \
    X(ogg_int64_t, raw_tell, (OggVorbis_File *)) \
    X(ogg_int64_t, raw_total, (OggVorbis_File *, int)) \
    X(double, time_tell, (OggVorbis_File *)) \
    X(double, time_total, (OggVorbis_File *, int)) \
    X(int, pcm_seek, (OggVorbis_File *, ogg_int64_t)) \
    X(int, pcm_seek_lap, (OggVorbis_File *, ogg_int64_t)) \
    X(int, pcm_seek_page, (OggVorbis_File *, ogg_int64_t)) \
    X(int, pcm_seek_page_lap, (OggVorbis_File *, ogg_int64_t)) \
    X(int, raw_seek, (OggVorbis_File *, ogg_int64_t)) \
    X(int, raw_seek_lap, (OggVorbis_File *, ogg_int64_t)) \
    X(int, time_seek, (OggVorbis_File *, double)) \
    X(int, time_seek_lap, (OggVorbis_File *, double)) \
    X(int, time_seek_page, (OggVorbis_File *, double)) \
    X(int, time_seek_page_lap, (OggVorbis_File *, double)) \
    X(int, crosslap, (OggVorbis_File *, OggVorbis_File *)) \
    X(vorbis_info *, info, (OggVorbis_File *, int)) \
    X(vorbis_comment *, comment, (OggVorbis_File *, int)) \
    X(long, read, (OggVorbis_File *, char *, int, int, int, int, int *)) \
    X(long, read_float, (OggVorbis_File *, float ***, int, int *))

typedef struct OpenflVorbis {
#ifdef OPENFL_HASHLINK
    void (*finalize)(void *);
#endif
    void *library;
    OggVorbis_File decoder;
    FILE *file;
    unsigned char *bytes;
    int length;
    int offset;
    int bitstream;
    int max_channels;
    bool opened;
#define DECLARE_FUNCTION(type, name, arguments) type (*name) arguments;
    VORBIS_FUNCTIONS(DECLARE_FUNCTION)
#undef DECLARE_FUNCTION
} OpenflVorbis;

void openfl_vorbis_close(void *handle)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    if (!reader) return;
    if (reader->opened) reader->clear(&reader->decoder);
    if (reader->file) fclose(reader->file);
    free(reader->bytes);
    if (reader->library)
    {
#ifdef _WIN32
        FreeLibrary((HMODULE)reader->library);
#else
        dlclose(reader->library);
#endif
    }
#ifdef OPENFL_HASHLINK
    reader->opened = false;
    reader->file = NULL;
    reader->bytes = NULL;
    reader->library = NULL;
#else
    free(reader);
#endif
}

static void *open_library(void)
{
#ifdef _WIN32
    HMODULE library = LoadLibraryA("libvorbisfile-3.dll");
    return library ? library : LoadLibraryA("vorbisfile.dll");
#elif defined(__APPLE__)
    return dlopen("libvorbisfile.3.dylib", RTLD_LOCAL | RTLD_NOW);
#else
    return dlopen("libvorbisfile.so.3", RTLD_LOCAL | RTLD_NOW);
#endif
}

static void *load_symbol(void *library, const char *symbol)
{
#ifdef _WIN32
    return (void *)GetProcAddress((HMODULE)library, symbol);
#else
    return dlsym(library, symbol);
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
    reader->library = open_library();
    if (!reader->library)
    {
        openfl_vorbis_close(reader);
        return NULL;
    }
#define LOAD_FUNCTION(type, name, arguments) \
    do { \
        reader->name = (type (*) arguments)load_symbol(reader->library, "ov_" #name); \
        if (!reader->name) { openfl_vorbis_close(reader); return NULL; } \
    } while (0);
    VORBIS_FUNCTIONS(LOAD_FUNCTION)
#undef LOAD_FUNCTION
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
    reader->opened = reader->open_callbacks(source, &reader->decoder, NULL, 0, callbacks) == 0;
    if (!reader->opened) return false;
    const long streams = reader->streams(&reader->decoder);
    for (int link = 0; link < streams; ++link)
    {
        const vorbis_info *info = reader->info(&reader->decoder, link);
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
        case 0: return (int)reader->bitrate(&reader->decoder, stream);
        case 1: return (int)reader->bitrate_instant(&reader->decoder);
        case 2: return (int)reader->seekable(&reader->decoder);
        case 3: return (int)reader->serialnumber(&reader->decoder, stream);
        case 4: return (int)reader->streams(&reader->decoder);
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
        case 0: position = reader->pcm_tell(&reader->decoder); break;
        case 1: position = reader->pcm_total(&reader->decoder, stream); break;
        case 2: position = reader->raw_tell(&reader->decoder); break;
        case 3: position = reader->raw_total(&reader->decoder, stream); break;
        default: position = OV_EINVAL; break;
    }
    write_integer(result, (uint64_t)position, 8);
}

double openfl_vorbis_time(void *handle, bool total, int stream)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    return total ? reader->time_total(&reader->decoder, stream) : reader->time_tell(&reader->decoder);
}

int openfl_vorbis_seek(void *handle, int operation, int low, int high)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    const ogg_int64_t position = (ogg_int64_t)high * INT64_C(4294967296) + (uint32_t)low;
    switch (operation)
    {
        case 0: return reader->pcm_seek(&reader->decoder, position);
        case 1: return reader->pcm_seek_lap(&reader->decoder, position);
        case 2: return reader->pcm_seek_page(&reader->decoder, position);
        case 3: return reader->pcm_seek_page_lap(&reader->decoder, position);
        case 4: return reader->raw_seek(&reader->decoder, position);
        case 5: return reader->raw_seek_lap(&reader->decoder, position);
        default: return OV_EINVAL;
    }
}

int openfl_vorbis_seek_time(void *handle, int operation, double seconds)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    switch (operation)
    {
        case 0: return reader->time_seek(&reader->decoder, seconds);
        case 1: return reader->time_seek_lap(&reader->decoder, seconds);
        case 2: return reader->time_seek_page(&reader->decoder, seconds);
        case 3: return reader->time_seek_page_lap(&reader->decoder, seconds);
        default: return OV_EINVAL;
    }
}

int openfl_vorbis_crosslap(void *handle, void *other)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    OpenflVorbis *destination = (OpenflVorbis *)other;
    return reader->crosslap(&reader->decoder, &destination->decoder);
}

bool openfl_vorbis_info(void *handle, int stream, unsigned char *result)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    const vorbis_info *info = reader->info(&reader->decoder, stream);
    if (!info) return false;
    const long values[] = {info->bitrate_lower, info->bitrate_nominal, info->bitrate_upper, info->channels, info->rate, info->version};
    for (int i = 0; i < 6; ++i) write_integer(result + i * 4, (uint32_t)values[i], 4);
    return true;
}

int openfl_vorbis_comment(void *handle, int stream, int index, unsigned char *result, int length)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    const vorbis_comment *info = reader->comment(&reader->decoder, stream);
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
    return (int)reader->read(&reader->decoder, (char *)output + offset, length, big_endian, word, is_signed, &reader->bitstream);
}

int openfl_vorbis_read_float(void *handle, unsigned char *output, int length, int samples)
{
    OpenflVorbis *reader = (OpenflVorbis *)handle;
    const size_t capacity = (size_t)length / sizeof(float) / (size_t)reader->max_channels;
    if (capacity == 0) return OV_EINVAL;
    if ((size_t)samples > capacity) samples = (int)capacity;
    float **channels_data = NULL;
    const int frames = (int)reader->read_float(&reader->decoder, &channels_data, samples, &reader->bitstream);
    if (frames <= 0) return frames;
    const vorbis_info *info = reader->info(&reader->decoder, reader->bitstream);
    if (!info || info->channels <= 0) return OV_EBADLINK;
    if ((size_t)frames > (size_t)length / sizeof(float) / (size_t)info->channels) return OV_EINVAL;
    for (int channel = 0; channel < info->channels; ++channel)
        for (int frame = 0; frame < frames; ++frame)
        {
            uint32_t sample;
            memcpy(&sample, &channels_data[channel][frame], sizeof(sample));
            write_integer(output + ((size_t)channel * frames + frame) * sizeof(sample), sample, sizeof(sample));
        }
    return frames;
}

int openfl_vorbis_bitstream(void *handle)
{
    return ((OpenflVorbis *)handle)->bitstream;
}

#ifdef OPENFL_HASHLINK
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
#endif
