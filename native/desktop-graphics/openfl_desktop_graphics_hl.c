
#include "openfl_desktop_graphics.h"

HL_PRIM bool HL_NAME(openfl_desktop_graphics_command)(vbyte *node, vbyte *bytes, int length, vbyte *bitmap) {
    return openfl_desktop_graphics_command((const FlightNode *)node, bytes, length, bitmap);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_command, _BYTES _BYTES _I32 _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_graphics_copy)(vbyte *target, vbyte *source) {
    return openfl_desktop_graphics_copy((const FlightNode *)target, (const FlightNode *)source);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_copy, _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_graphics_copy_styles)(vbyte *target, vbyte *source, bool fill) {
    return openfl_desktop_graphics_copy_styles((const FlightNode *)target, (const FlightNode *)source, fill);
}
DEFINE_PRIM(_BOOL, openfl_desktop_graphics_copy_styles, _BYTES _BYTES _BOOL);
