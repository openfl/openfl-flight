#include <SDL3/SDL.h>

#include <assert.h>
#include <math.h>
#include <string.h>

#include "openfl_desktop_gamepad.h"

static uint32_t read_int(const uint8_t *bytes) {
    return (uint32_t)bytes[0] | ((uint32_t)bytes[1] << 8) |
        ((uint32_t)bytes[2] << 16) | ((uint32_t)bytes[3] << 24);
}

static float read_value(const uint8_t *bytes) {
    uint32_t bits = read_int(bytes + 12);
    float value;
    memcpy(&value, &bits, sizeof(value));
    return value;
}

int main(void) {
    const char name[] = "OpenFL Virtual Gamepad";
    uint8_t record[128];
    OpenflDesktopGamepadInput *input = openfl_attach_desktop_gamepad();
    assert(input);

    SDL_VirtualJoystickDesc description;
    SDL_INIT_INTERFACE(&description);
    description.type = SDL_JOYSTICK_TYPE_GAMEPAD;
    description.name = name;
    description.naxes = SDL_GAMEPAD_AXIS_COUNT;
    description.nbuttons = 15;
    SDL_JoystickID id = SDL_AttachVirtualJoystick(&description);
    assert(id);
    SDL_Joystick *joystick = SDL_OpenJoystick(id);
    assert(joystick);

    openfl_poll_desktop_gamepad(input);
    assert(openfl_read_desktop_gamepad(input, record, 0) == 16 + sizeof(name) - 1);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16 + sizeof(name) - 1);
    assert(read_int(record) == 1 && read_int(record + 4) == id);
    assert(memcmp(record + 16, name, sizeof(name) - 1) == 0);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 0);

    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFTX, -32768));
    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, 0));
    assert(SDL_SetJoystickVirtualButton(joystick, SDL_GAMEPAD_BUTTON_SOUTH, true));
    openfl_poll_desktop_gamepad(input);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 3 && read_int(record + 4) == id && read_int(record + 8) == 0 && read_value(record) == -1);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 3 && read_int(record + 8) == 4 && fabsf(read_value(record) - 0.5f) < 0.001f);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 4 && read_int(record + 8) == 0 && read_value(record) == 1);

    assert(SDL_SetJoystickVirtualButton(joystick, SDL_GAMEPAD_BUTTON_SOUTH, false));
    openfl_poll_desktop_gamepad(input);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 4 && read_int(record + 8) == 0 && read_value(record) == 0);
    SDL_CloseJoystick(joystick);
    assert(SDL_DetachVirtualJoystick(id));
    openfl_poll_desktop_gamepad(input);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 2 && read_int(record + 4) == id);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 0);
    openfl_detach_desktop_gamepad(input);
    return 0;
}
