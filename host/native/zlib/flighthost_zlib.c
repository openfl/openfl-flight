/*
 * Deflate with a compression level, for lime.utils.Bytes on native targets, through the zlib-ng that Lime 8.4 builds
 * (host/native/thirdparty/zlib-ng, as zlib). HashLink's own haxe.zip.Compress needs its fmt library, which Lime does
 * not ship, so this gives the same zlib streams without it. Recorded in agents/flight-gaps.md.
 */
#include "flighthost_zlib.h"

#include <string.h>
#include <zlib.h>

int flighthost_zlib_bound(int length)
{
    if (length < 0) return -1;
    /* deflateBound for zlib framing, which a raw stream stays under */
    return (int)compressBound((uLong)length) + 16;
}

int flighthost_zlib_deflate(const unsigned char *input, int length, int level, int raw, unsigned char *dest, int capacity)
{
    if (length < 0 || capacity < 0 || !dest) return -1;
    if (level < -1) level = 0;
    if (level > 9) level = 9;

    z_stream stream;
    memset(&stream, 0, sizeof(stream));
    /* As deflateInit does, and haxe.zip.Compress with it, with a raw stream's window bits negated */
    if (deflateInit2(&stream, level, Z_DEFLATED, raw ? -MAX_WBITS : MAX_WBITS, 8, Z_DEFAULT_STRATEGY) != Z_OK) return -1;

    static const unsigned char empty = 0;
    stream.next_in = (Bytef *)(length > 0 && input ? input : &empty);
    stream.avail_in = (uInt)(length > 0 && input ? length : 0);
    stream.next_out = dest;
    stream.avail_out = (uInt)capacity;

    int result = deflate(&stream, Z_FINISH);
    int written = (int)stream.total_out;
    deflateEnd(&stream);
    return result == Z_STREAM_END ? written : -1;
}

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_zlib_##name
#include <hl.h>

HL_PRIM int HL_NAME(bound_hl)(int length) { return flighthost_zlib_bound(length); }
DEFINE_PRIM_WITH_NAME(_I32, bound_hl, _I32, bound);
HL_PRIM int HL_NAME(deflate_hl)(vbyte *input, int length, int level, bool raw, vbyte *dest, int capacity)
{
    /* The collector runs meanwhile, as Lime's own binding lets it; the caller keeps both buffers alive */
    hl_blocking(true);
    int result = flighthost_zlib_deflate(input, length, level, raw, dest, capacity);
    hl_blocking(false);
    return result;
}
DEFINE_PRIM_WITH_NAME(_I32, deflate_hl, _BYTES _I32 _I32 _BOOL _BYTES _I32, deflate);
#endif
