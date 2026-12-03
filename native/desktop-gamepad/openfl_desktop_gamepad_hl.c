#include "openfl_desktop_gamepad.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_gamepad_attach)(void) {
    return (vbyte *)openfl_attach_desktop_gamepad();
}
DEFINE_PRIM(_BYTES, openfl_desktop_gamepad_attach, _NO_ARG);

HL_PRIM void HL_NAME(openfl_desktop_gamepad_poll)(vbyte *input) {
    openfl_poll_desktop_gamepad((OpenflDesktopGamepadInput *)input);
}
DEFINE_PRIM(_VOID, openfl_desktop_gamepad_poll, _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_gamepad_read)(vbyte *input, vbyte *destination, int capacity) {
    return openfl_read_desktop_gamepad((OpenflDesktopGamepadInput *)input, destination, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_gamepad_read, _BYTES _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_gamepad_detach)(vbyte *input) {
    openfl_detach_desktop_gamepad((OpenflDesktopGamepadInput *)input);
}
DEFINE_PRIM(_VOID, openfl_desktop_gamepad_detach, _BYTES);
