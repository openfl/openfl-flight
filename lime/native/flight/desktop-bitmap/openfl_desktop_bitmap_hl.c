#include "openfl_desktop_bitmap.h"

HL_PRIM int HL_NAME(openfl_desktop_bitmap_version)(const vbyte *bitmap) {
    return (int)openfl_desktop_bitmap_version(bitmap);
}
DEFINE_PRIM(_I32, openfl_desktop_bitmap_version, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_bitmap_mark_premultiplied)(const vbyte *bitmap) {
    return openfl_desktop_bitmap_mark_premultiplied(bitmap);
}
DEFINE_PRIM(_BOOL, openfl_desktop_bitmap_mark_premultiplied, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_bitmap_texture_smoothing)(const vbyte *texture, bool smoothing) {
    openfl_desktop_bitmap_texture_smoothing(texture, smoothing);
}
DEFINE_PRIM(_VOID, openfl_desktop_bitmap_texture_smoothing, _BYTES _BOOL);

HL_PRIM int HL_NAME(openfl_desktop_bitmap_operation)(const vbyte *source, const vbyte *dest, const vbyte *map,
    const vbyte *data, int length, vbyte *output, int output_length) {
    return openfl_desktop_bitmap_operation(source, dest, map, data, length, output, output_length);
}
DEFINE_PRIM(_I32, openfl_desktop_bitmap_operation, _BYTES _BYTES _BYTES _BYTES _I32 _BYTES _I32);

HL_PRIM vbyte *HL_NAME(openfl_desktop_bitmap_encode)(const vbyte *bitmap, bool jpeg, float quality) {
    return openfl_desktop_bitmap_encode(bitmap, jpeg, quality);
}
DEFINE_PRIM(_BYTES, openfl_desktop_bitmap_encode, _BYTES _BOOL _F32);

HL_PRIM int HL_NAME(openfl_desktop_bitmap_encoded_length)(const vbyte *bytes) {
    return openfl_desktop_bitmap_encoded_length(bytes);
}
DEFINE_PRIM(_I32, openfl_desktop_bitmap_encoded_length, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_bitmap_read_encoded)(const vbyte *bytes, vbyte *output, int length) {
    return openfl_desktop_bitmap_read_encoded(bytes, output, length);
}
DEFINE_PRIM(_BOOL, openfl_desktop_bitmap_read_encoded, _BYTES _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_bitmap_free_encoded)(vbyte *bytes) {
    openfl_desktop_bitmap_free_encoded(bytes);
}
DEFINE_PRIM(_VOID, openfl_desktop_bitmap_free_encoded, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_bitmap_to_cairo)(const vbyte *bitmap, vbyte *target, int stride, int width, int height) {
    return openfl_desktop_bitmap_to_cairo(bitmap, target, stride, width, height);
}
DEFINE_PRIM(_BOOL, openfl_desktop_bitmap_to_cairo, _BYTES _BYTES _I32 _I32 _I32);

HL_PRIM int HL_NAME(openfl_desktop_bitmap_from_cairo)(const vbyte *bitmap, const vbyte *source, int stride, int width, int height) {
    return openfl_desktop_bitmap_from_cairo(bitmap, source, stride, width, height);
}
DEFINE_PRIM(_I32, openfl_desktop_bitmap_from_cairo, _BYTES _BYTES _I32 _I32 _I32);
