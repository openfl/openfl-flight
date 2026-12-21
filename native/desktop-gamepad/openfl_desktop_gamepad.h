#ifndef OPENFL_DESKTOP_GAMEPAD_H
#define OPENFL_DESKTOP_GAMEPAD_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct FlightSdlServiceHost FlightSdlServiceHost;
typedef struct OpenflDesktopGamepadInput OpenflDesktopGamepadInput;

OpenflDesktopGamepadInput *openfl_attach_desktop_gamepad(FlightSdlServiceHost *host);
void openfl_poll_desktop_gamepad(OpenflDesktopGamepadInput *input);
/* Returns the required size without dequeuing if capacity is too small. Returns zero when empty. */
int32_t openfl_read_desktop_gamepad(OpenflDesktopGamepadInput *input, uint8_t *destination, int32_t capacity);
/* Uses the same queue contract as the gamepad reader. */
int32_t openfl_read_desktop_joystick(OpenflDesktopGamepadInput *input, uint8_t *destination, int32_t capacity);
void openfl_detach_desktop_gamepad(OpenflDesktopGamepadInput *input);
bool openfl_desktop_gamepad_guid(const OpenflDesktopGamepadInput *input, int32_t id, uint8_t *dest, int32_t capacity);
bool openfl_rumble_desktop_gamepad(const OpenflDesktopGamepadInput *input, int32_t id, int32_t low, int32_t high, int32_t duration);
int32_t openfl_add_desktop_gamepad_mappings(const uint8_t *mappings, int32_t length);
/* Lime 8.4's gamepad controls by SDL instance id: the light, trigger rumble, sensors, kind and a virtual gamepad. */
int32_t openfl_desktop_gamepad_control(int32_t id, int32_t operation, int32_t a, int32_t b, int32_t c);
/* Pushes a gamepad touchpad (0x656 to 0x658) or sensor (0x659) event as SDL queues it. */
bool openfl_desktop_gamepad_push_event(int32_t type, int32_t which, int32_t index, int32_t finger, double x, double y, double z);

#ifdef __cplusplus
}
#endif

#endif
