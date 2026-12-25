#include "openfl_desktop_keyboard.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_keyboard_attach)(vbyte *window, bool winit) {
    return (vbyte *)openfl_attach_desktop_keyboard(window, winit);
}

HL_PRIM int HL_NAME(openfl_desktop_keyboard_read)(vbyte *input, vbyte *output, int capacity) {
    return openfl_read_desktop_keyboard((OpenflDesktopKeyboardInput *)input, output, capacity);
}

HL_PRIM void HL_NAME(openfl_desktop_keyboard_detach)(vbyte *input) {
    openfl_detach_desktop_keyboard((OpenflDesktopKeyboardInput *)input);
}

HL_PRIM bool HL_NAME(openfl_desktop_keyboard_set_text_input)(vbyte *input, bool enabled) {
    return openfl_desktop_keyboard_set_text_input((const OpenflDesktopKeyboardInput *)input, enabled);
}

DEFINE_PRIM(_BYTES, openfl_desktop_keyboard_attach, _BYTES _BOOL);
DEFINE_PRIM(_I32, openfl_desktop_keyboard_read, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, openfl_desktop_keyboard_detach, _BYTES);
DEFINE_PRIM(_BOOL, openfl_desktop_keyboard_set_text_input, _BYTES _BOOL);
