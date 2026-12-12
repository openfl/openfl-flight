#include <X11/Xatom.h>
#include <X11/Xlib.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    Display *display = XOpenDisplay(NULL);
    if (!display) return 3;
    Window window = strtoul(argv[1], NULL, 0);
    const char *action = argv[2];
    Atom state = XInternAtom(display, "_NET_WM_STATE", False);
    Atom horizontal = XInternAtom(display, "_NET_WM_STATE_MAXIMIZED_HORZ", False);
    Atom vertical = XInternAtom(display, "_NET_WM_STATE_MAXIMIZED_VERT", False);
    Atom hidden = XInternAtom(display, "_NET_WM_STATE_HIDDEN", False);

    if (strcmp(action, "unmap") == 0) {
        XUnmapWindow(display, window);
    } else if (strcmp(action, "map") == 0) {
        XMapWindow(display, window);
    } else if (strcmp(action, "expose") == 0) {
        XClearArea(display, window, 0, 0, 0, 0, True);
    } else if (strcmp(action, "maximize") == 0) {
        Atom modes[] = {horizontal, vertical};
        XChangeProperty(display, window, state, XA_ATOM, 32, PropModeReplace, (unsigned char *)modes, 2);
        XMoveResizeWindow(display, window, 0, 0, 400, 300);
    } else if (strcmp(action, "normalize") == 0) {
        XDeleteProperty(display, window, state);
        XMoveResizeWindow(display, window, 50, 50, 150, 90);
    } else if (strcmp(action, "minimize") == 0) {
        XChangeProperty(display, window, state, XA_ATOM, 32, PropModeReplace, (unsigned char *)&hidden, 1);
        XUnmapWindow(display, window);
    } else if (strcmp(action, "restore") == 0) {
        XDeleteProperty(display, window, state);
        XMapWindow(display, window);
    } else if (strcmp(action, "reparent") == 0) {
        Window root = DefaultRootWindow(display);
        Window frame = XCreateSimpleWindow(display, root, 44, 44, 162, 102, 0, 0, 0);
        XMapWindow(display, frame);
        XAddToSaveSet(display, window);
        XReparentWindow(display, window, frame, 6, 6);
        XSync(display, False);
        struct timespec delay = {0, 220000000};
        nanosleep(&delay, NULL);
        XReparentWindow(display, window, root, 50, 50);
        XRemoveFromSaveSet(display, window);
        XDestroyWindow(display, frame);
    } else {
        XCloseDisplay(display);
        return 4;
    }
    XSync(display, False);
    XCloseDisplay(display);
    return 0;
}
