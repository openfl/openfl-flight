/*
 * Drag and drop on X11 through the XDND protocol, for lime.ui.DragData and Window.dropTarget and doDragDrop.
 * Carried from native-desktop 1.2.2 (MIT): project/src/DragDropLinux.cpp, which Lime 8.4.0-rc.1 uses on Linux,
 * written in C, with the drag's data given as MIME types and bytes, which the Haxe side reads in the clipboard's
 * formats (PNG through lime-flight's own codec, where native-desktop loads gdk-pixbuf). Recorded in
 * agents/flight-gaps.md.
 *
 * This keeps its own connection to the X server, with a hidden window of its own. A target window gets an
 * XdndProxy property naming that window, so sources send their XDND messages here rather than to the host,
 * whose own file drops stop until the proxy is removed. Drags out grab the pointer on this connection, find the
 * XDND window under it, and serve the data from XdndSelection. Everything is polled, by flighthost_dragdrop_next.
 * libX11 is loaded at run time, as Lime loads it.
 */
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include "flighthost_dragdrop.h"

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#if defined(__linux__) && !defined(__ANDROID__)
#include <dlfcn.h>
#include <time.h>

typedef unsigned long Atom;
typedef unsigned long XWindow;

/* Xlib's event layouts, for the events used here */
typedef struct { int type; unsigned long serial; int send_event; void *display; XWindow window; } AnyEvent;
typedef struct { int type; unsigned long serial; int send_event; void *display; XWindow window; Atom message_type; int format; long data[5]; } ClientMessageEvent;
typedef struct { int type; unsigned long serial; int send_event; void *display; XWindow owner; XWindow requestor; Atom selection; Atom target; Atom property; unsigned long time; } SelectionRequestEvent;
typedef struct { int type; unsigned long serial; int send_event; void *display; XWindow requestor; Atom selection; Atom target; Atom property; unsigned long time; } SelectionEvent;
typedef struct { int type; unsigned long serial; int send_event; void *display; XWindow window; XWindow root; XWindow subwindow; unsigned long time; int x, y, x_root, y_root; unsigned int state; unsigned int detail; int same_screen; } PointerEvent;

typedef union {
    int type;
    AnyEvent any;
    ClientMessageEvent client;
    SelectionRequestEvent request;
    SelectionEvent selection;
    PointerEvent pointer;
    long padding[24];
} XEventUnion;

enum {
    KEY_PRESS = 2,
    BUTTON_RELEASE = 5,
    MOTION_NOTIFY = 6,
    SELECTION_REQUEST = 30,
    SELECTION_NOTIFY = 31,
    CLIENT_MESSAGE = 33
};

#define KEY_PRESS_MASK (1L << 0)
#define BUTTON_RELEASE_MASK (1L << 3)
#define POINTER_MOTION_MASK (1L << 6)
#define GRAB_MODE_ASYNC 1
#define PROP_MODE_REPLACE 0
#define XA_ATOM_TYPE ((Atom)4)
#define XA_WINDOW_TYPE ((Atom)33)
#define XDND_VERSION 5

enum { ACTION_NONE = 0, ACTION_COPY = 1, ACTION_MOVE = 2, ACTION_LINK = 4 };
enum { DRAG_ENTER = 1, DRAG_OVER = 2, DRAG_LEAVE = 3, DRAG_DROP = 4, DRAG_COMPLETE = 5 };

