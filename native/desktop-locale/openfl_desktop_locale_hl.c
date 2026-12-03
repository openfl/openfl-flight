#include "openfl_desktop_locale.h"

HL_PRIM int HL_NAME(openfl_desktop_locale_read)(vbyte *output, int capacity) {
    return openfl_read_desktop_locale(output, capacity);
}

DEFINE_PRIM(_I32, openfl_desktop_locale_read, _BYTES _I32);
