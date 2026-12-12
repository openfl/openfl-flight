#define _GNU_SOURCE
#include <SDL3/SDL.h>
#include <assert.h>
#include <dlfcn.h>
#include <stdlib.h>

#include "openfl_desktop_display.h"

DisplayOrientationEvents *openfl_desktop_display_watch_orientation(void) {
    const char *library_path = getenv("OPENFL_DISPLAY_ORIENTATION_FIXTURE");
    assert(library_path);
    void *library = dlopen(library_path, RTLD_NOW | RTLD_NOLOAD);
    assert(library);
    DisplayOrientationEvents *(*watch)(void) = dlsym(library, "openfl_desktop_display_watch_orientation");
    assert(watch);
    DisplayOrientationEvents *pending = watch();
    assert(pending);

    // Use the SDL instance already linked into the Flight binary under test.
    Dl_info info;
    assert(dladdr(watch, &info));
    const uintptr_t base = (uintptr_t)info.dli_fbase;
    const __typeof__(&SDL_GetDisplays) get_displays = (__typeof__(&SDL_GetDisplays))(base + SDL_FIXTURE_DISPLAYS);
    const __typeof__(&SDL_PushEvent) push_event = (__typeof__(&SDL_PushEvent))(base + SDL_FIXTURE_PUSH);
    const __typeof__(&SDL_free) free_sdl = (__typeof__(&SDL_free))(base + SDL_FIXTURE_FREE);
    int count = 0;
    SDL_DisplayID *displays = get_displays(&count);
    assert(displays && count > 0);
    SDL_Event event = {0};
    event.display.type = SDL_EVENT_DISPLAY_ORIENTATION;
    event.display.displayID = 0;
    event.display.data1 = SDL_ORIENTATION_PORTRAIT_FLIPPED;
    assert(push_event(&event));
    event.display.displayID = displays[0];
    event.display.data1 = SDL_ORIENTATION_PORTRAIT;
    assert(push_event(&event));
    event.display.data1 = SDL_ORIENTATION_LANDSCAPE_FLIPPED;
    assert(push_event(&event));
    free_sdl(displays);
    return pending;
}