static struct {
    int loaded;
    int available;
    void *(*XOpenDisplay)(const char *);
    XWindow (*XDefaultRootWindow)(void *);
    Atom (*XInternAtom)(void *, const char *, int);
    char *(*XGetAtomName)(void *, Atom);
    XWindow (*XCreateSimpleWindow)(void *, XWindow, int, int, unsigned int, unsigned int, unsigned int, unsigned long, unsigned long);
    int (*XChangeProperty)(void *, XWindow, Atom, Atom, int, int, const unsigned char *, int);
    int (*XDeleteProperty)(void *, XWindow, Atom);
    int (*XGetWindowProperty)(void *, XWindow, Atom, long, long, int, Atom, Atom *, int *, unsigned long *, unsigned long *, unsigned char **);
    int (*XFree)(void *);
    int (*XPending)(void *);
    int (*XNextEvent)(void *, XEventUnion *);
    int (*XCheckTypedEvent)(void *, int, XEventUnion *);
    int (*XCheckTypedWindowEvent)(void *, XWindow, int, XEventUnion *);
    int (*XSendEvent)(void *, XWindow, int, long, XEventUnion *);
    int (*XFlush)(void *);
    int (*XConvertSelection)(void *, Atom, Atom, Atom, XWindow, unsigned long);
    int (*XSetSelectionOwner)(void *, Atom, XWindow, unsigned long);
    int (*XQueryPointer)(void *, XWindow, XWindow *, XWindow *, int *, int *, int *, int *, unsigned int *);
    int (*XTranslateCoordinates)(void *, XWindow, XWindow, int, int, int *, int *, XWindow *);
    int (*XGrabPointer)(void *, XWindow, int, unsigned int, int, int, XWindow, unsigned long, unsigned long);
    int (*XUngrabPointer)(void *, unsigned long);
    int (*XGrabKeyboard)(void *, XWindow, int, int, int, unsigned long);
    int (*XUngrabKeyboard)(void *, unsigned long);
    unsigned char (*XKeysymToKeycode)(void *, unsigned long);
} x;

static void *display = NULL;
static XWindow helper = 0;

/* Bytes that grow */
typedef struct { unsigned char *data; size_t length; } Buffer;

static void buffer_set(Buffer *buffer, const unsigned char *data, size_t length)
{
    free(buffer->data);
    buffer->data = length ? (unsigned char *)malloc(length) : NULL;
    buffer->length = buffer->data ? length : 0;
    if (buffer->data) memcpy(buffer->data, data, length);
}

static void buffer_free(Buffer *buffer)
{
    free(buffer->data);
    buffer->data = NULL;
    buffer->length = 0;
}

/* The target windows, with the ids their drags are given */
#define MAX_TARGETS 64
static struct { XWindow window; int id; } targets[MAX_TARGETS];
static int target_count = 0;

static int load(void)
{
    if (x.loaded) return x.available;
    x.loaded = 1;

    void *library = dlopen("libX11.so.6", RTLD_NOW | RTLD_LOCAL);
    if (!library) return 0;

#define FLIGHTHOST_X11(name) *(void **)(&x.name) = dlsym(library, #name); if (!x.name) return 0;
    FLIGHTHOST_X11(XOpenDisplay)
    FLIGHTHOST_X11(XDefaultRootWindow)
    FLIGHTHOST_X11(XInternAtom)
    FLIGHTHOST_X11(XGetAtomName)
    FLIGHTHOST_X11(XCreateSimpleWindow)
    FLIGHTHOST_X11(XChangeProperty)
    FLIGHTHOST_X11(XDeleteProperty)
    FLIGHTHOST_X11(XGetWindowProperty)
    FLIGHTHOST_X11(XFree)
    FLIGHTHOST_X11(XPending)
    FLIGHTHOST_X11(XNextEvent)
    FLIGHTHOST_X11(XCheckTypedEvent)
    FLIGHTHOST_X11(XCheckTypedWindowEvent)
    FLIGHTHOST_X11(XSendEvent)
    FLIGHTHOST_X11(XFlush)
    FLIGHTHOST_X11(XConvertSelection)
    FLIGHTHOST_X11(XSetSelectionOwner)
    FLIGHTHOST_X11(XQueryPointer)
    FLIGHTHOST_X11(XTranslateCoordinates)
    FLIGHTHOST_X11(XGrabPointer)
    FLIGHTHOST_X11(XUngrabPointer)
    FLIGHTHOST_X11(XGrabKeyboard)
    FLIGHTHOST_X11(XUngrabKeyboard)
    FLIGHTHOST_X11(XKeysymToKeycode)
#undef FLIGHTHOST_X11

    /* Wayland sessions run X11 applications through XWayland, which has XDND too */
    display = x.XOpenDisplay(NULL);
    if (!display) return 0;

    XWindow root = x.XDefaultRootWindow(display);
    helper = x.XCreateSimpleWindow(display, root, -10, -10, 1, 1, 0, 0, 0);
    if (!helper) return 0;

    /* The helper is the proxy for every target, so it names itself as XDND asks */
    long version = XDND_VERSION;
    x.XChangeProperty(display, helper, x.XInternAtom(display, "XdndAware", 0), XA_ATOM_TYPE, 32, PROP_MODE_REPLACE, (const unsigned char *)&version, 1);
    x.XChangeProperty(display, helper, x.XInternAtom(display, "XdndProxy", 0), XA_WINDOW_TYPE, 32, PROP_MODE_REPLACE, (const unsigned char *)&helper, 1);
    x.XFlush(display);

    x.available = 1;
    return 1;
}

