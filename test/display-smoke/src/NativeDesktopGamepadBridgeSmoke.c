#define _GNU_SOURCE
#include <SDL3/SDL.h>

#include <assert.h>
#include <dlfcn.h>
#include <stdio.h>
#include <math.h>
#include <string.h>

#include "flight_ffi.h"
#include "openfl_desktop_gamepad.h"
#include "flight-sdl-bridge-symbols.h"

static uintptr_t sdl_base;
static FlightSdlServiceHost *service;

static void poll(FlightSdlServiceHost *host, OpenflDesktopGamepadInput *input) {
    assert(flight_pump_sdl_service_host(host));
    openfl_poll_desktop_gamepad(input);
}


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

static bool SDLCALL capture_rumble(void *userdata, Uint16 low, Uint16 high) {
    Uint16 *motors = userdata;
    motors[0] = low;
    motors[1] = high;
    return true;
}

static void check_raw_joystick(OpenflDesktopGamepadInput *input) {
    const char name[] = "Lime Virtual Raw Joystick";
    uint8_t record[128];
    int32_t length;
    while ((length = openfl_read_desktop_joystick(input, record, sizeof(record))) > 0) {
        assert(length <= (int32_t)sizeof(record));
    }

    SDL_VirtualJoystickDesc description;
    memset(&description, 0, sizeof(description));
    description.version = sizeof(description);
    description.type = SDL_JOYSTICK_TYPE_UNKNOWN;
    description.name = name;
    description.naxes = 2;
    description.nbuttons = 3;
    description.nhats = 1;
    SDL_JoystickID id = SDL_AttachVirtualJoystick(&description);
    assert(id && !SDL_IsGamepad(id));
    SDL_Joystick *joystick = SDL_OpenJoystick(id);
    assert(joystick);

    poll(service, input);
    assert(openfl_read_desktop_joystick(input, record, 16) == 60 + sizeof(name) - 1);
    assert(openfl_read_desktop_joystick(input, record, sizeof(record)) == 60 + sizeof(name) - 1);
    assert(read_int(record) == 1 && read_int(record + 4) == id);
    assert(read_int(record + 16) == 2 && read_int(record + 20) == 3 && read_int(record + 24) == 1);
    char guid[33];
    SDL_GUIDToString(SDL_GetJoystickGUID(joystick), guid, sizeof(guid));
    assert(memcmp(record + 28, guid, 32) == 0 && memcmp(record + 60, name, sizeof(name) - 1) == 0);
    assert(openfl_read_desktop_joystick(input, record, sizeof(record)) == 0);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 0);

    assert(SDL_SetJoystickVirtualAxis(joystick, 0, -16384));
    assert(SDL_SetJoystickVirtualButton(joystick, 2, true));
    assert(SDL_SetJoystickVirtualHat(joystick, 0, SDL_HAT_RIGHTUP));
    SDL_UpdateJoysticks();
    assert(SDL_SetJoystickVirtualAxis(joystick, 0, 0));
    assert(SDL_SetJoystickVirtualButton(joystick, 2, false));
    assert(SDL_SetJoystickVirtualHat(joystick, 0, SDL_HAT_CENTERED));
    poll(service, input);

    /* SDL publishes the initial neutral axis immediately before its first displacement. */
    const uint32_t kinds[] = {3, 3, 4, 5, 3, 4, 5};
    const uint32_t controls[] = {0, 0, 2, 0, 0, 2, 0};
    const float values[] = {0.0f, -0.5f, 1.0f, SDL_HAT_RIGHTUP, 0.0f, 0.0f, SDL_HAT_CENTERED};
    for (size_t i = 0; i < sizeof(kinds) / sizeof(kinds[0]); ++i) {
        assert(openfl_read_desktop_joystick(input, record, sizeof(record)) == 16);
        assert(read_int(record) == kinds[i] && read_int(record + 4) == id && read_int(record + 8) == controls[i]);
        assert(read_value(record) == values[i]);
    }
    assert(openfl_read_desktop_joystick(input, record, sizeof(record)) == 0);
    SDL_CloseJoystick(joystick);
    assert(SDL_DetachVirtualJoystick(id));
    poll(service, input);
    assert(openfl_read_desktop_joystick(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 2 && read_int(record + 4) == id);
    assert(openfl_read_desktop_joystick(input, record, sizeof(record)) == 0);
}

