# Lime compatibility fixtures

## Lime 8.4.0

The compatibility target is Lime 8.4.0 (tag 2cc15bca) with OpenFL 9.5.3; lime-flight has no other Lime mode.
The [public API snapshot](../../fixtures/lime-8.4.0-public-api.json) and the
[guarded behavior captures](../../fixtures/lime-behavior-8.4.0) are taken from the pinned release. The release,
source and offline dependency hashes are recorded in [the source pins](../vendored-sources.json).

To capture or compare the API, use `scripts/check-public-api.mjs --lime-reference` or `--lime-api`. Keep the
release source outside this checkout for guarded Haxe captures. The checker prints each package's totals and each
missing or changed signature.

For the behavior captures, use the commands below with the 8.4.0 release and add `-D lime=8.4.0` to the reference
and candidate builds. For the stock native build also supply `-D lime_sdl_sound` so the HashLink types match the
release libraries.

### Audio decode comparison

`audio-decode/AudioDecodeProbe` decodes each file in `test/fixtures/media/decode` through `AudioBuffer.fromFile`
and `fromBytes` and prints the channels, rate, sample size, frame count, first and last samples and a SHA-1 of all
of them. `audio-decode/make_fixtures.py` writes those files (AIFF, AIFC, AU in three encodings and headerless, FLAC at 8, 16
and 24 bits through the system libFLAC 1.5, VOC with each block type SDL_sound reads, raw PCM, and truncated AIFF,
AU and VOC, and Shorten written by a small encoder that mirrors SDL_sound's decoder: every prediction, LPC, a
running mean, bit shift and block size changes, versions 0 to 3, each sample type, a search past leading data and
a stream without its QUIT command), byte for byte the same on every run. Build the project in
`audio-decode` with `lime build linux [-hl] -release`, set `LIME_AUDIO_DECODE_FIXTURES` to the fixture folder, and
run it from its output folder through `check-behavior.py --suite audio-decode capture|compare
hl|cpp -- <command>`. The reference is built against the stock 8.4.0 release with `-D harness_lime_capture -D
lime_sdl_sound`, and is in `test/fixtures/lime-audio-decode-8.4.0` (the same on HashLink and hxcpp). lime-flight
matches it on both (2026-12-25).

### Tools tests

