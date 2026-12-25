#include "openfl_compression.h"

HL_PRIM vbyte *HL_NAME(openfl_compression_decode_raw_deflate)(const vbyte *input, int length) {
    /* The collector runs meanwhile, as Lime's own binding lets it; the caller keeps the input alive */
    hl_blocking(true);
    vbyte *member = (vbyte *)openfl_compression_decode_raw_deflate(input, length);
    hl_blocking(false);
    return member;
}
DEFINE_PRIM(_BYTES, openfl_compression_decode_raw_deflate, _BYTES _I32);

HL_PRIM vbyte *HL_NAME(openfl_compression_decode_zlib_member)(const vbyte *input, int length) {
    /* The collector runs meanwhile, as Lime's own binding lets it; the caller keeps the input alive */
    hl_blocking(true);
    vbyte *member = (vbyte *)openfl_compression_decode_zlib_member(input, length);
    hl_blocking(false);
    return member;
}
DEFINE_PRIM(_BYTES, openfl_compression_decode_zlib_member, _BYTES _I32);

HL_PRIM vbyte *HL_NAME(openfl_compression_decode_lime_zlib)(const vbyte *input, int length) {
    /* The collector runs meanwhile, as Lime's own binding lets it; the caller keeps the input alive */
    hl_blocking(true);
    vbyte *member = (vbyte *)openfl_compression_decode_lime_zlib(input, length);
    hl_blocking(false);
    return member;
}
DEFINE_PRIM(_BYTES, openfl_compression_decode_lime_zlib, _BYTES _I32);

HL_PRIM int HL_NAME(openfl_compression_member_length)(const vbyte *member) {
    return openfl_compression_member_length(member);
}
DEFINE_PRIM(_I32, openfl_compression_member_length, _BYTES);

HL_PRIM bool HL_NAME(openfl_compression_copy_member)(const vbyte *member, vbyte *output, int length) {
    return openfl_compression_copy_member(member, output, length);
}
DEFINE_PRIM(_BOOL, openfl_compression_copy_member, _BYTES _BYTES _I32);

HL_PRIM void HL_NAME(openfl_compression_free_member)(vbyte *member) {
    openfl_compression_free_member(member);
}
DEFINE_PRIM(_VOID, openfl_compression_free_member, _BYTES);
