# Display smoke test

The HTML5 check builds the standard Haxe OpenFL application with Lime 8.3.2
and the legacy Flight `d08b491` haxelib. Use an isolated haxelib registry
with this repository registered as `openfl`.

From the repository root:

```sh
(cd test/display-smoke && haxelib run lime build html5 -debug)
python3 -m http.server 8765 --bind 127.0.0.1 --directory build/display-smoke/html5/bin
```

In another shell, run the probe with Node 22+ and Chromium on `PATH`:

```sh
node test/display-smoke/check-browser.mjs http://127.0.0.1:8765/index.html
node test/display-smoke/check-browser.mjs http://127.0.0.1:8765/index.html --canvas
```

Set `CHROMIUM` to select a Chromium executable. The probe checks one
composited pixel each from the Graphics rectangle, Bitmap and Stage
background. It sends browser mouse input through DevTools and checks that the
OpenFL listener receives the event with the expected target and coordinates.

For cached and filtered WebGL render callbacks, build the shared probe with a
pinned Flight package and serve its output directory:

```sh
node lime/tools/flight/build-flight-app.mjs web build/flight-desktop test/display-smoke/src NativeCachedRenderEventProbe build/cached-render/web
python3 -m http.server 8765 --bind 127.0.0.1 --directory build/cached-render/web
```

Run `node test/display-smoke/check-browser.mjs http://127.0.0.1:8765/index.html --cached-render-event`
in another shell. The probe compares callback order, cache projection, and the
128 × 64 image against the guarded OpenFL reference.

## Native Winit frame probe

Install the pinned Flight desktop haxelib in an isolated registry. From the
repository root, compile the standalone probe for HL and hxcpp:

```sh
mkdir -p build/display-smoke/hl
haxe -cp openfl/src -cp test/display-smoke/src -lib flight -D openfl_flight_native_host \
  -main NativeDisplayFrameSmoke -hl build/display-smoke/hl/NativeDisplayFrameSmoke.hl
haxe -cp openfl/src -cp test/display-smoke/src -lib flight -D openfl_flight_native_host \
  -main NativeDisplayFrameSmoke -cpp build/display-smoke/cpp
```

On Linux, the runner needs Xvfb, xauth, xdotool, ImageMagick and a Vulkan
driver. Run each probe under its own X server:

```sh
env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET LD_LIBRARY_PATH="$PWD/build/display-smoke/hl" \
  xvfb-run -a test/display-smoke/check-native.sh hl build/display-smoke/hl/NativeDisplayFrameSmoke.hl
env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET \
  xvfb-run -a test/display-smoke/check-native.sh build/display-smoke/cpp/NativeDisplayFrameSmoke
```

The probe builds a Flight scene with explicitly owned bitmap-backed nodes,
presents it through the Winit host, and checks mouse ingress through Flight's
input state. The runner verifies the compositor pixels. This exercises the
native host and frame path independently of OpenFL Stage, Graphics and Bitmap.

## SDL and Winit pointer probe

The desktop package layers this repository's pointer, Scene2D root, and
window geometry bindings onto the pinned Flight-hx checkout. Build it using
the HashLink SDK headers that match the runtime:

```sh
node lime/tools/flight/build-flight-desktop.mjs /path/to/flight-hx /path/to/hashlink/src build/flight-desktop
node lime/tools/flight/build-flight-app.mjs hl build/flight-desktop test/display-smoke/src NativeDesktopPointerSmoke build/pointer/hl
node lime/tools/flight/build-flight-app.mjs cpp build/flight-desktop test/display-smoke/src NativeDesktopPointerSmoke build/pointer/cpp
```

The desktop SDK build generates the bindings and stages the package with
Cargo's `dev` profile. The pinned desktop patches set `flight-ffi` to
optimization level 2. They set `flight-bitmap`, `serde_json`, `nanomp3`,
`nanomp3-core`, `flight-host-text`, `flight-textlayout`, `rustybuzz`,
`ttf-parser`, and `tiny-skia` to level 3. The profile enables debug
assertions. The build defaults to `CARGO_INCREMENTAL=0` and, on Unix,
`CARGO_PROFILE_DEV_DEBUG=0` to keep the temporary Cargo tree smaller.
Explicit Cargo environment overrides take precedence.

