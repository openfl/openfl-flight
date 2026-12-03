#include "openfl_desktop_dialog.h"

HL_PRIM vbyte *HL_NAME(openfl_desktop_dialog_open)(vbyte *host, int operation, bool multiple, vbyte *options, int length) {
    return (vbyte *)openfl_open_desktop_dialog(host, operation, multiple, options, length);
}

HL_PRIM int HL_NAME(openfl_desktop_dialog_poll)(vbyte *dialog, vbyte *output, int capacity) {
    return openfl_poll_desktop_dialog((OpenflDesktopDialog *)dialog, output, capacity);
}

HL_PRIM void HL_NAME(openfl_desktop_dialog_close)(vbyte *dialog) {
    openfl_close_desktop_dialog((OpenflDesktopDialog *)dialog);
}

DEFINE_PRIM(_BYTES, openfl_desktop_dialog_open, _BYTES _I32 _BOOL _BYTES _I32);
DEFINE_PRIM(_I32, openfl_desktop_dialog_poll, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, openfl_desktop_dialog_close, _BYTES);
