#define _GNU_SOURCE
#include <assert.h>
#include <dlfcn.h>
#include <stdlib.h>

// The genuine Lime Linux library exposes the SDL2 entry points.
int SDL_PollEvent(void *event) {
    static int (*poll)(void *);
    static unsigned (*was_init)(unsigned);
    static int (*attach)(int, int, int, int);
    static void *(*open_joystick)(int);
    static int (*button)(void *, int, unsigned char);
    static void *joystick;
    static unsigned turn;
    if (!poll) {
        void *lime = dlopen(getenv("OPENFL_GAMEPAD_FIXTURE_LIBRARY"), RTLD_NOW | RTLD_NOLOAD);
        assert(lime);
        poll = dlsym(lime, "SDL_PollEvent");
        was_init = dlsym(lime, "SDL_WasInit");
        attach = dlsym(lime, "SDL_JoystickAttachVirtual");
        open_joystick = dlsym(lime, "SDL_JoystickOpen");
        button = dlsym(lime, "SDL_JoystickSetVirtualButton");
        assert(poll && was_init && attach && open_joystick && button);
    }
    // SDL_INIT_GAMECONTROLLER. Let the app subscribe before introducing the device.
    if (was_init(0x00002000)) {
        if (++turn == 4) {
            // SDL_JOYSTICK_TYPE_GAMECONTROLLER with standard axes, buttons and no hats.
            const int index = attach(1, 6, 15, 0);
            assert(index >= 0);
            joystick = open_joystick(index);
            assert(joystick);
        } else if (turn == 8) {
            assert(button(joystick, 0, 1) == 0);
        }
    }
    return poll(event);
}