Measure the shared library from the extracted SDK. On Linux, verify that
the app loads the staged `libflight_ffi.so` beside its executable and that
its SHA-256 matches `native/artifacts/Linux64.json` in the package. The
FlxEffectSprite audit reproduced that packaged library byte for byte by
applying the staging command, `strip -S`, to the producer library. The
producer and package therefore used the same compiled profile. The timing
spread occurred across separate run series. Interleave producer and
package runs with the same executable, CPU affinity, and fixture when
comparing their timing.

Native builds share the immutable SDK runtime files with hardlinks on the
same filesystem and copy them when hardlinks would cross filesystems.
Lime uses the same staging helper during project update and final
deployment so a rebuild replaces the application's runtime entry without
writing through the link to the SDK.

The integration gate runs `check-native.sh` on both outputs under Xvfb with
`OPENFL_FLIGHT_TEST_BACKEND=sdl` and `OPENFL_FLIGHT_TEST_BACKEND=winit`. It
verifies the pixels rendered from the owned Scene2D root after a native
window resize. It checks that physical motion, press, release, and one wheel
detent reach the binding with the expected local coordinates.

The public Stage input gate also reads the displayed X11 cursor after
pointer and keyboard input. Its helper requires a C compiler with the X11
and XFixes headers and libraries.

The public Stage pixel checks exercise inherited and explicit Bitmap shaders
on SDL and Winit. The shared WebGL appearance probe also checks a custom
vertex shader, a second bitmap sampler, and changes to the parent shader.

## Scale9 triangle paint smoke

Build `StageScale9TriangleOverlapProbe` with `lime/tools/flight/build-flight-app.mjs`.
Run `check-browser.mjs` with `--scale9-triangle-paint` and the served URL.
Use `?canvas` for the Canvas route and `?webgl` for WebGL. Run the native
probe under Xvfb with `check-native-scale9-triangles.sh` on SDL and Winit.

```sh
OPENFL_FLIGHT_TEST_BACKEND=winit xvfb-run -a test/display-smoke/check-native-scale9-triangles.sh \
  hl build/scale9-triangle/hl/app.hl
```

The fixture records guarded OpenFL Canvas and Cairo pixels for overlapping
faces, UVT, texture wrapping, and the extent of a nonrepeating texture.
The native capture also samples both axes at exact texel boundaries and the
shared edge between two translucent textured faces.

## Scale9 gradient stroke smoke

Build `StageScale9GradientStrokeProbe` with `lime/tools/flight/build-flight-app.mjs`.
Run `check-browser.mjs` with the served URL and `--scale9-gradient-strokes`.
Use `?canvas` and `?webgl` to select the browser render context.
Run the native probe with `check-native-scale9-triangles.sh --gradient-strokes`
under Xvfb on SDL and Winit.

The fixture covers linear and radial padded strokes, linear repeat and
rotated reflect strokes, and the bevel join at the first rectangle corner.

## Scale9 bitmap stroke smoke

Build `StageScale9BitmapStrokeProbe` with `lime/tools/flight/build-flight-app.mjs`.
Run `check-browser.mjs` with the served URL and `--scale9-bitmap-strokes`.
Use `?canvas` and `?webgl` to select the browser render context.
Run the native probe with `check-native-scale9-triangles.sh --bitmap-strokes`
under Xvfb on SDL and Winit. The fixture covers translated bitmap strokes,
repeat and edge handling, drawing bounds away from the origin, multiple
contours, paint changes, and copied graphics whose drawing bounds grow
between frames. It samples bitmap stroke placement with and without scale9.

## Scale9 shader fill smoke

Build `StageScale9ShaderFillProbe` with `lime/tools/flight/build-flight-app.mjs`.
Run `check-browser.mjs` with the served URL and `--scale9-shader-fills`.
Use `?canvas` and `?webgl` to select the browser render context.
Run the native probe with `check-native-scale9-triangles.sh --shader-fills`
under Xvfb on SDL and Winit. The fixture covers repeated and clamped shader
inputs, copying Graphics with textured triangles, and a shader without inputs.
The native fixture checks exact repeated texel boundaries across both
faces of the copied drawing.

Build `StageShaderTriangleProbe` and run `check-browser.mjs` with
`--shader-fill-triangles` to check perspective UVT, repeated sampling, and
indexed shader vertex coverage.

## Scale9 shader quad smoke

