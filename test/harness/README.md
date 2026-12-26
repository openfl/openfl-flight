# Compatibility harness

The harness compiles the same scenario sources against either OpenFL 9.5.2 or
openfl-flight. Run all commands from the repository root.

Capture reference fixtures with the pinned OpenFL release:

```sh
haxe test/harness/capture.hxml
```

Fixture capture verifies both the OpenFL 9.5.2 and Lime 8.3.2 source
trees. A source tree with a matching version string and different bytes
cannot be used as the reference.

To regenerate the Lime API snapshot from the pinned release, run
`node scripts/check-public-api.mjs --lime-reference /path/to/lime-8.3.2 build/lime-api.txt --write-snapshot`.
Use `--lime-api /path/to/lime-flight build/lime-api.txt` to compare a
candidate against the snapshot.

### Lime behavior fixtures

Run the [Lime behavior suite](lime/README.md) to capture observations against
the pinned Lime 8.3.2 release and compare lime-flight on eval, HashLink, hxcpp
and Chromium. Its capture guard requires the original Lime source digest
and does not require an OpenFL installation.

Capture mode pins Lime 8.3.2, the release paired with OpenFL 9.5.2. Both
haxelibs must be installed before running the command.
Capture logs print the resolved OpenFL source path. Capture rejects the
adapter checkout and packages without a matching OpenFL 9.5.2 manifest.
Use an isolated haxelib registry when keeping the adapter dev registration
active. When recorded, `test/harness/openfl-9.5.2-source.sha256` also
pins the resolved source tree. See the
[fixture provenance audit](../../agents/fixture-provenance.md) before
regenerating any existing fixture.

The interpreter capture skips `utils/byte-array-amf` because OpenFL 9.5.2
cannot reliably copy the encoded bytes on that target. Capture it on HashLink.

```sh
haxe test/harness/common-base.hxml -lib lime:8.3.2 -lib openfl:9.5.2 \
  -D harness_capture -D harness_scenario=utils/byte-array-amf -hl build/test/reference-amf.hl
hl build/test/reference-amf.hl
```

Capture `utils/byte-array-lzma` with the reference Lime native codec. Make
Lime's `lime.hdll` available on the HashLink library path.

```sh
haxe -cp test/harness/src -main harness.Main -lib lime:8.3.2 -lib openfl:9.5.2 \
  -D lime_cffi -D harness_capture -D harness_scenario=utils/byte-array-lzma -hl build/test/reference-lzma.hl
hl build/test/reference-lzma.hl
```

Compare openfl-flight with the committed fixtures:

```sh
haxe test/harness/compare.hxml
```

Compare mode resolves `openfl.*` only from the repository's `src/` tree. A
scenario for an OpenFL type that has not been implemented yet therefore fails at
compile time instead of silently falling back to the reference OpenFL library.

Capture mode rewrites the matching files under `test/fixtures/`. Review those
changes before committing them. Compare mode runs every scenario, reports each
failure, and exits nonzero if any observed result differs.

Add scenarios to `harness.Scenarios`. Scenario code must use only the public
`openfl.*` API and return JSON-compatible, deterministic data.

The reference system fixture initializes OpenFL's internal display root in
capture mode. Compare mode reads the adapter's public Capabilities fallback
values without loading a MovieClip.

The fixtures include OpenFL interp observations. Null can cross a non-nullable
`Bool`, `Int` or `Float` member/return boundary, either from uninitialized storage
or a nullable expression such as `Std.parseInt`. Interp can retain null where a
static target yields false/zero. In compare mode on **cpp and hl only**, `static-defaults.json` lists the
reviewed scenario IDs and exact result paths where fixture null may equal that
member's primitive default. Each entry cites the OpenFL 9.5.2 member and source
line proving both the declared primitive and the null source. The list never rewrites fixtures, initializes adapter fields, changes public
types, normalizes other paths, or accepts nondefault values. Missing/extra fields
still fail. New entries require the same source evidence and review approval.