`check-tools.sh` runs Lime 8.4.0's tools tests (`vendor/lime-8.4.0/tests/tools`, 875 tests run)
against lime-flight's tools, built as the `lime` command builds them, in a folder laid out as the lime haxelib
(lime-flight's `haxelib.json`, `include.xml`, `src`, `tools`, `run.n` and `extraParams.hxml`). lime-flight
carries only `templates/default/icon.svg` of Lime's templates, so the run takes stock's `templates` folder
from `LIME_84_SOURCE`.

```sh
LIME_84_SOURCE=<Lime 8.4.0 checkout or release> \
  sh test/harness/lime/check-tools.sh build/lime-tools
```

The gate runs it through `gate-tools.sh`, which takes stock's templates and the tests' utest, hxp and format from the
pinned archives in `SUITE_PINS` and compares the run with the committed stock result,
`stock/lime-8.4.0-tools.json`. It fails when a test stock's tools pass fails or does not run here, unless
`tools-not-applicable.json` lists it with its reason (the tests that read Lime's own repository, and
`PackedLibraryTest`'s favicon, below).

```sh
SUITE_PINS=<pinned archives> bash test/harness/lime/gate-tools.sh
```

The stock result is recorded from Lime 8.4.0's own tools running the same tests, built as its `tests/tools/test.hxml`
builds them, from a Lime 8.4.0 checkout (2cc15bca) registered as `lime`:

```sh
cd <Lime 8.4.0>/tests/tools
haxe -main ToolsTestMain -neko bin/tools-tests.n -D lime -cp src -cp ../../src -cp ../../tools \
  -cp ../../tools/platforms -lib format -lib hxp -lib utest
neko bin/tools-tests.n > stock-tools.log
python3 <this repository>/test/harness/lime/check-tools.py record stock-tools.log \
  <this repository>/test/harness/lime/stock/lime-8.4.0-tools.json
```

Measured 2026-12-29 on Linux. Stock is the Lime 8.4.0 checkout (2cc15bca) running the same tests on its own
tools, built as its `tests/tools/test.hxml` builds them (no native library, as Lime's CI runs them).

| | Passing assertions | Failing assertions | Errors | Tests failing |
| --- | ---: | ---: | ---: | ---: |
| Stock Lime 8.4.0 | 3,577 | 8 | 0 | 6 |
| lime-flight | 3,306 | 8 | 51 | 57 |

- Both fail the same three: `BuildEnvironmentTest.testABuildWithAnHxcppThatIsNotLibhxcppWarns` and the two
  `ElectronOutputTest` cases.
- Stock alone fails three `CommandLineTest` cases: `testAMainClassInASourcePathIsFound` and the two
  `testDisplayReads...ProjectFile...` cases.
- 53 that only lime-flight fails read Lime's own repository rather than running the tools: its CI workflow
  (`WorkflowTest`, 24), native C++ and Objective-C sources and build lists (`DesktopSourceTest` 13,
  `VulkanSourceTest` 6, `NativeBuildFlagsTest` 3, `AndroidSourceTest` 2, `NativeFilesTest` 1), and its
  changelog and Android extension files (`ChangelogTest` 1, `WindowsOutputTest` 2, `AndroidOutputTest` 1).
  Those errors stop each test early, which is why fewer assertions run.
- `PackedLibraryTest.testPackedAssetsAreNotCopiedToTheOutputFolder` finds `favicon.png` beside the pack in an
  html5 output. lime-flight's tools draw Lime's default icon without a native library (review ruling,
  2026-12-27), so an html5 update with no icons writes the favicon stock's release writes
  (`test/flight-app/check-default-icon.sh`). Stock passes only because its test process cannot draw the
  icon: built without its native library it has no SVG drawing, and built with it (`test-native.hxml`) its
  `svg.n` is looked for in the test's own haxelib folders, which hold none, so it writes no favicon either way.
- Fixed on 2026-12-29: the `ZestTargetTest` cases that read what the tools say before lime-flight refuses the
  target (`ZestHelper.refuse` now says stock's library, host and application id errors first), the
  `HXProjectTest` cases that read a `<template path>` file from an html5 output (`FlightPlatform` now writes
  template assets), and `HaxeThreeSourceTest` (no `#if` asks `target.threaded` inside a condition).

- `OpenURLTest.testOpeningDoesNotWaitForXdgOpen` can error in its teardown, while the stand-in `xdg-open` it
  starts is still writing; it passed on the other runs, and `CommandHelper` is stock's.

The support directory does not change the results: the run with Lime 8.4.0's `src` as the support
gives the same tests.

### Lime 8.4.0 suite results (HashLink, 2026-12-27)

The 8.4.0 suite as the lime gate, run once over the whole suite on SDL HashLink under Xvfb (`evidence/repin-840`
beside the repo: `unit-stock-hl.log`, `unit-flight-hl.log`, `compare-flight-hl.txt`).

- **Stock 8.4.0**: 2,853 pass, 12 fail, 40 skip. Its failures, by their messages (causes not investigated): the six
  video-over-HTTP cases (`VideoNetworkTest` five, `VideoTextureOpenGLTest.testATextureVideoThatCannotSeekKeepsPlaying`:
  "Cannot open http://127.0.0.1:…/video.mp4"); the two unresolvable-name cases (`CURLEasyTest` got no error,
  `HTTPRequestTransferTest` got 403, as from this sandbox's proxy); `WindowOrderTest.testWindowsAreStackedAsAsked`
  (Xvfb has no window manager); `StorageVolumeTest.testTheSystemVolumeIsListed` ("/ is not listed");
  `VideoInputTest.testVideoSourceWithoutVideoPlaysToTheEnd` ("a second of sound played in 0 s", with
  SDL_AUDIODRIVER=dummy); and `MediaMisuseTest.testPlayingTogetherWhatCannotPlayStartsTheRest`.
- **lime-flight**: 2,550 of the 2,689 cases stock passes in the 188 classes compared, with 15 cases not applicable
  (`not-applicable.json`, each with its reason) and `HTTPRequestTransferTest` and `AudioStreamVorbisFileTest` left
  out because their setup calls Lime's native backend classes.
  - 103 report nothing: the audio classes gated on `lime_sdl_sound` and `lime_audio_test_hooks` (below), and the two
    classes left out.
  - 36 fail. 30 of them are cases new in 8.4.0: `FrameConfigurationTest` (8, a frame profile set before the first
    window), `WindowAttributesTest` (3, context defaults and vsync), `BytePointerTest` (2), the HTTP progress and
    redirect cases (7), the idle-frame-rate sleep (2), `VideoSourceLoopTest` (2), `SystemOpenTest` (2, xdg-open),
    and single cases of `WindowTest`, `ImageCopyTest`, `ImageFillTest`, `VideoTextureOpenGLTest`,
    `ApplicationEventTest` and `HTTPRequestMethodsTest`. Six passed on 12-24: two SVG icon cases and the menu-bar
    leak case report that their tool (Neko's svg.n, a menu bar) cannot run here; `ImagePixelTest`'s dirty-flag case,
    `HTTPRequestRedirectTest.testARedirectLoopFails` and `AudioBufferLoadTest`'s long-decode case are open.
- The first full runs ended in an X I/O error before finishing; both causes were lime-flight's and are fixed:
  a display read quit SDL video and closed its X display, and a forked child that failed to exec (HashLink's
  `process_run`) ran the window notices' destructor and closed the parent's X connection.

### Vendored utest suite

`check-unit.py` makes a separate copy of the project with a structured reporter.
The source suite and utest remain byte-identical to their pinned inputs.
The gate includes tests that report passing results on the guarded stock
release and checks those same case IDs on lime-flight. Failed and ignored
stock results remain in the output. The offline project filters the two
public TLS tests and the public WebSocket test. The in-suite servers
listen on loopback.

```sh
python3 test/harness/lime/check-unit.py prepare build/lime-unit/stock --reference
# In the generated stock project and its isolated haxelib registry, with OpenAL Soft's null output:
ALSOFT_DRIVERS=null xvfb-run -a haxelib run lime test linux -hl -release -Dtravis
# Capture stdout in the stock log and repeat per target. Then, from the repository root:
python3 test/harness/lime/check-unit.py prepare build/lime-unit/flight --stock-log "$STOCK_LOG"
# In the generated Flight project and its isolated haxelib registry, with SDL's dummy output:
SDL_AUDIO_DRIVER=dummy xvfb-run -a haxelib run lime test linux -hl -release -Dtravis
# After recording the Flight log, from the repository root:
python3 test/harness/lime/check-unit.py compare "$STOCK_LOG" "$FLIGHT_LOG"
```

The gate runs this as `test/harness/lime/gate-unit.sh <hl|cpp>`, against the stock results committed in
`stock/lime-8.4.0-hl.log` and `stock/lime-8.4.0-cpp.log`. Those are recorded from full stock runs with
`check-unit.py record <stock log> <output>`, which keeps one result per case with the environment's skips folded in,
and are regenerated only on a re-pin, as fixtures are. The script exits non-zero when a stock-passing case fails or
reports nothing, unless `not-applicable.json` lists it.

Stock's hxcpp run cannot get past these cases on this machine, so its reference is a run prepared without them
(`--exclude` for each case, and `--classes '^(?!graphics\.ImageFlatPrimTest$)'` for the class), and they have no
stock result (2026-12-28):

- segmentation fault: `net.CURLTest.testCollectingWhileATransferRunsOnAnotherThread` and
  `media.OpenALTest.testDeletedObjectsCollectedLaterLeaveTheNextObjectsAlone` (both pass on stock HashLink and stay
  gated there);
- no further result for 86 minutes, three times, in three cases of `graphics.ImageFlatPrimTest`
  (`testUnmultiplyAlphaGivesWhatTheObjectPrimGives`, `testThresholdGivesWhatTheObjectPrimGives` and, with those two
  excluded, `testSetPixelsGivesWhatTheObjectPrimGives`), so the class is left out;
- "Memory exhausted": `net.CURLEasyTest.testPostFieldsLastUntilTheTransfer`, as in the recovery run below.

Both runs have an audio output that plays, so the audio cases are exercised on both sides (review ruling,
2026-12-28). A machine with no working sound output gives stock no device at all: OpenAL Soft leaves out its null
output unless `ALSOFT_DRIVERS` names it, and the audio cases then pass without playing. `ALSOFT_DRIVERS=null` gives
stock OpenAL Soft's null output, which mixes in real time without a sound card; `SDL_AUDIO_DRIVER=dummy` gives
lime-flight, whose output is Flight's SDL host, SDL's equivalent. Neither variable reaches the other's library.

A candidate build defines `lime_sdl_sound` and `lime_openal` by default, as Lime's native builds do; pass
`--no-native-audio` for a browser candidate, since stock's HTML5 build defines neither. The suite compiles its audio classes only under them, and lime-flight's library reads
neither define, so this is a test-build setting that changes which cases compile, not how lime-flight behaves
(review ruling, 2026-12-27). Without it those cases report nothing.

`not-applicable.json` takes three kinds of entry, each with its reason, all for cases that need Lime's own backend
(its private `NativeCFFI` bindings, `__backend` objects, test hooks and private fields):
- a case (`media.OpenALTest.testDroppingASourceAndItsBuffersLeavesNoError`): the case is removed from the candidate
  project, in every copied class, as a selected class may call into another's helpers;
- a whole class (`media.AudioStreamQueueTest`), when its setup needs Lime's backend: the class is not registered;
- a helper a child copy of the application runs (`media.AudioManagerTest.runChildCheck`): it is removed with the
  TestMain hook that calls it.

Helpers that nothing left calls are removed with them, so a helper only removed cases used does not keep Lime's
backend in the build.

`flight-cases/` holds lime-flight's own test classes, in Lime's package layout (`flight-cases/system/
DisplayConnectFlightTest.hx` is `system.DisplayConnectFlightTest`), for behaviour stock gets right in its own backend
that Lime's suite cannot reach on lime-flight's. A candidate project copies and registers the ones `--classes`
selects (a reference project never does), and `compare` lists them as lime-flight's own and gates every one of their
cases: a case that fails or a selected class that reports nothing fails the gate. A flight case may not take the name
of one of Lime's test classes. The first is the display connect case (review-9fd933c4, 2026-12-30): two connects in
one pump and a connect for a display that has gone again, which stock's SDLApplication handles by finding the
connected display by what it is (Lime's `DesktopSourceTest.testAConnectedDisplayIsNotLookedUpByALateIndex`).

Use `linux` without `-hl` for hxcpp. For Chromium, build or test `html5`
with `-Dtravis`, then pass the URL of the served output to
`run-unit-chromium.mjs`. Set `CHROMIUM` to the browser executable. For eval,
use `haxe --interp` from the generated project with the prepared `src`, utest,
and the appropriate Lime source on the class path. For stock eval also add
the harness source and `-D harness_lime_unit_reference`. Use `--classes` with
`prepare` and `compare` to reproduce a class subset.

The builder's app/system/ui regression set (27 classes, 251 tests on
HashLink and hxcpp, run with `OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_AUDIO_DRIVER=dummy`
under `xvfb-run -a`) is prepared with:

```sh
python3 test/harness/lime/check-unit.py prepare build/lime-unit/regression --classes '^(app\.(EventTest|FrameOptionsTest|FrameSwapCollectorTest|FutureTest|PromiseTest|TimerThreadTest|WorkerPromiseTest|ApplicationBackgroundTest)|system\.(BackgroundWorkerTest|CacheDirectoryTest|FileSystemInfoTest|LocaleTest|SensorTest|ThreadPoolTest|TimerTest|TrashTest|UserIdleTimeTest|UserDirectoryTest)|ui\.(KeyCodeTest|KeyModifierTest|WindowCompositorTest|WindowEventTest|WindowFullscreenStateTest|WindowOrderTest|WindowStateTest|WindowDisplayTest|GamepadTest))$'
```

At Flight 4c413c7d (Flight-hx 9f833144), whose SDL host passes over a vanished gamepad, takes background events
as they are sent, makes transparent windows and stacks windows, every test passes on SDL under Xvfb: 642 of 642
assertions on HashLink and 643 of 643 on hxcpp, including the compositor case and
`ui.WindowOrderTest.testWindowsAreStackedAsAsked`. Flight verified these capabilities on Linux X11 only. The OpenGL
software fallback hook is not applicable (`not-applicable.json`).

The text classes (`text.FontTest`, `FontRenderTest`, `FontGlyphOutputTest`, `FontReleasedDuringACallTest`,
`HarfBuzzFontTest`, `HarfBuzzBufferTest`, `HarfBuzzSetTest`, `UTF8StringTest` and `SystemFontTest`) pass in full on
HashLink and hxcpp (1,167 assertions each) with:

```sh
python3 test/harness/lime/check-unit.py prepare build/lime-unit/text --classes '^text\.(FontTest|FontRenderTest|FontGlyphOutputTest|FontReleasedDuringACallTest|HarfBuzzFontTest|HarfBuzzBufferTest|HarfBuzzSetTest|UTF8StringTest|SystemFontTest)$'
```

`SystemFontTest` reads the machine's fontconfig fonts: without a font for Japanese text it traces that the fallback
to one was not tested, and without an italic face of the `sans-serif` family it traces that the regular face was
given, as stock does.

Transparent windows (`ui.WindowCompositorTest`, and the transparency cases of `ui.WindowTest`) use Flight's
transparent window option on SDL and Winit. Under Xvfb they pass on SDL and Winit HashLink and SDL hxcpp: the
transparent window gets a 32-bit visual and no `_NET_WM_BYPASS_COMPOSITOR`, and the opaque window made after it a
24-bit visual with the property `1`, as with stock Lime. Xvfb runs no compositor, so whether the desktop shows through
can't be seen there; that needs a compositing window manager. The compositor cases need `xprop`, and pass saying why
without it.

Drops need a desktop SDK built with `lime/native/flight/desktop-window/sdl-drop-events.patch` for `onDropStart`, `onDropText`
and `onDropEnd`; an older SDK still gives `onDropFile`. On SDL a drop comes as SDL sends it: on X11 dropped text is
split at its line breaks into one `onDropText` per line, as stock Lime's SDL does. Winit takes only files (it refuses
text) and only paths that exist; the files it reports together come between one start and end.
`test/flight-app/LimeDropProbe` (built with `-cp lime/src -D lime_flight -D lime=8.4.0 -D lime_cffi`) checks
this under X11: `test/display-smoke/check-native-lime-drop.sh` drops text and files on it with
`test/display-smoke/xdnd-send.py`, a small XDND source over `libX11` (pass `--files-only` for a Winit build).

Clipboard formats (`system.ClipboardFormatTest` with `LIME_TEST_CLIPBOARD=1`) need a desktop SDK whose
`openfl_desktop_text.h` has `openfl_desktop_clipboard_set_items`; with an older one `setData` takes only text, and
the format cases pass with stock's trace that only text was tested. Under Xvfb all of them pass on HashLink and
hxcpp, and on Chromium, where the headless browser refuses the page's write and that case traces it, as on stock.

`system.StorageVolumeTest` fails `testTheSystemVolumeIsListed` on lime-flight as on stock where `/` is an overlay
mount, as in a container: only block devices are listed. `system.SecureStorageTest` traces its keyring cases as
untested unless `LIME_TEST_SECURE_STORAGE=1`. With no libsecret here, they were run against a file-backed stand-in
for `libsecret-1.so.0` on `LD_LIBRARY_PATH` (2026-12-22): every case passed, 18 methods on hxcpp (139 assertions,
with the class's no-session-bus and later-run cases) and 16 on HashLink. A real keyring has not been tried.

`media.AudioBufferLoadTest` fails `testTheMainThreadKeepsRunningWhileALongSoundDecodes` on lime-flight HashLink (a
known failure, queued, 2026-12-25): the main thread went 743 ms without an update while a sound that takes 438 ms to
decode loaded. It failed the same way on 2026-12-24, before Shorten decoding was added.

`ui.DragDropTest` passes on HashLink, hxcpp and Chromium. On native targets its drags go through
`NativeApplication.handleDragEvent`, as Lime's suite drives them. Real X11 drags are checked by
`test/display-smoke/check-native-lime-drag.sh` with `test/flight-app/LimeDragProbe`: text and files dragged onto
its drop target by `xdnd-send.py`, which sends to the target's `XdndProxy`, and text dragged out of one of its
windows onto the other with xdotool's pointer. It passes under Xvfb on SDL with HashLink and hxcpp, and on Winit
with HashLink.

`ui.InputEventTest` passes on HashLink (SDL and Winit) and hxcpp. Its long composition is SDL 2's
`SDL_TEXTEDITING_EXT`, which Lime takes while text input is off; see "Text input on and off" in
`agents/flight-gaps.md`.

`LimeMouseLockProbe` is driven by `test/display-smoke/check-native-lime-mouse-lock.sh`, which finds the probe's
window with `xwininfo` (and its focus-change mode needs `xmessage`). Where `xwininfo` is missing, find the window
with `xdotool search --classname`, which reads `WM_CLASS` and matches in any locale, or with `xdotool search --name`
under `LC_ALL=C`: in a UTF-8 locale SDL 3 types an hxcpp window's `WM_NAME` as `UTF-8`, which `xdotool` can't
match. SDL declined to change this, so the desktop SDK no longer patches it (see "SDL3: WM_NAME in the locale's
encoding" in `agents/flight-upstream.md`).

The classes run in an order utest picks, which differs between runs and
targets, so a test that leaves state behind shows in whichever class follows
it. `ui.GamepadTest` attaches and detaches a virtual gamepad within one test;
before Flight 4c413c7d, the stale device addition failed the SDL host's next
pump and ended the run in the next class on a frame loop. When `ui.GamepadTest` runs first, its tests run before
`exec()` has made the SDL host, so SDL is not initialised and
`testSDLsSensorAndTouchpadEventsReachTheGamepad` can't push its events; stock
Lime initialises SDL as the application is constructed. That is an open
difference, not an environment limit.

#### Measured unit results

The `media.Video*` rows were measured on 2026-12-22 with GStreamer 1.26.2 installed (gstreamer1.0-plugins-base,
-good and -libav, libgstreamer1.0-0), so stock and lime-flight decode. Earlier rows of those classes, and their notes,
were measured without it, where both take the no-decoder paths. Repeating them needs the same packages. With
GStreamer hidden from the process (its library and plugin folder bind-mounted over in a private mount namespace),
lime-flight takes those paths on HashLink and hxcpp and passed every case but `VideoBytesTest.testTheVideoIsEmbedded`
(measured before the embedding fix below; not repeated since).
lime-flight's two former `VideoBytesTest` failures were its tools giving the embedded video a file on desktop. Embedded
assets now stay embedded as stock does (`agents/flight-gaps.md`, Embedded assets on native), and both pass on HashLink
and hxcpp (2026-12-23). Its two missing `VideoSourceTest` cases, and 13 of stock's skipped ones, are
compiled only with `lime_openal`, which lime-flight does not define.
`media.CameraInputTest` was measured the same day, with the same packages, on stock and lime-flight alike: with and
without `LIME_TEST_CAMERA=1`, and on HashLink and hxcpp also with GStreamer hidden. There is no camera device here,
so only its no-device paths ran: with `LIME_TEST_CAMERA=1` both report "There is no camera, so nothing was captured".
`ui.WebViewTest` and `app.FrameLoopTest` were measured the same day with WebKitGTK 2.54.5 installed
(libwebkit2gtk-4.1-0), on stock and lime-flight alike; stock no longer skips their web view cases, and its earlier notes
for them, measured without WebKitGTK, are removed. With WebKitGTK hidden from the process, lime-flight on HashLink and
hxcpp starts and reports stock's "No web engine here" for the 20 view cases. lime-flight's four `FrameLoopTest`
failures then (an idle frame rate's sleep and resize, and a timer beside a shown window) were its loop's pacing, not
web views. Since the frame loop waits (2026-12-23, `agents/flight-gaps.md`), all 40 cases and 75 assertions pass on
HashLink with SDL and with Winit and on hxcpp, as on stock.

OpenGL (2026-12-24): `OpenGLTest` gave 12 failures and errors on lime-flight from its own GL layer (WebGL 2
offsets taken as bytes, state queries its native table did not list, `getQueryParameter`, mapped buffer pointers,
GL calls that did not follow the current context, and `Window.readPixels` reading the current context). With those
fixed (`agents/flight-gaps.md`), and with the windows' contexts sharing objects as Lime's do, it passes all 36
cases (110 assertions, as stock) on HashLink with SDL and with Winit. On hxcpp lime-flight and stock both pass the
first 20 and then end in a segmentation fault in `testGLObjectsStayRegisteredWhileOtherThreadsCollect`, so the
hxcpp cells count those 20. The fault is hxcpp 4.3.2's own: the case has three threads force full collections at
once, and a program with no Lime and no GL that does the same crashes in the same collector frame every time
(`agents/lime-upstream.md`). With that case left out, lime-flight passes the other 35 on hxcpp with no failures. Logs are in `evidence/opengl-b30` beside the repo.
On libhxcpp 6.2.2, the C++ toolchain pinned since 2026-12-31, the case passes 10 of 10 runs alone on stock and on
lime-flight, so the gate runs it with no special handling (`agents/lime-upstream.md`).

Audio input (2026-12-23) records through OpenAL Soft 1.25.2, vendored and linked statically as stock links it, for
capture only. There is no sound device here, so OpenAL Soft finds no capture device. `AudioInputTest`,
`AudioInputOptionsTest` and `ALCCaptureTest` give stock's result on every case both compile, on HashLink and hxcpp, with
and without `LIME_TEST_MICROPHONE=1`. The rows count runs without it. The cases missing from the `ALCCaptureTest` and
`AudioInputTest` rows (four and two) compile only with `lime_openal`, which lime-flight leaves undefined. A probe build
with `-Dlime_openal` gave stock's result on all six. In Chromium, stock's `HTML5AudioInput` passes all 14 cases. The
five Lime compile gates pass, and the 27-class set on hxcpp is 643/643. Logs are in `evidence/audio-input-b30`.

| Target | Stock pass | Stock fail | Stock skip | Candidate emitted | Candidate pass |
| --- | ---: | ---: | ---: | ---: | ---: |
| Eval, 30 portable classes | 530 | 25 | 0 | 530 | 501 |
| HashLink, full stock suite | 2,479 | 5 | 85 | 913 | 852 |
| hxcpp, five paired classes | 124 | 0 | 0 | 123 | 123 |
| Chromium, full stock suite | 1,086 | 2 | 4 | 769 | 700 |

Candidate counts include only IDs that passed on the corresponding stock
target. Each class cell gives **candidate passed / candidate reported /
stock passed**. Parentheses give stock failures and skips. A dash means the
class had no stock report on that target. Eval covers 30 portable classes.
Lower denominators on native and Chromium include compile blockers and
conditional cases that did not report. The broad HashLink and Chromium
candidate subsets exclude the classes implicated in the first full build
errors. The initial Chromium subset passed 651 cases. Subsequent runs passed
656, including the focused asset retry. Some compiled classes also register
different cases when a Flight feature define is absent.

Re-measured on HashLink, 2026-12-24 (`evidence/lime84-gaps-remeasure` beside the repo): of the 114 classes that were
not fully passing here, lime-flight passed 1,509 of the 1,647 cases stock passed, compared case by case on the same day.
Rows below are updated as each gap closes; rows not yet updated keep their earlier counts. The math classes
(`ColorMatrix`, `Matrix3`, `Matrix4`, `Vector4`) now carry Lime 8.4's code, which fixed bugs 8.3.2 had; the public
API of all four is unchanged between the two releases.

Audio defines (2026-12-24, `agents/flight-gaps.md`): native lime-flight now defines `lime_vorbis` wherever its
Flight package builds desktop audio, since `VorbisFile` runs over the vendored libvorbis, at Lime 8.4's pins. The
seven classes it lets compile (`AudioBufferDecodeTest`, `AudioBufferDurationTest`, `AudioBufferReadSamplesTest`,
`AudioBufferTest`, `VorbisFileTest`, `FinalizerTest`, `NativeStringTest`) pass every case that compiles: 45 cases and
282 assertions on HashLink, and the same 282 assertions on hxcpp, which has no stock run to compare. The cases left
out of those classes, and `AudioBufferFormatTest`, `AudioSourceTest`, `AudioStreamDownloadTest`, `AudioStreamQueueTest`
and `AudioStreamVorbisFileTest`, need one of two defines lime-flight leaves off:

- `lime_sdl_sound`, which Lime defines where SDL_sound's decoders are built. lime-flight now decodes FLAC, AIFF and AU
  as stock does (`AudioBufferFormatTest` passes 82/82 when built with the define as an experiment; see Audio decode
  comparison below), VOC, Shorten and tracker modules (MOD, XM, IT, S3M and the rest, through libmodplug) likewise, and refuses raw
  PCM as stock does, but it has not the SDL_sound
  bindings and backend internals the gated cases reach into (`lime_sdl_sound_*`, `AudioSource.__backend` and its OpenAL handles,
  `AudioBuffer.__getReader`, `AudioManager.outputDeviceCanReopen`), so defining it would claim formats it lacks and
  stop those classes compiling.
- `lime_audio_test_hooks`, which only Lime's test project sets. Its hooks report the buffers of stock's incremental
  stream queue, which lime-flight does not have while Flight decodes a sound whole (the incremental-decode upstream
  ask).

<details>
<summary>Results by class and target</summary>

| Lime upstream test class | Eval | HashLink | hxcpp | Chromium |
| --- | ---: | ---: | ---: | ---: |
| `app.ApplicationBackgroundTest` | — | 0/0/1 | — | — |
| `app.ApplicationTest` | — | 0/0/1 (0 fail, 4 skip) | — | — |
| `app.EventTest` | 31/31/31 | 31/31/31 | 31/31/31 | 31/31/31 |
| `app.FrameLoopTest` | — | 40/40/40 | 40/40/40 | — |
| `app.FrameOptionsTest` | — | 0/0/4 | — | 0/0/3 |
| `app.FrameSwapCollectorTest` | — | 0/0/1 | — | — |
| `app.FutureTest` | 25/25/25 | 32/32/33 | 32/32/33 | 25/25/25 |
| `app.HTML5FrameRateTest` | — | — | — | 0/0/6 (2 fail, 1 skip) |
| `app.HTML5FrameTest` | — | — | — | 2/6/6 |
| `app.PromiseTest` | 14/14/14 (1 fail, 0 skip) | 20/20/20 | 20/20/20 | 15/15/15 |
| `app.TimerThreadTest` | — | 0/0/1 | — | — |
| `app.WorkerPromiseTest` | — | 6/6/6 | — | 1/1/1 |
| `graphics.CairoArgumentTest` | — | 0/0/8 | — | — |
| `graphics.CairoCompositeTest` | — | 0/0/25 | — | — |
| `graphics.CairoDrawTest` | — | 0/0/30 | — | — |
| `graphics.CairoPathTest` | — | 0/0/36 | — | — |
| `graphics.CairoPatternTest` | — | 0/0/23 | — | — |
| `graphics.CairoSurfaceTest` | — | 0/0/25 | — | — |
| `graphics.CairoTest` | — | 0/0/27 | — | — |
| `graphics.CairoTextTest` | — | 0/0/27 | — | — |
| `graphics.CairoTransformTest` | — | 0/0/16 | — | — |
| `graphics.CairoWorkerTest` | — | 0/0/3 | — | — |
| `graphics.GIFDecodeTest` | — | 6/6/6 | — | — |
| `graphics.ImageAllocationTest` | — | 3/3/3 | — | — |
| `graphics.ImageBlurNativeTest` | — | 0/0/7 | — | 0/0/6 |
| `graphics.ImageBlurTest` | — | 0/0/1 | — | 0/0/1 |
| `graphics.ImageCodecTest` | — | 0/0/59 | — | — |
| `graphics.ImageCopyTest` | — | 35/48/48 | — | 35/48/48 |
| `graphics.ImageDataUtilTest` | — | 0/0/1 | — | 0/0/1 |
| `graphics.ImageDecodeBufferTest` | — | 0/0/9 | — | — |
| `graphics.ImageDecodeOutputTest` | — | 0/0/13 | — | — |
| `graphics.ImageEncodeOutputTest` | — | 0/0/7 | — | — |
| `graphics.ImageFillTest` | — | 28/34/34 | — | 28/34/34 |
| `graphics.ImageOperationOutputTest` | — | 0/0/33 | — | — |
| `graphics.ImagePixelTest` | — | 0/0/57 | — | 0/0/61 |
| `graphics.ImageRegionTest` | — | 22/26/26 | — | 22/26/26 |
| `graphics.ImageWorkerTest` | — | 0/0/8 | — | — |
| `graphics.OpenGLTest` | — | 36/36/20 (hxcpp crashes) | 20/20/20 (hxcpp crashes) | 0/0/1 |
| `math.ARGBTest` | 18/22/22 | 22/22/22 | — | 18/22/22 |
| `math.BGRATest` | 20/22/22 | 22/22/22 | — | 20/22/22 |
| `math.ColorMatrixTest` | 9/13/13 | 13/13/13 | — | 9/13/13 |
| `math.Matrix3Test` | 36/36/36 | 36/36/36 | — | 36/36/36 |
| `math.Matrix4Test` | 41/53/53 | 53/53/53 | — | 41/53/53 |
| `math.RGBATest` | 20/22/22 | 22/22/22 | — | 20/22/22 |
| `math.RectangleTest` | 25/29/29 | 29/29/29 | — | 25/29/29 |
| `math.Vector2Test` | 16/16/16 | 16/16/16 | — | 16/16/16 |
| `math.Vector4Test` | 24/25/25 | 25/25/25 | — | 24/25/25 |
| `media.ALCCaptureTest` | — | 0/0/4 | 0/0/4 | 1/1/1 |
| `media.AudioBufferDecodeTest` | — | 11/11/15 | — | — |
| `media.AudioBufferDurationTest` | — | 4/4/4 | — | 0/0/1 |
| `media.AudioBufferFormatTest` | — | 0/0/4 | — | 1/1/1 |
| `media.AudioBufferLoadTest` | — | 0/0/6 | — | — |
| `media.AudioBufferReadSamplesTest` | — | 6/6/7 | — | 0/0/2 |
| `media.AudioBufferStreamLoadTest` | — | 0/0/11 | — | 0/0/3 |
| `media.AudioBufferTest` | — | 9/9/12 | — | — |
| `media.AudioInputOptionsTest` | — | 12/12/12 | 12/12/12 | 7/7/7 |
| `media.AudioInputTest` | — | 4/4/6 | 4/4/6 | 6/6/6 |
| `media.AudioManagerTest` | — | 0/0/2 | — | — |
| `media.AudioOutputDeviceTest` | — | 1/1/4 | — | 0/0/2 |
| `media.AudioSourceTest` | — | 0/0/22 | — | 0/0/0 (0 fail, 2 skip) |
| `media.AudioStreamDownloadTest` | — | 0/0/9 | — | — |
| `media.AudioStreamQueueTest` | — | 0/0/13 | — | — |
| `media.AudioStreamVorbisFileTest` | — | 0/0/5 | — | — |
| `media.CameraInputTest` | — | 17/17/17 | 17/17/17 | 18/18/18 |
| `media.MediaMisuseTest` | — | 8/8/8 (1 fail, 0 skip) | — | 1/1/1 |
| `media.OpenALSourceTest` | — | 0/0/42 | — | — |
| `media.OpenALStateTest` | — | 0/0/30 | — | — |
| `media.OpenALTest` | — | 0/0/31 | — | — |
| `media.VideoBytesTest` | — | 16/16/16 | 16/16/16 | 3/3/3 |
| `media.VideoConversionTest` | — | 4/4/4 | 4/4/4 | — |
| `media.VideoDecoderTest` | — | 16/16/16 | 16/16/16 | 2/2/2 |
| `media.VideoFrameTest` | — | 3/3/3 | 3/3/3 | 3/3/3 |
| `media.VideoInputTest` | — | 17/17/17 (1 fail, 0 skip) | 17/17/17 (1 fail, 0 skip) | — |
| `media.VideoNetworkTest` | — | 0/0/0 (5 fail, 0 skip) | 0/0/0 (5 fail, 0 skip) | — |
| `media.VideoSourceEventTest` | — | 8/8/8 | 8/8/8 | 11/11/11 |
| `media.VideoSourceTest` | — | 20/20/22 (0 fail, 13 skip) | 20/20/22 (0 fail, 13 skip) | 1/1/1 |
| `media.VideoTextureOpenGLTest` | — | 3/3/3 (1 fail, 0 skip) | 3/3/3 (1 fail, 0 skip) | — |
| `media.VorbisFileTest` | — | 6/6/6 | — | — |
| `net.CURLEasyTest` | — | 0/0/37 (1 fail, 3 skip) | — | — |
| `net.CURLMultiTest` | — | 0/0/8 | — | — |
| `net.CURLTest` | — | 0/0/3 | — | — |
| `net.HTML5HTTPRequestTest` | — | — | — | 0/0/11 |
| `net.HTML5WebSocketTest` | — | — | — | 4/4/4 |
| `net.HTTPRequestMethodsTest` | — | 0/0/15 | — | — |
| `net.HTTPRequestRedirectTest` | — | 0/0/23 | — | — |
| `net.HTTPRequestResponseTest` | — | 0/0/23 | — | — |
| `net.HTTPRequestTest` | — | 0/0/10 | — | — |
| `net.HTTPRequestTransferTest` | — | 0/0/22 (1 fail, 0 skip) | — | — |
| `net.HTTPSTest` | — | 0/0/6 | — | — |
| `net.LocalSocketTest` | — | 11/11/11 | — | 8/8/8 |
| `net.NetworkInterfaceTest` | — | 8/8/8 | — | 4/4/4 |
| `net.URIParserTest` | 31/31/31 | 31/31/31 | 31/31/31 | 31/31/31 |
| `net.WebSocketTest` | — | 19/20/19 (1 fail, 0 skip) | — | — |
| `system.BackgroundWorkerTest` | — | 0/0/6 | — | — |
| `system.CacheDirectoryTest` | — | 0/0/4 | — | 0/0/1 |
| `system.ClipboardFormatTest` | — | 11/11/11 | — | 6/7/6 (0 fail, 1 skip) |
| `system.DisplayTest` | — | 0/0/4 | — | — |
| `system.FileSystemInfoTest` | — | 0/0/8 | — | 0/0/2 |
| `system.FinalizerTest` | — | 5/5/7 | — | — |
| `system.FullPathTest` | — | 1/1/1 | — | — |
| `system.GeolocationTest` | — | 17/17/17 | — | 0/0/14 |
| `system.HTML5ThreadPoolTest` | — | — | — | 2/4/4 |
| `system.LocaleTest` | — | 0/0/2 | — | — |
| `system.NativeBytesThreadTest` | — | 0/0/3 | — | — |
| `system.NativeStringTest` | — | 4/4/5 | — | — |
| `system.PrivateMemoryTest` | — | 0/0/2 | — | 0/0/1 |
| `system.ProcessTest` | — | 1/1/1 | — | — |
| `system.ResourceLeakTest` | — | 0/0/16 (0 fail, 5 skip) | — | 1/1/1 |
| `system.SecureStorageTest` | — | 2/16/2 (0 fail, 14 skip) | — | 2/2/2 |
| `system.SensorTest` | — | 0/0/3 | — | 0/0/2 |
| `system.StorageVolumeTest` | — | 5/6/5 (1 fail, 0 skip) | — | 3/3/3 |
| `system.SystemOpenTest` | — | 0/0/0 (0 fail, 2 skip) | — | — |
| `system.ThreadPoolTest` | — | 0/0/17 | — | — |
| `system.TimerTest` | — | 0/0/6 | — | 0/0/1 |
| `system.TrashTest` | — | 0/0/8 | — | 0/0/2 |
| `system.UserDirectoryTest` | — | 0/0/8 | — | — |
| `system.UserIdleTimeTest` | — | 0/0/1 | — | 0/0/1 |
| `text.AndroidFontListTest` | — | 8/8/8 | — | — |
| `text.FontGlyphOutputTest` | — | 0/0/6 | — | — |
| `text.FontReleasedDuringACallTest` | — | 0/0/6 | — | 1/1/1 |
| `text.FontRenderTest` | — | 0/0/8 | — | — |
| `text.FontTest` | — | 0/0/15 | — | 3/4/4 |
| `text.HarfBuzzBufferTest` | — | 0/0/35 | — | — |
| `text.HarfBuzzFontTest` | — | 0/0/37 | — | — |
| `text.HarfBuzzSetTest` | — | 0/0/22 | — | — |
| `text.SystemFontTest` | — | 0/0/5 (0 fail, 1 skip) | — | 0/0/1 |
| `text.UTF8StringTest` | — | 27/30/30 | — | 27/30/30 |
| `tools.IconHelperTest` | — | 0/0/5 | — | — |
| `tools.ImageHelperTest` | — | 0/0/5 | — | — |
| `ui.DesktopMisuseTest` | — | 4/4/4 | — | 0/0/1 |
| `ui.DragDropTest` | — | 0/0/19 | — | 0/0/4 |
| `ui.FileDialogTest` | — | — | — | 1/6/6 |
| `ui.GamepadTest` | — | 0/0/5 | — | — |
| `ui.HTML5KeyEventTest` | — | — | — | 0/0/14 |
| `ui.HTML5TouchEventTest` | — | — | — | 0/0/7 |
| `ui.HTML5WindowScaleTest` | — | — | — | 0/0/7 |
| `ui.InputEventTest` | — | 41/41/41 | — | 1/1/1 |
| `ui.KeyCodeTest` | — | 11/11/16 | — | 11/11/11 |
| `ui.KeyModifierTest` | — | 14/14/14 | — | 14/14/14 |
| `ui.MenuOpenCloseTest` | — | 8/8/8 | — | 5/5/5 |
| `ui.MenuTest` | — | 14/14/14 | — | 11/11/11 |
| `ui.MouseLockTest` | — | — | — | 0/0/7 |
| `ui.PlatformFallbackTest` | — | 2/2/2 | — | 2/2/2 |
| `ui.ScreenKeyboardTest` | — | 8/8/8 | — | 7/7/7 |
| `ui.TrayIconTest` | — | 0/1/0 (0 fail, 1 skip) | — | — |
| `ui.WebViewTest` | — | 21/21/21 | 21/21/21 | 2/2/2 |
| `ui.WindowCompositorTest` | — | 0/0/0 (0 fail, 4 skip) | — | — |
| `ui.WindowDisplayTest` | — | 0/0/9 (0 fail, 3 skip) | — | 0/0/1 |
| `ui.WindowEventTest` | — | 0/0/26 | — | — |
| `ui.WindowFullscreenStateTest` | — | 4/4/4 (0 fail, 1 skip) | — | — |
| `ui.WindowOrderTest` | — | 0/0/3 (1 fail, 0 skip) | — | 0/0/2 |
| `ui.WindowStateTest` | — | 0/0/6 (0 fail, 1 skip) | — | — |
| `ui.WindowTest` | — | 16/16/16 | — | 0/0/1 |
| `utils.ArrayBufferTest` | 2/2/2 | 2/2/2 | — | 2/2/2 |
| `utils.AssetBundleTest` | 6/6/6 (8 fail, 0 skip) | 0/0/19 | — | — |
| `utils.AssetCacheTest` | 0/0/0 (1 fail, 0 skip) | 31/31/31 | — | 0/0/24 |
| `utils.AssetLibraryTest` | — | 21/21/23 | — | 2/2/2 |
| `utils.AssetManifestTest` | 9/9/9 (15 fail, 0 skip) | 24/24/24 | — | — |
| `utils.AssetsLoadCacheTest` | — | 18/18/18 | — | 0/0/18 |
| `utils.AssetsTest` | — | 32/32/43 | — | — |
| `utils.Base64Test` | 9/9/9 | 9/9/9 | 9/9/9 | 9/9/9 |
| `utils.BytesTest` | 9/9/9 | 9/9/22 | — | 9/9/9 |
| `utils.CompressionOutputTest` | — | 12/12/12 | — | — |
| `utils.CompressionTest` | — | 45/45/45 | — | 45/45/45 |
| `utils.DataViewTest` | 6/6/6 | 6/6/6 | — | 6/6/6 |
| `utils.Float32ArrayTest` | 15/15/15 | 15/15/15 | — | 15/15/15 |
| `utils.Float64ArrayTest` | 13/13/13 | 13/13/13 | — | 13/13/13 |
| `utils.HTML5BytesTest` | — | — | — | 1/2/4 |
| `utils.HashLinkBytesTest` | — | 0/0/2 | — | 1/1/1 |
| `utils.Int16ArrayTest` | 19/19/19 | 19/19/19 | — | 18/18/18 |
| `utils.Int32ArrayTest` | 19/19/19 | 19/19/19 | — | 18/18/18 |
| `utils.Int8ArrayTest` | 23/23/23 | 23/23/23 | — | 22/22/22 |
| `utils.ObjectPoolTest` | 16/16/16 | 16/16/16 | — | 16/16/16 |
| `utils.PackedAssetLibraryTest` | — | 20/20/22 | — | — |
| `utils.PreloaderTest` | — | 18/18/18 | — | 18/18/18 |
| `utils.TypedArrayAllocationTest` | — | 2/2/2 | — | — |
| `utils.UInt16ArrayTest` | 9/9/9 | 9/9/9 | — | 9/9/9 |
| `utils.UInt32ArrayTest` | 13/13/13 | 13/13/13 | — | 13/13/13 |
| `utils.UInt8ArrayTest` | 9/9/9 | 9/9/9 | — | 9/9/9 |
| `utils.UInt8ClampedArrayTest` | 14/14/14 | 14/14/14 | — | 13/13/13 |

</details>

The focused compression batch emitted all 45 stock-passing cases on
HashLink and Chromium. Both passed 44. The remaining assertion checks
that LZMA compression honors presets 0 and 9. The Flight encoder currently
uses the same preset for both.

The focused HashLink async run passed 123 of 124 stock-passing cases.
The case about native image and sound decoding while a user future holds
a worker lacks a candidate result. Two packed audio cases also require
native decode features that did not report on Flight. Stock passed all
four HashLink `FrameOptionsTest` cases. The focused candidate compile
reached missing `BusyWaitMode`, `FrameOptions`, `FrameProfile` and
`TimePrecision`.

The separate upstream window-creation recovery and startup error checks
passed on both stock and Flight HashLink. The Linux hxcpp native-desktop
drag-and-drop smoke passed on stock and the Flight build reached missing
`lime.ui.DragData`. The upstream frame-loop smoke uses the Windows message
pump. The Linux frame-options tests supply separate timing evidence.
The focused HashLink key code and modifier checks passed all 30 stock cases
and 72 assertions after the native scan-code bounds fix.

<details>
<summary>Stock environment failures, skips and explicit exclusions</summary>

Two public TLS cases and the public WebSocket trust test were filtered before
suite registration. Each uses a public endpoint. The suite's tests of DNS
failure and a nonresponsive connection can produce different diagnostics
under a proxy or firewall.

The first stock hxcpp run segfaulted in
`net.CURLTest.testCollectingWhileATransferRunsOnAnotherThread`. The first
recovery excluded that test and segfaulted in
`media.OpenALTest.testDeletedObjectsCollectedLaterLeaveTheNextObjectsAlone`.
The next recovery omitted both and was stopped after five minutes without
another result in
`graphics.ImageFlatPrimTest.testUnmultiplyAlphaGivesWhatTheObjectPrimGives`.
These three IDs are explicit exclusions in the next stock hxcpp run.
A fourth attempt paused in the same class's threshold test. The last recovery
excluded the class and reported memory exhaustion in
`net.CURLEasyTest.testPostFieldsLastUntilTheTransfer`. The focused hxcpp
suite completed independently.

##### Eval

- fail · `utils.AssetManifestTest.testLoadFromFileFailsForAMissingFile`, `utils.AssetManifestTest.testLoadFromFileCompletesWithTheManifest`, `utils.AssetBundleTest.testRegisteredBundlesLoadAsLibraries`, `utils.AssetBundleTest.testLoadingAMissingFileFails`, `utils.AssetBundleTest.testBundlesLoadFromFiles`, `utils.AssetBundleTest.testAMissingBundleIsNamedWhenItsLibraryFails`, `utils.AssetBundleTest.testABrokenBundleIsNamedWhenItsLibraryFails`. Timed out waiting for 1 async calls
- fail · `utils.AssetCacheTest.setup`. setupClass timeout
- fail · `app.PromiseTest.testEachSingleThreadedCompleteAsyncJobRuns`. src/app/PromiseTest.hx:229: the jobs that completed: []
- fail · `utils.AssetBundleTest.testBundlesReadFromFiles`. src/utils/AssetBundleTest.hx:321: expected not null
- fail · `utils.AssetBundleTest.testCompressedBundlesGiveTheirFilesDecompressed`. src/utils/AssetBundleTest.hx:70: a.txt was given other bytes, src/utils/AssetBundleTest.hx:70: dir/data.bin was given other bytes
- fail · `utils.AssetBundleTest.testBundleLibrariesHaveTheAssetsTheirManifestLists`. src/utils/AssetBundleTest.hx:78: expected not null
- fail · `utils.AssetManifestTest.testFromFileReadsASerializedManifest`. src/utils/AssetManifestTest.hx:126: expected not null
- fail · `utils.AssetManifestTest.testAssetsAreFoundUnderTheRootPath`. src/utils/AssetManifestTest.hx:243: "a" read as other text, from <temp manifest directory>/root/a.txt, src/utils/AssetManifestTest.hx:243: "b" read as other text, from <temp manifest directory>/root/sub/b.txt
- fail · `utils.AssetManifestTest.testATrailingSlashOnTheRootPathIsNotDoubled`. src/utils/AssetManifestTest.hx:248: "a" read as other text, from <temp manifest directory>/root/a.txt, src/utils/AssetManifestTest.hx:248: "b" read as other text, from <temp manifest directory>/root/sub/b.txt
- fail · `utils.AssetManifestTest.testAnEmptyRootPathLeavesAssetPathsAsTheyAre`. src/utils/AssetManifestTest.hx:254: "a" read as other text, from <temp manifest directory>/root/a.txt, src/utils/AssetManifestTest.hx:258: "a" read as other text, from assets/mono-OFL.txt
- fail · `utils.AssetManifestTest.testANullRootPathLeavesAssetPathsAsTheyAre`. src/utils/AssetManifestTest.hx:263: "a" read as other text, from <temp manifest directory>/root/a.txt
- fail · `utils.AssetManifestTest.testAbsoluteAssetPathsAreNotUnderTheRootPath`. src/utils/AssetManifestTest.hx:269: "a" read as other text, from <temp manifest directory>/root/a.txt
- fail · `utils.AssetManifestTest.testParseFindsAssetsUnderItsRootPath`. src/utils/AssetManifestTest.hx:276: "a" read as other text, from <temp manifest directory>/root/a.txt, src/utils/AssetManifestTest.hx:276: "b" read as other text, from <temp manifest directory>/root/sub/b.txt
- fail · `utils.AssetManifestTest.testParseCombinesItsRootPathWithTheManifests`. src/utils/AssetManifestTest.hx:284: "a" read as other text, from <temp manifest directory>/root/a.txt, src/utils/AssetManifestTest.hx:284: "b" read as other text, from <temp manifest directory>/root/sub/b.txt
- fail · `utils.AssetManifestTest.testRelativeRootPathsCanClimbAboveWhereTheyStart`. src/utils/AssetManifestTest.hx:292: "a" read as other text, from ../stock-eval/assets/mono-OFL.txt
- fail · `utils.AssetManifestTest.testParseKeepsAnAbsoluteRootPath`. src/utils/AssetManifestTest.hx:298: "a" read as other text, from <temp manifest directory>/root/a.txt, src/utils/AssetManifestTest.hx:298: "b" read as other text, from <temp manifest directory>/root/sub/b.txt
- fail · `utils.AssetManifestTest.testManifestFilesFindAssetsBesideThem`. src/utils/AssetManifestTest.hx:304: there is no manifest
- fail · `utils.AssetManifestTest.testManifestFilesFindAssetsUnderTheirOwnRootPath`. src/utils/AssetManifestTest.hx:310: there is no manifest
- fail · `utils.AssetManifestTest.testManifestFilesFindAssetsUnderARootPathGiven`. src/utils/AssetManifestTest.hx:316: there is no manifest

##### HashLink

- fail · `net.CURLEasyTest.testPerformReportsANameThatDoesNotResolve`. src/net/CURLEasyTest.hx:102: expected 6 (Could not resolve hostname) but got 0 (No error)
- fail · `net.HTTPRequestTransferTest.testANameThatDoesNotResolveFails`. src/net/HTTPRequestTransferTest.hx:65: expected 0 but it is 403
- fail · `net.WebSocketTest.testAConnectThatTakesTooLongTimesOut`. src/net/WebSocketTest.hx:156: expected 2 but it is 1
- fail · `system.StorageVolumeTest.testTheSystemVolumeIsListed`. src/system/StorageVolumeTest.hx:109: / is not listed
- fail · `ui.WindowOrderTest.testWindowsAreStackedAsAsked`. src/ui/WindowOrderTest.hx:175: window a is not above the other after a.orderAbove(b), src/ui/WindowOrderTest.hx:175: window a is not above the other after b.orderBelow(a)
- fail · `media.VideoInputTest.testVideoSourceWithoutVideoPlaysToTheEnd`. src/media/VideoInputTest.hx:591: a second of sound played in 0 s (no audio output here)
- fail · `media.VideoTextureOpenGLTest.testATextureVideoThatCannotSeekKeepsPlaying`. src/media/VideoTextureOpenGLTest.hx:261: Cannot open http://127.0.0.1:<port>/video.mp4 for texture frames
- fail · `media.VideoNetworkTest.testANetworkVideoOpensAndDecodes`, `media.VideoNetworkTest.testAStalledStreamIsBufferingUntilPaused`, `media.VideoNetworkTest.testClosingAStalledStreamDoesNotWait`, `media.VideoNetworkTest.testSeekingAStalledStreamDoesNotWait`, `media.VideoNetworkTest.testSeekingWhileTheServerIsDownDoesNotWait`. Cannot open http://127.0.0.1:<port>/video.mp4: GStreamer opens no loopback URL here
- skip · `media.VideoSourceTest.testBadAudioPositionsDoNotMoveTheClock`, `media.VideoSourceTest.testClockCarriesOnWhenTheAudioOutputStalls`, `media.VideoSourceTest.testClockFollowsTheSoundBeingHeard`, `media.VideoSourceTest.testLoopsFollowOnWithoutAPause`, `media.VideoSourceTest.testMonotonicClockBringsTheSoundBackAfterAStall`, `media.VideoSourceTest.testPanReachesTheSoundAlreadyQueued`, `media.VideoSourceTest.testPanTurnsDownTheOppositeChannel`, `media.VideoSourceTest.testPanWhilePlayingCarriesOnFromTheSameSound`, `media.VideoSourceTest.testSmoothClockLearnsAnOutputThatRunsFast`, `media.VideoSourceTest.testSoundPlaysOnThroughALongPauseInUpdates`, `media.VideoSourceTest.testSoundPlaysOnThroughAPauseInUpdates`, `media.VideoSourceTest.testSuspendedAudioHoldsTheVideo`, `media.VideoSourceTest.testVideoPlaysOnWhenTheAudioDeviceIsReplaced`. There is no audio output here, so it was not tested
- skip · `system.ResourceLeakTest.testCamerasStartedAndDisposedKeepNothing`. LIME_TEST_CAMERA is not 1, or there is no camera here, so what a capture keeps was not measured
- skip · `system.SecureStorageTest.testAValueOf64KBOrMoreIsKept`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so a large value was not tested
- skip · `system.SecureStorageTest.testAnEmptyValueIsKeptAsEmptyNotMissing`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so an empty value was not tested
- skip · `system.SecureStorageTest.testAnotherApplicationsIdSeesNoneOfTheValues`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so another application's id was not tested
- skip · `system.SecureStorageTest.testBinaryValuesKeepEveryByteAndTheirZeros`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so binary values was not tested
- skip · `system.SecureStorageTest.testCallsBeforeThePackageNameIsSetFailRatherThanReadAsNoValue`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so calls before the package name is set was not tested
- skip · `system.SecureStorageTest.testClearingRemovesEveryValue`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so clearing the values was not tested
- skip · `system.SecureStorageTest.testKeysBeyondASCIIAreKeptApart`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so keys beyond ASCII was not tested
- skip · `system.SecureStorageTest.testKeysAFileNameCouldNotHoldAreKept`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so keys no file name could hold was not tested
- skip · `system.SecureStorageTest.testAMissingKeyGivesNull`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so reading a missing key was not tested
- skip · `system.SecureStorageTest.testAValueIsReadBackAsItWasSet`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so reading a value back was not tested
- skip · `system.SecureStorageTest.testAnEmptyOrNullKeyOrANullValueIsRefused`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so refusing keys and values was not tested
- skip · `system.SecureStorageTest.testARemovedKeyIsMissingAndRemovingAMissingKeySucceeds`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so removing a value was not tested
- skip · `system.SecureStorageTest.testSettingAKeyAgainReplacesItsValue`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so replacing a value was not tested
- skip · `system.SecureStorageTest.testValuesDontLeakBetweenKeys`. LIME_TEST_SECURE_STORAGE doesn't say an unlocked keyring runs, so values kept apart was not tested
- skip · `text.SystemFontTest.testTextAFontLacksFallsBackOnAFontThatHasIt`. No installed font has Japanese characters, so falling back on one was not tested
- skip · `ui.WindowFullscreenStateTest.testAFullscreenWindowIsStillFullscreenWhileMinimizedAndOnceRestored`. No minimize event came within 10 seconds, so the fullscreen state after it was not tested
- skip · `ui.WindowStateTest.testAWindowGetsOnlyTheOpenGLAttributesItAsksFor`. No multisampled OpenGL window can be made here, so samples carried over to the next window were not tested
- skip · `ui.WindowDisplayTest.testAFullscreenWindowIsFullscreenOnTheDisplayItAsksFor`. Only one display is connected here, so a fullscreen window on a display other than the primary one was not tested
- skip · `ui.WindowDisplayTest.testAWindowOpensCenteredOnTheDisplayItAsksFor`. Only one display is connected here, so a window asking for a display other than the primary one was not tested
- skip · `ui.WindowDisplayTest.testAWindowOnADisplayThatIsNotConnectedOpensOnThePrimaryOne`. Only one display is connected here, so falling back from a display that isn't connected to a primary one that isn't the default was not tested
- skip · `app.FrameLoopTest.testAnIdleListenerIsCalledWhileSwapsPaceTheFrames`. Swaps do not wait for the display here (1008 frames a second uncapped with vertical sync on, at 60 Hz), so idle listeners while swaps pace the frames were not tested
- skip · `app.FrameLoopTest.testVerticalSyncHoldsFramesToTheDisplay`. Swaps do not wait for the display here (464 frames a second uncapped with vertical sync on, at 60 Hz), so frames held to the display were not tested
- skip · `ui.TrayIconTest.testTheEventsCarryThePositionAndButton`. Tray icons are not supported here, so their events were not tested. lime-flight on Linux skips it always: it has no tray icons by ruling (see "Divergence: no Linux context or tray menus" in `agents/flight-gaps.md`)
- skip · `system.ResourceLeakTest.testTrayIconsMadeAndClosedKeepNothing`. Tray icons are not supported here, so what they keep was not measured. lime-flight on Linux skips it always, as above
- skip · `system.ResourceLeakTest.testVideoDecodersOpenedAndClosedKeepNothing`. Videos can't be decoded here, so what decoders keep was not measured
- skip · `system.ResourceLeakTest.testVideosOpenedAndDisposedKeepNothing`. Videos can't be decoded here, so what they keep was not measured
- skip · `net.CURLEasyTest.testTheTransferInfoFunctionIsNotCalledWithProgressOff`, `net.CURLEasyTest.testTheTransferInfoFunctionAbortsWhenItReturnsNonZero`, `net.CURLEasyTest.testAShortWriteAbortsTheTransfer`. Waiting on #2202
- skip · `system.ResourceLeakTest.testWebViewsOpenedAndClosedKeepNothing`. Web views are not supported here, so what they keep was not measured
- skip · `app.ApplicationTest.testAMinimisedApplicationWaitsForItsFramesInTheHardUncapMode`, `app.ApplicationTest.testAMinimisedApplicationUpdatesAtItsBackgroundFrameRate`, `app.ApplicationTest.testABackgroundFrameRateOfItsOwnIsKept`, `app.ApplicationTest.testABackgroundFrameRateOf0KeepsTheFullRate`. Windows could not be minimised here, so the background frame rate was not tested
- skip · `system.SystemOpenTest.testOpenURLHandsOnlyWebURLsToXdgOpen`, `system.SystemOpenTest.testOpenURLDoesNotWaitForWhatItOpensWith`. xdg-open isn't installed here, so openURL() was not tested
- skip · `ui.WindowCompositorTest.testEachOpaqueWindowAsksTheSame`, `ui.WindowCompositorTest.testAnOpaqueWindowAsksToBypassTheCompositorUnlessTheApplicationKeepsIt`, `ui.WindowCompositorTest.testAWindowAfterATransparentOneAsksAsAnOpaqueOne`, `ui.WindowCompositorTest.testATransparentWindowDoesNotAskToBypassTheCompositor`. xprop is not installed here, so what windows ask of the compositor was not tested

##### hxcpp

The five-class stock run had no failures or skips.

- fail · `net.CURLTest.testCollectingWhileATransferRunsOnAnotherThread`. Segmentation fault. Stock Lime 8.4 segfaulted
  here in the first full stock hxcpp run (see the hxcpp recovery note above). lime-flight's hxcpp build (vendored
  curl, `lime-curl` defined) completes the transfer, all 40,960 bytes, then segfaults in `Assert.equals` on the
  `Int` popped from the `Deque` the finished download thread filled, under hxcpp 4.3.2. Recorded as a stock failure,
  not as not applicable (review ruling, 2026-12-19).
- fail · `net.CURLEasyTest.testPostFieldsLastUntilTheTransfer`. "Memory exhausted" in the test's forced collections,
  as in the stock hxcpp recovery run above. Stock Lime 8.4 on its own `CURLEasyTest` ends the same way (2026-12-24:
  "Memory exhausted", "Illegal instruction", exit 132), and lime-flight passes the body to curl as a copy
  (`COPYPOSTFIELDS`), so no Haxe memory is held by curl. A crash ends the hxcpp run, so hxcpp runs of the vendored
  classes pass `--exclude net.CURLEasyTest.testPostFieldsLastUntilTheTransfer` to `prepare`. With it and the case above excluded, the three curl classes pass 314
  assertions on hxcpp after streaming `perform()` (2026-12-21). `net.CURLTest.testCollectingWhileHandlesAreMadeOnAnotherThread`
  misses its 10 s limit in about a third of hxcpp runs (2026-12-21: 3 of 10 at `ab2fac09`, before the Flight
  211bba2d re-pin, and 4 of 10 at `26774907`, before the 8.3.2 guards, zlib-ng deflate and fmt, so none of them
  caused it). It is not a deadlock: instrumented, each forced collection takes about 0.3 ms and the main thread
  makes its 8 handles between them in about 6 µs, so the other thread, which needs a gap between collections to
  allocate each handle, is woken too late for most of them. Its 1000 handles took 0.3 s to over 10 s across runs,
  with 800 to 32,000 collections, and its threads sleep on the collector's futex rather than on a lock. lime-flight
  does the same work per handle as Lime (one `curl_easy_init`, and the bundled certificates set by pointer with
  `CURL_BLOB_NOCOPY`), and running the native create in a GC-free zone did not change the spread. Stock Lime has no
  hxcpp result for this class to compare with. HashLink passes it.

##### Chromium

- fail · `app.HTML5FrameRateTest.testAFrameRateOfHalfTheDisplaysUpdatesOnEveryOtherAnimationFrame`. src/app/HTML5FrameRateTest.hx:119: at 30 fps on a 60 Hz display there were 44 updates in 43 animation frames
- fail · `app.HTML5FrameRateTest.testAThreadPoolsJobIsHeardOfWhenItEndsWithAnIdleFrameRate`. src/app/HTML5FrameRateTest.hx:317: a web worker's job that ended at once was heard of 1253 ms later, with an idle frame rate of 0.5
- skip · `app.HTML5FrameRateTest.testFramesStillComeAfterMadeUpFramesRunInsideARealOne`. Failed dependencies
- skip · `media.AudioSourceTest.testSourcesPlayedTogetherStartOnOneWebAudioTime`. No running AudioContext here, which a browser starts only from a user gesture, so playTogether was not tested
- skip · `media.AudioSourceTest.testASourceThatLoopsCompletesOnceAfterItsLoops`. No running AudioContext here, which a browser starts only from a user gesture, so playing was not tested
- skip · `system.ClipboardFormatTest.testTextSetWithSetDataIsTheClipboardsText`. The browser did not let the page write the clipboard, so setData's text was not tested

</details>

The 65 [shared behavior case and target pairs](#measured-coverage) also match
the corresponding Lime 8.4 guarded captures. The upstream test matrix above
uses its own stock-passing denominator.

## Lime fixture workflow

Run from the repository root with Haxe 4.3.7 and Python 3. Use separate
haxelib registries for stock Lime and lime-flight. Capture requires the
pinned Lime 8.4.0 release. The compile-time guard checks the resolved
class path and the committed source digest. The fixture runner accepts
capture output only from a guarded probe build.

Each JSON fixture records the observations for one target. The HTTP server
listens on loopback and Chromium reads from the same origin. Desktop capture
needs an Xvfb display with OpenGL support. Chromium uses SwiftShader for its
WebGL context. Both capture paths require `EXT_texture_filter_anisotropic`.

## Measured coverage

The shared suite previously sampled **8 of 19 public packages (42.1%)**, with
38 matching case and target pairs. This expansion adds one case per previously
unsampled package, in descending order of declaration count in the hxcpp
profile of the Lime 8.3.2 public API snapshot, since replaced by the [Lime 8.4.0 one](../../fixtures/lime-8.4.0-public-api.json).
The package counts include declarations for features exercised on a different
target, such as HowlerJS. One fixture case is a named JSON object with one or
more observations. Each target column counts whole cases matching stock Lime.
A dash marks a case outside that target's shared suite.

| Guarded case | Public package | Observations captured | eval | hl | cpp | Chromium |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| `async` | `lime.app` | Future/Promise progress, chaining, late completion and errors | 1 | 1 | 1 | 1 |
| `assets` | `lime.utils` | Manifest decode, lookup, text load and library removal | 1 | 1 | 1 | 1 |
| `http` | `lime.net` | Loopback status, headers, text and missing-response callbacks | — | 1 | 1 | 1 |
| `audio` | `lime.media` | PCM buffer format and disposal, plus AudioSource state and completion on desktop and Chromium | 1 | 1 | 1 | 1 |
| `window` | `lime.ui` | Initial size, title, resizable flag and a one-shot resize listener | — | 1 | 1 | 1 |
| `system` | `lime.system` | Endianness, timer and clipboard updates | 1 | 1 | 1 | 1 |
| `bytes` | `lime.utils` | Byte offsets, shared storage, view endianness and DataPointer offsets | 1 | 1 | 1 | 1 |
| `image` | `lime.graphics` | Pixel fills, edits, cloning and copies | 1 | 1 | 1 | 1 |
| `math` | `lime.math` | Rectangle boundaries, aliased matrix storage, vector output and alpha table | 1 | 1 | 1 | 1 |
| `uri` | `lime.net` | Relative and absolute URI paths, flags and repeated encoded query values | 1 | 1 | 1 | 1 |
| `gl` | `lime.graphics.opengl` (877) | GL buffer binding and lifetime, scissor state | — | 1 | 1 | 1 |
| `glExtensions` | `lime.graphics.opengl.ext` (540) | Anisotropy tokens and limit, unknown extension lookup | — | 1 | 1 | 1 |
| `tools` | `lime.tools` (388) | Dependency cloning and independent mutation | 1 | 1 | 1 | 1 |
| `openal` | `lime.media.openal` (340) | Mono PCM upload, metadata and buffer lifetime | — | 1 | 1 | — |
| `harfbuzz` | `lime.text.harfbuzz` (290) | UTF-8 byte clusters and inferred segment properties | — | 1 | 1 | — |
| `cairo` | `lime.graphics.cairo` (242) | Image surface layout and pixels after clipped paint | — | 1 | 1 | — |
| `vorbis` | `lime.media.vorbis` (58) | Chained stream metadata, PCM seek and exact decoded bytes | — | 1 | 1 | — |
| `curl` | `lime.net.curl` (41) | Date parsing, URL escaping and handle cloning | — | 1 | 1 | — |
| `font` | `lime.text` (36) | Glyph lookup, advance and height from the bundled font | — | 1 | 1 | — |
| `howler` | `lime.media.howlerjs` (35) | WAV codec support, master volume and unloaded sound state | — | — | — | 1 |
| `oauth` | `lime.net.oauth` (27) | Consumer identity, version changes and access token fields | 1 | 1 | 1 | 1 |
| **Passing cases** | | | **10/10** | **20/20** | **20/20** | **15/15** |

The shared suite now has **65 matching case and target pairs** and samples
**19 of 19 public packages (100%)** across the four targets. The 11 packages
with zero coverage in the previous shared suite are the rows with declaration
counts above. Every package now has at least one guarded shared fixture.
This percentage measures package breadth. The coverage of methods and edge
cases within each package has no measured denominator. For the separate API
signature audit and prior dedicated behavior probes, see
[Lime progress](../../../agents/remaining-work.md#lime-behavior-fixture-audit) and
[verification ledger](../../../agents/verification-ledger.md).

## Reference capture

Set `LIME_ROOT` to the pinned release. Select the stock registry with
`HAXELIB_PATH` and make the reference Lime native libraries available to the
runtime on Linux.

```sh
mkdir -p build/lime-behavior/reference-web
export LD_LIBRARY_PATH="$LIME_ROOT/ndll/Linux64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LIBGL_ALWAYS_SOFTWARE=1 SDL_AUDIODRIVER=dummy ALSOFT_DRIVERS=null

python3 test/harness/lime/check-behavior.py capture eval -- \
  haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools -D lime=8.4.0 \
  -D harness_lime_capture -main LimeBehaviorProbe --interp

haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools \
  -D desktop -D linux -D lime_cffi -D lime_curl -D lime_openal -D lime_vorbis \
  -D lime_opengl -D lime_cairo -D lime_freetype -D lime_harfbuzz \
  -dce full --macro "keep('haxe.io.Bytes')" \
  -D harness_lime_capture -main LimeBehaviorProbe \
  -hl build/lime-behavior/reference.hl
python3 test/harness/lime/check-behavior.py capture hl -- \
  xvfb-run -a hl build/lime-behavior/reference.hl

haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools \
  -D desktop -D linux -D lime_cffi -D lime_curl -D lime_openal -D lime_vorbis \
  -D lime_opengl -D lime_cairo -D lime_freetype -D lime_harfbuzz \
  -D harness_lime_capture -main LimeBehaviorProbe \
  -cpp build/lime-behavior/reference-cpp
python3 test/harness/lime/check-behavior.py capture cpp -- \
  xvfb-run -a build/lime-behavior/reference-cpp/LimeBehaviorProbe

haxe -cp test/harness/lime -cp test/harness/src -lib lime -D tools \
  -D html5 -D web -D lime_webgl -D lime_canvas -D lime_howlerjs \
  -D harness_lime_capture -main LimeBehaviorProbe \
  -js build/lime-behavior/reference-web/app.js
python3 test/harness/lime/check-behavior.py capture chromium -- \
  chromium build/lime-behavior/reference-web/app.js "$LIME_ROOT/dependencies/howler.min.js"
```

Capture updates the corresponding JSON under
[`test/fixtures/lime-behavior-8.4.0`](../../fixtures/lime-behavior-8.4.0). Keep the target
files because typed primitives and DataView storage differ in stock Lime on
eval, native, and browser. The Chromium capture validates the digest of the
Howler script supplied by Lime 8.4.0 before serving it.
The HashLink build retains `Bytes.toString()` for Lime's dynamic asset text
conversion. Full dead-code elimination drops the unused OAuth nonce digest
and its `fmt.hdll` dependency.

## Candidate comparison

Select the Flight registry and supply the pinned Flight-hx checkout
(`FLIGHT_HX_ROOT`) and extracted desktop SDK (`FLIGHT_SDK`). Eval uses the
interpreter-compatible Flight haxelib from the OpenFL harness.

```sh
python3 test/harness/lime/check-behavior.py compare eval -- \
  haxe test/harness/lime/candidate.hxml -cp test/harness/lime -cp host/src \
  -lib flight -main LimeBehaviorProbe --interp

for target in hl cpp; do
  node lime/tools/flight/build-flight-app.mjs "$target" "$FLIGHT_SDK" test/harness/lime \
    LimeBehaviorProbe "build/lime-behavior/$target" "" test/harness/lime/candidate-native.hxml
done
node lime/tools/flight/build-flight-app.mjs web "$FLIGHT_SDK" test/harness/lime \
  LimeBehaviorProbe build/lime-behavior/web "" test/harness/lime/candidate-web.hxml

export OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_AUDIO_DRIVER=dummy
LD_LIBRARY_PATH="$PWD/build/lime-behavior/hl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  python3 test/harness/lime/check-behavior.py compare hl -- \
  xvfb-run -a hl build/lime-behavior/hl/app.hl
LD_LIBRARY_PATH="$PWD/build/lime-behavior/cpp${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
  python3 test/harness/lime/check-behavior.py compare cpp -- \
  xvfb-run -a build/lime-behavior/cpp/LimeBehaviorProbe
python3 test/harness/lime/check-behavior.py compare chromium -- \
  chromium build/lime-behavior/web/app.mjs
```