Build `StageScale9ShaderQuadProbe` with `lime/tools/flight/build-flight-app.mjs`.
Run `check-browser.mjs` with the served URL and `--scale9-shader-quads`.
Use `?canvas` and `?webgl` to select the browser render context.
Use `--scale9-shader-quads-swiftshader` to force ANGLE SwiftShader and check the
additional guarded Canvas2D edge color at `(40, 83)`.
Run the native probe with `check-native-scale9-triangles.sh --shader-quads`
under Xvfb on SDL and Winit. The fixture covers atlas crops, skipped indices,
translation and affine transforms, a moved drawing position, and clipping
when the grid shrinks. The shrink case also checks fractional vector edge
coverage over the solid background and the atlas. The desktop samples
include colors at the edge of the skewed quad to check native GL precision.

## Premultiplied upload order smoke

Build `test/flight-app/PremultipliedUploadOrderProbe` with `lime/tools/flight/build-flight-app.mjs`
and run `check-web.mjs` with `--premultiplied-upload-order` (gate.sh does). A TextField is drawn
first, so the browser uploads a straight text canvas with `UNPACK_PREMULTIPLY_ALPHA_WEBGL` on; the
half-alpha red bitmaps uploaded after it (a shader quad, a Bitmap and a stroke drawn into a
BitmapData, as HaxeFlixel's FlxAtlas border) must show `800000` over black, as stock OpenFL 9.5.3
does. Without Flight patch `lime/native/flight/gl-data-upload/unpack-premultiply-reset.patch` they
are premultiplied twice and show `400000`. The fixture is sampled from the stock html5 build of the
same `populate` code.

## Aligned text lines smoke

`test/flight-app/AlignedTextLinesProbe.hx` shows centered and right-aligned multi-line TextFields whose lines have
different widths, on the stage and drawn into a BitmapData. `check-browser.mjs --aligned-text-lines` finds each
line's first ink column in each field and compares it with `test/fixtures/display/aligned-text-lines.json`, read
from stock OpenFL 9.5.3's html5 build of the same `populate` code. OpenFL's TextEngine, like Flash, rounds each
line's alignment shift to a whole pixel; Flight keeps the fraction unless the RichText sets `alignmentPixelSnap`
(the Flight patch `lime/native/flight/text-alignment`). Without it, lines start a pixel away from stock's.

## Hardware shader quad atlas smoke

Build `StageShaderQuadAtlasProbe` with `lime/tools/flight/build-flight-app.mjs`.
Run `check-native-scale9-triangles.sh --shader-quad-atlas` under Xvfb on SDL
GLX and EGL. The fixture checks transparent and partially transparent atlas
texels, a skipped quad index, and opacity controlled by a boolean uniform
and per-vertex data.

## Embedded text into BitmapData

Build `NativeEmbeddedTextBitmapProbe` with `lime/tools/flight/build-flight-app.mjs`.
Under Xvfb on SDL and Winit, run the probe with a font path and a writable
storage directory. Pass `--unregistered` to check that the same embedded
TextField paints no pixels before the font is registered.

## Software Stage with shaders

Build `NativeCairoShaderProbe` with `lime/tools/flight/build-flight-app.mjs` for the
desktop SDK. Run `check-native-cairo-stage.sh --shader` under Xvfb on SDL and
Winit. The probe assigns an active display-object shader, ShaderFilter, and
tile shaders across successive frames. It checks Cairo callbacks on each frame
with a new assignment and compares pixels and callbacks in `BitmapData.draw`.
The runner compares the final Stage pixels with guarded OpenFL 9.5.2.

Build `StaticTextDisplayProbe` the same way and run
`check-native-cairo-stage.sh --static-text` under Xvfb. Pass `--hardware`
after the probe command to compare hardware output. The fixture checks authored
glyph bounds, glyph masks, `BitmapData.draw`, and software Stage callbacks. Its
browser build runs through `test/flight-app/check-web.mjs --public-render-event`.

## Software Stage blend modes across clips

Build `NativeCairoClipBlendProbe` for the desktop SDK and run
`check-native-cairo-stage.sh --clip-blend` under Xvfb. The fixture checks
`BitmapData.draw` samples and the Stage frame around multiply-blended
siblings following containers with a scroll rectangle or mask. The guarded
OpenFL 9.5.2 capture clips the individual shapes to produce the expected
frame. Pass `--parent-clips` to that reference build to reproduce the
incorrect sibling pixels after a container clip.

## Native application lifecycle smoke

Build `NativeApplicationLifecycleProbe` with `lime/tools/flight/build-flight-app.mjs` for
the desktop SDK. Run it under Xvfb on SDL GLX, SDL EGL, and Winit. The same
driver accepts a `harness_capture` build against the pinned OpenFL and Lime
releases. It drives real X11 focus changes and checks event ordering, a vetoed
window close, and explicit application exit with status 29.

```sh
OPENFL_FLIGHT_TEST_BACKEND=winit xvfb-run -a test/display-smoke/check-native-application-lifecycle.sh \
  hl build/native-application/hl/app.hl
```

Build `NativeApplicationAutoExitProbe` the same way and run it with
`check-native-application-auto-exit.sh`. It checks automatic exit after the
last `CLOSE`, a canceled `EXITING`, `autoExit` disabled in a `CLOSE` listener,
and rendering a replacement window after a veto. The application runs timers
while it has no windows in the three cases that suppress automatic exit.

Build `NativeWindowCloseRequestProbe` for the desktop SDK and run it under Xvfb
with `check-native-window-close-request.sh`. The driver uses Xlib to send two
real window-manager close requests. The first can be vetoed and leaves the
window rendering. The second closes the window and exits the application.

Build `NativeSecondaryWindowsProbe` and run `check-native-secondary-windows.sh`
under Xvfb on SDL GLX, SDL EGL, and Winit. The driver checks hidden startup,
the child's 400 by 228 client size, independent window colors and real local
clicks. It also checks the owner and child close order and verifies that the
unrelated window keeps accepting input until the final application exit.

## Expanded HaxeFlixel demo pairing

`scripts/check-haxeflixel.mjs --expanded` checks the pinned Flixel 6.2.1
framework and selected demo projects from flixel-demos 3.3.1. Supply the
original archives and guarded reference trees as described in the
[Lime inventory](../../agents/lime-inventory.md#expanded-demo-gate). Use
`HAXEFLIXEL_DEMO` for a comma-separated case list, and optionally restrict
Linux to a runtime with `HAXEFLIXEL_LINUX_RUNTIME=hl` or `cpp` and a window
host with `HAXEFLIXEL_LINUX_HOST=sdl` or `winit`.

**Chromium canvas-upload workaround (browser lanes, both pages).** Under load,
Chromium can upload a 2D canvas as a WebGL texture without the draws issued to
that canvas just before it. A batch run is enough load. FlxText draws its text
twice in a frame, so a frame could show the first draw: FlxPexParser's caption
left-aligned, SplitScreen's "Arrow keys" white, FlxInputText with missing
glyphs. Real Lime and lime-flight make the same calls, and both lose the race.
The check injects [canvas-upload-commit.mjs](canvas-upload-commit.mjs) into the
reference and the candidate page alike. It reads one pixel of a canvas before
the canvas is uploaded, which commits its pending draws. This is a workaround
for the browser race, not a change to either side's rendering, and thresholds
are unchanged. lime-flight carries the same commit in its WebGL render context.

A demo whose artwork depends on time and `Math.random` can opt into a seeded,
frame-counted clock with `"frameClock": { "seed": N }`; FlxTrailArea does.
FlxPexParser stays on real-time capture, so a startup difference remains
visible. See [haxeflixel-clock.mjs](haxeflixel-clock.mjs).

FlxClothSprite checks textured cloth and rope colors and motion before and
after a wind click on Chromium, SDL, and Winit.

Transitions requires State A's red scene before the click and State B's blue
scene after both fades. On software-rendered SDL, HashLink can advance the
demo's fixed-step fades more slowly than wall time. Reusing native shader
sources removed most of the delay, but a paired replay still first matched
State B at 15.155 seconds. The Linux profile allows 25 seconds after the click
and records the first scene match in the runtime log.

Winit reports a custom context, so Flixel selects its software bitmap
renderer. The Winit rows for FlxEffectSprite, MosaicEffect, BlendModes,
ProjectJumper, and Filters use the same guarded Lime and OpenFL versions
with a Cairo window.
Only the stock project's extracted copy sets `hardware="false"`. Its demo
source is unchanged. MosaicEffect pairs static blitted artwork on these
routes, and the Chromium and SDL routes still check the moving and paused
sprite shader. Their paused frames are checked against the pinned backdrop
at each capture's fitted tween phase, with the raw paired difference
retained in the report. The result JSON records the native reference host
as `sdl` or `cairo`.

FlxEffectSprite's bitmap renderer rounds sprite placement. At the marked
post-click update 35, Winit and guarded Cairo both blit the flag at
`(280, 207)`. The guarded SDL tile renderer uses `(280.172, 206.235)`.
Comparing Winit with guarded SDL changed 3.713% of the wide post-click
crop. The matched Cairo pair changed 0.00%.

Keep a longer startup allowance only when Flight's first scene match is
within 1.5 times the stock match time in the same paired profile. SplitScreen
first matched at 4.343 seconds on stock and 5.835 seconds on Flight in the
paired SDL HashLink run, and at 9.059 and 11.033 seconds in the paired browser
run. Its initial scene has a 22-second allowance after the splash settle
period and still requires three stable samples. ProjectJumper uses its
32-second allowance on SDL. After aligning native asset preload with Lime,
first matches were 4.577 seconds on stock and 5.379 seconds on Flight with
HashLink, and 4.421 and 4.394 seconds with hxcpp. The browser Filters pair
first matched at 11.857 seconds on stock and 38.232 seconds on Flight with
the extended allowance. With the browser bitmap transfers batched, first
matches were 7.217 and 7.328 seconds and the default allowance passed.

BlendModes checks each operator against the Flash formula on the pinned
sprite textures. Where the guarded renderer falls back to Normal, the
gate verifies that fallback in the guarded artwork and uses the Flash
pixels for Flight. The report includes the raw paired difference and
both sides' per-cell results.

### Paired GamepadTest timing

Run the guarded Cairo and Flight Winit builds serially on the same CPU set
with the same fixture and runtime. The controlled Linux series used CPUs
`0–7` via `taskset -c 0-7`, an X11 Xvfb screen of `1280x960x24`, and
Mesa llvmpipe software Vulkan via
`VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json`. Use FIFO presentation
with `MESA_VK_WSI_PRESENT_MODE` unset and set `LP_NUM_THREADS=2`. Record
the CPU set and driver with the timing results.

Use the plain paired runs for frame-time comparisons. Report the first
connected interval alongside the warm connected p95, which starts at the
second connected interval. The first-attachment budget is 1.5× the guarded
Cairo median from the same run series. Each series used five alternating
launches per SDK and runtime, with the same Winit application binary for both
SDKs in each pair.

| Series | Runtime | Guarded Cairo | Previous SDK | Optimized SDK | Optimized / Cairo | Warm p95 / Cairo |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Builder | HashLink | 17.14 ms | 90.43 ms | 66.45 ms | 3.88× | 1.09× |
| Builder | hxcpp | 12.59 ms | 66.46 ms | 41.49 ms | 3.30× | 1.06× |
| Integration | HashLink | 15.84 ms | 99.74 ms | 84.01 ms | 5.30× | 1.16× |
| Integration | hxcpp | 14.45 ms | 74.49 ms | 55.02 ms | 3.81× | 1.29× |

Both runtimes exceeded the first-attachment budget in both series.

In a separate trace, the controller assigned 31 button labels and queried
their dimensions during the connection callback. Those dimension reads
took 34.51 ms on optimized Winit HashLink and 34.14 ms on optimized Winit
hxcpp, compared with 8.50 and 6.98 ms on guarded Cairo. Including the
controller list, the attachment rebuilt 37 text bitmaps. Native text metric
queries took 2.88 and 4.64 ms on optimized Winit HashLink and hxcpp,
including shaping on layout cache misses. The 56 native glyph raster calls
took 5.04 and 5.53 ms. Formatting and painting the text bitmaps outside
those raster calls took 29.85 and 21.18 ms. These timings overlap the
dimension-read times.

Across 12 Winit traces with the previous and optimized SDKs, the first
connected Flixel `postDraw` was followed by a single 720×540 Vulkan
buffer-to-image copy and the presentation of that frame. The copy was
recorded about 0.9 ms after `postDraw` with the optimized SDK. The
first-attachment interval ends at that marker. Vulkan timestamps measure
CPU command recording and presentation calls.

## Stage telemetry smoke

Build `NativeStageTelemetryProbe` with `lime/tools/flight/build-flight-app.mjs` and
`test/display-smoke/telemetry-fixture/project.hxml` on hxcpp. Run it under
Xvfb with `defaults` or `overrides` followed by a storage directory. The
fixture uses a test-only profiler recorder to verify initialization from
application metadata, frame markers, and timing and stack calls around
rendering. The same recorder can run against the guarded OpenFL and Lime
reference on Neko.

## SDL and Winit gamepad smoke

Build `NativeDesktopGamepadSmoke` with `lime/tools/flight/build-flight-app.mjs` for the
same desktop package and run it on SDL and Winit. Pass an existing directory
as the first argument for the host's storage. The smoke verifies that
gamepad support is reported and the host pumps and shuts down with no gamepad
required. On Linux, the fixture runner also drives virtual hotplug, checks the
analog trigger and button states, and forces a gamepad-attach failure. Pass the
copy of the Flight shared library loaded by the probe. SDL3 headers must match
the bundled library.

```sh
OPENFL_FLIGHT_TEST_BACKEND=winit xvfb-run -a test/display-smoke/check-native-gamepad.sh \
  build/gamepad/cpp/libflight_ffi.so "$SDL3_INCLUDE" build/gamepad/cpp/NativeDesktopGamepadSmoke
```

`NativeDesktopGamepadBridgeSmoke.c` creates an SDL virtual controller and
drives the native bridge without a window or external hardware. On Linux,
use the SDL3 headers and static archive from the Flight desktop build:

```sh
rustc --edition=2024 --crate-type staticlib lime/native/flight/desktop-gamepad/openfl_desktop_gamepad.rs -o build/libopenfl-gamepad.a
cc -I "$SDL3_INCLUDE" -I lime/native/flight/desktop-gamepad test/display-smoke/src/NativeDesktopGamepadBridgeSmoke.c \
  build/libopenfl-gamepad.a "$SDL3_STATIC" -lm -lpthread -ldl -o build/desktop-gamepad-smoke
build/desktop-gamepad-smoke
```

For the Lime facade, build `SharedLimeJoystickDesktopProbe` with the Lime
facade on the classpath. Run it with `OPENFL_GAMEPAD_FIXTURE_RAW=1` and the
same `check-native-gamepad.sh` command. The fixture connects an unmapped
device and drives an axis, button, and hat through two states in a single
host turn. Run it with `OPENFL_FLIGHT_TEST_BACKEND=sdl` and `winit`.

Build `SharedLimeGamepadDesktopProbe` to exercise both facades together. Set
`OPENFL_GAMEPAD_FIXTURE_SUBFRAME=1` with the same runner to send two SDL updates
in one host turn. Lime `Gamepad`, Lime `Application`, and OpenFL `GameInput`
should each see the trigger and button press followed by both releases.

## FileReference HTTP transfer smoke

Build `FileReferenceTransferSmoke` with `lime/tools/flight/build-flight-app.mjs` for
the Flight web and desktop packages. The loopback server validates the
multipart fields and original upload bytes. Run the browser probe with
Chromium and the desktop probe on SDL and Winit with the SDL3 Zenity
dialog driver. The runner supplies a deterministic Zenity executable to
its child process and checks the downloaded bytes at the selected path.

```sh
node test/display-smoke/file-reference-loopback.mjs browser chromium build/file-reference/web/app.mjs
OPENFL_FLIGHT_TEST_BACKEND=sdl xvfb-run -a node test/display-smoke/file-reference-loopback.mjs \
  native build/file-reference/cpp/FileReferenceTransferSmoke
```

## Desktop keyboard and locale smoke

Build `NativeDesktopKeyboardSmoke` for HashLink and hxcpp with the desktop
package. The keyboard runner uses Xvfb and xdotool to focus the window and
send a key. Use `OPENFL_FLIGHT_TEST_BACKEND=sdl` and `winit` to exercise both
hosts.

```sh
OPENFL_FLIGHT_TEST_BACKEND=winit xvfb-run -a test/display-smoke/check-native-keyboard.sh \
  build/keyboard/cpp/NativeDesktopKeyboardSmoke
```

Build `NativeLocaleSmoke` with the same package. SDL reads the ordered
preferred locale list and the smoke checks OpenFL's language and region.

```sh
SDL_PREFERRED_LOCALES=zh_TW,fr_FR build/locale/cpp/NativeLocaleSmoke zh TW zh-TW
SDL_PREFERRED_LOCALES=pt_BR,en_US build/locale/cpp/NativeLocaleSmoke pt BR pt
```

## Native Flixel project fonts

The `flixel-text` Lime project checks that a native project font is registered
before the entry point runs and that an embedded TextField draws glyph pixels
into a transparent BitmapData, as FlxText does. From the fixture directory run
`haxelib run lime build linux -hl` for HashLink or omit `-hl` for hxcpp. Add
`-Dopenfl_flight_winit` for the Winit candidate. Run `NativeFlixelTextSmoke`
from its output `bin` directory under Xvfb. For genuine Lime and OpenFL add
`-Dharness_capture` to the build to verify both reference source trees. Use
`hl hlboot.dat` in the reference HashLink output.

Build `NativeFlixelWelcomeCropProbe` with `lime/tools/flight/build-flight-app.mjs`
and pass the pinned HaxeFlixel 6.2.1 `assets/fonts/nokiafc22.ttf` path.
Run it under Xvfb with `OPENFL_FLIGHT_TEST_BACKEND` set to `sdl` or `winit`.
The probe draws the 8 px embedded label to a bitmap and compares its 2×
nearest-neighbor crop to the genuine Lime/OpenFL FlxInvaders frame.

## Desktop RichText smoke

Build `NativeDesktopTextLayoutSmoke` and `NativeDesktopTextFrameSmoke` for
HashLink and hxcpp with the desktop package. The first checks native layout,
selection, format runs, and keyboard editing. The frame probe reads the
visible glyph and background colors under Xvfb and exercises the UTF-8 SDL
clipboard on each host.

```sh
build/text-layout/cpp/NativeDesktopTextLayoutSmoke "$PWD/assets/fonts/NotoSerif-Regular.ttf"
OPENFL_FLIGHT_TEST_BACKEND=winit xvfb-run -a test/display-smoke/check-native-text.sh \
  "$PWD/assets/fonts/NotoSerif-Regular.ttf" build/text-frame/cpp/NativeDesktopTextFrameSmoke
```

Build `PublicDesktopTextProbe` from `test/flight-app` for the public Stage
path. Its runner checks word and line selection with multiple clicks,
keyboard replacement, cancelable insertion, copy and paste, and `event:` and
external links. The runner supplies a mock `xdg-open` for the external link.
Run it for `sdl` and `winit` with HashLink and hxcpp.

```sh
node lime/tools/flight/build-flight-app.mjs cpp build/flight-desktop test/flight-app PublicDesktopTextProbe build/public-text/cpp
OPENFL_FLIGHT_TEST_BACKEND=winit xvfb-run -a test/display-smoke/check-public-native-text.sh \
  "$PWD/assets/fonts/NotoSerif-Regular.ttf" build/public-text/cpp/PublicDesktopTextProbe
```

Build `NativeVideoSurfaceSmoke` with the desktop package for HashLink or
hxcpp. It checks the public Video surface bounds, properties, and NetStream
attachment before a decoded frame is available.

Build `NativeVideoSamplingProbe` with the video-enabled desktop package.
Run `check-native-video-sampling.sh` under Xvfb with
`OPENFL_FLIGHT_TEST_BACKEND=sdl` and `OPENFL_FLIGHT_TEST_BACKEND=winit`.
The two surfaces share a paused Y4M clip and swap nearest and linear
sampling. The driver measures the displayed pixels before and after the swap,
after detaching one view and closing the stream, and after disposing it.

Build `NativeVideoLifecycleProbe` with the current video-enabled desktop
package for both runtimes. Pass a writable storage directory and, optionally,
an HTTP URL ending in `.y4m` for a one-second 2×2 clip with four frames at 4 FPS.
Without a URL the probe generates the clip as a data URL. It checks metadata
before attachment, paused seeking, completion, failed playback and retry,
and frame retention on close followed by disposal. Run it with `sdl`, with
`sdl` and `SDL_VIDEO_FORCE_EGL=1`, and with `winit`.

## Native Stage3D context loss

Build `NativeStage3DLossSmoke` with the desktop package and add
`-D openfl_flight_test_context_loss` in the project HXML. Pass a writable
storage directory to the executable. Run with `OPENFL_FLIGHT_TEST_BACKEND=sdl`
and `OPENFL_FLIGHT_TEST_BACKEND=winit`, on HashLink and hxcpp. The SDL case
injects the window loss notification, replaces the actual GL context, and
checks resource invalidation and `create,lost,create,restored`. The Winit
case destroys the actual WGPU device and verifies loss delivery and renderer
retirement.

Build `NativeStage3DWgpuLossProbe` with `-D openfl_flight_test_context_loss`
and `-D openfl_flight_stage3d_wgpu_preview` to exercise a live Stage3D
context. The probe destroys Winit's device during a window update with draws
and an ATF upload pending. It checks the loss notification, resource disposal,
and continued application frames. Replacement remains pending at the host.

## CPU bitmap filter edges

Build `CpuFilterEdgeProbe` for HashLink or hxcpp. It checks seven complete
ARGB images with a partially transparent destination and clipped offset. It
also checks 21 blur captures covering quality 1–3, full-image and region
offsets, and single-column input. The reference is guarded native OpenFL
9.5.2 with Lime 8.3.2. `FilterPixelCapture` covers the four CPU displacement
modes.

## Authored Stage3D GLSL and profiles

Build `NativeStage3DGLSLProbe` for HashLink or hxcpp. Pass a writable storage
directory and run on SDL GLX, SDL EGL and Winit. Enable
`openfl_flight_stage3d_wgpu_preview` for the Winit runs. The GLSL probe checks
legacy and explicit-layout sources, active reflection, matrix uploads,
texture binding, pixels and replacement after a failed compile or link.

Build `NativeStage3DProfilesProbe` with that flag to check Winit selection,
texture limits, asynchronous errors and profile retention through recreation.
Build `Stage3DProfileParityProbe` with `-cp test/harness/probes` for Flight's
default desktop and web routes. For stock, use OpenFL 9.5.2 and Lime 8.3.2
with `-cp test/harness/src -D harness_capture` so the probe checks the source
digests before compiling. Pass the request as the first native argument or
the browser `mode` query parameter. Run `check-browser.mjs <url> --stage3d-profile`
to check the browser result. Compare default, named, software, matching and
live-context requests on SDL GLX, SDL EGL and Chromium.

## Paired native Stage3D timing

Build `NativeStage3DPerformanceProbe` for HashLink and hxcpp with the Stage3D
preview flag. Set `OPENFL_STAGE3D_TIMING_SCENE` to `starling` for the pinned
mesh and filter replay or `quads` for one indexed draw of 500 quads. Pass a
writable storage directory and choose SDL or Winit with
`OPENFL_FLIGHT_TEST_BACKEND`. Use four alternating SDL and Winit pairs per
scene and runtime with the CPU, Xvfb, Mesa, and FIFO settings from the paired
GamepadTest protocol above.

Each phase discards 30 warmup frames and records 96 samples. The draw phase
records Stage3D command time and elapsed time through native presentation.
The readback phase times `drawToBitmapData` immediately after drawing with a
reused bitmap. Compare the resulting frame hashes before pooling timings.
Winit reports pipeline hits and misses, separate Stage3D queue submissions,
and Stage3D batches carried by the outer Winit frame. SDL's GL driver owns
command submission and the fixture measures its public drawing and swap time.

## Native Stage3D Winit indexed draw proof

Build `NativeStage3DWgpuIndexedProbe` with the desktop package for HashLink
and hxcpp. Run under Xvfb with `OPENFL_FLIGHT_TEST_BACKEND=sdl` and
`OPENFL_FLIGHT_TEST_BACKEND=winit`. Pass a different writable storage
directory for each run. Compare the resulting `solid.rgba` and
`textured.rgba` captures with the SDL GLX and EGL controls. The Winit
probe uses the window's WGPU device and checks two draws per submission
with distinct vertex and fragment registers.

## Portable BitmapData.draw

Build `PortableDrawProbe` with `lime/tools/flight/build-flight-app.mjs` for the web and
for the desktop SDK. Run the web build's `app.mjs` with Node, which has no
document and therefore uses the portable software draw. Run the native build
under Xvfb, which draws through Cairo. A native build with a project HXML that
passes `-D openfl_portable_draw` forces the portable path on HashLink or hxcpp.
Pass the portable log and the Cairo log to `check-portable-draw.mjs`. It
requires byte-identical output on every case except the vector cases, where
the portable path refuses the tree and leaves the destination untouched. Both
paths follow Flash for group-composited containers, cacheAsBitmap alpha masks
and placed bitmap masks.

Load the web build's `index.html` in Chromium for the browser log. The browser
draws bitmap trees on the portable path and captures the rest with WebGL. Pass
the browser log as a third argument; it must match the portable log on every
bitmap case and Cairo on the vector case.

`test/flight-app/gate.sh` runs this comparison for Node, HashLink, hxcpp
and Chromium. Its browser log comes from `check-web.mjs <app> --portable-draw
<log>`. It also runs `BitmapMaskCaptureProbe` on the same three targets,
with `--bitmap-mask-capture` in Chromium.

`BlurKernelFlashProbe` compares the shared blur kernel with Flash's documented
box model on a single pixel. Run it with
`haxe -cp openfl/src -cp test/display-smoke/src --run BlurKernelFlashProbe`.

Build `PortableDrawStageProbe` for the web the same way to print the same trees
as rendered on a browser WebGL Stage. Its known differences from the portable
path are listed in `agents/flight-gaps.md` under Browser Stage rendering.
