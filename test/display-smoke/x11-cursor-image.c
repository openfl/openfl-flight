#include <inttypes.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <X11/Xlib.h>
#include <X11/extensions/Xfixes.h>

int main(void) {
    Display *display = XOpenDisplay(NULL);
    if (display == NULL) {
        fputs("Could not open the X11 display.\n", stderr);
        return EXIT_FAILURE;
    }
    XFixesCursorImage *cursor = XFixesGetCursorImage(display);
    if (cursor == NULL) {
        fputs("Could not read the X11 cursor image.\n", stderr);
        XCloseDisplay(display);
        return EXIT_FAILURE;
    }

    bool visible = false;
    uint64_t fingerprint = UINT64_C(14695981039346656037);
    size_t count = (size_t)cursor->width * cursor->height;
    for (size_t index = 0; index < count; index++) {
        uint32_t pixel = (uint32_t)cursor->pixels[index];
        visible |= (pixel >> 24) != 0;
        fingerprint = (fingerprint ^ pixel) * UINT64_C(1099511628211);
    }
    if (visible) {
        printf("%u:%u:%u:%u:%016" PRIx64 "\n",
            (unsigned)cursor->width, (unsigned)cursor->height,
            (unsigned)cursor->xhot, (unsigned)cursor->yhot, fingerprint);
    } else {
        puts("hidden");
    }
    XFree(cursor);
    XCloseDisplay(display);
    return EXIT_SUCCESS;
}
