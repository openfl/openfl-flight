"""Minimal XDND drag source for tests: drags text or files onto the X11 window named argv[1], hovering
before it drops, as a real drag does, and serving the data the target asks for.
Usage: xdnd-send.py <window-name> text <text> | files <path>... [--action copy|move|link]"""
import ctypes, ctypes.util, sys, time, subprocess, urllib.parse

X = ctypes.cdll.LoadLibrary(ctypes.util.find_library("X11") or "libX11.so.6")
c_ulong, c_long, c_int = ctypes.c_ulong, ctypes.c_long, ctypes.c_int
X.XOpenDisplay.restype = ctypes.c_void_p
X.XOpenDisplay.argtypes = [ctypes.c_char_p]
X.XInternAtom.restype = c_ulong
X.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, c_int]
X.XDefaultRootWindow.restype = c_ulong
X.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
X.XCreateSimpleWindow.restype = c_ulong
X.XCreateSimpleWindow.argtypes = [ctypes.c_void_p, c_ulong, c_int, c_int, ctypes.c_uint, ctypes.c_uint, ctypes.c_uint, c_ulong, c_ulong]
X.XSetSelectionOwner.argtypes = [ctypes.c_void_p, c_ulong, c_ulong, c_ulong]
X.XSendEvent.argtypes = [ctypes.c_void_p, c_ulong, c_int, c_long, ctypes.c_void_p]
X.XFlush.argtypes = [ctypes.c_void_p]
X.XPending.argtypes = [ctypes.c_void_p]
X.XNextEvent.argtypes = [ctypes.c_void_p, ctypes.c_void_p]
X.XChangeProperty.argtypes = [ctypes.c_void_p, c_ulong, c_ulong, c_ulong, c_int, c_int, ctypes.c_char_p, c_int]
X.XGetAtomName.restype = ctypes.c_char_p
X.XGetAtomName.argtypes = [ctypes.c_void_p, c_ulong]
X.XGetWindowProperty.argtypes = [ctypes.c_void_p, c_ulong, c_ulong, c_long, c_long, c_int, c_ulong, ctypes.POINTER(c_ulong),
                                 ctypes.POINTER(c_int), ctypes.POINTER(c_ulong), ctypes.POINTER(c_ulong), ctypes.POINTER(ctypes.c_void_p)]
X.XTranslateCoordinates.argtypes = [ctypes.c_void_p, c_ulong, c_ulong, c_int, c_int, ctypes.POINTER(c_int), ctypes.POINTER(c_int), ctypes.POINTER(c_ulong)]

class ClientMessage(ctypes.Structure):
    _fields_ = [("type", c_int), ("serial", c_ulong), ("send_event", c_int), ("display", ctypes.c_void_p),
                ("window", c_ulong), ("message_type", c_ulong), ("format", c_int), ("l", c_long * 5)]
class SelectionRequest(ctypes.Structure):
    _fields_ = [("type", c_int), ("serial", c_ulong), ("send_event", c_int), ("display", ctypes.c_void_p),
                ("owner", c_ulong), ("requestor", c_ulong), ("selection", c_ulong), ("target", c_ulong),
                ("property", c_ulong), ("time", c_ulong)]
class Selection(ctypes.Structure):
    _fields_ = [("type", c_int), ("serial", c_ulong), ("send_event", c_int), ("display", ctypes.c_void_p),
                ("requestor", c_ulong), ("selection", c_ulong), ("target", c_ulong), ("property", c_ulong), ("time", c_ulong)]
class XEvent(ctypes.Union):
    _fields_ = [("type", c_int), ("xclient", ClientMessage), ("xselectionrequest", SelectionRequest),
                ("xselection", Selection), ("pad", c_long * 24)]

ClientMessageType, SelectionRequestType, SelectionNotifyType = 33, 30, 31