static Atom get_atom(const char *name)
{
    return x.XInternAtom(display, name, 0);
}

static Atom get_atom_of(const unsigned char *name, int length)
{
    char *text = (char *)malloc((size_t)length + 1);
    if (!text) return 0;
    memcpy(text, name, (size_t)length);
    text[length] = 0;
    Atom atom = get_atom(text);
    free(text);
    return atom;
}

static int atom_is(Atom atom, const char *name)
{
    return atom && atom == get_atom(name);
}

/* A window property, whose format 32 values Xlib hands over as longs */
static int get_property(XWindow window, Atom property, Atom type, Buffer *data, Atom *actual_type)
{
    Atom returned_type = 0;
    int format = 0;
    unsigned long count = 0, remaining = 0;
    unsigned char *bytes = NULL;

    if (x.XGetWindowProperty(display, window, property, 0, 0x7FFFFFFF, 0, type, &returned_type, &format, &count, &remaining, &bytes) != 0) return 0;

    if (bytes)
    {
        size_t size = format == 32 ? count * sizeof(long) : count * (size_t)(format / 8);
        if (data) buffer_set(data, bytes, size);
        x.XFree(bytes);
    }

    if (actual_type) *actual_type = returned_type;
    return returned_type != 0;
}

static void send_client_message(XWindow to, XWindow window, const char *type, long a, long b, long c, long d, long e)
{
    XEventUnion event;
    memset(&event, 0, sizeof(event));
    event.client.type = CLIENT_MESSAGE;
    event.client.display = display;
    event.client.window = window;
    event.client.message_type = get_atom(type);
    event.client.format = 32;
    event.client.data[0] = a;
    event.client.data[1] = b;
    event.client.data[2] = c;
    event.client.data[3] = d;
    event.client.data[4] = e;

    x.XSendEvent(display, to, 0, 0, &event);
    x.XFlush(display);
}

static int action_from_atom(Atom atom)
{
    if (atom_is(atom, "XdndActionCopy")) return ACTION_COPY;
    if (atom_is(atom, "XdndActionMove")) return ACTION_MOVE;
    if (atom_is(atom, "XdndActionLink")) return ACTION_LINK;
    return ACTION_NONE;
}

static Atom atom_from_action(int action)
{
    if (action & ACTION_COPY) return get_atom("XdndActionCopy");
    if (action & ACTION_MOVE) return get_atom("XdndActionMove");
    if (action & ACTION_LINK) return get_atom("XdndActionLink");
    return 0;
}

/* A drag going out */
#define MAX_TYPES 32
static struct {
    int active;
    int dropped;
    int allowed;
    int id;
    int accepted;
    Atom accepted_action;
    Atom types[MAX_TYPES];
    Buffer data[MAX_TYPES];
    int type_count;
    XWindow target;
    XWindow target_proxy;
    int target_version;
    struct timespec dropped_at;
} outgoing;

/* Serves a request for the selection this owns, from a drag out, which may be this application's own target */
static void serve_request(const SelectionRequestEvent *request)
{
    XEventUnion reply;
    memset(&reply, 0, sizeof(reply));
    reply.selection.type = SELECTION_NOTIFY;
    reply.selection.display = display;
    reply.selection.requestor = request->requestor;
    reply.selection.selection = request->selection;
    reply.selection.target = request->target;
    reply.selection.time = request->time;
    reply.selection.property = 0;

    Atom property = request->property ? request->property : request->target;

    if (request->target == get_atom("TARGETS"))
    {
        Atom list[MAX_TYPES + 1];
        int count = 0;
        for (int i = 0; i < outgoing.type_count; i++) list[count++] = outgoing.types[i];
        list[count++] = get_atom("TARGETS");
        x.XChangeProperty(display, request->requestor, property, XA_ATOM_TYPE, 32, PROP_MODE_REPLACE, (const unsigned char *)list, count);
        reply.selection.property = property;
    }
    else
    {
        for (int i = 0; i < outgoing.type_count; i++)
        {
            if (outgoing.types[i] != request->target) continue;
            x.XChangeProperty(display, request->requestor, property, request->target, 8, PROP_MODE_REPLACE, outgoing.data[i].data, (int)outgoing.data[i].length);
            reply.selection.property = property;
            break;
        }
    }

    x.XSendEvent(display, request->requestor, 0, 0, &reply);
    x.XFlush(display);
}

