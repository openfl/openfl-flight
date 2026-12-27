# Windows and macOS checklist

lime-flight's tools build Windows and macOS applications through `FlightPlatform`, as they build Linux ones, but
none of these paths has run on a Windows or Mac machine: this sandbox is Linux x64 only, and cross-compiling Flight's
native package would need SDKs that are not installed. This file lists what is written, what is untested, and the
commands that check it on each machine.

## What the code does (2026-12-27)

- `lime build|test|run windows` and `mac` go to `FlightPlatform` (`lime/tools/CommandLineTools.hx`), as `linux` and
  `html5` do. A native build targets the machine the tools run on: Flight's package is built for that machine, so
  `lime build windows` on Linux stops with a message instead of producing a broken application.
- Output layout follows Lime's own platforms:
  - Windows: `Export/windows/bin/<file>.exe` (hxcpp) or `Export/hl/bin/<file>.exe` (HashLink's `hl.exe`), with
    `flight_ffi.dll`, `libhl.dll` and the `.hdll` files beside it, and assets in the same folder.
  - macOS: `Export/macos/bin/<file>.app` (or `Export/hl/bin/<file>.app`), with the executable, `libflight_ffi.dylib`,
    `libhl.dylib` and the `.hdll` files in `Contents/MacOS`, assets in `Contents/Resources`, and an `Info.plist`.
    hxcpp's executable is started by a launcher that puts `Contents/MacOS` on `DYLD_LIBRARY_PATH`.
- `lime.system.System.applicationDirectory` is a bundle's `Contents/Resources` on macOS, as SDL reports it for stock
  Lime, and the asset manifest resolves paths from it, so an application finds its assets wherever it is started from.
- The native cache (`lime/tools/flight/flight-native.mjs`) builds Flight's package for Linux64, LinuxArm64, Mac64,
  MacArm64 and Windows64, flight-hx's platform names, through flight-hx's own `tools/native/build.mjs`.
- HashLink from source (`lime/tools/flight/hashlink-runtime.mjs`): Linux and macOS on x64, with clang or gcc and
  libuv's macOS sources (vendored from 1.52.0). Windows uses `HL_PATH` (`lime config HL_PATH <dir>`) pointing at a
  HashLink 1.15 build with `hl.exe` and `libhl.dll`, because lime/native/hashlink does not carry libuv's Windows
  sources or an MSVC build yet. HashLink is x64 only (its JIT emits x86-64), as in stock Lime; arm64 machines build
  with hxcpp.
- `lime rebuild windows|mac` rebuilds Flight's package when run on that machine.

## Not done

- Windows HashLink from source (MSVC build of libhl, hl.exe and the hdlls).
- Code signing and notarisation: Lime's MacPlatform and WindowsPlatform do these; FlightPlatform does not yet.
- The Windows icon in the executable: FlightPlatform writes `obj/ApplicationMain.ico` as stock does (2026-12-27), but
  does not yet compile the resource script stock's hxcpp build embeds it with. The macOS bundle's `icon.icns` and its
  `CFBundleIconFile` are written.
- `lime deploy` and installers.
- The SDL-only native overlays (gamepad extras, dialogs, native window) compile for the desktop OS through Flight's
  SDL; whether each builds on Windows and macOS is untested.

## Checks to run

Each machine needs Haxe 4.3, Node with npm, Rust (rustup), and the platform's C/C++ compiler: Visual Studio Build
Tools with the C++ workload on Windows, Xcode command line tools on macOS. Then, in a clone with the README's three
`haxelib dev` lines:

1. Preflight: `node lime/tools/flight/flight-toolchain.mjs --preflight` lists nothing missing.
2. Native package: `haxelib run lime rebuild <windows|mac>` builds Flight's package into `lime/.native/<key>`.
   On Apple Silicon it should build MacArm64.
3. Minimal app (any `project.xml` with `<haxelib name="openfl" />` and one text asset):
   - `haxelib run lime test <windows|mac>` (hxcpp) opens a window, and the asset loads.
   - `haxelib run lime test <windows|mac> -hl` does the same on HashLink (x64 only; on Windows set `HL_PATH` first).
   - Start the hxcpp executable from another directory; assets still load. (A HashLink application starts from its
     own folder, where `hl` reads `hlboot.dat`, as with stock Lime.)
4. macOS: `open Export/macos/bin/<file>.app` from Finder works (the bundle runs without the launcher's environment
   only if the dylib is found through the bundle; record what happens).
5. HaxeFlixel: build one demo (`Colors`) with `lime test <windows|mac>`; it draws and takes input.
6. `lime rebuild <windows|mac> -hl` rebuilds HashLink's runtime (macOS) or reports `HL_PATH` (Windows).

Report each step's result and any error text; a failure in step 2 or 3 blocks the rest.
