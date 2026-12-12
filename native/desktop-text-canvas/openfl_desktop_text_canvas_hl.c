#include "openfl_desktop_text_canvas.h"

bool HL_NAME(openfl_desktop_text_canvas_install_gl)(vbyte *state, vbyte *host) {
    return openfl_desktop_text_canvas_install_gl(state, (FlightTextHost *)host);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_canvas_install_gl, _BYTES _BYTES);

bool HL_NAME(openfl_desktop_text_canvas_install_wgpu)(vbyte *state, vbyte *host) {
    return openfl_desktop_text_canvas_install_wgpu(state, (FlightTextHost *)host);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_canvas_install_wgpu, _BYTES _BYTES);

bool HL_NAME(openfl_desktop_text_canvas_rasterize)(vbyte *node, vbyte *host, vbyte *pixels,
    int length, int width, int height, double pixel_ratio) {
    return openfl_desktop_text_canvas_rasterize((const FlightNode *)node, (FlightTextHost *)host, pixels,
        length, width, height, pixel_ratio);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_canvas_rasterize, _BYTES _BYTES _BYTES _I32 _I32 _I32 _F64);

bool HL_NAME(openfl_desktop_text_canvas_rasterize_monochrome)(vbyte *node, vbyte *host, vbyte *pixels,
    int length, int width, int height, double pixel_ratio) {
    return openfl_desktop_text_canvas_rasterize_monochrome((const FlightNode *)node, (FlightTextHost *)host, pixels,
        length, width, height, pixel_ratio);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_canvas_rasterize_monochrome, _BYTES _BYTES _BYTES _I32 _I32 _I32 _F64);
