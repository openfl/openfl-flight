#ifndef OPENFL_DESKTOP_INPUT_H
#define OPENFL_DESKTOP_INPUT_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OpenflDesktopPointerInput OpenflDesktopPointerInput;

OpenflDesktopPointerInput *openfl_attach_desktop_pointer(const void *window, bool winit);

/* destination must have space for one 48-byte little-endian event record. */
bool openfl_read_desktop_pointer(OpenflDesktopPointerInput *input, uint8_t *destination);

void openfl_detach_desktop_pointer(OpenflDesktopPointerInput *input);

#ifdef __cplusplus
}
#endif

#endif
