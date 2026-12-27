# System headers for SDL's Linux backends

Flight builds SDL 3 from source (sdl3-src 3.4.22). On Linux, SDL's X11, Wayland, GL/EGL, D-Bus and udev backends, and
the audio backends through `../audio-headers`, compile against these headers and load each library at run time
(dlopen). They are here so a build needs no `-dev` package, no `pkg-config` and no `wayland-scanner`: a Linux
machine needs only Haxe, Node with npm, Rust and a C/C++ compiler. No code from these projects is compiled or
linked from this directory.

- `toolchain.cmake`: `lime/tools/flight/build-flight-desktop.mjs` passes it to SDL's CMake build
  (`CMAKE_TOOLCHAIN_FILE`) on Linux. It puts `include/` and `../audio-headers` first on every compile, names
  `pkg-config.mjs` and `wayland-scanner.mjs`, and points each library SDL looks for at its file in `dlopen/`.
- `dlopen/`: one empty linker script per library, named by its soname. SDL takes the soname it loads from the file
  name; its configure checks that link a program link these and need nothing at run time.
- `pkgconfig/`, `pkg-config.mjs`: the `.pc` files SDL asks for, answered by a small pkg-config in Node.
- `wayland-protocols/`: the client headers and glue code `wayland-scanner` 1.23.1 generates from each of SDL's
  protocol files (`SOURCES.sha256` holds the XML hashes). `wayland-scanner.mjs` hands SDL's build the
  pre-generated file for each XML and refuses one it was not generated from. To regenerate:
  `wayland-scanner client-header|private-code < <xml> > <file>`.

Only 64-bit Linux is covered: `dbus/dbus-arch-deps.h` is configured for LP64.

## Sources

Every file is unchanged from the release named, except the generated ones listed under it. Verified 2026-12-27 by
comparing each file with the release archive (sha256 below) and regenerating the generated ones.

### D-Bus 1.16.6 — AFL-2.1 or GPL-2.0-or-later

Archive: https://gitlab.freedesktop.org/dbus/dbus/-/archive/dbus-1.16.6/dbus-dbus-1.16.6.tar.gz (sha256 `823963ad1c6ba0b43e1c239aa2c9d548048a0dc03f9baeb166ecbe1cdf84f7b3`)

Files: `dbus/dbus-address.h`, `dbus/dbus-bus.h`, `dbus/dbus-connection.h`, `dbus/dbus-errors.h`, `dbus/dbus-macros.h`, `dbus/dbus-memory.h`, `dbus/dbus-message.h`, `dbus/dbus-misc.h`, `dbus/dbus-pending-call.h`, `dbus/dbus-protocol.h`, `dbus/dbus-server.h`, `dbus/dbus-shared.h`, `dbus/dbus-signature.h`, `dbus/dbus-syntax.h`, `dbus/dbus-threads.h`, `dbus/dbus-types.h`, `dbus/dbus.h`

Generated: `dbus/dbus-arch-deps.h` from `dbus-arch-deps.h.in`, configured for LP64 Linux (64-bit `long`, 8-byte pointers) and version 1.16.6

### Wayland 1.23.1 — MIT

Archive: https://gitlab.freedesktop.org/wayland/wayland/-/archive/1.23.1/wayland-1.23.1.tar.gz (sha256 `158ec49af498f2558c7fbf7e8b070d010d4e270cc6076003a18a6c813f87e244`)

Files: `wayland-client-core.h`, `wayland-client.h`, `wayland-cursor.h`, `wayland-egl-core.h`, `wayland-egl.h`, `wayland-util.h`

Generated: `wayland-version.h` from `wayland-version.h.in`, version 1.23.1; `wayland-client-protocol.h` `wayland-scanner client-header` 1.23.1 over `protocol/wayland.xml`

### libX11 1.8.12 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libx11/-/archive/libX11-1.8.12/libx11-libX11-1.8.12.tar.gz (sha256 `ea97bead1e8721d9002055970e8ad64ef79ee9dcee8595a3dae2cf5c2192a47f`)

Files: `X11/XKBlib.h`, `X11/Xlib.h`, `X11/Xlibint.h`, `X11/Xresource.h`, `X11/Xutil.h`, `X11/cursorfont.h`

Generated: `X11/XlibConf.h` from `XlibConf.h.in`, with `XTHREADS` and `XUSE_MTSAFE_API` defined

### libXScrnSaver 1.2.3 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libxscrnsaver/-/archive/libXScrnSaver-1.2.3/libxscrnsaver-libXScrnSaver-1.2.3.tar.gz (sha256 `65bd163029b11b2c7a4fbcc3fe8383ff2960ac4f661dcc4cfa4604cb74d60f4d`)

Files: `X11/extensions/scrnsaver.h`

### libXcursor 1.2.3 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libxcursor/-/archive/libXcursor-1.2.3/libxcursor-libXcursor-1.2.3.tar.gz (sha256 `840292e5cdfae8d8b795ba00bcbe620a0de0af6ae1847e142df09dec86a70edc`)

Generated: `X11/Xcursor/Xcursor.h` from `Xcursor.h.in`, with `XCURSOR_LIB_MAJOR` 1, `_MINOR` 2, `_REVISION` 3

### libXext 1.3.4 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libxext/-/archive/libXext-1.3.4/libxext-libXext-1.3.4.tar.gz (sha256 `1a0f56d602100e320e553a799ef3fec626515bbe5e04f376bc44566d71dde288`)