On the browser lane, `test/fixtures/target-differences/environment-dependent.json`
lists result paths whose values depend on the machine, such as text measured with
the installed fallback for Times New Roman (Liberation Serif on one machine,
DejaVu Serif on another). Any value passes for a listed path, and the scenario's
structural rules must hold instead (`harness.TextFlashRules` for the TextField
scenarios: autoSize width = textWidth + 4 with the fixture's anchors, letterSpacing
between characters, and word wrap that fills each line as far as the measured widths
allow). A scenario listed there without rules fails. The fixtures stay as captured.

Validate the comparison policy separately from Flight compatibility:

```sh
haxe test/harness/static-defaults-test.hxml --interp
haxe test/harness/static-defaults-test.hxml -cpp build/test/static-defaults
./build/test/static-defaults/StaticDefaultsTest
```

The C++ harness enables `HXCPP_CHECK_POINTER` and `HXCPP_STACK_TRACE`. Invalid null
pointer operations then throw a catchable String (`Null Object Reference`) instead
of terminating the process, so compare can report every scenario. Where that
String matches the captured error class, no adapter guard is required. This is
harness instrumentation, not a fixture change or a default-value equivalence.

If this target already has objects built without these flags, clean its generated
objects before rebuilding. Mixing an old hxcpp runtime with new stack-traced
objects can fail to link `hx::ExceptionStackFrame`:

```sh
(cd build/test/harness-cpp && haxelib run hxcpp Build.xml clean)
haxe test/harness/compare-cpp.hxml
```

## Incremental package compilation

The default target runs every scenario in registration order.
`harness_package` selects comma-separated groups at compile time; excluded
scenario classes are never loaded. `harness_scenario` selects exact fixture names
and can be combined with the package selection. Unknown selectors and empty
intersections are compile errors, so a typo cannot produce a passing empty run.

```sh
haxe test/harness/compare.hxml -D harness_package=geom
haxe test/harness/compare.hxml -D harness_package=geom,errors
haxe test/harness/compare.hxml -D harness_scenario=geom/point
```

Groups normally match the fixture name's first component (`events`, `display`,
`utils`, etc.). `geom` contains seven independent value scenarios: point,
rectangle, matrix, vector3d, color-transform, matrix3d, and utils3d. The existing
`geom/perspective-projection` and `geom/transform` fixtures construct a Stage or
Sprite and belong to `geom-display` for selection purposes. Their names, bodies,
fixtures, and positions in the full run are unchanged. Other package groups may
also have cross-package dependencies; exact scenario selection supports gradual
porting within them.

The Flight 0.6 HashLink port target starts with the eight `geom` scenarios:

```sh
haxe test/harness/compare-hl.hxml
haxe test/harness/compare-hl.hxml -D harness_package=errors
haxe test/harness/compare-hl.hxml -D harness_scenario=geom/point
haxe test/harness/compare-hl.hxml -D harness_package=all
```

`all` removes the corresponding filter when overriding an incremental target.

Register the patched desktop SDK in a separate haxelib repository while the
legacy pin remains in use. Both native comparisons accept
`-D harness_package=all`, and the C++ target uses the full catalog by default.
See [the native runtime guide](../../agents/flight-runtime.md) for the SDK and
HashLink setup. The full HashLink run loads HashLink's standard `ssl.hdll`.
On Linux, run desktop scenarios under Xvfb when a display server is unavailable.

A full pinned run reports 126 entries, including the Flight LZMA case. Legacy
eval registers 125 entries. A `BLOCKED` entry has a target API or scenario
adapter prerequisite recorded in `ScenarioRegistration.hx`. Blocked entries
remain in the count and cause a nonzero exit alongside comparison failures.
The native executable accepts `--scenario name` after the executable or HL
bytecode path to isolate a failing case. The compiler's legacy HashLink
out-of-memory error occurs before bytecode generation, even with the legacy
geometry selection. There is no scenario execution in that failing compile.
Neko remains a legacy diagnostic target.

