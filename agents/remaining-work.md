# Remaining compatibility work

The full paired AS3 gate scored 24/24 for Flight and 17/24 for OpenFL
9.5.2 with Starling 2.8 scored on main-menu construction after asset loading.
Unmodified AS3 Flixel Mode also passed through Chromium state creation. The
rerun used samples at `4e8ce1f8` and generator at `464dab5e`, now recorded
with archive hashes in the [source pins](../test/harness/vendored-sources.json).
The earlier gate record did not capture those two revisions.

1. **Starling 2.8 startup.** The focused Chromium gate passes root
   creation with the Royale XML reflection bridge and E4X iteration
   overlay. The overlay's browser probe covers filters, descendants,
   attributes, children, wildcard children, and typed method results.
   The Embed classes pass Royale `is Class`, construction and reflection.
   The canonical npm Dictionary and AS3 operations pass the paired probe.
   With the standalone npm timers forwarding rest arguments, Starling
   completes its startup asset queue and constructs the main menu in
   Chromium.

   Indexed npm ByteArray access restored Starling's vertex alpha. The
   optional Chromium exercise matches 140 of 140 background samples and
   passes every button texture, caption and driver label check. Mouse and
   touch each open, render, and return from all 12 scenes. The Stage
   routes browser contacts and emits compatible mouse events for the
   primary contact. The Back probe clicks above Starling's gesture margin.
   Chromium touch emulation reports one touch point. OpenFL reports
   `supportsCursor=true`, `supportsTouchEvents=false`, and
   `inputMode=touchPoint`. The scene walk covers touch-driven browser
   input through the compatible primary mouse sequence.

   The Royale bridge resolves public AS3 accessors emitted on class
   prototypes. Sprite 3D renders and returns to the menu on both input
   routes, including the `rotationX` tween.

   The pinned menu captions use Verdana. The TextFields scene exercises
   Desyrel. Its capital-I matches the atlas when the exercise compares
   the glyph's actual colors and the background through its transparent
   pixels. Benchmark now renders its first frame after the ByteArray
   default and zlib padding fixes. The pinned web menu contains no video
   entry.
