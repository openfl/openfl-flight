#include "openfl_desktop_text_canvas.h"

bool HL_NAME(openfl_desktop_text_canvas_install_gl)(vbyte *state, vbyte *host) {
    return openfl_desktop_text_canvas_install_gl(state, (FlightTextHost *)host);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_canvas_install_gl, _BYTES _BYTES);

bool HL_NAME(openfl_desktop_text_canvas_install_wgpu)(vbyte *state, vbyte *host) {
    return openfl_desktop_text_canvas_install_wgpu(state, (FlightTextHost *)host);
}
DEFINE_PRIM(_BOOL, openfl_desktop_text_canvas_install_wgpu, _BYTES _BYTES);