/* A drag coming in */
static struct {
    int active;
    int entered;
    int last_action;
    int allowed;
    XWindow source;
    XWindow target;
    Atom types[MAX_TYPES];
    int type_count;
    int version;
    int x, y;
    unsigned long time;
    /* What was read, as sources may make it for each request */
    Atom cached_types[MAX_TYPES];
    Buffer cached[MAX_TYPES];
    int cached_count;
} incoming;

/* The event given out and what answers it */
enum { AWAIT_NONE = 0, AWAIT_POSITION = 1, AWAIT_DROP = 2 };
static int awaiting = AWAIT_NONE;
static int ready[7];
static int ready_type = 0;

/* Drags out that ended, by id, until they are given out */
#define MAX_COMPLETES 16
static struct { int id; int action; } completes[MAX_COMPLETES];
static int complete_count = 0;

static void clear_cache(void)
{
    for (int i = 0; i < incoming.cached_count; i++) buffer_free(&incoming.cached[i]);
    incoming.cached_count = 0;
}

static int target_id(XWindow window)
{
    for (int i = 0; i < target_count; i++)
        if (targets[i].window == window) return targets[i].id;
    return 0;
}

static void make_ready(int type)
{
    ready_type = type;
    ready[0] = type;
    ready[1] = target_id(incoming.target);
    ready[2] = incoming.x;
    ready[3] = incoming.y;
    ready[4] = incoming.allowed;
    ready[5] = 0;
    ready[6] = 0;
}

static int offered(Atom type)
{
    for (int i = 0; i < incoming.type_count; i++)
        if (incoming.types[i] == type) return 1;
    return 0;
}

/*
 * Asks the source for the selection as type and waits for it, serving this connection's own requests meanwhile,
 * as a drag from this application to itself needs
 */
static Buffer *convert(Atom type)
{
    if (!offered(type)) return NULL;

    for (int i = 0; i < incoming.cached_count; i++)
        if (incoming.cached_types[i] == type) return &incoming.cached[i];
    if (incoming.cached_count >= MAX_TYPES) return NULL;

    Atom property = get_atom("FLIGHTHOST_DRAG");
    x.XConvertSelection(display, get_atom("XdndSelection"), type, property, helper, incoming.time);
    x.XFlush(display);

    for (int i = 0; i < 400; i++)
    {
        XEventUnion event;

        while (x.XCheckTypedEvent(display, SELECTION_REQUEST, &event)) serve_request(&event.request);

        if (x.XCheckTypedWindowEvent(display, helper, SELECTION_NOTIFY, &event))
        {
            if (event.selection.property == 0) return NULL;

            Buffer data = {NULL, 0};
            Atom actual_type = 0;
            get_property(helper, property, 0, &data, &actual_type);
            x.XDeleteProperty(display, helper, property);

            /* Large transfers in parts are not read */
            if (actual_type == get_atom("INCR"))
            {
                buffer_free(&data);
                return NULL;
            }

            int slot = incoming.cached_count++;
            incoming.cached_types[slot] = type;
            incoming.cached[slot] = data;
            return &incoming.cached[slot];
        }

        struct timespec wait = {0, 5000000};
        nanosleep(&wait, NULL);
    }

    return NULL;
}

