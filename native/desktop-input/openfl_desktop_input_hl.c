
#include "openfl_desktop_input.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_pointer_attach)(vbyte *window, bool winit) {
    return (vbyte *)openfl_attach_desktop_pointer(window, winit);
}
DEFINE_PRIM(_BYTES, openfl_desktop_pointer_attach, _BYTES _BOOL);

HL_PRIM bool HL_NAME(openfl_desktop_pointer_read)(vbyte *input, vbyte *destination) {
    return openfl_read_desktop_pointer((OpenflDesktopPointerInput *)input, destination);
}
DEFINE_PRIM(_BOOL, openfl_desktop_pointer_read, _BYTES _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_pointer_read_with_touch)(vbyte *input, vbyte *destination) {
    return openfl_read_desktop_pointer_with_touch((OpenflDesktopPointerInput *)input, destination);
}
DEFINE_PRIM(_BOOL, openfl_desktop_pointer_read_with_touch, _BYTES _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_pointer_detach)(vbyte *input) {
    openfl_detach_desktop_pointer((OpenflDesktopPointerInput *)input);
}
DEFINE_PRIM(_VOID, openfl_desktop_pointer_detach, _BYTES);
