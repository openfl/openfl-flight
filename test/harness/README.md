# Compatibility harness

The harness compiles the same scenario sources against stock OpenFL 9.6.0 with Lime 8.4.0, which captures the
fixtures, or against openfl-flight, which compares with them. Run every command from the repository root.

## Comparing

openfl-flight is compared on the three targets Flight 0.8.0 runs: the browser (ESM), HashLink and hxcpp. The gate
(`test/flight-app/gate.sh`) runs all three with every scenario.

```sh
# HashLink and hxcpp, built with lime-flight's own Flight binary through lime/tools/flight/build-flight-app.mjs
bash test/harness/compare-native.sh hl
bash test/harness/compare-native.sh cpp
# The browser, in Chromium with Flight's ESM build
node test/harness/run-js-esm.mjs --flight-root "$(haxelib libpath flight)" --package all --browser /usr/bin/chromium
```

`compare-native.sh <hl|cpp> [define ...]` writes `harness.hxml` in `build/test/harness-<target>` (`HARNESS_OUT`
names another directory) from `compare-hl.hxml` or `compare-cpp.hxml` and the given defines, builds it and runs it,
HashLink on lime-flight's runtime under `xvfb-run -a` (`HARNESS_DISPLAY` replaces that). A run reports 128 entries and
exits nonzero on any `FAIL` or `BLOCKED`. The Chromium catalog blocks only the 9 scenarios built on a type stock OpenFL's HTML5 build does not have (`ScenarioRegistration.browserBlocker`); `browser-blocked.json` lists each with the stock guard that leaves it out. The catalog exits nonzero on any `FAIL`, when the blocked set differs from that list in either direction, or when a blocked scenario's reason differs from the list's. Scenarios that mix such types with HTML5 ones run, with the `sys`-only parts under `#if sys` and null in their browser overlay. A scenario that waits on real time (utils/timer, display3d/core) also registers `runAsync`: in a browser the harness hands it done and fail callbacks and polls the page's timers instead of blocking, and every other target runs it as before. A failing scenario reports every differing path, not only the first: its
`FAIL` line gives the count, and each path follows on an indented line. The executable accepts `--scenario name` to
isolate a failing case.

The eval interpreter, Neko and the plain JavaScript target are no longer compare targets: Flight 0.8.0 has no backend
for them (`flight_hx.Package.configure()` accepts cpp, hl, or JavaScript with `flight_esm`). The interpreter still
captures, as below.

`harness_package` selects comma-separated groups at compile time and `harness_scenario` exact fixture names; excluded
scenario classes are never loaded. Unknown selectors and empty intersections are compile errors, so a typo cannot
produce a passing empty run. `all` removes the filter. On the native targets pass them as defines
(`bash test/harness/compare-native.sh hl harness_scenario=geom/point`); the browser runner takes `--package` and
`--scenario`. Groups normally match the fixture name's first component. `geom/perspective-projection` and
`geom/transform` construct a Stage or Sprite and belong to `geom-display`.

The browser runner packages Flight's consumer ZIP, compiles `compare-js-esm.hxml` with Flight's ESM generator, bundles
it and compares batches in fresh Chromium processes, retrying unfinished cases in smaller batches. It needs `TMPDIR`
short enough for Chromium's socket path. Chromium runs headless with the WebGL backend from `browser-gl.mjs`, under `xvfb-run -a`
when `DISPLAY` is unset (`HARNESS_BROWSER_XVFB=0` turns this off). `--out-dir` changes the `build/test/harness-esm`
artifact directory. `HARNESS_DEFINES` adds `-D` defines; `harness_stack` prints the stack of a failing scenario and
`harness_dump_actual` its result.

## Capturing