static void handle_incoming(const ClientMessageEvent *message)
{
    Atom type = message->message_type;

    if (atom_is(type, "XdndEnter"))
    {
        incoming.active = 1;
        incoming.entered = 0;
        incoming.last_action = 0;
        incoming.source = (XWindow)message->data[0];
        incoming.target = message->window;
        incoming.version = (int)((unsigned long)message->data[1] >> 24);
        incoming.type_count = 0;
        clear_cache();

        if (message->data[1] & 1)
        {
            Buffer list = {NULL, 0};
            get_property(incoming.source, get_atom("XdndTypeList"), XA_ATOM_TYPE, &list, NULL);
            for (size_t i = 0; i + sizeof(long) <= list.length && incoming.type_count < MAX_TYPES; i += sizeof(long))
                incoming.types[incoming.type_count++] = *(const unsigned long *)(list.data + i);
            buffer_free(&list);
        }
        else
        {
            for (int i = 2; i < 5; i++)
                if (message->data[i]) incoming.types[incoming.type_count++] = (Atom)message->data[i];
        }
    }
    else if (atom_is(type, "XdndPosition") && incoming.active)
    {
        int root_x = (int)(((unsigned long)message->data[2] >> 16) & 0xFFFF);
        int root_y = (int)((unsigned long)message->data[2] & 0xFFFF);
        XWindow child = 0;
        x.XTranslateCoordinates(display, x.XDefaultRootWindow(display), incoming.target, root_x, root_y, &incoming.x, &incoming.y, &child);

        incoming.allowed = action_from_atom((Atom)message->data[4]);

        /* XdndActionAsk lists what the source offers */
        if (incoming.allowed == ACTION_NONE)
        {
            Buffer list = {NULL, 0};
            get_property(incoming.source, get_atom("XdndActionList"), XA_ATOM_TYPE, &list, NULL);
            for (size_t i = 0; i + sizeof(long) <= list.length; i += sizeof(long))
                incoming.allowed |= action_from_atom(*(const unsigned long *)(list.data + i));
            buffer_free(&list);
            if (incoming.allowed == ACTION_NONE) incoming.allowed = ACTION_COPY;
        }

        incoming.time = (unsigned long)message->data[3];
        make_ready(incoming.entered ? DRAG_OVER : DRAG_ENTER);
        incoming.entered = 1;
        awaiting = AWAIT_POSITION;
    }
    else if (atom_is(type, "XdndLeave") && incoming.active)
    {
        if (incoming.entered) make_ready(DRAG_LEAVE);
        incoming.active = 0;
    }
    else if (atom_is(type, "XdndDrop") && incoming.active)
    {
        if (incoming.last_action)
        {
            incoming.time = (unsigned long)message->data[2];
            make_ready(DRAG_DROP);
            awaiting = AWAIT_DROP;
        }
        else
        {
            send_client_message(incoming.source, incoming.source, "XdndFinished", (long)incoming.target, 0, 0, 0, 0);
            incoming.active = 0;
            if (incoming.entered) make_ready(DRAG_LEAVE);
        }
    }
}

/*
 * The XDND window under the pointer, as a source finds it: the first window down from the root with XdndAware,
 * and the window its XdndProxy names
 */
static XWindow find_target(XWindow *proxy, int *version)
{
    XWindow window = x.XDefaultRootWindow(display);
    Atom aware = get_atom("XdndAware");

    for (int depth = 0; depth < 32; depth++)
    {
        XWindow root = 0, child = 0;
        int rx, ry, wx, wy;
        unsigned int mask;
        if (!x.XQueryPointer(display, window, &root, &child, &rx, &ry, &wx, &wy, &mask) || !child) return 0;
        window = child;

        Buffer data = {NULL, 0};

        if (get_property(window, aware, XA_ATOM_TYPE, &data, NULL) && data.length >= sizeof(long))
        {
            *version = (int)*(const unsigned long *)data.data;
            *proxy = window;
            buffer_free(&data);

            Buffer named = {NULL, 0};
            if (get_property(window, get_atom("XdndProxy"), XA_WINDOW_TYPE, &named, NULL) && named.length >= sizeof(long))
                *proxy = (XWindow)*(const unsigned long *)named.data;
            buffer_free(&named);
            return window;
        }

        buffer_free(&data);
    }

    return 0;
}

static void finish_outgoing(int action)
{
    x.XUngrabPointer(display, 0);
    x.XUngrabKeyboard(display, 0);
    x.XFlush(display);
    outgoing.active = 0;

    if (complete_count < MAX_COMPLETES)
    {
        completes[complete_count].id = outgoing.id;
        completes[complete_count].action = action;
        complete_count++;
    }
}

