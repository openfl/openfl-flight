#define _GNU_SOURCE
#include <SDL3/SDL.h>
#include <assert.h>
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "openfl_desktop_gamepad.h"

static void *get_flight_library(void) {
    const char *library_path = getenv("OPENFL_GAMEPAD_FIXTURE_LIBRARY");
    assert(library_path);
    void *library = dlopen(library_path, RTLD_NOW | RTLD_NOLOAD);
    assert(library);
    return library;
}

OpenflDesktopGamepadInput *openfl_attach_desktop_gamepad(FlightSdlServiceHost *host) {
    const char *mode = getenv("OPENFL_FLIGHT_TEST_GAMEPAD");
    if (mode && strcmp(mode, "fail") == 0) return NULL;
    OpenflDesktopGamepadInput *(*attach)(FlightSdlServiceHost *) = dlsym(get_flight_library(), "openfl_attach_desktop_gamepad");
    assert(attach);
    return attach(host);
}

bool flight_pump_sdl_service_host(FlightSdlServiceHost *host) {
    static bool (*pump)(FlightSdlServiceHost *);
    static uintptr_t base;
    static SDL_JoystickID id;
    static SDL_Joystick *joystick;
    static int turn;
    static bool artwork_pressed;
    if (!pump) {
        pump = dlsym(get_flight_library(), "flight_pump_sdl_service_host");
        assert(pump);
        Dl_info info;
        assert(dladdr(pump, &info));
        base = (uintptr_t)info.dli_fbase;
    }

    const char *mode = getenv("OPENFL_FLIGHT_TEST_GAMEPAD");
    if (mode && strcmp(mode, "fail") == 0) return pump(host);

    // The packaged Flight library embeds SDL and keeps its symbols local.
    // The test runner passes these addresses relative to that exact library.
    const bool raw = getenv("OPENFL_GAMEPAD_FIXTURE_RAW") != NULL;
    const bool subframe = getenv("OPENFL_GAMEPAD_FIXTURE_SUBFRAME") != NULL;
    const bool artwork = getenv("OPENFL_GAMEPAD_FIXTURE_ARTWORK") != NULL;
    const char *trigger = artwork ? getenv("OPENFL_GAMEPAD_ARTWORK_TRIGGER") : NULL;
    const char *press = artwork ? getenv("OPENFL_GAMEPAD_ARTWORK_PRESS") : NULL;
    if (trigger && access(trigger, F_OK) != 0) {
        return pump(host);
    }
    ++turn;
    // Queue the input before Flight polls its service. The artwork driver has
    // already signaled that the disconnected scene is visible.
    if (turn == (artwork ? 1 : 4)) {
        SDL_VirtualJoystickDesc description;
        SDL_INIT_INTERFACE(&description);
        description.type = raw ? SDL_JOYSTICK_TYPE_UNKNOWN : SDL_JOYSTICK_TYPE_GAMEPAD;
        description.naxes = raw ? 2 : SDL_GAMEPAD_AXIS_COUNT;
        description.nbuttons = raw ? 3 : 15;
        description.nhats = raw ? 1 : 0;
        description.name = artwork ? "Virtual Controller" : raw ? "Lime Virtual Raw Joystick" : "OpenFL Virtual Gamepad";
        id = ((__typeof__(&SDL_AttachVirtualJoystick))(base + SDL_FIXTURE_ATTACH))(&description);
        assert(id);
        joystick = ((__typeof__(&SDL_OpenJoystick))(base + SDL_FIXTURE_OPEN))(id);
        assert(joystick);
        if (!raw) {
            assert(((__typeof__(&SDL_SetJoystickVirtualAxis))(base + SDL_FIXTURE_AXIS))(
                joystick, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, -32768));
        }
    } else if (raw && turn == 6) {
        assert(((__typeof__(&SDL_SetJoystickVirtualAxis))(base + SDL_FIXTURE_AXIS))(joystick, 0, -16384));
        assert(((__typeof__(&SDL_SetJoystickVirtualButton))(base + SDL_FIXTURE_BUTTON))(joystick, 2, true));
        assert(((__typeof__(&SDL_SetJoystickVirtualHat))(base + SDL_FIXTURE_HAT))(joystick, 0, SDL_HAT_RIGHTUP));
        ((__typeof__(&SDL_UpdateJoysticks))(base + SDL_FIXTURE_UPDATE))();
        assert(((__typeof__(&SDL_SetJoystickVirtualAxis))(base + SDL_FIXTURE_AXIS))(joystick, 0, 0));
        assert(((__typeof__(&SDL_SetJoystickVirtualButton))(base + SDL_FIXTURE_BUTTON))(joystick, 2, false));
        assert(((__typeof__(&SDL_SetJoystickVirtualHat))(base + SDL_FIXTURE_HAT))(joystick, 0, SDL_HAT_CENTERED));
    } else if (!raw && (artwork ? !artwork_pressed && press && access(press, F_OK) == 0
                                : turn == 6 || (!subframe && turn == 8))) {
        const bool pressed = artwork || turn == 6;
        artwork_pressed = artwork;
        assert(((__typeof__(&SDL_SetJoystickVirtualAxis))(base + SDL_FIXTURE_AXIS))(
            joystick, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, pressed ? 0 : -32768));
        assert(((__typeof__(&SDL_SetJoystickVirtualButton))(base + SDL_FIXTURE_BUTTON))(
            joystick, SDL_GAMEPAD_BUTTON_SOUTH, pressed));
        if (subframe) {
            ((__typeof__(&SDL_UpdateJoysticks))(base + SDL_FIXTURE_UPDATE))();
            assert(((__typeof__(&SDL_SetJoystickVirtualAxis))(base + SDL_FIXTURE_AXIS))(
                joystick, SDL_GAMEPAD_AXIS_LEFT_TRIGGER, -32768));
            assert(((__typeof__(&SDL_SetJoystickVirtualButton))(base + SDL_FIXTURE_BUTTON))(
                joystick, SDL_GAMEPAD_BUTTON_SOUTH, false));
        }
    } else if (turn == 10 && !artwork) {
        ((__typeof__(&SDL_CloseJoystick))(base + SDL_FIXTURE_CLOSE))(joystick);
        assert(((__typeof__(&SDL_DetachVirtualJoystick))(base + SDL_FIXTURE_DETACH))(id));
    }
    return pump(host);
}