The desktop fixture for `geom/transform` uses pixels from the guarded native
OpenFL 9.5.2 renderer. Compile the reference scenario with
`harness_native_transform_capture` and Lime Cairo enabled to capture the
inherited color transforms and the composed color matrix. The native
comparison reads those two fields from `geom/transform.native.json`.

With the desktop gamepad bindings, `ui/game-input` sends synthetic controller
records through the shared host signal. It checks the same public GameInput
results as the reference fixture without a physical controller. The
[desktop gamepad probes](../display-smoke/README.md#sdl-and-winit-gamepad-smoke)
exercise SDL device delivery on both hosts.

Run registration plumbing checks with `python3 test/harness/registration_test.py`.
They compile the real registry/macro with inert scenarios and poison excluded
classes to verify that filtering happens before typing.

## Executing Flight 0.6 JavaScript

With Haxe 4.3.7 and Node 22, prepare a clean Flight-hx checkout at
`5211e828f101d53fba564bb78f27aa3d62178a62` using `npm ci` and
`npm run rehydrate` there. Then, from this repository:

```sh
node test/harness/run-js-esm.mjs --flight-root /absolute/path/to/flight-hx
```

The runner packages and extracts Flight's extern-only consumer ZIP, compiles
`compare-js-esm.hxml` with the official ESM generator, bundles the pinned real
Flight TypeScript sources, and **executes** Node against the committed fixtures.
It uses explicit installed-package paths from a neutral compile directory, so
local legacy haxelib registrations stay intact. No native runtime is needed.
The default selection is point, rectangle, matrix and vector3d. See the
[comparison results](../../agents/flight-stack.md) for the default and
expanded selections on each pin.
JS uses strict fixture comparison; the cpp/hl null-default policy is disabled.
The ESM configuration enables `js-enums-as-arrays` to match the Flight
generator's enum representation, including the AMF codec's value constructors.

`--package` and `--scenario` override the corresponding selectors (and reset the
other to `all` unless supplied). Use `--package all --browser /path/to/chromium`
for the full browser catalog. The browser runner compares batches in fresh
processes and retries unfinished cases in smaller batches. Browser-only or
native-only capability gaps appear as `BLOCKED` in the log and result JSON.
Chromium runs in its current headless mode with `--enable-unsafe-swiftshader`,
so WebGL2 is available on machines without a GPU. When Chromium's GL needs an
X display and `DISPLAY` is unset, the runner starts it under `xvfb-run -a` if
that is installed; `HARNESS_BROWSER_XVFB=0` turns this off. The workspace
Chromium uses ANGLE over Mesa GL, which needs a display. Without WebGL2,
`display/bitmap-data` and `display/rendering-composition` fail with "Failed to
get WebGL2 context".
`--out-dir` changes the default `build/test/harness-esm` artifact directory,
which contains the ZIP, extracted package, compiler/run logs, bundle, esbuild
metafile and provenance/results JSON. The old `compare-js.hxml` remains a
compile-only target. See [runtime notes](../../agents/flight-runtime.md#executing-the-adapter-harness-on-js-esm-2026-11-16)
for exact setup, the harness-only Node I/O shim and HTML5 build scope.

## Zlib failure probe

Build `ZlibFailureProbe` from `test/harness/probes` with
`lime/tools/flight/build-flight-app.mjs` and pass `test/harness/zlib-failure.hxml` as the
final build argument. Run the resulting HTML5 app in Chromium or the desktop
app under HashLink or hxcpp. The probe checks Flash's ByteArray exception and
preserved buffer alongside Lime's captured return or exception on that target.
Compiled with `-D harness_capture` against the pinned stock libraries, the same
probe prints the observations after verifying both source fingerprints.

## Flight desktop host probe

The [desktop-profile build](../../agents/flight-runtime.md#desktop-host-profile)
produces the Flight package required by `FlightDesktopHostProbe`. Compile from
the repository root with that package registered as `flight` in an isolated
haxelib registry. The window needs a desktop display and WGPU adapter. The
commands below use a Linux x86-64 host and HashLink on `PATH`.

```sh
mkdir -p build/test/desktop-host/hl
haxe -cp openfl/src -cp test/harness/probes -lib flight -D openfl_flight_native_host \
  -main FlightDesktopHostProbe -hl build/test/desktop-host/hl/probe.hl
(cd build/test/desktop-host/hl && hl probe.hl "$(mktemp -d)")

haxe -cp openfl/src -cp test/harness/probes -lib flight -D openfl_flight_native_host \
  -D HXCPP_M64 -main FlightDesktopHostProbe -cpp build/test/desktop-host/cpp
build/test/desktop-host/cpp/FlightDesktopHostProbe "$(mktemp -d)"
```

The probe checks the internal owner's startup, invalid-size rejection, WGPU
and input handle acquisition, Winit and SDL pumping, and idempotent teardown.
On Unix it seeds one preference in the empty temporary storage directory and
verifies that Flight's SDL-backed `Preferences.clearStorage` removes it.
Pass `--keyboard` after the directory, focus the window and press A to
verify that Winit delivers an OS key through Flight's input manager to its
input state. This probe reads the native pressed edge. OpenFL events still
need callback bindings. Pass `--system-exit` after a fresh storage directory
to verify that `System.exit` closes the current host and exits with code 7.

On Linux with Xvfb, unset `WAYLAND_DISPLAY` and `WAYLAND_SOCKET` inside the
Xvfb session so Winit selects its X11 backend. Mesa's software Vulkan driver
can provide the WGPU adapter.

The public OpenFL desktop entry still depends on the Flight 0.4 application,
signal and display adapters. Porting those dependencies is required before
this owner can drive `Application.createWindow`, `Stage`,
`NativeWindow` and `NativeApplication` on Flight 0.6. Stage also needs a
binding that returns the display root node of a newly created scene. The
existing `getScene2dRoot(node)` returns the scene containing an existing node.
The matching `flight_free_scene2_d_ref` for the owned scene is exposed in C
and needs an HL/hxcpp binding.

Flight-hx `b3a8d979` lends the Winit render target and input source. The native
Haxe package needs render-state creation and the WGPU render-pass operations
to present a frame, and input subscriptions to deliver OpenFL keyboard and
pointer events. Winit also needs shared-loop multi-window support for
additional `NativeWindow` instances, a cancelable native-close callback for
`Event.CLOSING`, and window-control bindings for the geometry, visibility,
focus, title, min/max size and display-state APIs. The SDL host lends
filesystem access where supported, with async filesystem and HTTP completion
bindings still pending. The generated HL `Preferences.setStorageItem` also
fails on its `String` to `hl.Bytes` conversion. The Lime decision gate remains open.

## Renderer-independent value fixtures

Select `text/value-types`, `text/font-metadata`, `display/graphics-values`,
and `filters/values`
with `harness_scenario` to compare the OpenFL 9.5.2 value contracts on
HashLink and hxcpp. The filter fixture covers the six concrete filters
whose public properties contain only scalar and array values. The graphics
fixture checks enums, paths, and scalar or array-backed graphics data.

`GraphicsBitmapFill` and `DisplacementMapFilter` need the native
`BitmapData` port. `GraphicsShaderFill`, `ShaderFilter`, and
`BitmapFilterShader` need the native `Shader` port. Their public types
still load those adapters even when their constructor arguments are null.
### Native HTTP loopback without Lime

Build `NativeURLLoaderLoopback` with `lime/tools/flight/build-flight-app.mjs`, using
`test/harness/probes` as its source directory and the pinned Flight desktop
package. Start it through the local HTTP test runner:

```sh
env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET \
  node test/harness/native-http-host.mjs xvfb-run -a hl build/http/hl/app.hl
env -u WAYLAND_DISPLAY -u WAYLAND_SOCKET \
  node test/harness/native-http-host.mjs xvfb-run -a build/http/cpp/NativeURLLoaderLoopback
```

HashLink needs its standard SSL module on the runtime library path. To run
the same checks over HTTPS, set `OPENFL_TEST_CERTIFICATE` and
`OPENFL_TEST_PRIVATE_KEY` to a test PEM certificate for localhost and its key.
The loopback checks cookie reuse across redirects and loader instances,
`manageCookies` opt-out, expiry, and behavior on HTTP and HTTPS. It also
checks that closing either a URLLoader or URLStream disconnects the in-flight
response and that the same object can complete a replacement request.
URLStream also checks when the body becomes readable and when close takes
effect during the final progress notification. Set
`OPENFL_FLIGHT_TEST_BACKEND` to `winit` to use Winit.

Build `URLLoaderCancellationProbe` from the same source directory with the web
package. Run the browser transport check with
`node test/harness/native-http-host.mjs --browser chromium <bundle>`.

The web gate runs `WebXMLSocketProbe` in Chromium against a WebSocket
loopback server. It checks the trailing null byte on send, incoming text and
binary message boundaries, remote close, and the error and close sequence
after a rejected handshake. The runner can also use Node's WebSocket client.

### HTTP AMF remoting

Build `NetConnectionAmfProbe` from `test/harness/probes` with
`lime/tools/flight/build-flight-app.mjs`. The loopback checks both request encodings
byte for byte, including UTF-8 arguments, and checks the result and fault
callbacks.

```sh
node test/harness/net-connection-amf-loopback.mjs native hl build/amf/hl/app.hl
node test/harness/net-connection-amf-loopback.mjs native build/amf/cpp/NetConnectionAmfProbe
node test/harness/net-connection-amf-loopback.mjs browser chromium build/amf/web/app.mjs
```

### Native RTMP

Build `NativeRtmpProbe` with `lime/tools/flight/build-flight-app.mjs` and pass the
probe command to `python3 test/harness/rtmp-loopback.py`. It verifies
fragmented handshakes, publish and play, metadata, AMF callbacks, and a
large data message. Add `--tls` for the same exchange over TLS and checks
for untrusted and hostname-mismatched certificates. The runner generates
a temporary self-signed certificate and trusts it only in the corresponding
probe process. `RtmpsBrowserProbe` checks Chromium's unsupported-transport
status. For media on Linux, use `NativeRtmpMediaProbe` and
pass `--media`. The runner samples X11 window pixels and captures SDL PCM.

### File selections and transfers

The desktop FileReference smoke uses SDL's dialog services and a scripted
Zenity fixture. It verifies that the multi-file picker returns two ordered
references with metadata and that each reference can read its file. It
also checks browse without a host, a failed stat, and the existing single-file
multipart upload and download.

### Native file streams

The desktop gate runs `NativeFileStreamProbe` on SDL and Winit with HashLink
and hxcpp. It checks multi-page reads, a seek within the read buffer, event
delivery on the caller's loop, and positioned asynchronous writes through
close and reopen. The probe also checks asynchronous object framing after a
read page is discarded, and verifies asynchronous file copy, move, deletion,
directory listing and cancellation. The `filesystem/file-stream` fixture
records the synchronous wire bytes and cursor for each object encoding.

The Linux `NativeUserFoldersProbe` takes a temporary root directory. Point
`XDG_CONFIG_HOME` at a `user-dirs.dirs` file’s parent directory and set
`XDG_DATA_HOME` to `data` inside the temporary root. Set `XDG_DESKTOP_DIR`
and `XDG_DOCUMENTS_DIR` in that file to the absolute paths of
`desktop redirect` and `documents rédirigés` inside the temporary root.
The probe checks the SDL binding and the guarded Linux public paths.

### Native sockets

The desktop gate builds and runs `NativeSocketLoopback` on HashLink and hxcpp
with SDL and Winit. It uses two loopback exchanges and a refused connection to
check endpoints, buffering, local close, reuse, peer close and error delivery
on the calling thread. The guarded OpenFL 9.5.2 HashLink probe drives reference
polling with `ENTER_FRAME`.

`NativeDatagramSocketLoopback` runs on the same desktop combinations. It
checks ephemeral bind, addressed and connected sends with byte slices,
source and destination endpoints, packet boundaries, and receive delivery
on the calling thread.

### Native sound playback

The desktop consumer gate builds `NativeSoundPlaybackProbe` for HashLink
and hxcpp, then runs each on SDL and Winit through
`test/harness/native-sound-capture.mjs`. The runner uses SDL3's disk audio
driver and checks the stereo PCM for gain, pan, overlapping clips, the
initial seek and repeat, the last pending channel, and three contiguous
`SampleDataEvent` blocks. The probe also checks completion order, seek,
explicit stop and closing a sound during playback.

Build `SoundAudioBufferProbe` with the same desktop package and pass
`test/fixtures/media/vorbis-left-tone.ogg` as its argument. The probe
checks a seekable `Assets.getMusic` stream with and without lime-flight.
The Lime build also checks lazy decoding and closing a shared AudioBuffer.
Pass `--vorbis` to `test/harness/native-sound-capture.mjs` before the
probe command to check two contiguous repeats during an application-thread
stall.

For a real-device check, clear `SDL_AUDIO_DRIVER` and
`SDL_AUDIO_DISK_OUTPUT_FILE`. On a desktop with working audio, play an
audible clip from an OpenFL app and assign `SoundTransform(0.5, -1)` and
`SoundTransform(0.5, 1)` to its channel. Listen for the change from the
left speaker to the right and verify silence immediately after
`SoundMixer.stopAll()`. Repeat with `flightBackend` set to `sdl` and
`winit` in `Application.createWindow`.

`WebSoundSamplesProbe` runs the browser build against a deterministic Web
Audio context. The same probe passes against OpenFL 9.5.2 with
`harness_reference_audio` enabled. It checks the synchronous first request,
stereo output, empty-stream completion and processor teardown.

### Lime audio pitch

Compile `probes/LimeAudioSourceProbe.hx` against the pinned Lime and OpenFL
libraries with `-cp test/harness/src -D harness_capture`. Use
`-D html5 -D lime_howlerjs` for JavaScript and load the pinned Lime
`dependencies/howler.min.js` before the compiled script. For the Linux
HashLink reference use `-D desktop -D linux -D lime_cffi -D lime_openal`
with the stock `lime.hdll`. Compile the Flight candidate with
`lime/tools/flight/build-flight-app.mjs` and include `-cp lime/src` in the
project HXML.

Use a two-second, mono, 16-bit, 44.1 kHz PCM WAV of a 441 Hz sine wave. Put
it at `assets/pitch.wav` for the browser runner, or pass its path as the
probe's first native argument.

```sh
node test/flight-app/check-web.mjs <app-dir> --lime-audio
node test/harness/native-sound-pitch-capture.mjs <probe-command> <probe-args>
```

The reference probe checks sample advancement at both rates. The browser
probe measures both frequencies from the Web Audio output. The SDL capture
checks for 200 and 50 frames per cycle.

### Lime audio context and manager

Build `LimeHTML5AudioContextProbe` through the same browser route and serve
the WAVE tone as `assets/pitch.wav`. Run `check-web.mjs` with `--lime-audio`.
Reference capture uses `-D html5 -D lime_webgl -D harness_capture` and
works with either setting of `lime_howlerjs`. The probe checks context
selection, manager initialization, and real media-element loading, seeking,
playback and pause.

Compile `LimeAudioContextNativeProbe` for HashLink with the guarded reference
libraries and `-D harness_capture -D desktop -D linux -D lime_cffi
-D lime_openal -D lime_vorbis`. Run it with the pinned `lime.hdll` and
`ALSOFT_DRIVERS=null`. Build the Flight candidate with `-cp lime/src`
in the project HXML and run under SDL and Winit. The probe reopens the listed
playback device and checks its extension names, core and EFX versions, and
negotiated context attributes when supported. The Flight run also checks
global device queries and the manager's lifetime as the window opens and closes.

For playback through the manager, build `NativeAudioDeviceSuspendProbe` with
`-cp lime/src -D harness_lime_audio_manager` and run it through
`native-sound-capture.mjs --suspend`. The capture checks pause and resume
against the decoded voice and the queued PCM stream.

### Lime OpenAL static sources

Build `LimeOpenALStaticProbe` with the same native reference and candidate
settings. The guarded probe checks PCM buffer metadata, cross-context
ownership, static source state, and sample and byte offsets. For the candidate
on SDL and Winit, run `native-sound-capture.mjs --openal-static` with the compiled
probe command. It checks stereo PCM at double pitch, a silent interval
during manager suspension, and a gapless mono loop with alternating samples.

### Lime OpenAL streaming sources

Build `LimeOpenALQueueProbe` with the same native reference and candidate
settings. The guarded probe checks queue formats, processed buffer counts,
and offsets before and after removing a buffer. Run the Flight probe on SDL
and Winit with `native-sound-capture.mjs --openal-queue`. It checks frame order
during live refill and interpolation at the boundaries of a 22.05 kHz loop.

### Lime OpenAL buffer loop points

Build `LimeOpenALBufferLoopProbe` with the same native reference and candidate
settings. Run `node test/harness/native-openal-loop-capture.mjs --reference hl
loops.hl` against guarded Lime. Omit `--reference` on SDL and Winit. The probe
checks integer metadata and loop point validation. The capture checks the
intro, custom loop, one-shot tail and full streaming loops. The Flight
capture also checks half-speed interpolation across the loop boundary.

### Lime OpenAL PCM formats

Build `LimeOpenALPCMFormatsProbe` with the same reference and candidate
settings. Run `node test/harness/native-openal-pcm-formats-capture.mjs
--reference hl formats.hl` against guarded Lime. Omit `--reference` for
SDL and Winit. Both mono and stereo captures check float32 and double samples
and all 256 A-law and mu-law codewords through static and streaming sources.
The probe also checks encoded byte offsets and queue format validation. The
Flight candidate uploads from a nonzero typed-view offset.

### Lime OpenAL ADPCM

Build `LimeOpenALADPCMProbe` with the same reference and candidate settings.
Run `native-openal-adpcm-capture.mjs` with `--reference` for the guarded
Lime run, or with the Flight desktop probe command for SDL and Winit. The
capture compares two full decoded blocks for mono and stereo IMA4 and
MS ADPCM at default and custom alignments. The probe also checks decoded
buffer metadata, compressed byte offsets, mixed-alignment queues, and
nonzero input view offsets on Flight.

### Lime OpenAL multichannel playback

Build `LimeOpenALMultichannelProbe` with the same reference and candidate
settings. Run `native-openal-multichannel-capture.mjs` with `--reference`
for Lime, or with the Flight desktop probe command for SDL and Winit. It
measures each speaker and the combined signal for five layouts and four
encodings through the stereo output. The probe also checks the legacy quad
aliases, encoded offsets, and rear versus front stereo queue validation.

### Lime OpenAL B-format

Build `LimeOpenALBFormatProbe` with the same reference and candidate
settings. Run `native-openal-bformat-capture.mjs` with `--reference`
for Lime, or with the Flight desktop probe command for SDL and Winit.
The capture checks 2D and 3D input in 8-bit, 16-bit, float32 and mu-law,
source and listener orientations, and listener-relative playback. It
compares the settled output during live rotations and checks Flight for
lost, repeated, or silent frames.

Pass `--extended` before the probe command to check `AL_SOFT_bformat_ex`.
Use `--reference --extended` for Lime. The extended run covers FuMa and
ACN ordering with FuMa, SN3D and N3D scaling in both layouts. It also
checks property writes before and after upload, rejects changes on
referenced buffers, and verifies queue compatibility.

### Lime OpenAL source routing

Build `LimeOpenALSourceRoutingProbe` with the same reference and candidate
settings. Run `native-openal-source-routing-capture.mjs` with `--reference`
for Lime, or with the Flight desktop probe command for SDL and Winit. The
capture checks both direct-channel modes, stereo source angles, and the
settled output after live property changes. It also checks the silent
interval when drop mode has no matching output speakers.

### Lime OpenAL listener

Build `LimeOpenALSpatialProbe` with the same native reference and candidate
settings. The guarded probe checks context-local position, velocity, gain,
orientation, distance and Doppler settings. It also checks float and integer
source arrays, buffer attachment by numeric name, and property errors. Run
the Flight probe on SDL and Winit with `native-sound-capture.mjs --openal-spatial`.
It checks deferred listener updates, stereo channel gains during live playback,
distance attenuation, source cones, relative coordinates, and Doppler playback
length while using the source array controls.

For `AL_EXT_source_distance_model`, build `LimeOpenALDistanceModelProbe` and
run it through `native-openal-distance-model-capture.mjs`. Use `--reference`
for guarded Lime. The probe checks capability state, property validation and
context isolation. The capture measures distance gain relative to the
unattenuated signal, including clamping and changes while a source plays.

Build `LimeOpenALGainClampProbe` for `AL_SOFT_gain_clamp_ex` and run it through
`native-openal-gain-clamp-capture.mjs`. Use `--reference` for guarded Lime. The
probe checks the global gain limit, extended source gain bounds and validation.
The capture measures when listener and filter gain enter the limit for stereo,
spatial mono and filtered echo sends. The Flight build needs the filtered-send
SDK.

### Lime AudioSource listener

Build `LimeAudioSourceListenerProbe` with the same native reference and
candidate settings. The guarded probe checks that assigning position selects
the unattenuated distance model and that public gain and pitch report the
requested values. On SDL and Winit, run
`native-sound-capture.mjs --lime-listener` with the probe command and
`test/fixtures/media/vorbis-left-tone.ogg` as its argument. The capture checks
live listener changes, context isolation and closure, Doppler playback length,
stereo channel placement, and a muted Vorbis stream.

### Lime OpenAL direct filters

Build `LimeOpenALFilterProbe` with the same native reference and candidate
settings. Run `node test/harness/native-openal-filter-capture.mjs --reference hl
filters.hl` with the guarded Lime build and its OpenAL Soft WAVE backend.
For Flight, omit `--reference` and run the compiled probe command with each
desktop window backend. This requires a Flight SDK built with the direct-filter
mixer extension. The runner compares low-pass, high-pass and band-pass gain
against the measured Lime fixture, then checks live filter reattachment and
removal in a continuous 32,768-frame recording on Flight.

### Lime OpenAL echo sends

Build `LimeOpenALEchoProbe` with the same reference and candidate settings.
Run `node test/harness/native-openal-echo-capture.mjs --reference hl echo.hl`
against guarded Lime. Omit `--reference` for Flight and run the candidate on
SDL and Winit with the echo-enabled desktop SDK. The runner compares the two
slots' stereo taps and the damped feedback tail with the reference fixture.
It includes mono and stereo input, fractional delay rounding, and a dry
impulse after the sends are removed.

### Lime OpenAL filtered sends

Build `LimeOpenALFilteredSendProbe` with the same reference and candidate
settings. Run `node test/harness/native-openal-filter-capture.mjs --auxiliary
--reference hl filtered.hl` against guarded Lime. For Flight on SDL and
Winit, use the filtered-send desktop SDK and omit `--reference`. The runner
compares the three filter responses on an echo send at index 15. The probe
also checks slot and filter name validation and send-count negotiation.
The Flight capture checks that reattaching the filter and detaching the send
preserve every dry frame during playback.

### Lime OpenAL automatic modulation

Build `LimeOpenALModulationProbe` with the filtered-send SDK settings. Run
`node test/harness/native-openal-modulation-capture.mjs --reference hl modulation.hl`
against guarded Lime. Omit `--reference` for the SDL and Winit candidates.
The runner compares the measured low-frequency gain and high-to-low ratio
for cone and air absorption controls, automatic and manual echo slots,
and stereo input.

### DNS loopback

The runner provides a local TCP DNS server and checks A, AAAA, MX, PTR and
SRV questions. The probe verifies returned fields, asynchronous events,
IPv4 and IPv6 reverse lookups, and errors without contacting an external
resolver.

```sh
node test/harness/native-dns-loopback.mjs haxe -cp openfl/src -cp test/harness/probes --run DnsResolverProbe
```
