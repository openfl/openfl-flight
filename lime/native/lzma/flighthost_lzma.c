/*
 * LZMA compression with a preset, for lime.utils.Bytes on native targets, through the LZMA SDK at the commit Lime
 * 8.4 pins (host/native/thirdparty/lzma, public domain). Carried from Lime 8.4's project/src/utils/compress/LZMA.cpp
 * (MIT): the same properties, dictionary size and .lzma header, so the streams are Lime's byte for byte. Recorded
 * in agents/flight-gaps.md.
 */
#include "flighthost_lzma.h"

#include <stdlib.h>
#include <string.h>

#include "LzmaEnc.h"

static SRes lzma_progress(void *p, UInt64 in_size, UInt64 out_size)
{
    (void)p;
    (void)in_size;
    (void)out_size;
    return SZ_OK;
}

static void *lzma_alloc(void *p, size_t size)
{
    (void)p;
    return malloc(size);
}

static void lzma_free(void *p, void *address)
{
    (void)p;
    if (address) free(address);
}

int flighthost_lzma_bound(int length)
{
    if (length < 0 || length > 0x60000000) return -1;
    return length + length / 5 + (1 << 16) + LZMA_PROPS_SIZE + 8;
}

int flighthost_lzma_compress(const unsigned char *input, int length, int level, unsigned char *dest, int capacity)
{
    if (length < 0 || !dest) return -1;
    const int header = LZMA_PROPS_SIZE + 8;
    if (capacity < flighthost_lzma_bound(length)) return -1;

    CLzmaEncProps props;
    memset(&props, 0, sizeof(props));
    LzmaEncProps_Init(&props);
    if (level < 0) {
        /* No level is preset 5 with a 1 MB dictionary, as before levels could be chosen */
        props.dictSize = 1 << 20;
    } else {
        props.level = level > 9 ? 9 : level;
        /* The preset's dictionary, up to 64 MB, but no larger than the data, which is all the encoder can use and
         * all a decoder will allocate */
        UInt32 preset_dict_size = LzmaEncProps_GetDictSize(&props);
        UInt32 dict_size = 1 << 12;
        while (dict_size < preset_dict_size && dict_size < (UInt32)length) dict_size <<= 1;
        props.dictSize = dict_size < preset_dict_size ? dict_size : preset_dict_size;
    }
    props.writeEndMark = 0;
    props.numThreads = 1;

    static const unsigned char empty = 0;
    SizeT output_size = (SizeT)length + (SizeT)length / 5 + (1 << 16);
    Byte props_data[100];
    SizeT props_size = sizeof(props_data);
    ICompressProgress progress = {lzma_progress};
    ISzAlloc alloc_small = {lzma_alloc, lzma_free};
    ISzAlloc alloc_big = {lzma_alloc, lzma_free};

    /* As Lime, which keeps what the encoder wrote whatever it returns */
    LzmaEncode(dest + header, &output_size, length > 0 && input ? input : &empty, (SizeT)length, &props, props_data,
        &props_size, props.writeEndMark, &progress, &alloc_small, &alloc_big);
    if (props_size != LZMA_PROPS_SIZE) return -1;

    memcpy(dest, props_data, LZMA_PROPS_SIZE);
    unsigned long long uncompressed = (unsigned long long)length;
    for (int i = 0; i < 8; i++) dest[LZMA_PROPS_SIZE + i] = (unsigned char)(uncompressed >> (8 * i));
    return (int)(output_size + header);
}

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_lzma_##name
#include <hl.h>

HL_PRIM int HL_NAME(bound_hl)(int length) { return flighthost_lzma_bound(length); }
DEFINE_PRIM_WITH_NAME(_I32, bound_hl, _I32, bound);
HL_PRIM int HL_NAME(compress_hl)(vbyte *input, int length, int level, vbyte *dest, int capacity)
{
    /* The collector runs meanwhile, as Lime's own binding lets it; the caller keeps both buffers alive */
    hl_blocking(true);
    int result = flighthost_lzma_compress(input, length, level, dest, capacity);
    hl_blocking(false);
    return result;
}
DEFINE_PRIM_WITH_NAME(_I32, compress_hl, _BYTES _I32 _I32 _BYTES _I32, compress);
#endif
