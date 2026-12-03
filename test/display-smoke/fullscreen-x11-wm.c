#include <X11/Xatom.h>
#include <X11/Xlib.h>
#include <stdio.h>
#include <string.h>

int main(void) {
    Display *display = XOpenDisplay(NULL);
    if (!display) return 1;
    int screen = DefaultScreen(display);
    Window root = RootWindow(display, screen);
    Window support = XCreateSimpleWindow(display, root, 0, 0, 1, 1, 0, 0, 0);
    Atom check = XInternAtom(display, "_NET_SUPPORTING_WM_CHECK", False);
    Atom supported = XInternAtom(display, "_NET_SUPPORTED", False);
    Atom state = XInternAtom(display, "_NET_WM_STATE", False);
    Atom fullscreen = XInternAtom(display, "_NET_WM_STATE_FULLSCREEN", False);
    Atom wm_name = XInternAtom(display, "_NET_WM_NAME", False);
    Atom utf8 = XInternAtom(display, "UTF8_STRING", False);
    Atom atoms[] = {state, fullscreen, wm_name};
    const char *name = "OpenFL X11 fullscreen test";
    XSelectInput(display, root, SubstructureRedirectMask | SubstructureNotifyMask);
    XChangeProperty(display, root, check, XA_WINDOW, 32, PropModeReplace, (unsigned char *)&support, 1);
    XChangeProperty(display, support, check, XA_WINDOW, 32, PropModeReplace, (unsigned char *)&support, 1);
    XChangeProperty(display, support, wm_name, utf8, 8, PropModeReplace, (const unsigned char *)name, strlen(name));
    XChangeProperty(display, root, supported, XA_ATOM, 32, PropModeReplace, (unsigned char *)atoms, 3);
    XSync(display, False);
    puts("READY");
    fflush(stdout);
    XWindowAttributes saved = {0};
    Window current = None;
    for (;;) {
        XEvent event;
        XNextEvent(display, &event);
        switch (event.type) {
        case MapRequest:
            XMapWindow(display, event.xmaprequest.window);
            break;
        case ConfigureRequest: {
            XConfigureRequestEvent request = event.xconfigurerequest;
            XWindowChanges change = { .x = request.x, .y = request.y, .width = request.width,
                .height = request.height, .border_width = request.border_width, .sibling = request.above, .stack_mode = request.detail };
            XConfigureWindow(display, request.window, request.value_mask, &change);
            break;
        }
        case ClientMessage: {
            XClientMessageEvent message = event.xclient;
            if (message.message_type != state || message.data.l[1] != (long)fullscreen) break;
            if (message.data.l[0] == 1 && current == None) {
                current = message.window;
                XGetWindowAttributes(display, current, &saved);
                XMoveResizeWindow(display, current, 0, 0, DisplayWidth(display, screen), DisplayHeight(display, screen));
                XChangeProperty(display, current, state, XA_ATOM, 32, PropModeReplace,
                    (unsigned char *)&fullscreen, 1);
            } else if (message.data.l[0] == 0 && current == message.window) {
                XMoveResizeWindow(display, current, saved.x, saved.y, saved.width, saved.height);
                XChangeProperty(display, current, state, XA_ATOM, 32, PropModeReplace, NULL, 0);
                current = None;
            }
            break;
        }
        }
    }
}
