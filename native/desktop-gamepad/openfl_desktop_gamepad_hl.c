#include "openfl_desktop_gamepad.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_gamepad_attach)(vbyte *host) {
    return (vbyte *)openfl_attach_desktop_gamepad((FlightSdlServiceHost *)host);
}
DEFINE_PRIM(_BYTES, openfl_desktop_gamepad_attach, _BYTES);

HL_PRIM void HL_NAME(openfl_desktop_gamepad_poll)(vbyte *input) {
    openfl_poll_desktop_gamepad((OpenflDesktopGamepadInput *)input);
}
DEFINE_PRIM(_VOID, openfl_desktop_gamepad_poll, _BYTES);

HL_PRIM int HL_NAME(openfl_desktop_gamepad_read)(vbyte *input, vbyte *destination, int capacity) {
    return openfl_read_desktop_gamepad((OpenflDesktopGamepadInput *)input, destination, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_gamepad_read, _BYTES _BYTES _I32);

HL_PRIM int HL_NAME(openfl_desktop_joystick_read)(vbyte *input, vbyte *destination, int capacity) {
    return openfl_read_desktop_joystick((OpenflDesktopGamepadInput *)input, destination, capacity);
}
DEFINE_PRIM(_I32, openfl_desktop_joystick_read, _BYTES _BYTES _I32);

HL_PRIM void HL_NAME(openfl_desktop_gamepad_detach)(vbyte *input) {
    openfl_detach_desktop_gamepad((OpenflDesktopGamepadInput *)input);
}
DEFINE_PRIM(_VOID, openfl_desktop_gamepad_detach, _BYTES);

HL_PRIM bool HL_NAME(openfl_desktop_gamepad_guid)(vbyte *input, int id, vbyte *dest, int capacity) {
    return openfl_desktop_gamepad_guid((const OpenflDesktopGamepadInput *)input, id, dest, capacity);
}
DEFINE_PRIM(_BOOL, openfl_desktop_gamepad_guid, _BYTES _I32 _BYTES _I32);

HL_PRIM bool HL_NAME(openfl_desktop_gamepad_rumble)(vbyte *input, int id, int low, int high, int duration) {
    return openfl_rumble_desktop_gamepad((const OpenflDesktopGamepadInput *)input, id, low, high, duration);
}
DEFINE_PRIM(_BOOL, openfl_desktop_gamepad_rumble, _BYTES _I32 _I32 _I32 _I32);

HL_PRIM int HL_NAME(openfl_desktop_gamepad_add_mappings)(vbyte *mappings, int length) {
    return openfl_add_desktop_gamepad_mappings(mappings, length);
}
DEFINE_PRIM(_I32, openfl_desktop_gamepad_add_mappings, _BYTES _I32);