static void move_outgoing(int root_x, int root_y, unsigned long time)
{
    XWindow proxy = 0;
    int version = 0;
    XWindow target = find_target(&proxy, &version);

    if (target != outgoing.target)
    {
        if (outgoing.target) send_client_message(outgoing.target_proxy, outgoing.target, "XdndLeave", (long)helper, 0, 0, 0, 0);

        outgoing.target = target;
        outgoing.target_proxy = proxy;
        outgoing.target_version = version < XDND_VERSION ? version : XDND_VERSION;
        outgoing.accepted = 0;

        if (target)
        {
            long types[3] = {0, 0, 0};
            for (int i = 0; i < outgoing.type_count && i < 3; i++) types[i] = (long)outgoing.types[i];
            long flags = ((long)outgoing.target_version << 24) | (outgoing.type_count > 3 ? 1 : 0);
            send_client_message(proxy, target, "XdndEnter", (long)helper, flags, types[0], types[1], types[2]);
        }
    }

    if (target)
    {
        Atom action = atom_from_action(outgoing.allowed);
        send_client_message(outgoing.target_proxy, target, "XdndPosition", (long)helper, 0, ((long)root_x << 16) | (root_y & 0xFFFF), (long)time, (long)action);
    }
}

static void handle_outgoing(const XEventUnion *event)
{
    if (event->type == MOTION_NOTIFY)
    {
        move_outgoing(event->pointer.x_root, event->pointer.y_root, event->pointer.time);
    }
    else if (event->type == BUTTON_RELEASE)
    {
        if (outgoing.target && outgoing.accepted)
        {
            send_client_message(outgoing.target_proxy, outgoing.target, "XdndDrop", (long)helper, 0, (long)event->pointer.time, 0, 0);
            outgoing.dropped = 1;
            clock_gettime(CLOCK_MONOTONIC, &outgoing.dropped_at);
            x.XUngrabPointer(display, 0);
            x.XUngrabKeyboard(display, 0);
            x.XFlush(display);
        }
        else
        {
            if (outgoing.target) send_client_message(outgoing.target_proxy, outgoing.target, "XdndLeave", (long)helper, 0, 0, 0, 0);
            finish_outgoing(ACTION_NONE);
        }
    }
    else if (event->type == KEY_PRESS && event->pointer.detail == x.XKeysymToKeycode(display, 0xFF1B))
    {
        /* Escape */
        if (outgoing.target) send_client_message(outgoing.target_proxy, outgoing.target, "XdndLeave", (long)helper, 0, 0, 0, 0);
        finish_outgoing(ACTION_NONE);
    }
}

int flighthost_dragdrop_is_supported(void)
{
    return load();
}

int flighthost_dragdrop_set_target(double window, int id, int enabled)
{
    XWindow handle = (XWindow)(uintptr_t)window;
    if (!handle || !load()) return 0;

    Atom proxy = get_atom("XdndProxy");
    int found = -1;
    for (int i = 0; i < target_count; i++)
        if (targets[i].window == handle) found = i;

    if (enabled)
    {
        if (found < 0)
        {
            if (target_count >= MAX_TARGETS) return 0;
            found = target_count++;
        }

        /* Sources send XDND messages for the window to the helper instead */
        x.XChangeProperty(display, handle, proxy, XA_WINDOW_TYPE, 32, PROP_MODE_REPLACE, (const unsigned char *)&helper, 1);

        long version = XDND_VERSION;
        x.XChangeProperty(display, handle, get_atom("XdndAware"), XA_ATOM_TYPE, 32, PROP_MODE_REPLACE, (const unsigned char *)&version, 1);
        targets[found].window = handle;
        targets[found].id = id;
    }
    else
    {
        x.XDeleteProperty(display, handle, proxy);
        if (found >= 0) targets[found] = targets[--target_count];
    }

    x.XFlush(display);
    return 1;
}

static uint32_t read_u32(const unsigned char *data)
{
    return (uint32_t)data[0] | ((uint32_t)data[1] << 8) | ((uint32_t)data[2] << 16) | ((uint32_t)data[3] << 24);
}