static void check_transient_joystick(OpenflDesktopGamepadInput *input) {
    SDL_VirtualJoystickDesc description;
    SDL_INIT_INTERFACE(&description);
    description.type = SDL_JOYSTICK_TYPE_UNKNOWN;
    description.name = "OpenFL Virtual Transient Joystick";
    description.naxes = 1;
    SDL_JoystickID id = SDL_AttachVirtualJoystick(&description);
    assert(id);
    assert(SDL_DetachVirtualJoystick(id));

    poll(service, input);
    uint8_t record[128];
    assert(openfl_read_desktop_joystick(input, record, sizeof(record)) == 0);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 0);
}

static void check_initial_and_remapped_gamepad(void) {
    SDL_VirtualJoystickDesc description;
    memset(&description, 0, sizeof(description));
    description.version = sizeof(description);
    description.type = SDL_JOYSTICK_TYPE_GAMEPAD;
    description.naxes = SDL_GAMEPAD_AXIS_COUNT;
    description.nbuttons = 15;
    description.vendor_id = 0x07ba;
    description.product_id = 0x07bc;
    description.name = "OpenFL Virtual Remappable Gamepad";
    SDL_JoystickID id = SDL_AttachVirtualJoystick(&description);
    assert(id);
    SDL_Joystick *joystick = SDL_OpenJoystick(id);
    assert(joystick);
    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFTX, 16384));
    assert(SDL_SetJoystickVirtualButton(joystick, SDL_GAMEPAD_BUTTON_SOUTH, true));
    SDL_UpdateJoysticks();

    assert(flight_pump_sdl_service_host(service));
    OpenflDesktopGamepadInput *input = openfl_attach_desktop_gamepad(service);
    assert(input);
    uint8_t record[128];
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) > 16);
    assert(read_int(record) == 1 && read_int(record + 4) == id);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 3 && read_int(record + 8) == SDL_GAMEPAD_AXIS_LEFTX && fabsf(read_value(record) - 0.5f) < 0.001f);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 4 && read_int(record + 8) == SDL_GAMEPAD_BUTTON_SOUTH && read_value(record) == 1);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 0);

    char guid[33], mapping[120];
    SDL_GUIDToString(SDL_GetGamepadGUIDForID(id), guid, sizeof(guid));
    const int length = snprintf(mapping, sizeof(mapping), "%s,Remapped,a:b0,lefty:a0,platform:Linux,\n", guid);
    assert(length > 0 && (size_t)length < sizeof(mapping));
    assert(openfl_add_desktop_gamepad_mappings((const uint8_t *)mapping, length) >= 0);
    poll(service, input);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 3 && read_int(record + 8) == SDL_GAMEPAD_AXIS_LEFTX && read_value(record) == 0);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 3 && read_int(record + 8) == SDL_GAMEPAD_AXIS_LEFTY && fabsf(read_value(record) - 0.5f) < 0.001f);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 0);

    openfl_detach_desktop_gamepad(input);
    SDL_CloseJoystick(joystick);
    assert(SDL_DetachVirtualJoystick(id));
}