Files: `X11/extensions/XShm.h`, `X11/extensions/Xdbe.h`, `X11/extensions/Xext.h`, `X11/extensions/Xge.h`, `X11/extensions/shape.h`, `X11/extensions/sync.h`

### libXfixes 6.0.0 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libxfixes/-/archive/libXfixes-6.0.0/libxfixes-libXfixes-6.0.0.tar.gz (sha256 `0c409e3bad3953a830ac949f284b2078ceee87d9f6865baa398438f28c2aa165`)

Files: `X11/extensions/Xfixes.h`

### libXi 1.8.2 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libxi/-/archive/libXi-1.8.2/libxi-libXi-1.8.2.tar.gz (sha256 `ae4562071396d41a395b801819270ffc83adb7beb80936e9ba3540d3b8eab469`)

Files: `X11/extensions/XInput.h`, `X11/extensions/XInput2.h`

### libXrandr 1.5.4 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libxrandr/-/archive/libXrandr-1.5.4/libxrandr-libXrandr-1.5.4.tar.gz (sha256 `a1909cbe9ded94187b6420ae8c347153f8278955265cb80a64cdae5501433396`)

Files: `X11/extensions/Xrandr.h`

### libXrender 0.9.12 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libxrender/-/archive/libXrender-0.9.12/libxrender-libXrender-0.9.12.tar.gz (sha256 `470559df9e0e4dbc81d5855d3d364a17e12263600a08217232f8b1f6ef3cddbf`)

Files: `X11/extensions/Xrender.h`

### libXtst 1.2.5 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libxtst/-/archive/libXtst-1.2.5/libxtst-libXtst-1.2.5.tar.gz (sha256 `df40471202bb02cca1bd83c559da45a0b4e6d4eddfad5d2bdf8e9d16141c9f7f`)

Files: `X11/extensions/XTest.h`

### libglvnd 1.7.0 — MIT (Khronos, Mesa)

Archive: https://gitlab.freedesktop.org/glvnd/libglvnd/-/archive/v1.7.0/libglvnd-v1.7.0.tar.gz (sha256 `2b6e15b06aafb4c0b6e2348124808cbd9b291c647299eaaba2e3202f51ff2f3d`)

Files: `GL/gl.h`, `GL/glext.h`, `GL/glx.h`, `GL/glxext.h`, `GLES/gl.h`, `GLES/glext.h`, `GLES/glplatform.h`, `KHR/khrplatform.h`

### libxcb 1.17.0 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/lib/libxcb/-/archive/libxcb-1.17.0/libxcb-libxcb-1.17.0.tar.gz (sha256 `113a6f8f614e037ff03cad218cdcbfe307dfc9d909a842b17276a694476ed639`)

Files: `xcb/xcb.h`

Generated: `xcb/xproto.h` libxcb's `src/c_client.py` over `src/xproto.xml` of xcb-proto 1.17.0 (archive https://gitlab.freedesktop.org/xorg/proto/xcbproto/-/archive/xcb-proto-1.17.0/xcbproto-xcb-proto-1.17.0.tar.gz)

### libxkbcommon 1.7.0 — MIT

Archive: https://github.com/xkbcommon/libxkbcommon/archive/refs/tags/xkbcommon-1.7.0.tar.gz (sha256 `20d5e40dabd927f7a7f4342bebb1e8c7a59241283c978b800ae3bf60394eabc4`)

Files: `xkbcommon/xkbcommon-compat.h`, `xkbcommon/xkbcommon-compose.h`, `xkbcommon/xkbcommon-keysyms.h`, `xkbcommon/xkbcommon-names.h`, `xkbcommon/xkbcommon.h`

### systemd 257.13 (libudev) — LGPL-2.1-or-later

Archive: https://github.com/systemd/systemd/archive/refs/tags/v257.13.tar.gz (sha256 `1eb7d5f9ff8a426ff880a3cded9ce819613ba8003ac5ddde9eca162f14ddabe7`)

Files: `libudev.h`

### xorgproto 2024.1 — MIT/X11

Archive: https://gitlab.freedesktop.org/xorg/proto/xorgproto/-/archive/xorgproto-2024.1/xorgproto-xorgproto-2024.1.tar.gz (sha256 `c92466091663b68d93997eab4f329d0be511cb448a61b61fe74a738f2698b77c`)

Files: `X11/X.h`, `X11/Xatom.h`, `X11/Xdefs.h`, `X11/Xfuncproto.h`, `X11/Xfuncs.h`, `X11/Xmd.h`, `X11/Xosdefs.h`, `X11/Xproto.h`, `X11/Xprotostr.h`, `X11/Xthreads.h`, `X11/extensions/XI.h`, `X11/extensions/XI2.h`, `X11/extensions/XKB.h`, `X11/extensions/XKBstr.h`, `X11/extensions/dbe.h`, `X11/extensions/randr.h`, `X11/extensions/render.h`, `X11/extensions/saver.h`, `X11/extensions/shapeconst.h`, `X11/extensions/shm.h`, `X11/extensions/syncconst.h`, `X11/extensions/xfixeswire.h`, `X11/extensions/xtestconst.h`, `X11/keysym.h`, `X11/keysymdef.h`

`include/xcb/xproto.h` also follows xcb-proto's licence (MIT/X11).

Licences: `licenses/` holds each project's licence file; the GL, GLES and KHR headers carry theirs in the file, and
`licenses/libglvnd-README-licenses.md` is libglvnd's licence section.
