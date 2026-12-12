#define _GNU_SOURCE
#include <assert.h>
#include <dlfcn.h>
#include <stdlib.h>
#include <unistd.h>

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
        poll = dlsym(RTLD_NEXT, "SDL_PollEvent");
        Dl_info info;
        const char *library = poll && dladdr(poll, &info) ? info.dli_fname : getenv("OPENFL_GAMEPAD_FIXTURE_LIBRARY");
        void *lime = dlopen(library, RTLD_NOW | RTLD_NOLOAD);
        assert(lime);
        if (!poll) poll = dlsym(lime, "SDL_PollEvent");
        was_init = dlsym(lime, "SDL_WasInit");
        attach = dlsym(lime, "SDL_JoystickAttachVirtual");
        open_joystick = dlsym(lime, "SDL_JoystickOpen");
        button = dlsym(lime, "SDL_JoystickSetVirtualButton");
        assert(poll && was_init && attach && open_joystick && button);
    }
    // SDL_INIT_GAMECONTROLLER. Let the app subscribe before introducing the device.
    const char *trigger = getenv("OPENFL_GAMEPAD_ARTWORK_TRIGGER");
    if (trigger && access(trigger, F_OK) == 0 && was_init(0x00002000)) {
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
