#ifndef OPENFL_DESKTOP_KEYBOARD_H
#define OPENFL_DESKTOP_KEYBOARD_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OpenflDesktopKeyboardInput OpenflDesktopKeyboardInput;

OpenflDesktopKeyboardInput *openfl_attach_desktop_keyboard(const void *window, bool winit);
/*
 * Returns the required record size without dequeuing when capacity is too small.
 * Text-edit records (kind 4) with flag 1 use the key code and location slots for
 * the signed selection start and length in characters.
 */
int32_t openfl_read_desktop_keyboard(const OpenflDesktopKeyboardInput *input, uint8_t *output, int32_t capacity);
void openfl_detach_desktop_keyboard(OpenflDesktopKeyboardInput *input);
/* Attaches the window's text input while enabled, and releases it otherwise; attached when the keyboard is. */
bool openfl_desktop_keyboard_set_text_input(const OpenflDesktopKeyboardInput *input, bool enabled);

#ifdef __cplusplus
}
#endif

#endif