int main(int argc, const char **argv) {
    assert(argc == 2);
    Dl_info flight;
    assert(dladdr(dlsym(RTLD_DEFAULT, "flight_pump_sdl_service_host"), &flight));
    sdl_base = (uintptr_t)flight.dli_fbase;
    service = flight_create_sdl_service_host(argv[1], "openfl-gamepad-bridge-smoke");
    assert(service);
    const char name[] = "OpenFL Virtual Gamepad";
    uint8_t record[128];
    Uint16 rumble_motors[2] = {0};
    OpenflDesktopGamepadInput *input = openfl_attach_desktop_gamepad(service);
    assert(input);

    SDL_VirtualJoystickDesc description;
    memset(&description, 0, sizeof(description));
    description.version = sizeof(description);
    description.type = SDL_JOYSTICK_TYPE_GAMEPAD;
    description.name = name;
    description.naxes = SDL_GAMEPAD_AXIS_COUNT;
    description.nbuttons = 15;
    description.userdata = rumble_motors;
    description.Rumble = capture_rumble;
    SDL_JoystickID id = SDL_AttachVirtualJoystick(&description);
    assert(id);
    SDL_Joystick *joystick = SDL_OpenJoystick(id);
    assert(joystick);

    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, -32768));
    poll(service, input);
    assert(openfl_read_desktop_gamepad(input, record, 0) == 16 + sizeof(name) - 1);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16 + sizeof(name) - 1);
    assert(read_int(record) == 1 && read_int(record + 4) == id);
    assert(memcmp(record + 16, name, sizeof(name) - 1) == 0);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 0);

    char expected_guid[33];
    SDL_GUIDToString(SDL_GetGamepadGUIDForID(id), expected_guid, sizeof(expected_guid));
    assert(!openfl_desktop_gamepad_guid(input, id, record, 32));
    assert(openfl_desktop_gamepad_guid(input, id, record, sizeof(record)));
    assert(strcmp((char *)record, expected_guid) == 0);
    assert(openfl_rumble_desktop_gamepad(input, id, 16383, 49151, 100));
    assert(rumble_motors[0] == 16383 && rumble_motors[1] == 49151);
    const char mapping[] = "03000000deaddeadbeef000000000000,Flight custom mapping,a:b0,b:b1,leftx:a0,platform:Linux,\n";
    assert(openfl_add_desktop_gamepad_mappings((const uint8_t *)mapping, sizeof(mapping) - 1) >= 0);
    char *installed = SDL_GetGamepadMappingForGUID(SDL_StringToGUID("03000000deaddeadbeef000000000000"));
    assert(installed && strstr(installed, "Flight custom mapping"));
    SDL_free(installed);

    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFTX, -32768));
    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, 0));
    assert(SDL_SetJoystickVirtualButton(joystick, SDL_GAMEPAD_BUTTON_SOUTH, true));
    poll(service, input);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 3 && read_int(record + 4) == id && read_int(record + 8) == 0 && read_value(record) == -1);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 3 && read_int(record + 8) == 4 && fabsf(read_value(record) - 0.5f) < 0.001f);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 4 && read_int(record + 8) == 0 && read_value(record) == 1);

    assert(SDL_SetJoystickVirtualButton(joystick, SDL_GAMEPAD_BUTTON_SOUTH, false));
    poll(service, input);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 4 && read_int(record + 8) == 0 && read_value(record) == 0);

    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, 32767));
    assert(SDL_SetJoystickVirtualButton(joystick, SDL_GAMEPAD_BUTTON_SOUTH, true));
    SDL_UpdateJoysticks();
    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, 0));
    assert(SDL_SetJoystickVirtualButton(joystick, SDL_GAMEPAD_BUTTON_SOUTH, false));
    poll(service, input);
    const uint32_t kinds[] = {3, 4, 3, 4};
    const uint32_t controls[] = {4, 0, 4, 0};
    const float values[] = {1.0f, 1.0f, 0.5f, 0.0f};
    for (size_t i = 0; i < sizeof(kinds) / sizeof(kinds[0]); ++i) {
        assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
        assert(read_int(record) == kinds[i] && read_int(record + 4) == id && read_int(record + 8) == controls[i]);
        assert(fabsf(read_value(record) - values[i]) < 0.001f);
    }
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 0);

    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFTX, 0));
    assert(SDL_SetJoystickVirtualAxis(joystick, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, -32768));
    poll(service, input);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    SDL_CloseJoystick(joystick);
    assert(SDL_DetachVirtualJoystick(id));
    poll(service, input);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 16);
    assert(read_int(record) == 2 && read_int(record + 4) == id);
    assert(openfl_read_desktop_gamepad(input, record, sizeof(record)) == 0);
    assert(!openfl_desktop_gamepad_guid(input, id, record, sizeof(record)));
    assert(!openfl_rumble_desktop_gamepad(input, id, 0, 0, 0));
    check_raw_joystick(input);
    check_transient_joystick(input);
    openfl_detach_desktop_gamepad(input);
    check_initial_and_remapped_gamepad();
    assert(flight_destroy_sdl_service_host(service));
    return 0;
}
