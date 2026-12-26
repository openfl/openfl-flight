
#include "openfl_desktop_filters.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_filters_create)(void) {
    return openfl_desktop_filters_create();
}
DEFINE_PRIM(_BYTES, openfl_desktop_filters_create, _NO_ARG);

HL_PRIM void HL_NAME(openfl_desktop_filters_bitmap)(vbyte *filters, const vbyte *bitmap) {
    openfl_desktop_filters_bitmap(filters, bitmap);
}
DEFINE_PRIM(_VOID, openfl_desktop_filters_bitmap, _BYTES _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_filters_effect)(vbyte *filters, const vbyte *effect) {
    openfl_desktop_filters_effect(filters, effect);
}
DEFINE_PRIM(_VOID, openfl_desktop_filters_effect, _BYTES _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_filters_mask)(vbyte *filters, vbyte *node, bool detached) {
    openfl_desktop_filters_mask(filters, (const FlightNode *)node, detached);
}
DEFINE_PRIM(_VOID, openfl_desktop_filters_mask, _BYTES _BYTES _BOOL);

HL_PRIM void HL_NAME(openfl_desktop_filters_add)(vbyte *filters, vbyte *node, vbyte *data, int length) {
    openfl_desktop_filters_add(filters, (const FlightNode *)node, data, length);
}
DEFINE_PRIM(_VOID, openfl_desktop_filters_add, _BYTES _BYTES _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_filters_prepare_gl)(vbyte *filters, vbyte *state, vbyte *proxies) {
    return openfl_desktop_filters_prepare_gl(filters, state, proxies);
}
DEFINE_PRIM(_BOOL, openfl_desktop_filters_prepare_gl, _BYTES _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_filters_prepare_wgpu)(vbyte *filters, vbyte *state, vbyte *proxies) {
    return openfl_desktop_filters_prepare_wgpu(filters, state, proxies);
}
DEFINE_PRIM(_BOOL, openfl_desktop_filters_prepare_wgpu, _BYTES _BYTES _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_filters_close_gl)(vbyte *filters, vbyte *state) {
    openfl_desktop_filters_close_gl(filters, state);
}
DEFINE_PRIM(_VOID, openfl_desktop_filters_close_gl, _BYTES _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_filters_close_wgpu)(vbyte *filters, vbyte *state) {
    openfl_desktop_filters_close_wgpu(filters, state);
}
DEFINE_PRIM(_VOID, openfl_desktop_filters_close_wgpu, _BYTES _BYTES);