int flighthost_dragdrop_start(double window, double host_display, const unsigned char *items, int length, int allowed, int id)
{
    if (!window || !load() || outgoing.active) return 0;

    for (int i = 0; i < outgoing.type_count; i++) buffer_free(&outgoing.data[i]);
    outgoing.type_count = 0;

    size_t offset = 0, size = length > 0 ? (size_t)length : 0;

    while (items && offset + 4 <= size && outgoing.type_count < MAX_TYPES)
    {
        uint32_t type_length = read_u32(items + offset);
        offset += 4;
        if (offset + type_length + 4 > size) break;
        Atom type = get_atom_of(items + offset, (int)type_length);
        offset += type_length;
        uint32_t data_length = read_u32(items + offset);
        offset += 4;
        if (offset + data_length > size) break;

        int slot = outgoing.type_count++;
        outgoing.types[slot] = type;
        outgoing.data[slot].data = NULL;
        outgoing.data[slot].length = 0;
        buffer_set(&outgoing.data[slot], items + offset, data_length);
        offset += data_length;
    }

    if (outgoing.type_count == 0) return 0;

    x.XChangeProperty(display, helper, get_atom("XdndTypeList"), XA_ATOM_TYPE, 32, PROP_MODE_REPLACE, (const unsigned char *)outgoing.types, outgoing.type_count);

    /* The host holds the pointer while its button is down, and lets it go so this connection can follow it */
    void *host = (void *)(uintptr_t)host_display;
    if (host)
    {
        x.XUngrabPointer(host, 0);
        x.XFlush(host);
    }

    XWindow root = x.XDefaultRootWindow(display);

    if (x.XGrabPointer(display, root, 0, (unsigned int)(BUTTON_RELEASE_MASK | POINTER_MOTION_MASK), GRAB_MODE_ASYNC, GRAB_MODE_ASYNC, 0, 0, 0) != 0) return 0;
    x.XGrabKeyboard(display, root, 0, GRAB_MODE_ASYNC, GRAB_MODE_ASYNC, 0);
    x.XSetSelectionOwner(display, get_atom("XdndSelection"), helper, 0);

    outgoing.active = 1;
    outgoing.dropped = 0;
    outgoing.allowed = allowed ? allowed : ACTION_COPY;
    outgoing.id = id;
    outgoing.accepted = 0;
    outgoing.accepted_action = 0;
    outgoing.target = 0;
    outgoing.target_proxy = 0;

    XWindow root_return = 0, child = 0;
    int root_x = 0, root_y = 0, window_x, window_y;
    unsigned int mask = 0;
    x.XQueryPointer(display, root, &root_return, &child, &root_x, &root_y, &window_x, &window_y, &mask);
    move_outgoing(root_x, root_y, 0);

    /* X11 shows the pointer's own cursor while dragging; an image is not drawn here */
    return -1;
}

void flighthost_dragdrop_respond(int action)
{
    if (!x.available) return;

    if (awaiting == AWAIT_POSITION)
    {
        incoming.last_action = action;
        /* Accepted or not, and more positions wanted while it moves */
        send_client_message(incoming.source, incoming.source, "XdndStatus", (long)incoming.target, (action ? 1 : 0) | 2, 0, 0, (long)atom_from_action(action));
    }
    else if (awaiting == AWAIT_DROP)
    {
        send_client_message(incoming.source, incoming.source, "XdndFinished", (long)incoming.target, action ? 1 : 0, (long)atom_from_action(action), 0, 0);
        incoming.active = 0;
    }

    awaiting = AWAIT_NONE;
}

int flighthost_dragdrop_next(unsigned char *bytes)
{
    int *out = (int *)bytes;
    if (!x.available || !out) return 0;

    /* An event given out and left unanswered is refused */
    if (awaiting != AWAIT_NONE) flighthost_dragdrop_respond(ACTION_NONE);
    ready_type = 0;

    for (;;)
    {
        if (complete_count > 0)
        {
            memset(out, 0, sizeof(int) * 7);
            out[0] = DRAG_COMPLETE;
            out[5] = completes[0].id;
            out[6] = completes[0].action;
            complete_count--;
            memmove(completes, completes + 1, sizeof(completes[0]) * (size_t)complete_count);
            return DRAG_COMPLETE;
        }

        if (ready_type)
        {
            memcpy(out, ready, sizeof(ready));
            return ready_type;
        }

        /* A target that never finishes ends the drag after a while */
        if (outgoing.active && outgoing.dropped)
        {
            struct timespec now;
            clock_gettime(CLOCK_MONOTONIC, &now);
            if (now.tv_sec - outgoing.dropped_at.tv_sec > 5)
            {
                finish_outgoing(outgoing.accepted ? action_from_atom(outgoing.accepted_action) : ACTION_NONE);
                continue;
            }
        }

        if (x.XPending(display) <= 0) return 0;

        XEventUnion event;
        x.XNextEvent(display, &event);

        switch (event.type)
        {
            case CLIENT_MESSAGE:
            {
                Atom type = event.client.message_type;

                if (atom_is(type, "XdndStatus") && outgoing.active && (XWindow)event.client.data[0] == outgoing.target)
                {
                    outgoing.accepted = (event.client.data[1] & 1) ? 1 : 0;
                    outgoing.accepted_action = (Atom)event.client.data[4];
                }
                else if (atom_is(type, "XdndFinished") && outgoing.active && outgoing.dropped)
                {
                    int accepted = outgoing.target_version < 5 || (event.client.data[1] & 1);
                    Atom action = outgoing.target_version >= 5 ? (Atom)event.client.data[2] : outgoing.accepted_action;
                    int taken = action_from_atom(action);
                    finish_outgoing(accepted ? (taken ? taken : ACTION_COPY) : ACTION_NONE);
                }
                else
                {
                    handle_incoming(&event.client);
                }
                break;
            }

            case SELECTION_REQUEST:
                serve_request(&event.request);
                break;

            case MOTION_NOTIFY:
            case BUTTON_RELEASE:
            case KEY_PRESS:
                if (outgoing.active && !outgoing.dropped) handle_outgoing(&event);
                break;

            default:
                break;
        }
    }
}