2. **Mode compiler profile.** Royale class reflection and the browser stage
   bootstrap clear the previous state creation failure. The stock OpenFL npm
   reference previously stopped at its missing Embed runtime helper.

   The strict diagnostic reports four unqualified reads. The pinned archive
   contains no original compiler settings or built SWF.

   ```text
   FlxObject.as:690    while(i < length)
   FlxObject.as:741    while(i < length)
   FlxTilemap.as:828   while(i < length)
   FlxTilemap.as:870   while(i < length)
   ```

   The non-strict overlay checks these comparison operands. It reads a
   dynamic instance member when present and throws `ReferenceError` when
   the lookup fails. Chromium verified both cases with an iframe present.
   A non-strict SWF probe emitted AVM2 `getlex`. Its specified behavior
   is to throw when the scope lookup fails.
   [Mode source](https://github.com/AdamAtomic/Mode) · [Adobe AVM2 overview](https://jmendeth.com/snapshot/4d9475cfb10af8142e331551dc9b91e1217dc8c6/media/2014-05-17-reverse-engineering-flash/avm2overview.pdf#page=63)
3. **integration, font subsetting.** The browser receives full fonts when
   metadata specifies `unicodeRange`. The pinned AS3 Mode and Flixel source
   archives contain no `unicodeRange` embed. Flixel’s font embed requests
   the full Nokia face. The separate `EmbeddedFontProbe` exercises
   `U+0041-005A` and is the local verification entry point.
Use the pinned archive and the command in the
[Royale acceptance guide](../scripts/npm/README.md) to reproduce the score.

## Upstream OpenFL test projects

### Flight `29972c0c` proof pass

The rerun records 560 project-route outcomes for Flight `29972c0c` and
Flight-hx `a659a6e6`. It applies the review parcel over `22ee5aea` in an
isolated checkout. The tested product tree is
`bf1b05a805ff21f1ea25808cb8a5105727228011`. Stock and Flight Chromium
both use the committed ANGLE-over-Mesa launcher.

| Edition | Flight route | `6b9d6892` paired | `29972c0c` paired |
| --- | --- | ---: | ---: |
| 9.5.2 | SDL HashLink | 984/985 | 985/985 |
| 9.5.2 | Winit HashLink | 983/985 | 984/985 |
| 9.5.2 | SDL hxcpp | 985/986 | 985/986 |
| 9.5.2 | Winit hxcpp | 984/986 | 984/986 |
| 9.5.2 | Chromium | 959/962 | 959/962 |
| 9.5.2 | npm ESM | 570/572 | 570/572 |
| 9.6.0-dev | SDL HashLink | 1075/1293 | 1076/1293 |
| 9.6.0-dev | Winit HashLink | 1074/1293 | 1075/1293 |
| 9.6.0-dev | SDL hxcpp | 1078/1297 | 1078/1297 |
| 9.6.0-dev | Winit hxcpp | 1077/1297 | 1077/1297 |
| 9.6.0-dev | Chromium | 1081/1263 | 1083/1263 |

Every previously passing case that passed both stock references still passed.
The sample sweep repeated 25/32 passes, two expected failures and five
skips on each of HTML5, `neko` and cpp. Flight routes `neko` through hxcpp.

- [Paired project matrix](../evidence/openfl-matrix-29972c0c/paired-matrix.tsv)
- [Case regressions](../evidence/openfl-matrix-29972c0c/regressions.tsv)
- [Failures and logs](../evidence/openfl-matrix-29972c0c/failures.tsv)
- [Comparison on common stock cases](../evidence/openfl-matrix-29972c0c/common-stock-cases.tsv)
- [Paired samples](../evidence/openfl-matrix-29972c0c/paired-samples.tsv)
- [Run notes and tree provenance](../evidence/openfl-matrix-29972c0c/run-notes.txt)

### Flight `6b9d6892` proof pass

The full rerun records 560 project-route outcomes using Flight `6b9d6892`
and Flight-hx `a735a08d`. Web and HashLink used the supplied review
tree. Final hxcpp and native sample runs include header fix `191bf735`.
Both trees were tested in isolated checkouts over `4a8ce400`.

| Edition | Flight route | `97fe0b0f` paired | `6b9d6892` paired |
| --- | --- | ---: | ---: |
| 9.5.2 | SDL HashLink | 796/986 | 984/985 |
| 9.5.2 | Winit HashLink | 795/986 | 983/985 |
| 9.5.2 | SDL hxcpp | 742/988 | 985/986 |
| 9.5.2 | Winit hxcpp | 741/988 | 984/986 |
| 9.5.2 | Chromium | 780/963 | 959/962 |
| 9.5.2 | npm ESM | 415/428 | 570/572 |
| 9.6.0-dev | SDL HashLink | 668/1293 | 1075/1293 |
| 9.6.0-dev | Winit HashLink | 667/1293 | 1074/1293 |
| 9.6.0-dev | SDL hxcpp | 614/1297 | 1078/1297 |
| 9.6.0-dev | Winit hxcpp | 613/1297 | 1077/1297 |
| 9.6.0-dev | Chromium | 683/1178 | 1081/1263 |

The 9.6.0-dev XML project passed 216/216 on all five Flight routes.
The new Chromium run uses ANGLE over Mesa. The fresh 9.6.0-dev
Chromium stock baseline gained 85 passing cases. See the
[common-stock comparison](../evidence/openfl-matrix-6b9d6892/common-stock-cases.tsv)
for deltas on matching stock-passing cases.

Stock OpenFL over lime-flight Chromium remained at 922/964 paired
cases. The 43 HaxeFlixel demos are pending the landed B-7 AssetsMacro
change. The pinned sample sweep repeated 25/32 passes, two expected
failures and five skips per target. The `neko` target uses hxcpp
through the Flight CLI.

- [Full route results](../evidence/openfl-matrix-6b9d6892/summary.tsv)
- [Project deltas](../evidence/openfl-matrix-6b9d6892/project-delta.tsv)
- [Failures and logs](../evidence/openfl-matrix-6b9d6892/failures.tsv)
- [Run notes and tree provenance](../evidence/openfl-matrix-6b9d6892/run-notes.txt)
- [Sample results](../evidence/openfl-matrix-6b9d6892/samples.tsv)

Earlier runs are recorded first. See the [current-pin proof pass](#openfl-952-proof-pass-at-3e3deb12) for the December 17 verification.

The [suite runner](../test/harness/openfl-suite/README.md) uses the unchanged
9.5.2 and 9.6.0-dev `ca023f9` projects. Stock totals include all reported
cases. Each Flight total contains passing stock cases for the same edition
and runtime, with documented Flash divergences reported separately.

| Edition | Project | Stock HashLink | Flight SDL HashLink | Flight Winit HashLink | Stock Chromium | Flight Chromium | Flight npm ESM |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 9.5.2 | `bitmapdata` | 55/60 | 52/55 first runtime, 53/54 final, 53/53 with the second divergence | 53/54 | 59/60 | Build blocked first, 56/59 first runtime, 57/58 final | 46/59 first, 55/58 final |
| 9.5.2 | `displayobject` | 113/116 | 79/113 first, 113/113 final | 113/113 | 113/116 | Build blocked first, 77/113 first runtime, 113/113 final | Pending |
| 9.5.2 | `errors` | Pending | Pending | Pending | 17/17 | 17/17 | 17/17 |
| 9.5.2 | `eventdispatcher` | Pending | Pending | Pending | 25/25 | 25/25 | 24/25 first, 25/25 after stage setup |
| 9.5.2 | `filters` | Pending | Pending | Pending | 34/34 | 34/34 | Pending |
| 9.5.2 | `geom` | 145/147 | 145/145 | 145/145 | 145/147 | 144/145 first, 145/145 after the Matrix3D fix | Build blocked first, 141/145 first runtime, 145/145 final |
| 9.5.2 | `graphics` | Pending | Pending | Pending | 60/65 | 60/60 | Pending |
| 9.5.2 | `renderer-dom` | Pending | Pending | Pending | Build blocked first, 1/1 on clean retry | 1/1 | Pending |
| 9.5.2 | `shader` | Pending | Pending | Pending | 23/25 | 23/23 | Pending |
| 9.5.2 | `stage` | Pending | Pending | Pending | 23/23 | 23/23 | Pending |
| 9.5.2 | `stage3d` | Pending | Pending | Pending | 14/69 | 14/14 | Pending |
| 9.5.2 | `tilemap` | Pending | Pending | Pending | 31/31 | 31/31 | Pending |
| 9.6.0-dev | `geom` | 145/147 | 145/145 | Pending | 145/147 | 145/145 | Pending |
| 9.6.0-dev | `xml` | 216/216 | 0/216 build blocked first, 216/216 final | 216/216 | 216/216 | 0/216 build blocked first, 216/216 final | Pending |

### Full upstream matrix at `3e3deb12`

The OpenFL 9.5.2 and 9.6.0-dev matrix records 528 project-route outcomes
plus 32 npm ESM outcomes, using Flight `97fe0b0f` and Flight-hx `1c06696f`.

- [Totals by edition and route](../evidence/openfl-matrix-97fe0b0f/summary.tsv)
- [Per-project results](../evidence/openfl-matrix-97fe0b0f/matrix.tsv)
- [Case failures and log paths](../evidence/openfl-matrix-97fe0b0f/failures.tsv)
- [Commands and stock reference provenance](../evidence/openfl-matrix-97fe0b0f/run-notes.txt)

The separate stock OpenFL over lime-flight Chromium gate built 30 of 32
upstream projects and passed 922 of 964 paired cases. All 43 HaxeFlixel
demos failed to build with a missing `lime._internal.macros.AssetsMacro`.
[Browser gate results](../evidence/lime-browser-97fe0b0f/summary.txt)

### OpenFL 9.5.2 proof pass at `3e3deb12`

Flight is pinned to `97fe0b0f` and Flight-hx to `1c06696f`.
Stock totals count all reported cases. Flight totals use the corresponding
stock-passing cases. [Verified Git trees](../evidence/proof-3e3deb12/flight-trees.txt)

| Project | Stock HashLink | Stock hxcpp | Flight SDL HashLink | Flight Winit HashLink | Flight SDL hxcpp | Flight Winit hxcpp |
| --- | ---: | ---: | --- | --- | --- | --- |
| `bitmapdata` | 55/60 | 55/60 | 53/54 (1 divergent) | 53/54 (1 divergent) | 0/55 | 0/55 |
| `displayobject` | 113/116 | 114/117 | 113/113 | 113/113 | 113/114 | 113/114 |
| `errors` | 17/17 | 17/17 | 17/17 | 17/17 | 17/17 | 17/17 |
| `eventdispatcher` | 25/25 | 25/25 | 25/25 | 25/25 | 25/25 | 25/25 |
| `filters` | 34/34 | 34/34 | 34/34 | 34/34 | 34/34 | 34/34 |
| `geom` | 145/147 | 145/147 | 145/145 | 145/145 | 145/145 | 145/145 |
| `graphics` | 60/65 | 60/65 | 60/60 | 60/60 | 60/60 | 60/60 |
| `renderer-dom` | 1/1 | 1/1 | 1/1 | 1/1 | 1/1 | 1/1 |
| `shader` | 23/25 | 23/25 | 23/23 | 23/23 | 23/23 | 23/23 |
| `stage` | 23/23 | 23/23 | 23/23 | 23/23 | 23/23 | 23/23 |
| `stage3d` | 14/69 | 14/69 | 14/14 | 14/14 | 14/14 | 14/14 |
| `tilemap` | 31/31 | 31/31 | 31/31 | 31/31 | 31/31 | 31/31 |

| Project | Stock Chromium | Flight npm ESM |
| --- | ---: | --- |
| `application` | 18/18 | Build failed |
| `assets` | 0/1 | 0/0 |
| `bitmapdata` | 59/60 | 46/59 |
| `displayobject` | 113/116 | Build failed |
| `errors` | 17/17 | 17/17 |
| `eventdispatcher` | 25/25 | 25/25 |
| `externalinterface` | 4/4 | 4/4 |
| `filesystem` | 3/3 | Build failed |
| `filters` | 34/34 | 34/34 |
| `functional` | Build failed | Build failed |
| `geom` | 145/147 | Build failed |
| `globalization` | 19/19 | Build failed |
| `graphics` | 60/65 | 60/60 |
| `input` | 45/46 | 45/45 |
| `loader` | 25/34 | 25/25 |
| `movieclip` | 27/27 | 27/27 |
| `nativewindow` | Unavailable | Build failed |
| `renderer-dom` | 1/1 | 1/1 |
| `security` | 7/7 | 7/7 |
| `sensors` | 9/9 | 9/9 |
| `shader` | 23/25 | 23/23 |
| `sharedobject` | 8/8 | 8/8 |
| `socket` | 2/2 | Build failed |
| `sound` | 38/39 | 38/38 |
| `stage` | 23/23 | Build failed |
| `stage3d` | 14/69 | 14/14 |
| `system` | 7/7 | 7/7 |
| `textfield` | 102/103 | Build failed |
| `tilemap` | 31/31 | Build failed |
| `urlloader` | 8/8 | 8/8 |
| `urlrequest` | 17/19 | 17/17 |
| `utils` | 80/84 | Build failed |

The [commands](../evidence/proof-3e3deb12/commands.txt) and
[failure rows](../evidence/proof-3e3deb12/failures.tsv) link the
observations to build and runtime logs.

### OpenFL samples conformance

The build sweep uses OpenFL samples at `56422354`. The total includes
expected failures and skipped samples. The `neko` row is the script's
requested target label. The Flight CLI invoked hxcpp and staged Linux
binaries for that target.

| Target | Pass/total | Fail | Expected fail | Skip |
| --- | ---: | ---: | ---: | ---: |
| `neko` | 25/32 | 0 | 2 | 5 |
| `cpp` | 25/32 | 0 | 2 | 5 |
| `html5` | 25/32 | 0 | 2 | 5 |

The first 9.5.2 Flight HashLink launch could not locate `hl`. The rerun
selected the runtime explicitly. The first 9.6-dev stock HashLink run
resolved the Lime 8.3.2 `libhl.so` and failed on `hl_setup`. The rerun
selected the Lime 8.4 library. The first 9.6-dev XML candidate could not
resolve the new `openfl.xml` classes. The carried 9.6 package passes every
stock case on the first run of each route. [9.6 API plan](openfl-9.6.md#xml-and-e4x)
In this container, Flight Chromium needs ANGLE over Mesa GL. The runner's
SwiftShader flags failed to create a WebGL2 context, so the XML and `geom`
Chromium reruns used a local wrapper that drops them. Stock Chromium does not
need WebGL2. [chromium-flight.sh](../test/harness/chromium-flight.sh) is that
wrapper; pass it as `--chromium` with `CHROMIUM_BINARY` naming the real
browser.

Stock OpenFL 9.5.2 over lime-flight in Chromium (`flight-lime-chromium`)
passed 922/964 at 3e3deb12 and passes 964/964 across all 30 projects now.
Unset web window sizes reached stock Stage as null logical sizes, so
`stageWidth` stayed null and synthetic mouse input missed every object;
lime-flight now fills them with Lime 8.3.2's HTML5 defaults. Stock
`ExternalInterface` uses a direct `eval` that the web bundler had rejected.
The HaxeFlixel demos stopped at the missing Lime `AssetsMacro`, now carried;
they were not rerun here because the pinned HaxeFlixel archives are not in
this workspace. [lime-browser.sh](../test/harness/openfl-suite/lime-browser.sh)
runs both parts.

The npm ESM runner uses the public `Application.createWindow` startup before
running tests that use `Lib.current`. The `geom` project needed a constant
that the published Haxe extern comments out. The npm package now ships the
published Haxe externs with that constant restored, and the route compiles
against them. [OpenFL test proposal](openfl-upstream.md#perspectiveprojection-uses-a-source-only-constant-in-its-tests)
The first runtime then failed four cases. A `Vector.concat()` call without an
argument appended `null`, so `Matrix3D.clone` saw 17 values. `Transform` was
compiled in both the display and the extras ESM runtimes. Display objects
built the display copy, whose unused accessors were removed. `Transform` is
now built only in the display runtime.

Forty-nine public modules still resolve to the extras runtime while the
display runtime compiles its own copy of the same class or interface. When
the display runtime creates the instance, `is` and `instanceof` against the
imported class disagree. Examples are the error classes, the `Graphics*`
data classes, `LoaderContext`, `ApplicationDomain` and `URLLoader`. Moving each such class into
the runtime that constructs it, as with `Transform`, is pending.

`bitmapdata` has one expected-divergent case on each measured Flight route.
New Flight bitmaps return `null` for the Lime `image` field as documented
for Flash Player. The remaining case directly mutates
`image.premultiplied`. Chromium now floors color-transform channel values
like stock and passes the existing bitmap fixture. The `displayobject`
fixes connect application updates and window mouse signals
to stage input, invalidate rotated bounds, resolve attached loader metadata,
and update scale-9 graphics before offstage capture. All 113 stock-passing
cases now pass on SDL and Winit HashLink and Chromium.

| Edition | Project | Stock hxcpp | Flight SDL hxcpp | Flight Winit hxcpp |
| --- | --- | ---: | ---: | ---: |
| 9.5.2 | `errors` | 17/17 | 17/17 | 17/17 |
| 9.5.2 | `geom` | 145/147 | 145/145 | 145/145 |
| 9.5.2 | `bitmapdata` | 55/60 | Crashed first, 53/53 with 2 expected-divergent final | Crashed first, 53/53 with 2 expected-divergent final |
| 9.5.2 | `displayobject` | 114/117 | 113/114 first, 114/114 final | 113/114 first, 114/114 final |
| 9.6.0-dev | `xml` | 216/216 | 216/216 | 216/216 |

The first stock hxcpp `geom` launcher exhausted the system temporary
filesystem. The retry ran with workspace scratch storage.

Three 9.5.2 projects were build-blocked on Flight and now run:

| Project | Flight SDL HashLink | Flight SDL hxcpp | Flight Chromium |
| --- | ---: | ---: | ---: |
| `sharedobject` | 8/8 | 8/8 | Not run |
| `utils` | 79/79 | 79/79 | 80/80 |
| `textfield` | 101/102 first, 102/102 final | 101/102 first, 102/102 final | 98/102 first, 99/102 final |

`sharedobject` named a flight-hx raw extern class whose contents shift with
the generated surface. [Untyped Flight C functions](flight-gaps.md#untyped-flight-c-functions)
`utils` needed the stock conversion from a Lime byte order to `Endian`; it
matches the constructor names, so openfl-flight does not import lime-flight.
`textfield` needed `openfl.text._internal.TextEngine`, which now filters
through the same restrict path as TextField input. Once it ran,
`test_autoSizeHeightWithFinalNewLine` showed that `textHeight` omitted the
lines after a final break that `numLines` counts. Chromium still fails three
TextField mouse selection cases, the same area as the stock-over-lime-flight
mouse failures. The hxcpp harness `text` package has three fixture
differences both before and after these changes.

The first hxcpp `bitmapdata` runs ended with a segmentation fault in
`test_colorTransform`, which sets `premultiplied` on the null Lime image.
`lime build -debug` through lime-flight did not compile with Haxe `-debug`,
so hxcpp had no null pointer checks. It now does, as stock Lime does, and the
case fails like on HashLink. [check-lime-cli-debug.sh](../test/flight-app/check-lime-cli-debug.sh)
guards the build flag. The case is now an expected Flash divergence on every
Flight route, beside `test_image`. `getObjectsUnderPoint` runs only on hxcpp.
The native Graphics hit test now matches 9.5.2, which tests in local space
and excludes the left and top edges.

On npm ESM, `BitmapData` pixel methods returned a `ByteArray` compiled inside
the display runtime without its length setter. The display runtime now uses
the core `ByteArray`. The published package declares
`BitmapData.fromImage(image: any)`, so the Lime-free npm route now reads a Lime
`Image` by shape and `test_BitmapData_fromImage` passes (56/58 with one
expected divergence).
`test_fromImage` and `test_image` compile without assertions there, because
the npm route does not define `lime`. `displayobject` does not compile against
the published externs, which lack `lime.ui.Touch`. [Extern gaps](openfl-upstream.md#tests-that-the-published-npm-haxe-externs-cannot-compile)

## Lime 8.3.2 public API

The hxcpp signature snapshot has 6,042 declarations. The `--lime-api` report
tracks matches against the entire snapshot by owner.

| Owner | lime-flight present | Lime 8.3.2 expected |
| --- | ---: | ---: |
| builder | 3594 | 3594 |
| builder2 | 800 | 801 |
| builder3 | 1252 | 1259 |
| integration | 388 | 388 |

The 388 integration matches are vendored tool signatures. Runtime tooling checks
separately cover whether the CLI can compile and run a project.

The JavaScript audit matches all 1,986 declarations for builder,
772 of 773 for builder2, 1,179 of 1,184 for builder3, and all 388 for integration.
All 281 declarations in `lime.math` and the Image, ImageBuffer, ImageChannel,
ImageFileFormat, ImageType and PixelFormat group match on HashLink, hxcpp and
JavaScript. The pinned Lime and Flight HashLink math and image probes pass.

### Lime behavior fixture audit

The declaration snapshot covers all packages below. At `482b685d`, Lime
had no standalone set of committed expected behavior values. Existing
probes still establish behavior on the specific calls they exercise. A
guarded probe invokes the release-source hash check and runs assertions
against stock Lime. A paired probe indicates an earlier reference run
without that check in the probe. Representative probes are listed below.

| Lime package | Behavior evidence at `482b685d` | Coverage still needed |
| --- | --- | --- |
| `lime.app` | Guarded `LimeApplicationLifecycleProbe`; paired `LimeAsyncProbe`. | Captured Future and Promise results, late subscribers, error and progress. |
| `lime.graphics` | Paired `LimeImageSmoke`; guarded GL and Cairo probes consume Image values. | Captured Image pixel and buffer operations without a renderer. |
| `lime.graphics.cairo` | Guarded `LimeCairoSmoke` and `LimeCairoFontSmoke`. | Remaining Cairo APIs lack reference behavior fixtures. |
| `lime.graphics.opengl` | Guarded `LimeNativeGLSmoke` and `LimeWebGLHandlesSmoke`. | Remaining GL methods need reference coverage by context. |
| `lime.graphics.opengl.ext` | Guarded `LimeNativeGLSmoke` queries absent extensions and exercises available KHR debug. | Other extension declarations and driver-dependent capabilities. |
| `lime.math` | Paired `LimeMathSmoke`; guarded Cairo and audio probes exercise a subset of math values. | Standalone guarded math fixtures. |
| `lime.media` | Guarded `LimeAudioWaveProbe`, `LimeAudioVorbisProbe`, `LimeAudioSourceProbe` and context probes. | Captured AudioBuffer and AudioSource public state on matching targets. |
| `lime.media.howlerjs` | Guarded `LimeHowlerWebProbe`. | Browser engine-specific paths beyond the probe. |
| `lime.media.openal` | Guarded `LimeOpenAL*Probe` cases include PCM, timing, listener state, filters, sends and buffer queues. | Remaining effects and unsupported hardware paths. |
| `lime.media.vorbis` | Guarded `LimeVorbisFileProbe` and `LimeAudioSourceListenerProbe`. | Stream error and callback behavior beyond covered cases. |
| `lime.net` | Guarded `LimeHTTPCompatibilityProbe` and `LimeHTTPFailureProbe`; paired URI and request probes. | Captured HTTP request results, exported headers and error callbacks. |
| `lime.net.curl` | Guarded `LimeCurlProbe` and `LimeCURLValuesProbe`. | Remaining options and multi request edge cases. |
| `lime.net.oauth` | Guarded `LimeOAuthProbe`. | Transport and signing cases beyond the current probe. |
| `lime.system` | Guarded `LimeScreenTimeoutProbe`, `LimeSystemDirectoryProbe`, `LimeFileWatcherProbe`, `LimeSensorProbe`, CFFI and JNI probes. | Captured System values and clipboard event behavior. |
| `lime.text` | Guarded `LimeCairoFontSmoke` and `LimeHarfBuzzFontProbe`; paired font metrics and glyph probes. | Remaining font operations without a renderer. |
| `lime.text.harfbuzz` | Guarded `LimeHarfBuzz*Probe` cases cover values, buffers, faces, blobs, sets and shaping. | Remaining text scripts and OpenType options. |
| `lime.tools` | CLI launch and build smokes. The vendored tool inventory has declaration coverage only against stock Lime. | Guarded comparative execution and outputs. |
| `lime.ui` | Guarded `LimeApplicationLifecycleProbe`, `LimeMouseLockProbe`, `LimeFileDialogProbe`, X11 and shared input probes. | Captured Window attributes and event dispatch. |
| `lime.utils` | Guarded `LimeDataViewProbe`, `LimeDataPointerProbe` and `LimeRawDataPointerProbe`; paired asset and utility probes. | Captured library and manifest behavior, shared Bytes and views, and pointer conversions. |

[Lime declaration snapshot](../test/fixtures/lime-8.3.2-public-api.json) · [Harness probes](../test/harness/probes) · [Graphics and input probes](../test/flight-app)

The standalone [behavior fixtures](../test/fixtures/lime-behavior) now cover
the framework-facing async, asset, byte-view, image, audio, system and
clipboard paths. Both desktop runtimes and Chromium also capture Window and
loopback HTTP behavior. The four target-specific captures match lime-flight.
The math follow-up captures rectangle boundaries, shared Matrix3 storage,
vector outputs, and the ColorMatrix alpha lookup table on the same targets.
URI parsing captures relative paths, flags and repeated percent-encoded query
values on all four targets.
Eval uses the disabled-renderer declarations that the shared APIs reference.
On a native HTTP error, the callback receives Lime's empty error string and
the response retains the actual body. Chromium keeps the numerical status.
[Capture and compare commands](../test/harness/lime/README.md)

### Declaration and probe notes

Lime `Application` forwards primary-window activation, deactivation, mouse
entry and exit, exposure, minimization, restore, file drops, and text
composition from the shared window. The device orientation reads the browser
screen and reports `UNKNOWN` on the pinned Linux desktop target, matching Lime.
The display and device orientation events add two matches per profile. The SDL
host relays display rotation with Lime's zero-based display index. The browser
reports orientation through the getter and leaves the events available to
listeners, matching the pinned HTML5 backend.
`System.allowScreenTimeout` adds one match per profile. It reads and updates the
desktop SDL screen saver setting and exposes Lime's `true` getter on HTML5.
`SystemDirectory` adds one match per profile. Lime caches system directory
lookups and resolves the Linux HashLink executable directory from the running
process. Browser directory getters return null.
`Sensor` and `SensorType` add seven matches per profile. Lime and OpenFL use
the same browser motion stream, verified with HaxeFlixel 6.2.1 acceleration
updates and the pinned desktop sensor registry.
The vendored publishing tools have the Lime OAuth client, consumer, protocol
identifiers and token types. Guarded Lime and Flight agree in eval and Chromium.
Lime `HTTPRequest` restores the common request interface and adds 17 matches
per profile. Paired loopback checks cover upload content types, explicit header
precedence, native User-Agent, browser response charset and byte-order marks,
and unchanged binary response bytes.
The typed request error response adds four matches per profile. In Chromium,
explicit cancellation and timeouts return Lime's status zero and empty text
result, preserve null binary data, and expose empty headers when requested.
Lime `CFFI` and `System.load` expose application extension primitives through
the Haxe runtime. The hxcpp probe loads a fixture extension eagerly, lazily,
and through its Prime entry point. The failure probe covers missing libraries
and symbols on hxcpp and Neko, including cached and lazy loads. Enabled requests
for the reserved Lime backend name report unavailable primitives.
On hxcpp, `CFFIPointer.get()` exposes the address of an extension handle.
Flight-managed handles retain their own identity. Portable JNI adds 27
declaration matches per profile, with paired checks for reflected invocation,
disabled Java fields and methods, and dispatch onto Haxe's main thread. The
active Android JNI backend still requires Android host integration.
The HarfBuzz value types and Haxe 4 `UTF8String` alias add 200 matching declarations
on both hxcpp and JavaScript. Their values and Unicode code-point behavior pass
on hxcpp, Chromium, and eval.
Lime `DataView` matches the pinned native and Chromium view behavior.
`HBSet` matches native set operations, complements and iteration, with the
pinned disabled results in Chromium. Together these add 44 hxcpp and 41
JavaScript declaration matches.
The cURL value types, `System.embed`, and `FileWatcher` add 14 hxcpp matches
and 15 JavaScript matches. The focused browser probes cover the embed
configuration and disabled watcher, and the native watcher probe covers
directory addition, moves, deletion and subscription removal.
`CURL`, `CURLMulti` and `CURLMultiMessage` add 35 matches per profile. The
loopback probe exercises binary body delivery, per-header callbacks, transfer
totals, multi-handle completion identity, and independent cloned uploads.
`HBBlob`, `HBLanguage`, and browser `DataPointer` conversions add 12 hxcpp
matches and 22 JavaScript matches. The native blob probe covers immutable
views, duplicate ownership and normalized language tags. Chromium retains
the pinned disabled results.
The native `DataPointer` conversions retain the source bytes and capture the
byte offset when a `BytePointer` is converted. Zero addresses stay zero under
arithmetic. This restores six native declaration matches. The `Bytes` adapters
name `haxe.io.Bytes` directly, restoring two matches per profile while keeping
native and browser storage sharing and eval's copy behavior.
Native `DataPointer` adds two hxcpp declaration matches through extension
handles and typed `cpp.Pointer` conversions. Native byte copies and HarfBuzz
blobs use those addresses and retain the originating extension handle when
borrowing storage.
`HBFace` adds seven matches on each profile. Its native probe covers a
standalone font, indexed faces in a TrueType collection, metadata overrides,
and the shared empty face.
`HBBuffer` adds 27 matches on both profiles. The native probes cover code
points, UTF-8 and UTF-16 cluster offsets, direction and script detection,
cluster ordering, and reset behavior.
`HBFont`, `HBFTFont` and `HB.shape` add 22 matches on both profiles. Guarded
Lime and Flight agree on HarfBuzz ligature glyphs and metrics, explicit RTL
clusters, subfont scaling and FreeType load flags.
`ObjectPool` adds 12 matches per profile. Lime and OpenFL callers use the
Lime implementation in the paired build, with guarded parity for capacity,
removal and reuse on HashLink, hxcpp, Chromium and eval.
The audit reads members of shared Lime aliases from their target declarations.
This accounts for 45 existing matches on each profile across `Future`,
`Promise`, `KeyCode`, `KeyModifier` and `ScanCode`, plus their five type
declarations. The diff records the alias declarations. The audit also reads ten
existing members of `Event` from its generic-build template. Compile-time
inspection confirms that the alias resolves to the shared typed event and
exposes the same generated public fields as Lime. The paired async probe
verifies typed dispatch, cancellation, progress and completion.

The binary and text HTTPRequest specializations explicitly declare `load`
and share the same transport implementation. On `52aa34cb`, the declaration
audit matched 1,252 of 1,259 builder3 hxcpp declarations and 1,179 of 1,184
JavaScript declarations. Eval and Node probes passed `Future.ofEvents`
with generated `Int` and `String` completion events.

| Declaration | Profiles | Why Flight differs |
| --- | --- | --- |
| `lime.app.Event` | hxcpp, JS | Flight's generic-build macro aliases the shared typed event used by Lime and OpenFL. The paired async probe checks the generated public surface and dispatch. |
| `lime.app.Future.ofEvents` | hxcpp, JS | The completion parameter accepts the typed event's `add` method structurally. A nominal generic parameter rejected the generated integer and string event classes in the Haxe probe. The error and progress parameters retain their event types. |
| `lime.app.Application.ApplicationBackend` | hxcpp, JS | Flight binds its application lifecycle to the shared `WindowHost`, including hosts opened through OpenFL. The private stock alias points to Lime's target-specific application backend. |
| `lime.ui.Window.WindowBackend` | hxcpp, JS | Flight delegates the window to the shared `WindowHost` interface. Its desktop and browser implementations own the real windows and events for both front ends. |
| `lime.net.HTTPRequest.HTTPRequestBackend` | hxcpp, JS | Flight uses the shared native URL request or browser network host. The common request owns cancellation and response settlement, so the private stock backend alias is unnecessary. |
| `lime.utils.DataPointer` | hxcpp | Flight's backing object keeps byte storage or an extension handle alive and preserves offsets. The public conversion and arithmetic paths also support numeric buffer offsets and raw extension addresses. |
| `lime.utils.DataPointer.DataPointerType` | hxcpp | The private stock alias describes the `Float` representation. Flight keeps the backing object and exposes numeric conversion to `Float` at the public boundary. |

The native OpenGL ES and WebGL 2 context views expose the pinned Lime constants
and forward supported methods to the window's shared OpenGL context. Separate
blend equations, factors, and constant color use the same context and retain
their types on readback. `LimeNativeGLSmoke` exercises these declarations on
SDL GLX and EGL under HashLink and hxcpp and against guarded Lime 8.3.2.
The same probe verifies fractional depth clear and range values, independent
front and back stencil state, and sampler ownership and typed parameter queries.
It also draws inside a native occlusion query and verifies query identity across
the context views, typed result retrieval, and bounded pointer output. The
desktop GL check verifies that CPU readback preserves a bound query buffer.
The native graphics views accept scalar, vector, and matrix uniform uploads.
The probe renders with floating-point, signed, and unsigned data, including
vector arrays and rectangular matrices. Native pointer counts and typed matrix
views are checked before the driver reads their source bytes.
The framebuffer probe routes three draw attachments, reads normalized,
signed, and unsigned results, and blits a selected source to a second
framebuffer. It also exercises a depth/stencil clear and rejects a short
color source view.
The texture probe copies framebuffer pixels into mutable and immutable
2D textures and separate layers of a texture array. It verifies layer and
renderbuffer queries and reads back each selected attachment.
The texture upload checks exercise 2D row alignment, 3D image strides,
typed-view byte ranges, and offsets into bound pixel unpack buffers.
Compressed texture checks sample ETC2 colors after 2D and array-layer uploads
with typed views and pixel unpack buffer offsets.
The public framebuffer readback checks verify packed row offsets,
destination view bounds, and writes to bound pixel pack buffers.
The shader probe round-trips source, validates a linked program, and
checks typed status output. Shader precision uses the OpenGL ES driver
query and returns null for the guarded Lime desktop profile.
The native fence probe verifies 64-bit waits, context ownership, and
deletion. Flight reads typed fence status from the driver. Pinned Lime 8.3.2
leaves native fence parameter queries unimplemented.
The transform feedback probe checks an indexed buffer range, linked varying
metadata, pause and resume, and copies of the two captured vertices.
The native capability probe checks driver and indexed extension strings,
linked fragment output locations, and renderbuffer sample-count queries.
The typed state probe checks Boolean, float, integer, and 64-bit values
at byte offsets, indexed buffer identity and ranges, and variable-length
compressed texture format lists.
Vertex attribute checks cover floating, signed, and unsigned current values
and both vertex buffer pointer formats. Flight verifies offset queries.
The pinned Lime HashLink pointer query raises SIGSEGV.
Uniform block checks cover names, bindings, std140 offsets, active indices,
and stage references from the linked program.
Uniform value checks read rectangular matrices, array elements, and scalar
and vector values while preserving destination sentinels.
The program binary probe serializes a linked program, loads its bytes from
an offset, and checks the restored link status and fragment output.
The buffer mapping probe checks mapped ranges, typed size and map queries, and
the bytes written through a mapping. Flight also checks that unmapping, replacing
storage, deleting a buffer, and closing its context invalidate borrowed views.
Context, texture, and framebuffer checks cover creation attributes, generated
object names, typed texture values, and attachment invalidation.
On HTML5, the Cairo facade matches the disabled native backend in Lime 8.3.2.
The guarded Chromium probe covers context and font defaults, surface and
pattern results, and image pixels after drawing calls.
The guarded WebGL 2 probe verifies typed query, sampler, fence, transform
feedback, and vertex array handles through creation, use, and deletion.
Lime and OpenFL share the same public render context on borrowed windows.
The shared-window probe checks native Cairo surface replacement on resize,
browser Canvas2D and DOM handles, and WebGL loss and restoration.
The native GL probe checks that OpenGL, OpenGL ES 2 and 3, and both WebGL
views expose the same driver limits and that the ES 2 view reports GL strings.

The builder2 Lime audit matches 772 of 773 JavaScript declarations. The
separately assigned Window and FileDialog declarations are counted in the
builder3 total. Window placement, system cursors and FileDialog now use shared
host adapters. `Window.readPixels` supports browser canvases, SDL GL, borrowed
Cairo surfaces, and presented WGPU frames of borrowed Winit windows. The
Winit adapter retains an 8-bit GPU copy and reads the requested area on
demand. Standalone Winit exposes a `CUSTOM` context without a render API, so
its window has no submitted frame to capture.
`Window.opacity` queries and changes a live SDL window or the X11 compositor
property of a Winit window. Winit opacity on other window systems needs a
platform-specific provider.

Lime uses the full backing image for `Window.setIcon`. The browser updates the
favicon. SDL and Winit pass the icon to the OS. `Window.mouseLock` on SDL reads
and sets relative mouse mode on that window. Winit uses native cursor lock
where available. On X11 it combines confinement with raw device motion so the
relative deltas continue at the window edge. The Lime HTML5 getter reports
false, as in 8.3.2.
Lime queries the display mode lists through SDL and Winit and remembers the
selected fullscreen mode for each window. Winit applies the selection through
exclusive fullscreen on platforms that support it. Wayland window mode
selection needs a compositor capability.
Lime's native `onTextEdit` preserves SDL selection ranges and converts
Winit's UTF-8 byte ranges to character positions. `onDropFile` receives native
path strings through the window overlay and a `FileList` in HTML5. SDL
window notifications include visibility, exposure, placement, focus, and
application activation. Winit forwards application suspend and resume and
native focus. On X11, Winit observes actual map, unmap, expose, and window
manager state transitions. Window manager reparenting preserves the visibility
and placement state. Other Winit window systems still need native visibility,
exposure, and placement providers.

The media surface now includes the pinned EFX enums, Vorbis return codes and
deprecated OpenAL context constructors. Browser `getProcAddress` queries
return null on both Lime surfaces, matching guarded Chromium. Guarded native
Lime resolves a known OpenAL symbol to an address and returns zero for an
unknown name. Native Flight still needs callable OpenAL entry points
corresponding to its logical handles. The private `AudioSourceBackend` typedef
accounts for the remaining JavaScript audit entry.

1. **HaxeFlixel HTML5 acceptance.** The unmodified FlxInvaders 3.3.1 demo
   with HaxeFlixel 6.2.1 passes the Chromium artwork gate on stock and Flight.
   The gate checks all five alien sprite colors and silhouettes plus the
   embedded welcome text in PlayState. Manifest fonts register under the full
   face name used by the stock Lime asset template.
   The unmodified Mode demo also builds and passes the Chromium artwork gate.
   The HTML5 `@:bitmap` constructor accepts the cold decode callback used by
   `FlxTilemap.hx` and reuses the decoded image synchronously on later calls.
   The Flight web pitch probe passed
   the live rate assertions. The stock web probe reported 2 on both
   channels after setting independent rates of 0.5 and 2.
2. **HaxeFlixel Linux acceptance.** FlxInvaders and Mode compile on SDL and
   Winit with both HashLink and hxcpp after the SharedObject Preferences
   migration, the FlxSave path helpers, the text-input rectangle, and the Lime
   hxcpp build fix. The native asset library decodes asynchronously read image
   bytes. The desktop manifest points at copied files for assets that would
   otherwise name embedded classes. All eight unmodified Flight builds pass the
   X11 startup gate. The shader atlas and native project-font registration
   fixes restore the post-splash artwork on SDL and Winit with HashLink and
   hxcpp. FlxInvaders shows its welcome line, aliens, shields and ship. Mode
   shows its title, credit and three labeled buttons. Capture Mode before its
   timed attract replay. Genuine Lime 8.3.2 shows the same scene elements and
   passes the startup gate for both demos on both runtimes. The monochrome
   bitmap text fix matches all 10,880 pixels of the genuine Lime FlxInvaders
   welcome crop on both Flight hosts and runtimes. The crop contains 1,872
   white pixels and zero partial pixels. Local Winit runs use X11 and Mesa
   llvmpipe.

The genuine Linux C++ and HashLink references both pass the X11 artwork
check. The [Linux rerun notes](lime-inventory.md#linux-hxcpp-reference-rerun)
record why the earlier C++ check missed the window.

## builder (68 items)

The Flight 156f4dca re-pin makes TriangleBatch and QuadBatch available as
delegation targets for `Graphics.drawTriangles` and `Graphics.drawQuads`.
TriangleBatch covers GL, WGPU, Canvas, hit testing, and custom shader
streams. QuadBatch expands quads to that triangle stream. Flight’s opt-in
triangle read path and scale9 remap registration overlap the carried
shape-triangle patches. After the re-pin, register the upstream command
path before dropping the carried reads and check atlas pixels, skipped
indices, and nine-slice copies against the existing probes.

### 1. Starling and AS3 acceptance follow-up

Prioritize Stage3D render targets, resource lifetime, render-state changes, texture and upload edges, and BitmapData capture.

- [Winit Stage3D design](winit-stage3d.md) defines the shader and indexed-draw proof, public context and composition, texture uploads, and render-state rollout.
- The Winit context and composition gate replays the pinned Starling 2.8 startup sequence and MeshEffect and FilterEffect AGAL in a native Haxe probe. It compares full frame bytes with SDL GLX and EGL on HashLink and hxcpp. The pinned AS3 Starling application runs through Royale in the browser. An actual native Starling application remains open pending a decision on pinning a native-compatible framework source.
- [Stage3D](spec-display3d.md#stage3d) covers DOM projection, browser zoom, alignment, and native context loss.
- Context3D covers [back-buffer limits](spec-display3d.md#construction-and-properties), [disposal and recreation](spec-display3d.md#back-buffer-draw-and-presentation-commands), and [blend, color mask, culling, depth, sampler, scissor and stencil state](spec-display3d.md#pipeline-state-and-binding-commands).
- [Programs](spec-display3d.md#program3d) and [buffers](spec-display3d.md#indexbuffer3d-and-vertexbuffer3d) cover reflection, disposal, uploads, usage and validation.
- [Textures](spec-display3d.md#textures) cover storage, attachments, uploads and async ATF readiness.
- [Context3D value types](spec-display3d.md#context3d-value-types) cover nullable equality and inequality.
- [Tile and Tilemap](checklist-display.md#tile-tilecontainer-tileset-and-tilemap) cover clipping, alpha, tint, blending and shader behavior.
- [BitmapData texture invalidation](checklist-display.md#procedural-pixels-and-texture-invalidation) covers power-of-two storage and Cairo surface behavior.
- [SimpleButton](checklist-display.md#simplebutton) covers native pointer delivery and visual state transitions.

### 2. Broader parity

- [Graphics](checklist-display.md#graphics) covers draw commands, bounds, renderer acknowledgement and readback.
- BitmapData covers [storage](checklist-display.md#storage-pixels-and-lifetime), [region operations](checklist-display.md#region-operations-and-drawing), and [procedural pixels, factories and texture invalidation](checklist-display.md#procedural-pixels-and-texture-invalidation).
- [SimpleButton](checklist-display.md#simplebutton) covers hit-state targeting and mask gates.
- [Renderer state](checklist-display.md#renderer-owned-side-effects-noted-not-adopted) covers dirtiness, cache clipping and DOM transform acknowledgement.
- [Display fixtures](checklist-display.md#highest-value-fixture-gaps) cover invalidation, compositing, seeded pixels, bounds and command ownership.
- [Display and geometry](checklist-text-and-xpkg.md#display-and-geometry-interactions) covers bounds, transform ownership, and inherited color.
- [BitmapData.draw and Bitmap](checklist-text-and-xpkg.md#bitmapdatadraw-and-bitmap-display-interaction) covers shared texture lifetime, smoothing, and mixed capture.
- [Cross-package fixtures](checklist-text-and-xpkg.md#highest-value-follow-up-coverage) cover rendered transforms, filter order, masks, and disposed BitmapData.

## builder2

### 1. Starling and AS3 acceptance follow-up

Prioritize touch delivery from real mouse input, hit targets, focus and keyboard cancellation, and event ordering used by the acceptance probe.

- **Starling Stage and path diagnostics cleared.** The pinned compile accepts
  the zoom event, Stage color and numeric path coordinates. Chromium verifies
  the zoom event and the Royale vector conversion. See the
  [Stage and path compatibility notes](flight-gaps.md#starling-stage-and-path-compatibility).
- `PublicStageTouchProbe` checks real pointer targeting, capture and bubbling,
  and keyboard cancellation on Chromium, SDL, and Winit.
  [Stage input checklist](checklist-events.md#native-stage-router-difference)

### 2. Broader parity

- [Native render context loss](flight-gaps.md#native-render-context-loss). SDL has
  an in-place context replacement overlay. Winit reports WGPU device loss. Winit
  recovery needs a replacement device, updated surface configuration, and a
  Stage3D command backend.
- The display and render checks cover transform dirtiness, nested color and
  blend state, filter caching, focus removal, and frame broadcasts. The public
  Stage probes run on Chromium, SDL GLX/EGL and Winit. The appearance
  comparison uses the same Flash SWF under pinned Ruffle and the guarded
  OpenFL 9.5.2 comparison. The Adobe projector capture is still pending.
  [Display checklist](checklist-display.md)
  [Event checklist](checklist-events.md)
  [Flash appearance reference](flight-gaps.md#flash-appearance-reference)
- On Xvfb with the repinned SDK, the Winit HashLink public Stage probe
  failed 7 of 20 runs after the displacement expectations were aligned.
  It passed 20 of 20 after the driver waited for Stage pointer and button
  events, then a renderer callback and the updated window pixels. SDL
  GLX and EGL also passed with the synchronized driver.
- The guarded desktop checks cover `NativeApplication` activation and exit
  ordering, the four auto-exit outcomes, `NativeWindow` size limits and
  ownership, and concurrent window input and rendering. The repinned desktop
  SDL and Winit runs passed these probes. [Desktop specification](spec-desktop.md)
- The native `geom/transform` scenario matches the guarded 9.5.2 capture on
  HashLink and hxcpp. Both backends pass perspective centering against a live
  Stage. `NativeStageTelemetryProbe` passes on SDL and Winit with frame markers,
  render timing, and application metadata.
  [Transform specification](spec-geom.md#openflgeomtransform)
  [Telemetry specification](spec-remaining.md#openflprofilertelemetry)
- The SDK with native context-loss handling passed all 126 catalog scenarios
  on HashLink and hxcpp with SDL and Winit. The same SDK passed the six native
  containment, Stage, and window lifecycle probes on SDL GLX, SDL EGL, and Winit
  with both runtimes. Chromium passed the public Stage, public RenderEvent,
  and Stage3D presentation probes.
- The public TextField query and link probes are tracked in the text checklist.
  The remaining native catalog text layout and font discrepancies are owned
  by builder3. [Text checklist](checklist-text-and-xpkg.md#highest-value-follow-up-coverage)

### GamepadTest first-connect on Winit

Two HashLink traces on the first connected `postDraw` interval agreed on
the following work counts. The reference uses OpenFL 9.5.2 and Lime 8.3.2
with Cairo. The candidate uses integrated Flight 0.8 with Winit.

| Renderer | TextField destination draws | Text composites | Raster rebuilds | Composites using a cached raster |
| --- | ---: | ---: | ---: | ---: |
| Guarded Cairo | 549 | 549 | 63 | 486 |
| Flight Winit | 549 | 430 | 56 | 374 |

Each of the 24 populated controller button labels performed 16 outline
draws and one foreground draw on both routes. Each label rebuilt its raster
twice and reused it in 15 composites. Seven empty labels accounted for
Cairo's other 119 composites and seven raster rebuilds.

Cairo draws into the surface backed by the destination bitmap. The Flight
adapter reads the destination into a separate Cairo image and copies the
result back, even on repeated draws that can reuse the text raster. The
extra work per destination draw remains a first-connect performance gap.

The [prior controlled paired runs](../test/display-smoke/README.md#paired-gamepadtest-timing)
recorded HashLink at 66.45 ms against 17.14 ms for guarded Cairo in the
builder series and 84.01 ms against 15.84 ms in integration. Both exceeded
the 1.5× budget. A quiet repeat with the integrated SDK was unavailable
in this session. The first attempt observed up to 21.9% CPU steal on
cores 0–7, and two retries either lost the quiet interval during a run
or failed the idle preflight. The new timing attempts provide no budget
result.

## builder3 (26 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize font selection, text measurement and layout, plus asset and HTTP behavior that can affect startup.

- **Starling follow-up.** The candidate supplies `ImageDecodingPolicy`,
  `LoaderContext.imageDecodingPolicy`, `Camera`, `VideoTexture.attachCamera`, and
  `System.pauseForGCIfCollectionImminent`. The paired run confirms these
  definitions resolve on Flight. The original demo passed the 24-scene
  input exercise. A targeted replay of its compiled Starling classes
  verified eager bitmap decode, streamed texture readiness and detachment,
  and unavailable camera discovery.

### 2. Broader parity

In order of priority after the Starling and HaxeFlixel gates:

1. `NetConnection.call` over HTTP sends an `application/x-amf` POST using the
   existing AMF0 and AMF3 `ByteArray` codecs. The local server checks both
   encodings and the `Responder` result and status callbacks on HashLink,
   hxcpp and Chromium.
2. `LocalConnection.connect` and `send` use `BroadcastChannel` and Web Locks
   in the browser and per-user Unix sockets on Linux. Native peers verify
   exclusive name ownership, ordered AMF arguments, sender status, and reuse
   after close. Chromium verifies iframe delivery, ownership contention, AMF
   arguments and sender status. The macOS and Windows transports remain open.
3. Native RTMP and direct RTMPS support named streams, `NetStream.send`,
   ScreenVideo, and linear PCM. H.264, AAC, native camera and microphone
   publication, and HTTP or HTTPS tunnels remain open.
   [NetStream compatibility notes](flight-gaps.md#flash-remoting-and-streaming-transports)

- Native Y4M playback covers [Video and NetStream lifecycle](spec-media.md#video).
  Sorenson and On2 VP6 deblocking requires the corresponding codecs.
- Windows known folders and macOS application directories still need native runtime verification. Linux file paths and FileStream are verified. [Filesystem](spec-remaining.md#file-identity-paths-and-metadata)

Blur, Convolution and DisplacementMap have guarded pixel coverage on Chromium
and on SDL GLX, SDL EGL and Winit with both desktop runtimes. The same profiles
cover Bevel, DropShadow, Glow, ShaderFilter first presentation and masked caches.
[Filter behavior audit](spec-filters.md) · [Display filter and cache checklist](checklist-text-and-xpkg.md#display-filters-and-cacheasbitmap)

Sound from AudioBuffer, seekable Vorbis streaming and repeat, and browser
and desktop Accelerometer behavior are verified in their respective specs.
Native mobile motion still requires a host that supplies it.


## Follow-up after the Flight re-pin

The composed Linux64 SDK at Flight `27d25647` and Flight-hx `04588d99`
passed all 47 strict source-patch checks and rebuilt the shared FFI
generator with 27,835 bindings. The packaged binaries passed 110 native
render probes across HashLink and hxcpp on SDL GLX, SDL EGL and Winit.
All 30 raw captures from indexed draws, pipelines, resources and startup
matched the prior guarded files byte for byte.

Flight-hx 29aeb098 adds native surfaces that can replace parts of OpenFL's
local desktop bindings. The generated desktop SDK confirms the SDL GL frame
seam is present through `flight.HostSdl` with shared `GlRenderState` and
`GlRenderPass` types. OpenFL's native Stage3D state bridge still needs a
separate parity check. Each integration below needs runtime parity before
its existing provider can retire.

| Owner | Candidate | Verify before removing local code |
| --- | --- | --- |
| builder2 | Gamepad ingress and connect, axis, and button signals | The SDL service on Flight `156f4dca` owns the device handles and event watch. The service overlay exposes ordered raw and mapped observations to `native/desktop-gamepad`, which retains Lime's SDL GUIDs, hat values, held controls, and live mapping changes. |
| builder3 | Shell process spawning with a working directory | The Unix adapter uses Flight child pipes, termination and blocking wait. The desktop SDK enables `host-shell` and the checked launch maps OS failure to error 3219. `NativeProcessSmoke` checks that refusal and a genuine exit code 127. The Windows launch retains its console and inheritance settings. |
| builder3 and builder2 | Channel, stream, and bus pan | Per-channel and mixer pan changes reached the repinned SDL audio device on both window hosts. The HashLink and hxcpp PCM captures matched. The [mixer coverage audit](flight-gaps.md#openal-mixer-re-pin-coverage) records the retained direct filters, echo slots, and filtered sends with matching PCM fingerprints. |
| builder2 and builder3 | Clipboard watch, file dialog handles, and locale | The clipboard watch now subscribes to Flight's SDL service. Keep the native clipboard text bridge for synchronous reads. The configured dialog bridge still supplies titles and starting paths. Locale keeps its host-independent lookup and Lime's raw Linux locale string. |
| builder2 | Native WGPU device loss and app-window render-context loss | Winit device and surface replacement remains open. Keep the native Stage3D GL state binding for the scoped render pass. |
| builder3 and builder | Native video hosts | SDL GLX/EGL and Winit match Y4M playback and per-view texture ownership on HashLink and hxcpp. [Video evidence](spec-media.md#video) |
| builder2 | Winit compressed texture upload | BC1 ATF 2D passes with the compressed-image resolver and uploader registered. The direct WGPU uploader samples all six cube faces. The compressed-image resolver accepts only single-face images. |

The previous Linux64 SDK with SDL 3.4.22 passed the local mapped gamepad and
raw joystick probes on SDL and Winit with HashLink and hxcpp. The packaged bridge
fixture also checks GUIDs, remapping, and both rumble motors. A direct
`flight_attach_gamepad_input` probe on both window hosts receives mapped
connect, stick, button, and disconnect callbacks, with extra stick events
during a same-turn press and release. The same probe receives no callbacks for
an unmapped SDL virtual joystick. The compatibility adapter consumes the
service's raw observations for unmapped joysticks and uses the same SDL handles
for device metadata and remapping.

The SDL and Winit two-process clipboard probe receives an external replacement
through the service notification before reading it. The current native locale
guard preserves OpenFL `fr-FR` and the Lime `fr_FR.UTF-8` string when `LC_ALL`
and `LANG` select different locales. Flight's Winit locale capability can
return `de-DE` in that environment. The app-window capability also needs a
live window, while OpenFL's public locale queries work before one opens.

The Linux64 SDK passed the OpenFL SDL Stage3D and Lime GL probes on GLX
and EGL. The SDK's scoped GL callback restored the viewport and scissor
state. It rejected context reselection inside the callback, which
OpenFL's native Stage3D composite currently calls.

The Linux Winit device advertises `TEXTURE_COMPRESSION_BC`. The original
and rebuilt SDKs both render the same 4 × 4 BC1 ATF through a Flight sprite
when the compressed-image resolver and upload function are registered.
Disabling upload leaves the background visible. The direct WGPU container
uploader samples all six cube faces, with the same RGBA values as the
public SDL Stage3D uploads. Flight's
`wgpu_compressed_texture.rs::upload_wgpu_compressed_image` limits the
compressed-image resolver to single-face, single-layer sources. The public
Winit Stage3D preview uses the direct uploader for device-owned cube views.
The native resource probe compares three BC1 mip levels on all six faces,
`TEXTURE_READY`, rollback after malformed input, and disposal on Winit, SDL
GLX, and SDL EGL with both HashLink and hxcpp.
[Native Stage3D resource probe](../test/display-smoke/src/NativeStage3DWgpuResourcesProbe.hx)

The forced-loss probe destroys Winit's real WGPU device and verifies that the
window reports loss, retires the frame renderer, and keeps delivering updates.
The pinned host exposes the current device and surface creation, and the
replacement-device and surface-reconfiguration API remains open.

## Same-target compatibility triage

Use the interp fixtures as the common baseline and list exact per-target fields
when a guarded OpenFL 9.5.2 and Lime 8.3.2 build reproduces Flight's value.
The harness accepts only the listed target, scenario, path, and value.
It still compares the rest of that scenario.

| Scenario or probe | Tag | Evidence and next action |
| --- | --- | --- |
| `integration/display-geom` shape hit between two fills | target-difference | Guarded Chromium and Flight both include the gap in the bounds and exclude it from the filled shape. The interpreter fixture includes it in both tests. The browser observation covers only the precise hit at that point. |
| `external/external-interface` availability | target-difference | Chromium HTML5 reports `true` on both implementations. |
| `system/capabilities` printing and `printing/print-job` support | target-difference | Chromium HTML5 reports both capability flags as `true`; PrintJob starts successfully on both. |
| `system/capabilities` browser platform | verified | Guarded Chromium reports `HTML5` for the OS and `OpenFL HTML5` for the manufacturer, matching Flight. The exact browser observations also cover `StandAlone` and the false 32-bit-process flag. Flight reports its documented `WEB 32,0,0,0` compatibility version. |
| `ui/defaults` and `ui/multitouch` touch capability | target-difference | Chromium HTML5 without touch emulation reports `false` on both implementations. |
| `globalization/date-time-formatter` locale IDs | target-difference | Guarded Chromium HTML5 and Flight return an empty list and the same patterns and formatted values. |
| `globalization/locale-id` language for `en_US` | target-difference | The guarded HTML5 getter yields no language or region for non-default locales, matching Flight. The observations list the exact fields. |
| `ui/keyboard` caps-lock primitive | target-difference | Guarded HashLink and C++ expose a Bool, matching Flight. |
| `system/capabilities` total-memory runtime type | target-difference | Guarded C++ and Flight both report TFloat. |
| `utils/byte-array` zero-initialization | target-difference | The same ten-byte allocation reads as all zero in guarded Chromium, HashLink, and C++, matching Flight. |
| `events/event-basics` non-cancelable default prevention | verified | Guarded OpenFL and Flight HashLink return the same prevention state. The fixture compares the value before and after the call, and the raw fields capture the target's default. |
| `events/clone-inventory` and `events/public-surface` HashLink execution | verified | Guarded OpenFL 9.5.2 and Flight reproduce the same null-class and reflective-constructor exceptions. Both catalogs use typed constructors and guard class lookups for anonymous field values. The HashLink exit-event string has the same uppercase `NaN` in both runs. |
| `events/public-surface`, `text/stage-text`, and `desktop/native-window` release execution | verified | The last uncaught error listener can be removed, disposed StageText text access throws, and missing NativeWindow options throw before creating a host window. See [the reference observations](flight-gaps.md#listener-removal-and-native-lifecycle-errors). |
| `ui/keyboard` num-lock primitive | target-difference | Guarded OpenFL 9.5.2 and Flight both expose a `Bool` on HashLink and C++. The interp fixture records a null value and a false runtime type check. |
| `desktop/native-window` activation and requested bounds | verified | Stock and Flight remain inactive immediately after requesting focus on HashLink and C++. Stock also exposes integer requested bounds and size limits before the event loop runs. Flight now exposes those values while continuing to dispatch geometry events from observed host changes. |
| `display/bitmap-data` drawShape and `display/rendering-composition` bitmap draws | target-difference | Guarded OpenFL 9.5.2 and Lime 8.3.2 HashLink Cairo, C++ Cairo, and Chromium HTML5 capture six colored pixels in the direct draw and twelve in the cached draw. The native references also capture six colored pixels in `drawShape`. |
| `display/rendering-composition` Chromium cached draw | verified | The WebGL bitmap cache clears to `opaqueBackground` and uses OpenFL's padded dimensions. The pinned Chromium harness matches both 30-pixel arrays. Guarded HTML5 probes also match background changes, nested caches, bitmap-only draws, and a color-matrix filter. |
| `display/loader` and `display/loader-info` bitmap content | verified | A guarded HashLink and C++ probe loads a valid red PNG and completes with an empty Bitmap for a corrupt PNG. Flight desktop matches the pixels, dimensions, byte counters, and completion event. The graphics and loader scenarios pass on HashLink and C++. |
| `display/advanced` Perlin noise | target-difference | Guarded stock and Flight HashLink produce the same twelve pixels. The interpreter produces a different repeatable sequence. |
| `text/surface` layout-edge line counts | target-difference | Guarded Chromium, Linux HashLink, and Linux hxcpp report four lines before and after disabling multiline, matching Flight. The interpreter reports three. The native input path also verifies cancellation, bubbling, and link activation. The guarded HashLink probe registers the same DejaVu Serif face from bytes because the local stock `Font.fromFile` binding faults. |
| `text/unmapped` native scroll and dimensions | verified | Guarded Linux HashLink and hxcpp agree with Flight on 44-by-42 px, three lines, and a maximum scroll position of three. The catalog checks those values on both native targets. |
| `net/datagram-socket` and `text/font-and-style` | target-difference | Guarded HashLink and hxcpp both construct UDP sockets and agree on bind, close, and errors. Both return null for an empty `Font.fromBytes`. The fixtures check the exact native results. |
| `net/file-reference` | verified | The synchronous catalog creates a hidden SDL host and discards pending dialog requests before pumping. The live HashLink SDL and Winit smoke exercises browse, upload, download, and selected files using the native services handle. |
| `media/sound-lifecycle` PCM load | verified | The native resource keeps the source sample rate, including the 4 Hz input in the fixture. The same event sequence passes on HashLink and hxcpp. |
| `text/text-field` autoSize and `text/text-field-behavior` format metrics | verified | Native layout and rendering round each glyph advance before applying letter spacing and scale ascent and descent from the selected face. Guarded stock and Flight on HashLink and hxcpp agree on 54-by-18 px for the initial autosize modes, center and right x positions of 63 and 86 px, and a first-character boundary height of 13.96875 px. The formatted line is 190 px with Flash spacing and 192.5 px in the stock native capture. |
| `text/text-field` and `text/text-field-behavior` Chromium | verified | Text widths retain Canvas fractions and programmatic selection retains the requested indices. Stock HTML5 ignores letter spacing in its measurements and draws. Flight follows Flash and adds 25 px between the eleven glyphs in the formatted line, giving a width of 190.267578125 px. |
| `events/advanced` mouse localX and `display/stage-layout` fullscreen crop | verified | Native synthetic windows now supply their intended dimensions and fullscreen state. HashLink and C++ match the captured localX of 5 and crop scale of 6. |
| `ui/game-input` native probe | verified | The scenario uses the shared gamepad signal on HashLink and C++. SDL and Winit device delivery is covered by the desktop smoke probes. |
| `filters/properties` and `geom/transform` desktop probes | verified | Native filter assertions use the descriptors consumed by the desktop renderer. The transform checks draw nested bitmaps and a color-matrix filter into BitmapData and compare the resulting pixels with guarded stock captures. Projection defaults are checked relative to the current Stage midpoint. |

The full pinned desktop rerun at `454ffcd` recorded 107 passed, 12 failed,
and 7 blocked on HashLink and 109 passed, 10 failed, and 7 blocked on hxcpp.
Both runtimes passed 31 display and Stage3D scenarios. That package lacked
the Screen adapter, and the filter and Transform probes were added later.
The Shell-enabled Flight `156f4dca` SDK passes all 126 scenarios, including
Screen and Transform, on HashLink and release hxcpp with SDL GLX, SDL EGL,
and Winit. The legacy interpreter passes all 125 of its scenarios. The
focused `filters/properties` rerun passes on Chromium, HashLink, and hxcpp.
It checks the native convolution and color matrix descriptors, ShaderFilter
invalidation, and Flash's null argument errors. The separate live filter
captures cover SDL GLX, SDL EGL, and Winit with both native runtimes.

Legacy Flight 0.4 HashLink is non-gating. An empty program with `-lib flight`
compiles, as does importing only `flight.types.Vector2Like`. Importing
`flight.Geometry` or `flight._Geometry` reproduces the compiler failure
without running a scenario or loading OpenFL's macros. The facade import
passes typing with `--no-output`, but fails during HashLink code generation
even with full DCE. The equivalent OpenFL point compiles on JavaScript, and
the pinned Flight 0.6 HashLink catalog builds and runs. These observations
localize the issue to legacy Flight geometry code generation without
identifying a specific recursive type.
