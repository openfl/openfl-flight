#!/usr/bin/env python3
"""Names the run-time packages the Lime unit gate needs, before it builds anything.

The committed stock results (stock/lime-8.4.0-<target>.log) were recorded with these packages installed, so stock
decoded the test videos, opened the web view and read window properties. Without them lime-flight takes the
no-decoder and no-engine paths, its cases skip, and the comparison reports them as stock-passing cases that reported
nothing. This check says which package is missing instead.

Libraries are loaded with the real dynamic loader (not ldconfig -p, whose cache can be stale), and GStreamer is asked
for each element the video backend and the test videos need. Package names are Debian's and Ubuntu's.

  python3 test/harness/lime/check-runtime-packages.py
"""
import ctypes
import shutil
import sys

LIBRARIES = [
    ("libgstreamer-1.0.so.0", "libgstreamer1.0-0"),
    ("libgstapp-1.0.so.0", "libgstreamer-plugins-base1.0-0"),
    ("libgstvideo-1.0.so.0", "libgstreamer-plugins-base1.0-0"),
    ("libwebkit2gtk-4.1.so.0", "libwebkit2gtk-4.1-0"),
]
# The video backend builds uridecodebin ! videoconvert ! appsink; the test videos are H.264 in MP4 and VP8/VP9 in WebM
ELEMENTS = [
    ("uridecodebin", "gstreamer1.0-plugins-base"),
    ("videoconvert", "gstreamer1.0-plugins-base"),
    ("appsink", "gstreamer1.0-plugins-base"),
    ("qtdemux", "gstreamer1.0-plugins-good"),
    ("matroskademux", "gstreamer1.0-plugins-good"),
    ("avdec_h264", "gstreamer1.0-libav"),
]
# WindowCompositorTest reads window properties with xprop; lime opens URLs and files with xdg-open
TOOLS = [
    ("xprop", "x11-utils"),
    ("xdg-open", "xdg-utils"),
]

missing = []
loaded = {}
for name, package in LIBRARIES:
    try:
        loaded[name] = ctypes.CDLL(name)
    except OSError as error:
        missing.append((package, f"{name} does not load ({error})"))

gst = loaded.get("libgstreamer-1.0.so.0")
if gst is not None:
    gst.gst_init_check.restype = ctypes.c_int
    gst.gst_init_check.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
    gst.gst_element_factory_find.restype = ctypes.c_void_p
    gst.gst_element_factory_find.argtypes = [ctypes.c_char_p]
    if not gst.gst_init_check(None, None, None):
        missing.append(("libgstreamer1.0-0", "GStreamer did not initialise"))
    else:
        for element, package in ELEMENTS:
            if not gst.gst_element_factory_find(element.encode()):
                missing.append((package, f"GStreamer has no {element} element"))

for tool, package in TOOLS:
    if shutil.which(tool) is None:
        missing.append((package, f"{tool} is not on PATH"))

if missing:
    print("The Lime unit gate needs run-time packages that are missing here; without them its video, web view and "
          "window cases skip and are reported as mismatches:", file=sys.stderr)
    for package, reason in missing:
        print(f"  {package}: {reason}", file=sys.stderr)
    packages = " ".join(dict.fromkeys(package for package, _ in missing))
    print(f"Install them (for example: sudo apt-get install {packages}), then run the gate again.", file=sys.stderr)
    sys.exit(3)
print("PASS Lime unit run-time packages (GStreamer with plugins base, good and libav; WebKitGTK 4.1; x11-utils; "
      "xdg-utils)")