int flighthost_dragdrop_offers(const unsigned char *type, int length)
{
    if (!x.available || !incoming.active || !type || length <= 0) return 0;
    return offered(get_atom_of(type, length));
}

int flighthost_dragdrop_get(const unsigned char *type, int length, unsigned char *dest, int capacity)
{
    if (!x.available || !incoming.active || !type || length <= 0) return -1;
    Buffer *data = convert(get_atom_of(type, length));
    if (!data) return -1;
    if (dest && capacity >= 0 && data->length <= (size_t)capacity && data->length > 0) memcpy(dest, data->data, data->length);
    return (int)data->length;
}

#else

int flighthost_dragdrop_is_supported(void) { return 0; }
int flighthost_dragdrop_set_target(double window, int id, int enabled) { (void)window; (void)id; (void)enabled; return 0; }
int flighthost_dragdrop_start(double window, double display, const unsigned char *items, int length, int allowed, int id)
{
    (void)window; (void)display; (void)items; (void)length; (void)allowed; (void)id;
    return 0;
}
int flighthost_dragdrop_next(unsigned char *out) { (void)out; return 0; }
void flighthost_dragdrop_respond(int action) { (void)action; }
int flighthost_dragdrop_offers(const unsigned char *type, int length) { (void)type; (void)length; return 0; }
int flighthost_dragdrop_get(const unsigned char *type, int length, unsigned char *dest, int capacity)
{
    (void)type; (void)length; (void)dest; (void)capacity;
    return -1;
}

#endif

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_dragdrop_##name
#include <hl.h>

HL_PRIM bool HL_NAME(is_supported_hl)(void) { return flighthost_dragdrop_is_supported() != 0; }
DEFINE_PRIM_WITH_NAME(_BOOL, is_supported_hl, _NO_ARG, is_supported);
HL_PRIM bool HL_NAME(set_target_hl)(double window, int id, bool enabled) { return flighthost_dragdrop_set_target(window, id, enabled) != 0; }
DEFINE_PRIM_WITH_NAME(_BOOL, set_target_hl, _F64 _I32 _BOOL, set_target);
HL_PRIM int HL_NAME(start_hl)(double window, double display, vbyte *items, int length, int allowed, int id)
{
    return flighthost_dragdrop_start(window, display, items, length, allowed, id);
}
DEFINE_PRIM_WITH_NAME(_I32, start_hl, _F64 _F64 _BYTES _I32 _I32 _I32, start);
HL_PRIM int HL_NAME(next_hl)(vbyte *out) { return flighthost_dragdrop_next(out); }
DEFINE_PRIM_WITH_NAME(_I32, next_hl, _BYTES, next);
HL_PRIM void HL_NAME(respond_hl)(int action) { flighthost_dragdrop_respond(action); }
DEFINE_PRIM_WITH_NAME(_VOID, respond_hl, _I32, respond);
HL_PRIM bool HL_NAME(offers_hl)(vbyte *type, int length) { return flighthost_dragdrop_offers(type, length) != 0; }
DEFINE_PRIM_WITH_NAME(_BOOL, offers_hl, _BYTES _I32, offers);
HL_PRIM int HL_NAME(get_hl)(vbyte *type, int length, vbyte *dest, int capacity) { return flighthost_dragdrop_get(type, length, dest, capacity); }
DEFINE_PRIM_WITH_NAME(_I32, get_hl, _BYTES _I32 _BYTES _I32, get);
#endif