def main():
    name, kind = sys.argv[1], sys.argv[2]
    args = sys.argv[3:]
    action = "copy"
    if "--action" in args:
        i = args.index("--action"); action = args[i + 1]; del args[i:i + 2]
    dpy = X.XOpenDisplay(None)
    atom = lambda s: X.XInternAtom(dpy, s.encode(), 0)
    root = X.XDefaultRootWindow(dpy)
    out = subprocess.run(["xdotool", "search", "--name", "^" + name + "$"], capture_output=True, text=True).stdout.split()
    if not out: print("no window", name); return 2
    target = int(out[0])
    if kind == "files":
        payload = "".join("file://" + urllib.parse.quote(p) + "\r\n" for p in args).encode()
        types = ["text/uri-list"]
    else:
        payload = args[0].encode("utf-8")
        types = ["text/plain;charset=utf-8", "UTF8_STRING", "text/plain"]
    # Messages go to the window XdndProxy names, when the target has one, as XDND asks
    proxy = target
    kind_ret, fmt, count, left, data = c_ulong(), c_int(), c_ulong(), c_ulong(), ctypes.c_void_p()
    if X.XGetWindowProperty(dpy, target, atom("XdndProxy"), 0, 1, 0, 33, ctypes.byref(kind_ret), ctypes.byref(fmt),
                            ctypes.byref(count), ctypes.byref(left), ctypes.byref(data)) == 0 and count.value and data.value:
        proxy = ctypes.cast(data, ctypes.POINTER(c_ulong))[0]
        print("proxy", hex(proxy))
    src = X.XCreateSimpleWindow(dpy, root, 0, 0, 1, 1, 0, 0, 0)
    X.XSetSelectionOwner(dpy, atom("XdndSelection"), src, 0)
    def send(msg, l):
        ev = XEvent(); ev.xclient.type = ClientMessageType; ev.xclient.window = target
        ev.xclient.message_type = atom(msg); ev.xclient.format = 32
        for i, v in enumerate(l): ev.xclient.l[i] = v
        X.XSendEvent(dpy, proxy, 0, 0, ctypes.byref(ev)); X.XFlush(dpy)
    rx, ry, child = c_int(), c_int(), c_ulong()
    X.XTranslateCoordinates(dpy, target, root, 20, 40, ctypes.byref(rx), ctypes.byref(ry), ctypes.byref(child))
    tatoms = [atom(t) for t in types] + [0, 0, 0]
    send("XdndEnter", [src, 5 << 24, tatoms[0], tatoms[1], tatoms[2]])
    send("XdndPosition", [src, 0, (rx.value << 16) | ry.value, 0, atom("XdndAction" + action.capitalize())])
    ev = XEvent(); deadline = time.time() + 5; status = None; finished = None; dropped = False; drop_at = None
    while time.time() < deadline and finished is None:
        while X.XPending(dpy):
            X.XNextEvent(dpy, ctypes.byref(ev))
            if ev.type == ClientMessageType:
                mt = X.XGetAtomName(dpy, ev.xclient.message_type).decode()
                if mt == "XdndStatus":
                    status = (ev.xclient.l[1] & 1, ev.xclient.l[4])
                    print("status accept=%d action=%s" % (status[0], X.XGetAtomName(dpy, status[1]).decode() if status[1] else "None"))
                    if not dropped:
                        dropped = True
                        if status[0]: drop_at = time.time() + 0.3  # hover, as a real drag does, before dropping
                        else: send("XdndLeave", [src, 0, 0, 0, 0]); finished = (0, 0)
                elif mt == "XdndFinished":
                    finished = (ev.xclient.l[1] & 1, ev.xclient.l[2])
            elif ev.type == SelectionRequestType:
                r = ev.xselectionrequest
                tname = X.XGetAtomName(dpy, r.target).decode()
                prop = r.property or r.target
                X.XChangeProperty(dpy, r.requestor, prop, r.target, 8, 0, payload, len(payload))
                n = XEvent(); n.xselection.type = SelectionNotifyType; n.xselection.requestor = r.requestor
                n.xselection.selection = r.selection; n.xselection.target = r.target; n.xselection.property = prop; n.xselection.time = r.time
                X.XSendEvent(dpy, r.requestor, 0, 0, ctypes.byref(n)); X.XFlush(dpy)
                print("served", tname)
        if drop_at and time.time() >= drop_at:
            drop_at = None
            send("XdndDrop", [src, 0, 0, 0, 0])
        time.sleep(0.01)
    if finished is None: print("no finish"); return 1
    print("finished accepted=%d action=%s" % (finished[0], X.XGetAtomName(dpy, finished[1]).decode() if finished[1] else "None"))
    return 0

sys.exit(main())
