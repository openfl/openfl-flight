#ifndef OPENFL_DESKTOP_GAMEPAD_H
#define OPENFL_DESKTOP_GAMEPAD_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OpenflDesktopGamepadInput OpenflDesktopGamepadInput;

OpenflDesktopGamepadInput *openfl_attach_desktop_gamepad(void);
void openfl_poll_desktop_gamepad(OpenflDesktopGamepadInput *input);
/* Returns the required size without dequeuing if capacity is too small. Returns zero when empty. */
int32_t openfl_read_desktop_gamepad(OpenflDesktopGamepadInput *input, uint8_t *destination, int32_t capacity);
void openfl_detach_desktop_gamepad(OpenflDesktopGamepadInput *input);

#ifdef __cplusplus
}
#endif

#endif