Fixtures are captured from stock OpenFL 9.6.0 with Lime 8.4.0, registered in a haxelib repository of their own (the
capture guard rejects lime-flight and openfl-flight, and checks the stock sources' digests):

```sh
HAXELIB_PATH=/path/to/stock-registry haxe test/harness/capture.hxml
```

Capture rewrites the matching files under `test/fixtures/`; review every changed value before committing them, and
see the [fixture provenance audit](../../agents/fixture-provenance.md). No fixture is edited by hand.

The interpreter runs stock's Haxe code paths. Where stock HashLink takes Lime's native code instead, or the
interpreter cannot produce a value, the fixture is captured on stock HashLink with Lime's prebuilt `lime.hdll`:

```sh
haxe -cp test/harness/src -main harness.Main -lib lime:8.4.0 -lib openfl:9.6.0 \
  -D lime_cffi -D harness_capture -D harness_scenario=utils/byte-array-lzma -hl build/test/reference.hl
LD_LIBRARY_PATH=<lime 8.4.0>/ndll/Linux64:<hashlink> xvfb-run -a hl build/test/reference.hl
```

The 9.5.3/8.4.0 capture (2026-12-28) and the 9.6.0/8.4.0 one (2026-12-31) kept three fixtures as they were captured on
9.5.2/8.3.2, because the interpreter's values for them are not stock's: `filesystem/file`, `desktop/native-window` and
`utils/byte-array`. Stock Lime 8.4.0 with OpenFL 9.5.3 on HashLink confirmed the kept values
(`evidence/recapture-84/hl-stock`); they have not been re-confirmed on 9.6.0. `utils/byte-array-amf` is
captured on HashLink, as the interpreter cannot copy the encoded bytes.

The browser overlays (`<scenario>.browser.json`) are captured from stock's HTML5 build in Chromium:

```sh
HAXELIB_PATH=/path/to/stock-registry node test/harness/capture-html5.mjs --browser /usr/bin/chromium --write
```

It captures every scenario that has an overlay, or those named, and writes only the fields each overlay already holds.
`--dump <dir>` with named scenarios writes each one's whole stock capture to `<dir>/<scenario>.json` instead, overlay
or not, and writes no fixture, so two browser builds can be compared with `diff -r`.

The browser harness runs in the distribution's `chromium` package (Debian and Ubuntu: `sudo apt-get install chromium`),
the browser the overlays were captured in. Chrome for Testing (Playwright's browser) resolves a missing font family and
the default serif differently, and stock OpenFL 9.6.0's own results change with it: in Chrome for Testing 159.0.8154.6
a missing family no longer measures as `_serif` (`text/font-fallback`) and the wrapped field in `text/unmapped` breaks
into three lines, against two in Chromium 159.0.8154.58, on stock and openfl-flight alike (2027-01-01). `run-js-esm.mjs`
prints the browser's version and stops before building when it is Chrome for Testing.

## Target differences

A target's comparison reads the fixture with its overlay (`.browser.json` or `.native.json`) over it, then permits the
differences recorded under `test/fixtures/target-differences/`:

- `flash-divergences.json`: where openfl-flight follows Flash over stock, each with the Flash reference in
  `agents/flight-gaps.md` (`interp` is the fixture's value, `expected` the target's);
- `observations.json`: stock's own value on that target where it differs from the interpreter's (`reference`); a record
  with `toolchain` holds only for C++ builds on that toolchain (`libhxcpp`, or `hxcpp` for hxcpp 4.3.2), as stock's
  string for a NaN is `NaN` on libhxcpp and `nan` on hxcpp 4.3.2;
- `environment-dependent.json`: paths whose values depend on the machine or build, checked by structural rules in
  `harness.EnvironmentDependent` instead (text measured with the installed fallback font in the browser; the
  platform names stock puts in `Capabilities.manufacturer` and `os` only when the build defines them);
- `static-defaults.json` (cpp and hl): reviewed paths where a fixture's interpreter null may equal the member's
  primitive default, each citing the stock member and source line.

After a re-capture, move the records onto the new fixtures with the tool, not by hand:

```sh
python3 test/harness/refresh-target-differences.py <revision with the previous fixtures> [--write]
```

A record whose `interp` equals the previous fixture's value takes the new one; a record whose target value now equals
the fixture is removed; a record that matched neither is reported and left. The files keep their layout.

Validate the comparison policy separately from Flight compatibility:

```sh
haxe test/harness/static-defaults-test.hxml --interp
```

The C++ harness enables `HXCPP_CHECK_POINTER` and `HXCPP_STACK_TRACE`, so a null pointer operation throws a catchable
String (`Null Object Reference`) and compare can report every scenario. Where that String matches the captured error
class, no adapter guard is required.

The desktop fixture for `geom/transform` reads two fields from `geom/transform.native.json`, captured from stock's
native renderer with `harness_native_transform_capture` and Lime Cairo. With the desktop gamepad bindings,
`ui/game-input` sends synthetic controller records through the shared host signal, so it runs without a controller.

Add scenarios to `harness.Scenarios`. Scenario code uses only the public `openfl.*` API and returns JSON-compatible,
deterministic data. Run the registration checks with `python3 test/harness/registration_test.py`.

### Lime behavior fixtures

The [Lime behavior suite](lime/README.md) captures observations against stock Lime 8.4.0 and compares lime-flight. Its
capture guard requires the stock Lime source digest and does not need OpenFL.

To regenerate the Lime API snapshot from the pinned release, run
`node scripts/check-public-api.mjs --lime-reference /path/to/lime-8.4.0 build/lime-api.txt --write-snapshot`.
Use `--lime-api /path/to/lime-flight build/lime-api.txt` to compare a candidate against the snapshot.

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
