# Flight Gaps

Upstream flight-hx capabilities needed for OpenFL parity that are missing,
incomplete, or unclear. Each entry describes what OpenFL needs and what Flight
currently provides (or doesn't). An upstream Flight implementation is not
treated as resolved here until the refreshed generated flight-hx facade exposes
the capability that this adapter can compile against.

Last updated: merged Flight team feedback with ByteArray/Timeline audit (2026-09-02).

## Lime 8.4 zest target (unsupported)

Lime 8.4.0 adds an experimental `zest` target: `lime build zest` (or a desktop
target with `-zest`) compiles the project to a cppia script, packed into a
`.zest` file that a prebuilt Zest host runs. lime-flight carries the tools code
unchanged (`lime/src/lime/tools/ZestHelper.hx`, the platform and command-line
handling), so the CLI, its help text and Lime 8.4.0's tools tests match stock.
Flight has no cppia host, so running the target cannot work: with
`lime_flight_tools`, any command given `zest` or `-zest` stops with an error
naming why (`ZestHelper.refuse`, called once the project is read), never
building a file that cannot start. It first says what stock's tools say
before they build (an `.hxp` project, a missing `zest` or `zest-openfl`
library, no host for this machine, a `<meta package>` that is no application
id), in their order, so Lime 8.4.0's `ZestTargetTest` reads the same messages
(2026-12-29). A Flight cppia host is not planned unless the user asks for it
(review ruling, 2026-12-26).

## Font.fontType of loaded and embedded fonts (Flash, 2026-12-27)

- **Stock:** OpenFL 9.5.3 left `fontType` `null` on fonts from `Font.fromFile`, `fromBytes`, `loadFromFile` and
  `Assets.getFont`. OpenFL 9.6.0 sets `FontType.DEVICE` on them (`Font.__initializeFontStyleAndType`, with Lime
  8.4.0); a `new Font()` still reports `null`, which the 9.6.0 suite's `FontTest.test_fontType` asserts and
  openfl-flight matches.
- **Here:** `FontType.EMBEDDED`, as Flash reports for fonts it embeds or registers ("Indicates that this is an
  embedded font", `flash.text.FontType.EMBEDDED`). Text fields with `embedFonts` pick faces by it. Kept over 9.6.0's
  `DEVICE` (review ruling, 2026-12-31): a font the program loaded is not a device font in Flash.
- Everything else `openfl.text.Font` exposes now matches stock: it extends `lime.text.Font`, and name, ascender,
  descender, height, unitsPerEM and numGlyphs are Lime's (`evidence/sweep/FontProbe.hx`, HashLink and hxcpp).

## BitmapData.image as a synced Lime Image (2026-12-27)

- **Stock:** `BitmapData.image` is the pixel storage: a `lime.graphics.Image`, premultiplied BGRA32 on native targets.
- **Here:** pixels live in a Flight bitmap, and Flight gives no pointer to its pixel memory, only copies in and out
  of a region. So `image` is a getter (`image(get, null)`, one allow-list entry) returning a Lime `Image` kept in
  step with the bitmap:
  - made on first read, in stock's format (premultiplied BGRA32 on native);
  - refreshed on a later read only when the bitmap changed since: its Flight version
    (`Bitmap.getVersion`) or handle moved;
  - written back to the bitmap before the bitmap is next used (every use goes through the `__bitmap` accessor, and
    `Bitmap` checks each frame) when the image's `version` moved: its own edits, or a caller who changed
    `buffer.data` and bumped `version` as stock requires for its texture upload.
  - On native the premultiplied bytes are copied as they are, red and blue swapped, so values round as stock's.
  - `fromImage` converts the given image to premultiplied BGRA32 and adopts it, as stock's `__fromImage` does.
- **Cost:** one copy of the bitmap when the image is read after a change, or written back after an edit; none
  otherwise.
- **Follow-up (C):** zero-copy, with the image buffer viewing the bitmap's memory, through our own native overlay
  in lime's Flight build (not a flight-hx change), if profiles show the copies matter (review ruling, 2026-12-27).
- **Test:** `evidence/sweep/ImageProbe.hx`, compared with stock OpenFL 9.5.3 + Lime 8.4.0 on HashLink and hxcpp.

## Window and Application over Lime on Flash (deferred)

openfl's `Window` and `Application` extend `lime.ui.Window` and
`lime.app.Application` on every target except Flash, as stock OpenFL 9.5.2
does when `lime` is defined. Stock also extends them in a Lime build for
Flash, so on the flash and air API profiles openfl-flight's classes stand
alone and lack the `close` and `createWindow` overrides. lime-flight is
untested on Flash, so this is deferred until a Flash-target acceptance case
exists (review ruling, 2026-12-26). The four entries are in
`test/fixtures/openfl-public-api-allowlist.json`.

## SDL's Linux system headers (2026-12-27)

Flight builds SDL 3 from source with `build-from-source-static`, and SDL's CMake looks on the build machine for the
X11, Wayland, GL/EGL, D-Bus, udev, PulseAudio and ALSA development headers, `pkg-config` and `wayland-scanner`. A
backend whose headers are missing is silently left out, so a machine without the `-dev` packages built an SDL with
no window system. The headers of the 16 projects SDL reads are carried at their release tags in
`lime/native/thirdparty/sdl-headers` (with `../audio-headers`), plus Node stand-ins for `pkg-config` and
`wayland-scanner` (the latter hands out the client code generated by wayland-scanner 1.23.1 from SDL's own
protocol files) and one empty linker script per library in `dlopen/`, named by soname, so SDL's configure checks
that link a program pass without the library and SDL still loads each one at run time by that soname.
`build-flight-desktop.mjs` names the toolchain file in `CMAKE_TOOLCHAIN_FILE` on Linux, and the native package's
cache key covers both header folders. Upstream: SDL or `sdl3-sys` could carry these headers for its dlopen
backends (SDL already carries the Khronos ones in `src/video/khronos`).

## lime-openalsoft without lime-openal (review-4d46396d, 2026-12-28)

Lime 8.4.0's `include.xml` defines `lime-openalsoft` on Windows, Linux, macOS and Android (unless `static_link`,
`lime-mojoal` or `winrt`), and `lime-openal` whenever `lime-openalsoft` is set. lime-flight defines
`lime-openalsoft` under the same conditions (`FlightPlatform` for builds through the tools, `FlightDefines` for any
other build) and leaves `lime-openal` undefined, as the 12-19 and 12-22 rulings keep playback on Flight's mixer.
- Differs from stock: user code under `lime_openal`, and stock OpenFL's `Sound` path through Lime's AL, stay off
  natively. Turning `lime-openal` on belongs to the undecided native story for stock OpenFL over lime-flight.
- With `lime-openalsoft`, Lime's OpenAL presents as OpenAL Soft, as stock's does: `AL.getString` gives
  "OpenAL Community", "OpenAL Soft" and "1.1 ALSOFT 1.25.2" (the OpenAL Soft vendored in
  `lime/native/thirdparty/openal`). `AL.DIRECT_CHANNELS_SOFT`, `DROP_UNMATCHED_SOFT` and `REMIX_UNMATCHED_SOFT` are
  public, as stock declares them under `lime_openalsoft`. `AudioManager` carries stock's `contextAttributes`,
  `getContextAttributes` and `openALSoftConfigSetsHRTF` (ask OpenAL Soft for no HRTF unless its configuration chooses
  it); Flight's playback devices name no `ALC_SOFT_HRTF`, so Lime's context is made with no attributes.
- Code under `lime_openalsoft` that assumes `lime_openal`: none reachable. Stock's `AudioManager` and
  `NativeAudioSource` guards are not in lime-flight's versions, and `NativeVideoSource`'s use AL calls declared
  without `lime_openal`. `test/openalsoft-define` (gate, hl and cpp) builds an application with the define pair and
  checks it.
- Lime's suite: the OpenAL Soft cases (`OpenALSandbox.isOpenALSoft`) now run instead of passing untested, and pass on
  hl and cpp against the stock run with `ALSOFT_DRIVERS=null`.

## Native window creation diagnostics

Lime 8.4 reports the platform error when a first window fails and lets
application code try again in the same process. In Flight 27d25647 the
SDL failure explanation combines the host stage and platform error in
one string, and Winit returns an empty handle on creation failure. The
shared desktop host carries the SDL explanation with its creation error.
Lime extracts the platform message from the known SDL diagnostic format
and retains the full explanation for other formats. See the request for
[structured creation diagnostics](flight-upstream.md#structured-native-window-creation-diagnostics).

## Royale Flash-style asset embedding

The separate Royale browser overlay emits TTF and OTF bytes for Class-valued
embeds and uses the OpenFL FontFace loading path. The Chromium AS3 probe
verifies construction, registration, enumeration, metadata and glyph pixels.
Full font data is currently emitted when the source specifies `unicodeRange`.
Flash-compatible subsetting remains open. Binary/XML/ATF data uses a
ByteArray subclass. The compiler decodes PNG, JPEG and the first GIF frame
into ARGB pixels so dimensions and pixels are available synchronously in the
Bitmap constructor. MP3 constructs a Sound, with decoding handled by the
existing asynchronous browser path. SWF symbol embedding remains open.

The npm runtime reads Royale's prototype class metadata for
`getQualifiedClassName()`, `getDefinitionByName()`, and `describeType()`.
Haxe's type registry covers the OpenFL classes. The reflection document uses
the public traits supplied by the compiler, including constant declarations,
class flags, members, and retained annotations. A class description puts its
static traits at the root and its instance traits under `factory`.
[ActionScript describeType reference](https://airsdk.dev/reference/actionscript/3.0/flash/utils/package.html#describeType())

The npm `openfl.utils.Dictionary` export is a constructor with the published
9.5.2 instance surface. The browser runtime supplies Royale with property
operations that preserve object and function keys before JavaScript coerces
them. Primitive keys use ordinary dynamic properties. Weak dictionaries store
values in a `WeakMap` and use weak references to enumerate live object keys.
[Adobe AVMPlus Dictionary implementation](https://github.com/adobe/avmplus/blob/master/core/DictionaryGlue.cpp)

The Royale compiler overlay rewrites eligible AS3 `Object.hasOwnProperty`
calls when `openfl.as3.ownProperty` is enabled. The npm bridge checks own
properties, public fixed instance traits in Royale reflection metadata, and
OpenFL's native Haxe accessors. It preserves custom `hasOwnProperty` methods.
AVM2 looks up public fixed traits as well as dynamic properties, so declared
methods and inherited accessors count as instance properties. The paired
Chromium check compares the same AS3 probe with the bridge enabled and
disabled. [Adobe AVMPlus Object implementation](https://github.com/adobe/avmplus/blob/master/core/ObjectClass.cpp#L73-L103) · [ActionScript Object reference](https://airsdk.dev/reference/actionscript/3.0/Object.html#hasOwnProperty())

The standalone npm `setTimeout` and `setInterval` functions collect trailing
arguments before forwarding them to the Haxe `Lib` timers. This preserves the
event argument in Starling's deferred `dispatchEvent` call and lets both timer
surfaces use the existing numeric IDs and cancellation logic.

The npm SWC exposes Flash rest signatures for `ExternalInterface.call`,
`MovieClip.addFrameScript`, `Event.formatToString`, and `SharedObject.send`.
The `ExternalInterface.addCallback` signature takes a name and a function.
The Royale probe exercises both external interface methods, native `Array`
and `Function` calls, typed Flash vectors, and the npm OpenFL Vector's
`concat`, `push`, `splice`, and `unshift`. The SWC also accepts the Flash
rest signatures for browser security and media methods. Those calls use the
runtime's existing local behavior. `AVM1Movie` is absent from the npm SWC.
[ActionScript ExternalInterface reference](https://airsdk.dev/reference/actionscript/3.0/flash/external/ExternalInterface.html)

## Flash Player compatibility version

Starling 2.8 checks the major version before requesting Stage3D and requires
Flash Player 19 or later. The Flight implementation of `Capabilities.version`
keeps the existing platform prefixes and reports `32,0,0,0` on Haxe and npm.
The compile-time `openfl` define identifies the OpenFL library version.
[ActionScript Capabilities reference](https://airsdk.dev/reference/actionscript/3.0/flash/system/Capabilities.html#version)

The recorded fixture divergence is `system/capabilities`, at
`fixture.capabilities.version`. The pinned OpenFL 9.5.3 capture records
`OFL 9,5,3,0`; the browser comparison requires `WEB 32,0,0,0`, and HashLink and
hxcpp the build's platform prefix with `32,0,0,0`.
The npm smoke checks `WEB 32,0,0,0`. Starling uses `playerType` in the diagnostic
for an unavailable hardware rendering context and `isDebugger` for additional
validation. The existing values satisfy those paths.

## Flash Error string and stack trace

`Error.toString()` returns the error's name, then `": "` and the message when there is one
(`Error: boom`, `ArgumentError: argument`, `Error` for an empty message), as Flash's avmplus
`Error.prototype.toString` does and OpenFL 9.6.0 does too. OpenFL 9.5.2 returned the message
alone. `getStackTrace()` starts with that line, as in the
[ActionScript Error.getStackTrace reference](https://airsdk.dev/reference/actionscript/3.0/Error.html#getStackTrace())
example (`TypeError: Error #1009: ...` followed by the frames).
Strings built with `Std.string(error)` from a caught OpenFL error carry the prefix too.

No longer a divergence from the stock reference: the fixtures captured from OpenFL 9.6.0 agree, and their records
were retired with that capture. Covered by the 9.6.0 suite's `ErrorTest.test_toString` and
`test_getStackTraceStartsWithError`.

## Flash event dispatch, display list and Graphics bounds (OpenFL 9.6)

Each item follows Flash where OpenFL 9.5.2 differed. OpenFL 9.6.0 behaves the same except where an item says
otherwise, and its suite cases cover them, so with the 9.6.0 capture these are no longer divergences from the stock
reference and their fixture records were retired. The Haxe interpreter fixtures kept from the earlier capture still
record the capture-phase stop (`events/propagation`, `events/dispatcher-capture`).

- **Event propagation.** Stopping propagation ends the dispatch after the current node in any phase,
  including the capturing phase (9.5.2 still dispatched at the target and bubbled), and `dispatchEvent`
  returns false whenever a listener prevented the default of a cancelable event (9.5.2 returned true
  once propagation stopped, and ignored a prevention while bubbling). A broadcast such as
  `removedFromStage` still reaches every object in the subtree: each gets its own dispatch in Flash,
  so the shared event's stop flags are cleared per object.
- **Redispatch.** A listener that redispatches the event it is handling dispatches a clone, as
  [EventDispatcher.dispatchEvent](https://airsdk.dev/reference/actionscript/3.0/flash/events/EventDispatcher.html#dispatchEvent())
  documents, so the remaining listeners see the original unchanged.
  The clone is dispatched even when `clone()` returns another class, so a subclass without `clone()` arrives as a
  plain `Event`; OpenFL 9.6.0 redispatches the original instead. Recorded against the 9.6.0 suite as
  `EventDispatcherTest.test_redispatchEventWithoutClone` (agents/openfl-upstream.md, Redispatching an event without
  clone).
  `Event` also starts its propagation state false on every target (JavaScript and the 9.5.2 HashLink
  capture left an unassigned `Bool` null).
- **`root`.** The main timeline for objects under it, the Stage for the Stage itself and for objects
  added to it directly
  ([DisplayObject.root](https://airsdk.dev/reference/actionscript/3.0/flash/display/DisplayObject.html#root)).
- **Display list methods do not call each other**, so an override of one (for example `addChildAt`)
  does not see calls made through another (`addChild`). `Loader.removeChildren` therefore removes
  the content as `removeChildren` does, as in OpenFL 9.6.
- **Stroke bounds.** `getBounds` pads a stroke by its thickness rounded to a whole pixel, half to even,
  halved, whatever the joints (9.5.2: `ceil(thickness / 2)`, `ceil(thickness)` for miter joints, and
  twice the padding at a line's end on x). A stroke that rounds to 0 bounds by its geometry.
- **Gradients** end at their first record with ratio 255; later records never paint, not even in the
  padded area. `readGraphicsData` keeps every record.
- **readGraphicsData has no implicit origin path.** The HTML5 build records a `moveTo(0, 0)` when Graphics is
  created or cleared, for its cursor and bounds; readGraphicsData leaves it out, as Flash returns
  [fill, path, endFill] for `beginFill; moveTo; lineTo; endFill`
  ([Graphics.readGraphicsData](https://airsdk.dev/reference/actionscript/3.0/flash/display/Graphics.html#readGraphicsData())).
  No 9.5.2 fixture or suite test expected the origin path. Found by the Royale alias probe.
- **Event propagation flags start false in the browser too** (`isDefaultPrevented()` before any call, and after
  `preventDefault()` on a non-cancelable event), where the 9.5.2 HTML5 capture read an unassigned null.
- **Fill and stroke matrices** are copied when a command is recorded, so reusing a matrix does not
  change earlier commands.
- **`ByteArray.length` growth** gives back the bytes an earlier shorter length left out, as the Flash and
  AIR runtimes do and OpenFL 9.6.0 asserts (`test_lengthGrowthGivesBackBytes`); `clear()` drops them, so
  growing after it gives zeros. A negative length is ignored.

## BitmapData.draw in the source's own space (OpenFL 9.6)

`BitmapData.draw` renders a display object in its own space, as Flash does and as OpenFL 9.6 now does:
from an identity, keeping the source's `scrollRect`, instead of through the inverse of its place in the
display list. A source scaled to 0 on either axis (an empty progress bar) still draws, and its position
cannot move anti-aliased edges. The native Cairo draw (`FlightCairoBitmapDraw`) and the browser scene
capture (`BitmapData.__drawDisplayObject`) were changed; the portable draw already worked this way. A
mask elsewhere on the stage keeps its place relative to the source.

The same 9.6 change separates a timeline clipping layer from a mask: `clippingLayer` still masks the
object where it is placed, but `draw` lifts it while drawing the source, because it belongs to the
parent's timeline. A `mask` set on the source is still applied. `TextField` bounds include the SWF text
offset (`__offsetX`, `__offsetY`) where the text is drawn, as in OpenFL, so a filtered text field is
cached around its text. Covered by OpenFL 9.6 `BitmapDataTest.test_drawInOwnSpace` and
`test_drawFilteredTextFieldWithTextOffset`.

## TextField width with paragraph insets

Flight's text layout reports `textWidth` as the right edge of the widest line, so a paragraph's
`leftMargin`, `blockIndent` and first-line `indent` are part of it, and an auto-sized field never
includes `rightMargin`. In Flash, and in OpenFL's TextEngine, `textWidth` is the widest line without
those insets, and an auto-sized field is as wide as its widest line with both insets and the right margin,
plus the 4-pixel gutter. When any format sets an inset, `TextField` measures each line from Flight's
line metrics (the same source as `getLineMetrics`, whose `width` already leaves the inset out) and adds the
line's right margin; other fields keep Flight's single measurement. Upstream candidate: a content width
without insets in Flight's `TextLayoutResult`. Covered by OpenFL 9.6
`TextFieldTest.test_widthAndTextWidth_{leftMargin,rightMargin,indent,blockIndent}`.

## Blur kernels against the Lime 8.4 reference (review-0aa9413c)

**No longer a divergence (2026-12-28).** Since the bitmap filter blurs take Lime 8.4.0's rectangle and
premultiplied input (the section on the 9.5.3/8.4.0 re-capture), FlxSpriteFilters matches stock Lime 8.4.0 with
OpenFL 9.5.3 within the 2% profile bound: 1.26% in the browser, 0.26% on SDL (HashLink and hxcpp) and 0.37% on
Winit. Its known-divergence records are removed; stock OpenFL over lime-flight measures 0.72%. The text below is
kept for history.

The HaxeFlixel check compares openfl-flight with real Lime 8.4.0-rc.1 and OpenFL 9.5.2. Their filters blur with
Lime's StackBlur; openfl-flight blurs with Flight's kernel, and Flash with its own box kernel, which matches
neither. The two kernels give slightly different blurred alpha, and a glow's strength multiplies the difference.
FlxSpriteFilters (a GlowFilter at blur 50 and strength 1.5) is recorded as a known divergence for the
openfl-flight lane in `test/display-smoke/haxeflixel-demos.json`; the reference also has the upstream StackBlur
bug (`agents/lime-upstream.md`). Measured 3.15% against a 2% profile bound, recorded up to 6%. On Linux the row measures 2.26% under SDL and 2.37% under Winit, in both modes and on HashLink and hxcpp, because stock Lime blurs with the same Haxe StackBlur on native; it has its own records.

`BitmapData.applyFilter` with a `GlowFilter` or `DropShadowFilter` ignored `strength` on its CPU path; it now
multiplies the blurred alpha by strength and clamps it, then applies the filter's alpha, as Flash does and as
the display-list shader already did. The `filters/strength` harness scenario pins the rule at the pixel level,
independent of the kernel: at strengths 2 and 0.5, every pixel outside the source follows strength 1's alpha
times strength, clamped, within one step. OpenFL 9.5.2 on eval leaves no partly transparent pixels there, so its
fixture records `blurred: false`; `flash-divergences.json` records `true` for the browser, hl and cpp.


Flash sizes an auto-sized field, and moves it for `RIGHT` and `CENTER`, as soon as `autoSize`, the text,
the format or the size changes, so `x` is current before `width` is read. OpenFL 9.5.2 does it when the
layout is next read, so its fixture shows an empty field keeping `x = 50` after `autoSize` is set, until a
`width` read moves it. `TextField` resolves autoSize where it is invalidated. Flash reference: the
`TextField.autoSize` documentation ("the text field is resized ... the right side remains fixed"), applied at
the assignment. Recorded in `flash-divergences.json` as `text/text-field`
`autoSizeMutations.{center,right}.empty.x` (108 and 166, against 50) and covered in the browser by the
anchor rules in `harness.TextFlashRules`, which read `x` before `width` after each text change. On HashLink and
hxcpp, where fonts measure, `autoSizeMutations.{center,right}.{first,second}.x` are also recorded (95.5, 141, 45
and 40, against 108 and 166). Each text change keeps the centre or right edge fixed as Flash does. The stock native
reference (observations.json) lags one layout behind, reading 108/166 for `first.x` and the first text's
95.5/141 for `second.x`, because OpenFL 9.5.2 moves the field only when `width` is next read.


Flight's canvas replay (`scene2d-canvas` `createLinearGradient`, used by the WebGL raster fallback and
the Canvas renderer) draws a padded linear gradient between the images of (-819.2, 0) and (819.2, 0), so
its bands are always square to that axis. Flash places each point by the first coordinate of the inverse
of the gradient matrix, so a skewed matrix (columns not perpendicular, as SWF exporters write) tilts the
bands. In the browser, `Graphics` hands Flight an equivalent orthogonal matrix for a skewed linear
gradient: the same origin and the same first row of the inverse, which gives every point the same place
in the gradient. `readGraphicsData` keeps the original matrix. Upstream candidate: map points through
the inverse in Flight's canvas gradient. Covered by OpenFL 9.6
`GraphicsTest.test_beginGradientFillSkewedMatrix` (the native Cairo renderer already passed).

## Weak Dictionary keys on C++ (carried from OpenFL 9.6)

`Dictionary(true)` holds its object keys weakly on C++ through `haxe.ds.WeakMap`, as Flash does and as
OpenFL 9.6 does; functions, boxed values and strings stay in the strong map, because each use makes a new
object nothing else holds. The other targets keep strong keys (the Haxe standard library has no weak map
there), as the 9.6 documentation states. The 9.6 code is merged with this repo's JavaScript null-key
handling. Covered by OpenFL 9.6 `DictionaryTest.testWeakKeysAreCollected`.

On the web, a Dictionary with object keys is an `ObjectMap` subclass that also holds a null key
(`NullKeyObjectMap`), so it converts to and from `ObjectMap` sharing one storage, as OpenFL 9.6.0's does
(`DictionaryTest.test_asObjectMap`), and keeps the null key the 9.5.2 fixture records. `ObjectMap`'s `get`,
`exists` and `clear` are inline on JavaScript, so the subclass sets them on its prototype: code holding the map
as an `ObjectMap` reads the storage directly, as with stock, while the Dictionary's calls go through the map's
interface and reach the null-key versions. A Dictionary made from a plain `ObjectMap` is that map, as on stock.

## Character sets in web ByteArray.readMultiByte (carried from OpenFL 9.6.0)

On the web, `readMultiByte` decodes with the browser's `TextDecoder` when the bytes are not UTF-8 in the
named character set, as OpenFL 9.6.0 does; `writeMultiByte` still writes UTF-8, so UTF-8 text reads as such.
Native targets read UTF-8, as stock's do. Covered by OpenFL 9.6.0 `ByteArrayTest.test_readMultiByteOfCharacterSet`
(html5 and Flash only).

## Class names: npm follows Flash, Haxe targets do not yet (review-2fa150e6)

On npm (openfljs), `Lib.getQualifiedClassName` and `getQualifiedSuperclassName` follow Flash:
- AS3 names (`openfl.display::Sprite`);
- "Object" as the superclass of a root class;
- primitives named "int", "Number", "Boolean", "String", and "null" or "void".

`Lib.getDefinitionByName` also resolves classes from every npm ESM runtime, through a registry the runtimes share (`JsClassReflection.registerClasses`). The OpenFL tests that expect the Haxe names are recorded as npm Flash divergences.

**Follow-up, not done:** the Haxe targets (HashLink, hxcpp, HTML5 Haxe) still return 9.5.2's names:
- dotted `openfl.display.Sprite`;
- "Int", "Float", "Bool";
- null for a root class's superclass and for null.

Flash is the behavioral standard, so they differ from Flash there. Changing them was left out of this item by ruling.

## npm Vector and Dictionary (review-baa70f3f)

- **Fixed length:** setting a fixed npm Vector's length from Haxe throws Flash's RangeError #1126 and keeps the length. This holds for the openfljs abstract and the npm extern. A JavaScript caller sets the array's own length, which cannot be intercepted.
- **Element defaults:** as Flash. A Vector<Int>, Vector<UInt>, Vector<Float> or Vector<Bool> made in Haxe fills the elements it grows by with 0 or false. The npm vector is an untyped JavaScript array, so the shipped Haxe extern picks the constructor by element type (`@:multiType`, as OpenFL's Haxe route), which gives the array a non-enumerated default, and its length setter fills with it; copy, concat, filter, slice and splice keep it. A vector made from JavaScript or AS3 (`new Vector(n)`, Royale's `Vector.<int>`) carries no element type and still grows with `undefined`. See [scripts/npm/README.md](../scripts/npm/README.md).
- **Dictionary:** the npm Haxe Dictionary uses the runtime's identity-keyed storage, so distinct object keys no longer collide.

## Centred text lines are not snapped to whole pixels (review-789c7f54)

OpenFL 9.5.2's TextEngine rounds a centred line's offset: `offsetX = Math.round((totalWidth - lineWidth) / 2)`. openfl-flight keeps Flight's text layout, which centres without rounding (`(containerWidth - lineW - 2 * gutter) / 2` in Flight's textlayout), so a centred line can sit on a half pixel and draw with anti-aliased edges.

This follows Flash. Flash documents `GridFitType.PIXEL` as fitting text to the pixel grid only for left-aligned text, so Flash does not snap centred lines. [GridFitType](https://help.adobe.com/en_US/FlashPlatform/reference/actionscript/3/flash/text/GridFitType.html)

Observed: HaxeFlixel FlxPexParser's centred caption, openfl-flight against real Lime, 1.64% on the frame clock, inside the unchanged 2% threshold. No fixture or suite case asserts the rounded offset; record one here if one ever does.

## TextField underline position and thickness (review-f68cb2d8)

Flight's rich text draw (`draw_rich_text_to_canvas` in flight-scene2d-gl, and the canvas path in flight-scene2d-canvas) strokes an underline at the baseline plus the line's descent, `size / 16` thick. OpenFL 9.5.2's native CairoTextField places it from the font's own metrics: `-underlinePosition / unitsPerEM * size` below the baseline, `underlineThickness / unitsPerEM * size` thick, falling back to `floor(ascent * 0.185) + 0.5` and `max(1, 0.05 * size)` when the font has none. With NotoSerif at 12-32 px Flight's line sits 2-5 px lower than stock and is thicker.

The desktop text overlay (`lime/native/flight/desktop-text-canvas`) skips Flight's decoration strokes while Flight draws the text, then draws each underlined run the way CairoTextField does, using the font metrics from Flight's text host.

Covered by `test/display-smoke/src/TextUnderlineCapture.hx`: underline rows for sizes 12, 16, 20 and 32 captured on stock OpenFL 9.5.2 + Lime 8.4.0-rc.1 (hxcpp). Flight's default path draws the same low line (evidence/repin-9260/measure-textfield), so this is a Flight feedback item: decorations from the font's underline metrics, as Flash and OpenFL draw them.

## Chromium canvas-upload race (review-e4a82479)

Under CPU or browser load, Chromium can upload a 2D canvas as a WebGL texture without the draws issued to that canvas just before. HaxeFlixel FlxText draws its text twice in one frame, the second time after a later change, so a frame could show the first draw:
- FlxPexParser's caption left-aligned;
- SplitScreen's "Arrow keys" white instead of red;
- FlxInputText with missing glyphs.

Real Lime and lime-flight make the same calls in the same order, and both lose the race. This was reproduced with 14 busy processes on a 16-core host. Real Lime dropped three FlxInputText fields entirely.

Mitigations:
- lime-flight's `WebGLRenderContext.texImage2D`/`texSubImage2D` read one pixel of a canvas source (`getImageData(0, 0, 1, 1)`) before uploading it.
- The HaxeFlixel check injects the same commit into both pages (test/display-smoke/canvas-upload-commit.mjs).
- With both, FlxPexParser, SplitScreen and FlxInputText pass under load at their isolated values (0.00%, 1.16%, 0.13%), twice. The FlxInputText "2 px row offset" under load was the same race and is gone.

Cheaper flushes were tested under the same load, with the check's injection off:

| Flush | Result |
|---|---|
| `getImageData` (1 px) | fixes it |
| `drawImage` of 1 px into a scratch canvas | does not fix it: the candidate stayed stale in FlxPexParser and SplitScreen |
| `willReadFrequently: true` (CPU-backed) Lime canvases, no commit | does not fix it: the candidate stayed stale in most runs |

So only a pixel read commits whatever Chromium is holding back.

Cost, from agents/chromium-canvas-upload-race.html. The table gives median ms per frame with 40 text canvases drawn and uploaded per frame; fresh = new canvases per upload. Each cell is one 240-frame run in headless Chromium under Xvfb (Chrome for Testing 159 class build), no load:

| Flush | Reused canvases | Fresh canvases |
|---|---|---|
| none | 1.7–2.5 | 9.7–17.8 |
| `getImageData` | 11.8–20.6 | 38.4–52.8 |
| `drawImage` | 1.6–2.5 | 7.9–17.2 |
| CPU-backed canvases | 2.0 | 12.5 |

- The `getImageData` commit costs roughly 0.25–0.5 ms per uploaded canvas idle, and more under load (busy, reused canvases: 32.6 against 2.0 ms per frame).
- It applies only when a BitmapData's version changed, so a demo that redraws a few texts per frame pays a fraction of a millisecond.
- Chromium does not report whether it moved a read-back canvas to the CPU. The CPU-backed variant above shows that being moved there would not slow text canvases down.

On openfl-flight's web stage (review-c5cad5f7), measured with test/display-smoke/src/CanvasCommitBench.hx. It was built with and without `-D openfl_flight_no_canvas_commit`. Each run timed 240 frames after 60 warm-up frames, in headless Chromium under Xvfb; busy = 14 busy processes on 16 cores. Median frame interval in ms:

| Workload | Idle, no commit | Idle, commit | Busy, no commit | Busy, commit |
|---|---|---|---|---|
| 10 Shapes cleared and redrawn per frame | 17.0 | 17.2 | 27.5 | 25.7 |
| 100 Shapes | 23.8 | 31.8 | 30.5 | 28.4 |
| 500 Shapes | 33.9 | 35.6 | 74.4 | 71.7 |
| 100 TextFields changing text per frame | 30.9 | 27.3 | 77.6 | 46.2 |

- **Shapes:** the redraw makes no canvas uploads at all, because Flight draws Graphics as GL geometry. So the commit never runs, and the differences in the shape rows are run-to-run noise.
- **Text:** about 100 canvas uploads per frame, each committed. The reads totalled 841 ms over about 300 frames idle (about 2.8 ms per frame, 0.03 ms per read) and 2,018 ms busy (about 6.7 ms per frame). Frame time did not get worse.
- The commit was kept as it is. Narrowing it, for example to canvases drawn more than once since their last upload, would mean wrapping every 2D context's drawing calls to track draws, for a saving that shows only when every text changes every frame.

The standalone page has not reproduced the race: 0 stale uploads in 9,600 checks per run, idle and busy, with reused or fresh canvases and the intermediate copy FlxText makes. So the trigger needs more of the demo's environment. See agents/chromium-canvas-upload-race.md.

## Flash ByteArray defaults and packed zlib

The npm package initializes `ByteArray` in big-endian order on CJS, ESM and
UMD for Flash compatibility. The standard Haxe library retains OpenFL 9.5.2's
platform byte order unless built with `openfl_big_endian`. On the little-endian
reference machine, the extracted npm package writes `02 01 DA 78` for
`writeUnsignedInt(0x78DA0102)`. Flight's npm builds write `78 DA 01 02`. Starling's built-in
Mini bitmap font relies on big-endian ordering when it writes compressed data
as uint words. The Flight decoder reads the Adler-32 trailer immediately
after the final DEFLATE block, checks it, and ignores any later bytes. This
allows the packed font XML to be decoded and preserves rejection of malformed
or missing checksums.

Flight `156f4dca` computes the trailer offset after the last DEFLATE block
and requires the input to end there. The native and web zlib overlays use
that offset and require the full trailer, allowing the trailing padding that
OpenFL's ByteArray accepts.

The packaged Linux64 HashLink probe accepts a valid zlib stream with trailing
bytes and rejects a corrupt checksum even when the suffix contains the correct
one. The same SDK decodes the pinned Starling Mini bitmap and XML streams to
32,768 and 16,943 bytes, respectively, matching Node zlib.

[ActionScript ByteArray reference](https://airsdk.dev/reference/actionscript/3.0/flash/utils/ByteArray.html#endian)

Flash restores the original bytes, length, and position when decompression
fails, then throws `IOError` #2058 with the message “There was an error
decompressing the data.” An empty input returns immediately. The OpenFL
adapter follows that behavior. [Adobe AVMPlus ByteArray implementation](https://github.com/adobe-flash/avmplus/blob/master/core/ByteArrayGlue.cpp#L1342-L1454)
[AIR runtime error 2058](https://airsdk.dev/reference/actionscript/3.0/runtimeErrors.html).

The [guarded observations](../test/fixtures/target-differences/zlib-failure-observations.json)
record OpenFL 9.5.2 and Lime 8.3.2 on Chromium and Linux64 HashLink and
hxcpp. Each nonempty ByteArray starts at position 2.

| Input | OpenFL 9.5.2 Chromium | OpenFL 9.5.2 HashLink | OpenFL 9.5.2 hxcpp |
| --- | --- | --- | --- |
| Bad Adler-32, 11 bytes | String `incorrect data check`, 11 bytes at position 2 | Empty, position 0 | Original 11 bytes, position 0 |
| Truncated Adler-32, 9 bytes | `foo`, 3 bytes at position 0 | `foo`, 3 bytes at position 0 | `foo`, 3 bytes at position 0 |
| Garbage, 4 bytes | String `incorrect header check`, 4 bytes at position 2 | Empty, position 0 | Original 4 bytes, position 0 |

Lime follows the guarded result for each target. Chromium throws the original
strings on bad Adler-32 and garbage. HashLink returns zero-length bytes and
hxcpp returns null. All three return `foo` on the truncated trailer. Flight
supplies a bounded decoded prefix and validation status for that adapter.

## Flash BitmapData filter arguments

`BitmapData.applyFilter` throws `TypeError` #2007 for a null source bitmap,
source rectangle, destination point, or filter. Guarded OpenFL 9.5.2 in
Chromium returns on a null source bitmap and raises JavaScript errors while
dereferencing the other null arguments. The `filters/properties` fixture
checks each argument and its exact error on Flight. [AIR BitmapData.applyFilter](https://airsdk.dev/reference/actionscript/3.0/flash/display/BitmapData.html#applyFilter())
[AIR runtime error 2007](https://airsdk.dev/reference/actionscript/3.0/runtimeErrors.html).

## Flash BitmapData filter sampling and modes

Flash filters `sourceBitmapData` into the receiver. Guarded native OpenFL 9.5.2 filters the receiver's own pixels and ignores the source: a blur into a fresh transparent bitmap stays transparent. Its CPU path also collapses the filter modes:
- `BevelFilter` gives identical pixels for `inner`, `outer` and `full`.
- `GlowFilter` gives identical pixels for inner, outer and knockout.
- `DropShadowFilter` gives the plain shadow for inner, knockout and `hideObject`.
- `ConvolutionFilter` leaves the pixels unchanged.

openfl-flight follows Flash on every Flight target (HashLink, hxcpp, browser and npm ESM):
- `applyFilter` reads the source.
- Blur, plain outer glow and shadow, color matrix and displacement keep their existing kernels.
- Bevels, convolution and the inner, knockout and hidden-object glow and shadow modes run through the CPU passes the native display list already uses (`FlightCairoBevel`, `FlightCairoConvolution`, `FlightCairoGlowShadow`). They run on a copy of the source region at `destPoint`, so `applyFilter` and the display list share one definition. Those passes now compile for every Flight target, with straight browser storage premultiplied around them.

Without Flash pixel references, `CpuFilterEdgeProbe` checks what the documented composition implies:
- An inner effect leaves the transparent field untouched.
- An outer effect keeps the opaque interior.
- Knockout clears the opaque source.
- `hideObject` draws no object pixels.
- A fresh target receives the blurred source.
- Mode variants differ.

Guarded stock hashes stay in the probe. The six seeded cases that change are marked as Flash cases.

**Displacement regions (review-e5cc2593).** Flash writes only the `sourceRect`-sized region of the source at `destPoint`. 9.5.2's displacement ignored both and wrote the whole receiver. Once `applyFilter` read the source, that painted the full source over the receiver, and `FilterPixelCapture` aborted at startup from 2026-12-14 (d3588a19).
- The CPU kernel is unchanged: Lime's normalized offsets and the receiver-stride smooth taps, mode-independent, with bounded reads returning transparent black. It now runs over the clipped source region and writes the matching receiver region; every other pixel keeps its value.
- A full-bitmap rectangle at the origin is the guarded 9.5.2 case, and its pixels are unchanged.
- `FilterPixelCapture` keeps its four guarded 9.5.2 colors as the stock record and asserts the Flash region rule over every pixel in all four modes.
- `filters/properties` now diverges from 9.5.2 only at `displacementIgnoresArguments[18]`, the destination pixel. It is recorded for HashLink, hxcpp and Chromium.
- Flash's edge modes now apply on this path too (see "Flash displacement edge modes"). The `filters/properties` paths that change on HashLink, hxcpp and Chromium are recorded in `test/fixtures/target-differences/flash-divergences.json`.

[AIR BitmapData.applyFilter](https://airsdk.dev/reference/actionscript/3.0/flash/display/BitmapData.html#applyFilter()) · [BevelFilter](https://airsdk.dev/reference/actionscript/3.0/flash/filters/BevelFilter.html) · [GlowFilter](https://airsdk.dev/reference/actionscript/3.0/flash/filters/GlowFilter.html) · [DropShadowFilter](https://airsdk.dev/reference/actionscript/3.0/flash/filters/DropShadowFilter.html) · [ConvolutionFilter](https://airsdk.dev/reference/actionscript/3.0/flash/filters/ConvolutionFilter.html)

## Flash convolution kernel and bias

Flash applies a `matrixX` by `matrixY` kernel (up to 15x15), row-major from the top-left. It divides by `divisor` (0 acts as 1), adds `bias` in channel units, and samples outside the image from the nearest edge or as `color` and `alpha`. With `preserveAlpha`, alpha stays out of the convolution. OpenFL 9.5.2 instead:
- uses a fixed 3x3 kernel and rejects any other matrix length;
- reads `bias` as a normalized channel offset (0.125 is +32);
- maps negative divisors to 1;
- leaves the CPU `applyFilter` pixels unchanged.

openfl-flight follows Flash on every path:
- `FlightCairoConvolution` (native display-list caches and `applyFilter` on every Flight target) implements the definition above. It keeps premultiplied color under the source alpha for `preserveAlpha`, as Flight's GL pass does; Flash leaves translucent arithmetic undocumented.
- `ConvolutionFilter` accepts any kernel length.
- The Flight effect receives the real size, Flash bias, clamp and edge color. Rows are reversed, because Flight's effect rows start at the bottom of the render target.
- `ConvolutionFlashProbe` checks exact bytes from the definition: an asymmetric 5x5, an edge detect with bias 128, an outside color, a zero divisor and convolved alpha. It covers `applyFilter` and the display list on HashLink, hxcpp and Chromium.
- The changed `filters/properties` paths are recorded divergences: the descriptor size, the removed 3x3 setter error and the CPU pixels.

- The SDL GL and Winit WGPU desktop display lists both run Flight's convolution effect. Our 3x3 WGPU shader is gone.
- A neutral Flight patch makes WGPU `preserveAlpha` match GL.
- `check-native-convolution.sh` checks the presented pixels exactly.

Kernels up to 15x15 run on the GPU display lists through neutral Flight patches: GL holds the weights as `vec4[57]` (with `highp`), and WGPU reads kernels above 49 weights from a row of an r32float texture. A result of exactly n.5 may round down on the GPU; Flash does not document tie rounding, so the probes accept either neighbor for those channels only.
[AIR ConvolutionFilter](https://airsdk.dev/reference/actionscript/3.0/flash/filters/ConvolutionFilter.html)

## Portable BitmapData.draw

Two targets have no scene renderer for `BitmapData.draw(DisplayObject)`:
- Flight ESM without a document, such as the npm bundle in Node;
- the legacy Flight (before 0.6) branch.

Native capture uses Cairo. OpenFL 9.5.2 has no renderer for these targets either: its HTML5 Canvas renderer needs a document. Flash is therefore the reference.

[PortableBitmapDraw](../src/openfl/display/_internal/PortableBitmapDraw.hx) renders trees of Bitmaps and containers in software. It serves three routes:
- Node;
- native capture when the Cairo path declines a tree;
- the browser, which tries it first and captures with the WebGL scene renderer only what it refuses.

Before the browser used it, the browser capture differed from Flash and Cairo. Small bitmap trees went through the legacy flattener: it ignored a container's group blend and `opaqueBackground`, computed the leaf blend modes differently, and rounded alpha differently. Trees the flattener refused went to the WebGL capture, which clipped a scroll rectangle one pixel too large and used the GPU filter kernels. `check-portable-draw.mjs` with a browser log now requires the browser to match the portable path byte for byte on every bitmap case.
- It follows `FlightCairoBitmapDraw` step by step, including implicit caches for color transforms and filters, `opaqueBackground`, scroll rectangles and masks.
- Premultiplied pixels are composited with pixman's integer arithmetic for OVER, ADD, MULTIPLY, SCREEN, OVERLAY, DARKEN, LIGHTEN, HARDLIGHT and DIFFERENCE.
- Cache filters run through [DisplayFilterChain](../src/openfl/display/_internal/DisplayFilterChain.hx), which the Cairo path now uses too. It keeps the native reference kernel for blur, outer glow and outer drop shadow, so Node caches match native ones. `BitmapData.applyFilter` keeps its per-target OpenFL reference behavior.
- [PortableDrawProbe](../test/display-smoke/src/PortableDrawProbe.hx) and `check-portable-draw.mjs` require Node and a forced portable HashLink build to match native Cairo byte for byte on 15 cases, including:
  - nesting, scroll rectangles, color transforms, `opaqueBackground` and bounds masks;
  - blur, glow, drop shadow and color matrix filters;
  - a parent color transform over a filtered child;
  - every supported leaf blend mode.

`BitmapData.draw` follows Flash where OpenFL 9.5.2 does not, on the portable path, in the browser and in the native Cairo capture alike. The probe checks these values on every path, and `check-portable-draw.mjs` requires the native Cairo capture to match the portable path byte for byte on them:
- **Group blends:** a container with a blend mode composites as one group over the backdrop ([Display blend groups](#display-blend-groups)). OpenFL 9.5.2's Cairo renderer applies the mode to each leaf. Cairo now draws the container into a Cairo group and composites the group with the mode, inside the container's clips.
- **Alpha masks:** a mask and a maskee that both cache as bitmaps mask by alpha ([DisplayObject.mask](https://airsdk.dev/reference/actionscript/3.0/flash/display/DisplayObject.html#mask)). OpenFL 9.5.2 clips to the mask's shape. Cairo renders the mask at its placement into a target-sized surface and composites the maskee's cache through it.
- **Mask placement:** each part of a mask is placed by its own transform, and a Bitmap contributes its bitmap's rectangle (`placed mask` case). OpenFL 9.5.2 uses the mask's outer width and height and ignores child transforms.

The native Cairo Stage keeps OpenFL 9.5.2 rendering for these three, because its pixel checks compare with guarded OpenFL 9.5.2 captures. `BitmapData.draw(stage)` and the presented Cairo frame therefore differ for blended containers and these masks.

The portable path refuses some content explicitly: `draw` leaves the bitmap unchanged instead of drawing part of the tree. Refused content:
- vector Graphics, text, video, tilemaps and SimpleButtons;
- shader filters, `cacheAsBitmapMatrix` and render-event listeners;
- the ALPHA, ERASE, INVERT, SUBTRACT and SHADER blend modes;
- clips or masks that are rotated or fall between pixels.

Vector content and shaders are migration candidates for a portable Flight rasterizer ([upstream ask](flight-upstream.md#portable-cpu-vector-rasterization)).

A Bitmap drawn with scale, rotation or a fractional offset is resampled through Flight's bitmap transform, which can differ from Cairo's filter by a level. Flight's transform maps a destination pixel's index, not its center, and rounds for nearest sampling, so unsmoothed scaling moved every source column boundary one pixel early. The portable path now offsets the inverse matrix so both nearest and bilinear sample at destination pixel centers, as Flash and Cairo do ([upstream note](flight-upstream.md#bitmap-transform-pixel-centers)). The `scaled nearest` case checks it.

`test/flight-app/gate.sh` runs PortableDrawProbe on Node, HashLink, hxcpp and Chromium through `check-portable-draw.mjs`, and BitmapMaskCaptureProbe on HashLink, hxcpp and Chromium.

The legacy flattener now refuses the same features instead of ignoring them. These are masks, scroll rectangles, color transforms, filters, opaque backgrounds, caches and blended containers. It is not compiled in this workspace's Flight 0.8 builds, and the browser route on Flight 0.6 and later no longer uses it.

### Browser Stage rendering of the same trees

[PortableDrawStageProbe](../test/display-smoke/src/PortableDrawStageProbe.hx) renders the PortableDrawProbe trees on a browser WebGL Stage and prints the presented pixels. Compared with the portable path (Flash and Cairo where they agree), the on-screen Stage matches on:
- nesting, scroll rectangles and bounds masks;
- container group blends;
- every leaf blend mode;
- `opaqueBackground` on an uncached container or Bitmap ([Flash](https://airsdk.dev/reference/actionscript/3.0/flash/display/DisplayObject.html#opaqueBackground)), including under the object's alpha.

The uncached background is drawn through the group raster in `FlightWebBitmapCaches`. The object renders each frame into a raster at its full transform. An opaque rectangle comes first, then the content at the object's alpha, and the raster is composited with the object's blend mode. The rectangle follows OpenFL 9.5.2's uncached rule, which Flash's documentation does not contradict: it starts at the local origin with the object's public `width` and `height`. It ignores the object's alpha and color transform. The group composite applies the object's clip, so its scroll rectangle and mask clip the background; the `clipped background` case checks both against the portable path.

A Bitmap or container with a non-default color transform still differs (`translucent background` case). OpenFL 9.5.2's software renderers draw such an object through an implicit cache, so its background is tinted and padded by one pixel; the Cairo and portable draws do the same. 9.5.2's GL renderer applies the color transform in a shader and leaves the background untinted, as the WebGL Stage does now. Flash's documentation does not say which is right; it waits on a Flash capture ([list](#waiting-on-a-flash-capture)).

**Alpha masks** now match too: when a maskee and its mask both cache as bitmaps, Flash masks by alpha ([DisplayObject.mask](https://airsdk.dev/reference/actionscript/3.0/flash/display/DisplayObject.html#mask)). OpenFL 9.5.2's Context3D renderer clips the cached maskee to the mask's rectangle instead; this is a recorded divergence. The mask is left out of the maskee's clip, which keeps only its scroll rectangle. When `FlightWebBitmapCaches` composites the cache, it rasterizes the cache and the mask at their transforms into matching targets and keeps the content where the mask has alpha. The mask's own alpha and color transform are not applied, as on the portable path. The browser capture of refused trees uses the same composite. `PublicStageAppearanceWebSmoke` asserts the Flash values on its cached row. The native SDL and Winit Stage follow the same rule (see the Bitmap mask entry under native rendering).

**Blur, glow and drop shadow** match too. [FlightWebReferenceFilter](../src/openfl/display/_internal/FlightWebReferenceFilter.hx) runs the native reference cache kernel of `DisplayFilterChain` as WebGL2 integer passes for blurs and for outer glows and drop shadows that are neither knockout nor hidden-source. The kernel reproduces Lime 8.3.2's StackBlur: the ring buffer's initial slots, the packed prefix an offset shadow blurs, Lime's premultiply, and the preserved-object composite. Two steps whose reference result depends on double-precision rounding read lookup tables computed on the CPU: the final unpremultiply and the glow alpha. The `blur quality 3`, `wide glow` and `negative shadow` cases cover more radii, qualities and offsets. Inner, knockout and hidden-source variants still use Flight's GPU effects. The kernel is carried code: it reproduces OpenFL's software reference rather than a general blur, so it is not proposed as a Flight patch.

**Color transforms under filters** match too. A filtered WebGL cache bakes its artwork without color, runs the filters, then applies the object's effective color transform to the result with Lime's tables ([FlightWebReferenceFilter](../src/openfl/display/_internal/FlightWebReferenceFilter.hx) `applyColor`), as the native and portable caches do. Before this, a parent's color transform was lost for a filtered child (`nested color filter` case).

Remaining color differences:
- **`alphaOffset` order:** Flash multiplies alpha by `alphaMultiplier` and then adds `alphaOffset` ([ColorTransform](https://airsdk.dev/reference/actionscript/3.0/flash/geom/ColorTransform.html)). The WebGL Stage, the Cairo `BitmapData.draw` and the portable draw all do that now: when a cache's color transform has an alpha offset, the draw bakes alpha into the cache before the offset and composites at full opacity. PortableDrawProbe asserts 173 for an opaque pixel under `alphaMultiplier` 0.6 and `alphaOffset` 20 on every path. OpenFL 9.5.2's software cache adds the offset with the multiplier at 1 and multiplies at composite, giving 153. The native Cairo Stage keeps that 9.5.2 order, because its pixel checks compare guarded 9.5.2 captures, so `BitmapData.draw(stage)` and the presented Cairo frame differ for such objects. The `color transform` case now differs from the Stage only by one-level rounding.
- **One-level rounding:** the color matrix filter (21 pixels), nested color transforms (`color transform`, 21 pixels) and a filtered child under a translucent parent (`nested color filter`, 24 pixels) differ by one level on translucent pixels. The draw paths keep Lime's truncating premultiply; the WebGL Stage rounds. Flash's rounding is not documented.

It differs on these, which are on-screen renderer gaps:

### Browser capture gaps

Trees the portable path refuses (vector Graphics, text and the other refused content) are still captured with the WebGL scene renderer.
- **Scroll rectangles:** in that capture, a scroll rectangle's clip reaches half a pixel further on its left and bottom edges, and those edge pixels are half covered. PortableDrawProbe's `vector scroll rect` case shows 18 differing pixels against Cairo and the on-screen Stage. `check-portable-draw.mjs` reports it as known.
- **Cause, as far as measured:** the clip is a whole-pixel scissor, but the defect appears only with multisampling on the capture context. A capture context with `antialias: false` matches Cairo exactly; one without `preserveDrawingBuffer` still shows it. The on-screen Stage, which also multisamples but has no alpha channel, is correct.
- **Not changed:** turning off multisampling for captures would also remove antialiasing from GL-drawn edges in those trees, such as rotated bitmaps, tiles and vector mask clips. That is left as a decision.

### Waiting on a Flash capture

These are undecided until a Flash Player capture exists; whether to make one is an open user decision. No rule is chosen in the meantime, and each stays recorded where it is described:
- **Tinted `opaqueBackground`:** whether a color transform tints an uncached object's background, and whether that background is padded by a pixel (`translucent background` case, [Browser Stage rendering](#browser-stage-rendering-of-the-same-trees)).
- **Partial ALPHA blend:** half-opacity ALPHA inside a LAYER parent, where Ruffle and Flight disagree ([Flash appearance reference](#flash-appearance-reference)).
- **Blur box for even sizes, and blur rounding:** Flash documents `BlurFilter` as `quality` passes of a box `blurX` pixels wide ([BlurFilter](https://airsdk.dev/reference/actionscript/3.0/flash/filters/BlurFilter.html)). The shared kernel (Lime 8.3.2's StackBlur, used by Cairo, the portable path and the WebGL reference filter) has that box's extent and shape for odd sizes, but truncates (a single pixel keeps 251 or 250 of 255 at quality 2 or 3). For even sizes it uses a box one pixel wider: 3 for `blurX` 2 and 5 for 4. Flash's documentation allows fractional sizes but does not say how an even box is centered or weighted, so the kernel is kept. [BlurKernelFlashProbe](../test/display-smoke/src/BlurKernelFlashProbe.hx) asserts the odd-size match and reports the rest as known.
- **Premultiplied rounding of color filters and translucent composites:** one level on translucent pixels between the WebGL Stage and the Cairo and portable draws ([Browser Stage rendering](#browser-stage-rendering-of-the-same-trees)).
- **SimpleButton hit-state edge cases:** a button used as a mask with an explicit Sprite hit state, and a null hit state over Shape artwork. Guarded OpenFL 9.5.2 and the adapter differ on both ([display checklist](checklist-display.md), the open "Owner builder" SimpleButton item).

[AIR BitmapData.draw](https://airsdk.dev/reference/actionscript/3.0/flash/display/BitmapData.html#draw()) · [DisplayObject.mask](https://airsdk.dev/reference/actionscript/3.0/flash/display/DisplayObject.html#mask)

## Listener removal and native lifecycle errors

`events/public-surface` expects `uncaughtErrorEvents.lastRemoveThrows` to
be false. AIR lists `UncaughtErrorEvents.removeEventListener` as inherited
from `EventDispatcher`. That method removes a registered listener and
does nothing when no matching registration exists. The harness checks
that the last listener is gone and an absent listener can be removed.
Guarded OpenFL 9.5.2 throws while checking the discarded listener map.
OpenFL 9.6.0 turns the private dispatch flag off once the last uncaught
error listener goes, and openfl-flight does the same. Removing a listener
from a dispatcher that never had one keeps the flag, where 9.6.0 throws.
[AIR UncaughtErrorEvents](https://airsdk.dev/reference/actionscript/3.0/flash/events/UncaughtErrorEvents.html)
[AIR EventDispatcher.removeEventListener](https://airsdk.dev/reference/actionscript/3.0/flash/events/EventDispatcher.html#removeEventListener())

`text/stage-text` expects `boundaries.focusesWhenNotEditable` to be false.
AIR documents `assignFocus()` as a no-op when the field is non-editable.
The guarded 9.5.2 fallback assigns focus in that case. The harness also
checks that an attached, editable field can still take focus.
[AIR StageText.assignFocus](https://airsdk.dev/reference/actionscript/3.0/flash/text/StageText.html#assignFocus())

The desktop StageText fallback explicitly throws `Error` on access to the
field and format it releases in `dispose()`. Guarded OpenFL 9.5.2 eval throws
on the same text and format reads. `NativeWindow` checks null options before
creating or registering a host window. The desktop catalog exercises both
operations in release builds where hxcpp does not supply null pointer checks.
[AIR StageText.dispose](https://airsdk.dev/reference/actionscript/3.0/flash/text/StageText.html#dispose())
[AIR NativeWindow constructor](https://airsdk.dev/reference/actionscript/3.0/flash/display/NativeWindow.html#NativeWindow())

## Flash remoting and streaming transports

Flight's pinned IPC contracts have no desktop provider and the web host's
IPC group is empty. `LocalConnection` and `StatusEvent` are Flash compatibility
shims for local method dispatch. Linux uses per-user Unix sockets with an
exclusive name lock. Browser peers use BroadcastChannel within one origin
and Web Locks for cross-context name ownership. A duplicate name throws
synchronously in the same context and reports `AsyncErrorEvent` between
browser contexts when the asynchronous lock request is denied. The transport
acknowledges method delivery and reports failures through the sender's
`StatusEvent`. Chromium verifies ordered iframe calls and failure after the
receiver closes. Mac and Windows providers and AIR's cross-domain rules are
open. [Flash LocalConnection](https://airsdk.dev/reference/actionscript/3.0/flash/net/LocalConnection.html)

OpenFL 9.5.2 implements `NetConnection.connect(null)` for local HTTP media
playback and reports success through `NetStatusEvent`. Its non-Flash source
contains no working `NetConnection.call` or `NetStream.send`. The HTML5
`NetStream.play` sets the attached video element's media source and starts
playback. `SharedObject.send` is a no-op and `getRemote` returns null.
The Flight port sends `NetConnection.call` as an AMF0 or AMF3 HTTP POST
and dispatches the corresponding result or fault to `Responder`. The
loopback checks the encoding and callbacks on HashLink, hxcpp and Chromium.
Ordinary browser pages have no raw TCP or TLS socket. `NetConnection.connect`
reports `NetConnection.Connect.Failed` for a valid RTMPS endpoint on those
targets. A browser gateway would need to supply HTTP media or
WebSocket to the page and speak RTMP to the media server. An RTMPT provider
would need to implement the HTTP tunnel and observe the server's origin policy.
[ActionScript NetConnection reference](https://airsdk.dev/reference/actionscript/3.0/flash/net/NetConnection.html) · [ActionScript NetStream reference](https://airsdk.dev/reference/actionscript/3.0/flash/net/NetStream.html)

Native Flight uses the existing OpenFL Socket and AMF codecs for the
version 3 RTMP handshake, named streams, status, and publisher data.
`NetStream.send` sends AMF values on the published stream, and subscribers
receive them through `client`. Native playback uses Flight bitmaps for
ScreenVideo and the shared audio sample mixer for linear PCM. The Linux
loopback verifies both runtimes and hosts, including aggregate media tags,
rendered keyframe and delta pixels, and contiguous stereo samples.

On HashLink and hxcpp, RTMPS shares the RTMP handshake, AMF commands, and
stream lifecycle over the existing `SecureSocket` event loop. The socket
verifies the certificate chain and endpoint hostname. Flight's pinned C TLS
surface requires a native callback and serializes blocking connection I/O.
The existing socket path supplies the asynchronous Haxe read and write loop.
The TLS default port is 443. A connected stream reports `protocol=rtmps`
and `usingTLS=true`. Both `proxyType=best` and the default `none` use the
direct route in this adapter. HTTP CONNECT, HTTPS fallback, and RTMPT need
a tunnel provider. Certificate rejection goes through the documented
`NetConnection.Connect.Failed` status with `level=error` and TLS details in
`description`. AIR separately documents runtime error 2128 for a certificate
error. The native loopback records the actual runtime message for each
certificate failure.
[AIR NetConnection proxyType](https://airsdk.dev/reference/actionscript/3.0/flash/net/NetConnection.html#proxyType)
[AIR NetStatusEvent](https://airsdk.dev/reference/actionscript/3.0/flash/events/NetStatusEvent.html#info)
[AIR runtime errors](https://airsdk.dev/reference/actionscript/3.0/runtimeErrors.html)

## Winit lanes that built SDL (2026-12-25)

lime-flight picks SDL or Winit at compile time (`-Dopenfl_flight_winit`, read in `lime/src/lime/_internal/flight/DesktopWindow.hx`)
and never reads `OPENFL_FLIGHT_TEST_BACKEND`. Several of my Lime 8.4 unit runs labelled Winit set only that variable,
so they built and ran SDL twice: `ui.Window*Test` (2026-12-21 and 12-24), `ui.InputEventTest` (12-21),
`graphics.OpenGLTest` (12-24) and two `app.FrameLoopTest` reruns (12-24). The FrameLoop runs of 12-23 and the X11
notification probe's Winit lane did build Winit. Rerun with the define:

- `ui.InputEventTest`: 69/69, as on SDL.
- `graphics.OpenGLTest`: passes, but tests nothing: a Winit window has no OpenGL context (it renders through WGPU),
  so every case reports that and returns. SDL runs 110 assertions.
- `ui.Window*Test` (8 classes): `testFlashing` aborted the process, so the classes after it never ran. Fixed:
  - **Flash:** Flight's Winit host has no frame flash and throws when asked (see `agents/flight-upstream.md`).
    `FlightDesktopWindowGeometry.flash` flashes briefly on Winit as SDL 3 does on X11.
  - **Position:** a coordinate not given was left where the window opened, which Winit leaves to the window manager
    (0,0 under Xvfb). `LimeDesktopWindow` now centers each coordinate not given on the display, as SDL 3 does for
    Lime 8.4's undefined position, on both backends.
  - **Keyboard grab:** asked on an unfocused window, Flight's Winit host refuses it. `Window.keyboardGrab` keeps the
    request, as SDL 3 does, and asks again when the window gains the focus.
  - **Compositor bypass (2026-12-25):** `WindowCompositorTest`'s three cases read the window's
    `_NET_WM_BYPASS_COMPOSITOR` property, which stock Lime's SDL sets to 1 on each opaque window unless the
    application defines `lime_keep_compositor`. That is observable behaviour, not an SDL detail, so it is a gap:
    SDL 3 set it on its own (hence SDL passed), Winit never did, and neither backend honoured
    `lime_keep_compositor`. `LimeDesktopWindow` now sets it on every new window through
    `openfl_desktop_window_set_bypass_compositor` (Xlib, in the overlay): 1 on an opaque window, removed on a
    transparent one or with `lime_keep_compositor`.
  - **Exclusive fullscreen (2026-12-25):** `WindowDisplayTest.testAWindowCreatedFullscreenAtADisplayModeUsesIt`
    reads Lime's window flags through `lime_application_test_window_flags`. A Winit window created fullscreen at a
    display mode did enter exclusive fullscreen (Flight's `set_exclusive_fullscreen`), but the query asked only SDL,
    so it reported desktop fullscreen. The overlay now records whether a Winit window entered exclusive fullscreen,
    in both places it asks for it, and the query reports it.

## Lime Application and Window startup

The application observes SDL display orientation through the native display
bridge. It converts SDL3 display IDs to the indices Lime 8.3.2 delivers.
One observer serves the application across multiple windows and is released
with the final window. Flight's Winit host supplies no orientation notification,
and mobile device orientation producers are outside the desktop host.

The native display bridge implements `System.allowScreenTimeout` through SDL's
screen saver API. It retains the SDL video subsystem through the Flight host
so the screen saver setting survives window creation and closure while the
application is active. The retained video reference starts on first use and
is released during application exit.

The Lime system directory adapter caches the first lookup using the shared
desktop path provider. On Linux HashLink, the application base path resolves
the running HashLink executable to match the SDL result. Browser directory
getters retain the pinned null results.

The shared window binding exposes the existing Flight host to the Lime
application and window facades. Both facades share the render context,
dimensions, focus, resize, close and frame updates. The CLI binds the Lime
application after creating the OpenFL window and before calling the user entry.

The Lime-flight profile uses Flight display and resource paths on OpenFL.
Lime 8.3.2's typed events and byte views supply callback priority,
cancellation, and buffer conventions independently of the host.

Lime's `Rectangle` and its `Vector2` dependency retain the 8.3.2
arithmetic. The two classes keep reference behavior for mutable coordinates,
optional result objects, and empty rectangle bounds.

Lime's five window mouse signals subscribe to the same Flight input as the
OpenFL Stage. Browser callbacks receive logical canvas coordinates and retain
the reported wheel units. Cancellation reaches the browser event after the
same ingress makes its payload available to each facade. The desktop wheel
signal reports `UNKNOWN` units as Lime 8.3.2 does. Browser dragging outside
the canvas still needs parity verification.

Stock OpenFL's browser bitmap filters use Lime 8.3.2's stack blur on CPU
image data. Lime Flight carries the pinned Haxe implementation so the
filters can use that path through the browser frontend.

The Lime scheduler carries the 8.3.2 `ThreadPool` and `WorkOutput` code.
Its update listener uses the shared application's frame signal. `Log` and
`LogLevel` retain the pinned logging behavior. The HTML5 thread adapter
uses the current module URL and module workers for Flight ESM builds. The
CLI starts the application on the page and leaves the worker entry to the
thread adapter. The guarded Lime 8.3.2 reference and Flight both hit a null
work-output error when threaded jobs run on Haxe eval. The normal eval build
uses the single-threaded scheduler.

## Stock OpenFL 9.5.2 over lime-flight in the browser (HaxeFlixel parity)

Found by the HaxeFlixel 43-demo Chromium gate in stock-OpenFL mode (B-12). Each item matches real Lime 8.3.2.

- **`ImageDataUtil.displaceMap`** is carried from Lime 8.4.0 (with its bilinear helpers). Stock OpenFL's
  `DisplacementMapFilter` calls it on every target; without it the FlxSpriteFilters demo did not compile. Its
  displacement is Lime's, but its reads stay inside the map and the source, as Flash's `DisplacementMapFilter`
  (review-ad669cce, 2027-01-02): a target pixel whose map sample is outside the map is not displaced (0x80 in both
  components), and a displaced read outside the source follows `mode`, which the function takes as optional
  arguments (`mode`, `color`, `alpha`; "wrap", Flash's default, when stock OpenFL's call passes none). Lime 8.4.0
  reads past both buffers, which libhxcpp 6.2.2 throws on (`agents/lime-upstream.md`, displaceMap reads outside the
  map and the source). Covered by lime-flight's own `graphics.DisplaceMapFlightTest` (seven cases, HashLink and C++
  with libhxcpp 6.2.2) and by FlxSpriteFilters on C++ in the HaxeFlixel check's stock-OpenFL mode.
- **`Window.__backend`.** Frameworks reach Lime's private platform backend with `@:privateAccess`: flixel-ui 2.6.3
  `FlxInputText` calls `window.__backend.setTextInputEnabled` in the browser. lime-flight has no platform
  backend object, so `__backend` is a small `LimeWindowBackend` holding only the measured calls, each going through
  the window's public behaviour. Nine demos that pull flixel-ui did not compile without it.
- **Embedded web fonts.** Lime's HTML5 tools declare each embedded font with `@font-face` under the font's full
  name and load it by that name. lime-flight's web manifest lists the font file, so `Font.loadFromName` given a
  font file path (with Lime's cache-break query) fetches it and registers a `FontFace` under the full name from
  its name table, the name Lime's tools would have declared, as lime-flight's native fonts are named. A failed
  load completes, as in Lime. Without it stock OpenFL drew Flixel's text in the browser's serif font.
- **Controller polling** starts from `Application.exec`, as Lime's main loop polls controllers. Stock OpenFL makes
  its own windows, which do not pass through lime-flight's `bind`, so gamepads were never polled (GamepadTest).

## HaxeFlixel gate fixes in openfl-flight (B-12)

- **Browser without WebGL.** Flight's web frame throws when the browser gives no WebGL2 context (WebGL disabled,
  a GPU process that failed to start, too many live contexts). As Lime's HTML5 window does, the Stage now draws
  with Flight's canvas renderer (the frame used for `renderer="canvas"`) and reports a canvas render context;
  `BitmapData.draw` then captures with the canvas renderer for the rest of the session. Stage3D is unavailable
  in that case, as in OpenFL's canvas mode. Found by Transitions, FlxPieDial and FlxClothSprite, whose gate
  browser had no X display for its GPU process. Upstream candidate: a canvas fallback in Flight's web host.
- **Gate browser display (2026-12-25).** Chromium gets a GPU process only with an X display; without one it rasters
  canvas in software and WebGL times out. The gate's browser steps now run under `xvfb-run -a` when `DISPLAY` is
  unset, so they check the GPU raster path most users run, as integration's runs already did. The earlier note that
  builder's Chromium could not start its GPU process was this missing display, not a broken browser.
- **Scale9 repeat and reflect gradients on GPU raster (2026-12-25).** A mapped repeat or reflect gradient in a
  nine-slice region was one canvas gradient holding every period's stops (about 125 stops for 25 periods).
  Chromium's GPU rasterizer turns a gradient with that many stops into a lookup table, which moved the hard repeat
  seams by about half a pixel (integration's canvas and WebGL failures at (35,76)). `FlightWebCanvasCommands` now
  draws each period as its own small gradient clipped to its band, and strokes take the context's device transform
  into the pattern, as fills already did. Flight's own web path draws one period into a strip and repeats it as a
  pattern, so it does not have this problem and no upstream ask is needed. Checked by `--scale9-gradient-strokes`,
  now in the gate for canvas and WebGL.
  Correction (2026-12-25): only strokes are drawn period by period now. The clips antialias each seam, which mixed
  a fill's seam pixel with the period before it (PublicAlternateRenderEventWebSmoke's skewed repeat sample read
  189/0/67 against Flash's hard seam, 226/0/29), so fills keep the single tiled gradient, which that probe and
  the stroke check both pass on canvas and WebGL. The probe had been listed as failing only on builder's machine;
  it was this regression.
- **Empty bitmaps.** A `Bitmap` whose `BitmapData` has a 0 width or height (OpenFL allows it) gives Flight no
  texture; Flight's canvas renderer cannot make an image of it.
- **Desktop Graphics during static initialization.** The desktop command buffers are made on first use, so a
  static initializer can draw before `FlightDesktopGraphics`' own statics are set: Flixel's `FlxSpriteUtil`
  makes its drawing Sprite in one, which crashed FlxPieDial on every native lane.

## Lime CLI on Flight

The CLI sources (`lime/tools`) and the `lime.tools` package are carried from
Lime 8.4.0-rc.1 (`982bb212`; they were 8.3.2 until 2026-12-25). They keep the
pinned project XML and HXP loaders, platform dispatch, and asset packaging
logic; `CommandLineTools` differs from stock only where it sends the Linux and
HTML5 targets to `FlightPlatform`. The Flight launcher builds the tools in
Lime 8.4 mode, so that it never rebuilds the stock Lime NDLLs, and uses
crossbyte to serve `lime test html5` where it is installed, as Lime 8.4's
launcher does.

- **No stock Lime source (2026-12-25).** The tools compile against
  lime-flight's own `src` and lime-flight's with CFFI off, where they used
  Lime 8.3.2's `src` (`LIME_TOOLS_SUPPORT`). Under CFFI off both give the
  tools the same pure Haxe helpers; the image helpers that need Lime's NDLL
  (`Image.fromFile`) report unsupported on both. lime-flight's eval-only
  stubs (Cairo values, the WebGL contexts) now cover Neko too, and Neko is no
  lime-flight runtime. The hxp 1.3.1 and format 3.8.0 modules the tools use
  are carried in `lime/tools/support`, so a clone needs no other haxelib.
- **Compiled once.** The launcher compiles the tools to Neko in
  `lime/.cache/tools`, keyed by the sources, Haxe and crossbyte, as Lime
  ships `run.n`, instead of compiling them in eval on every command.
- **Flight from a clone; the native build in lime-flight (2026-12-25).** A user
  registers the pinned flight-hx clone as `flight` (README, Get started).
  Browser builds bundle from it directly. Its committed externs are the
  default profile's, and openfl-flight's desktop profile adds 674 extern files
  and changes 160 (asked of flight-hx in `flight-upstream.md`), so native
  builds use a desktop package lime-flight builds once:
  `lime/tools/flight/flight-native.mjs` checks the clone's pin, Rust, CMake, a C
  compiler and (for HashLink) the HashLink headers, naming what is missing,
  then runs `lime/tools/flight/build-flight-desktop.mjs` with the release profile,
  strips the libraries and caches the package in `lime/.native/<key>`, keyed
  by the pins, the patch set and the native overlay. Before reading a native
  project the tools point the `flight` haxelib at that package, because the
  clone's `include.xml` names binaries it does not have;
  `-Dflight_native=<dir>` names a prebuilt one. Measured on this machine: the
  first build takes about 11 minutes (4 min 48 s of it Cargo's release
  compile); the stripped `libflight_ffi.so` is 66 MB (82 MB with symbols,
  164 MB from the dev profile) and `flight.hdll` 17 MB. The native overlay
  moved from `native/` to `lime/native/flight/`, and the desktop build scripts
  to `lime/tools/flight/`, so lime-flight owns them.
- **The document class sees its stage (2026-12-25).** A project whose main
  class has a constructor and no `main()` (PiratePig) got `stage` null in the
  constructor: the entry point built it before adding it to `Lib.current`.
  It now sets the stage reference first, adds it and dispatches
  `ADDED_TO_STAGE`, as openfl-flight's and stock OpenFL's `DocumentClass`
  do.
- **A page-filling HTML5 window (2026-12-25).** `<window width="0"
  height="0" if="html5"/>` (PiratePig) means fill the page on Lime's HTML5
  template. The tools' page handed the window a new canvas, so the window
  measured the canvas's default 300 x 150. The page now puts the window in
  a content element that fills the page, as Lime's `index.html` does, and
  the window follows its container's resizes. A window of width 0 and
  height 0 made without an element (OpenFL's `createWindow({})`, or Lime's)
  fills the browser's viewport and follows its resizes through Flight's
  window resize path (`WebWindowHost.fitToPage`), with a Stage RESIZE or a
  Lime `onResize` for each. Before, OpenFL's ignored resizes, and Lime's
  observed `body`, which grew with the canvas it held (129 x 2496 after 599
  resizes in the check). Covered by `--page-fill-resize` for both.

- **Rebuilds and settings as stock's (2026-12-25).** `lime rebuild linux`
  crashed ("Output path escapes project directory") and `lime rebuild tools`
  only warned that lime had no rebuild script. `lime rebuild linux` and
  `lime rebuild hl` now build Flight's desktop package again (lime-flight's
  native library) through lime-flight, `lime rebuild tools` recompiles the
  tools, and `lime rebuild html5` says there is nothing to rebuild; other
  platforms report that only Linux is supported yet. User builds no longer
  read openfl-flight's own environment variables (review): the host layer is
  found through Haxelib, in lime (no `FLIGHTHOST_ROOT`); the native cache location
  and job count are the Lime config values `FLIGHT_NATIVE_CACHE`/`_JOBS`,
  then `-D flight_native_cache`/`_jobs` (review, 12-26: config first, as
  `HL_PATH`; tests point `LIME_CONFIG` at their own config file); the HaxeFlixel gate's staging
  hook left the tools. `scripts/check-user-build-env.mjs` (gate) fails when
  a file on the user build path reads a removed name. HashLink's
  `HASHLINK_INCLUDE` and `FLIGHT_HL_RUNTIME` went with HashLink built from
  source (below).
- **HashLink built from source (2026-12-25).** Stock Lime builds HashLink
  from its `hashlink` submodule and ships it beside the application; a
  Flight application ran on whichever `hl` was installed, and its HashLink
  libraries compiled against that HashLink's headers (`HASHLINK_INCLUDE`).
  `lime/native/hashlink` now carries HashLink c3f2a156 with Lime's `jit.c`
  and `std/sys.c`, its PCRE2, its `ssl`, `uv`, `ui` and `mysql` libraries and
  the libuv 1.52.0 sources `uv` needs on Linux (3.8 MB, 142 files; Lime links
  the system's libuv). `lime/tools/flight/hashlink-runtime.mjs` builds `hl`,
  `libhl.so` and the four libraries into lime-flight's cache in about 12 s
  (Mbed TLS from `thirdparty`), and `lime build linux -hl` lays the output
  out as Lime's `HashlinkHelper.copyHashlink` does: `hl` as the executable,
  the application as `hlboot.dat`, `libhl.so` and the libraries beside it,
  `-D hl-ver=1.16.0` as Lime sets for its bundled HashLink, and Lime's config
  `HL_PATH` instead when set. The old launcher script is gone; as in stock,
  `hl` finds `hlboot.dat` in the folder it starts in. Non-Lime HashLink builds
  (`build-flight-app.mjs hl`) get the runtime beside `app.hl`. `lime rebuild hl`
  builds it again. Every HashLink library (Flight's adapter, the bindings,
  fmt) compiles against `lime/native/hashlink/src`, whose `hl.h` keys Flight's
  package. Unlike stock, `fmt.hdll` is still only copied beside applications
  that bind it (`lime._internal.flight.HashLinkFormat`).
- **Stock OpenFL through lime-flight's tools (2026-12-25).** Two
  regressions from the install work, found by integration on addd16c6. The
  generated entry code set `DisplayObject.__initStageReference`, which only
  openfl-flight has, so stock OpenFL 9.5.2 projects failed to compile; the
  entry macro now emits it only when the compiled `DisplayObject` has that
  static. And `lime test html5` printed "These tools were built without
  CrossByte" after the README install: Lime 8.4's release ships `tools.n`
  with CrossByte compiled in, so a clean install serves on port 3000. The
  tools now compile against carried copies of the CrossByte 1.0.1 and
  emitter 2.0.0 modules they use (`lime/tools/vendor`, 297 files listed by
  `-D dump-dependencies`, 3.2 MB), with the `-lib` defines and CrossByte's host-platform macro, and serve as
  stock's does (200, ranges as 206, no-store, open CORS) with no crossbyte
  haxelib. Patch (review ruling): CrossByte's pure Haxe Brotli codec
  (`crossbyte/_internal/brotli`, 75 files, about 4 MB, mostly dictionary
  tables) is replaced by a stub `Brotli` class with the same API that
  reports no codec, so the server never offers `br`; the dev server does
  not compress responses in the first place, so what it serves is
  unchanged. `test/flight-app/check-stock-openfl-tools.sh` (gate, skipped
  with a message when `OPENFL_REFERENCE` is unset) builds a stock OpenFL 9.5.2 project through the tools
  in the browser through that server, on HashLink and on hxcpp.
- **Stripped package, kept symbols (2026-12-25).** lime-flight strips the
  desktop package's libraries, as a release is stripped, so the HaxeFlixel
  GamepadTest fixture, which finds SDL's internal `SDL_*_REAL` functions with
  `nm`, found none (integration, addd16c6). Before stripping, lime-flight now
  keeps each library's symbols with `objcopy --only-keep-debug` in
  `<package>.symbols/<library>.debug` beside the cached package, and
  `check-native-gamepad.sh --symbols` reads them; the user's library stays
  stripped.

- **8.3.2 surface.** In the default 8.3.2 mode the 8.4 additions to
  `lime.tools` (two new classes and 18 members) carry `@:noCompletion`, and
  `AIRHelper.build`, `HashlinkHelper.copyHashlink` and `WindowData` keep their
  8.3.2 signatures, so the 8.3.2 snapshot still matches and the package still
  compiles there. One implementation serves both modes.
- **FlightPlatform, as Lime's platforms behave** (found by Lime 8.4's tools
  tests): it finds lime-flight's root through the `lime` haxelib when the
  launcher has not named it (stock's launcher, `--haxelib-lime=`); it runs the
  application and the build through `System.runCommand`, so `-dryrun`,
  `-verbose` and a failing command behave as on Lime's platforms, and the
  application gets `-verbose` and `-livereload` as from Lime's
  `LinuxPlatform`; and the web page is an update file carrying the project's
  title, which `-noupdate` keeps, as Lime's HTML5 `index.html` is. The page
  had the title "OpenFL app" before.
- **Gap: Lime's templates.** lime-flight ships no `templates` folder, so tools
  features that read one of Lime's templates report it missing: `-minify`
  (Closure Compiler), `-yui`, `webify` for fonts, and the templates of targets
  Flight does not build. The tools tests take stock's folder for their run.
  `lime create` has no samples or project templates to copy for the same
  reason ("Could not find sample"); that was so with the 8.3.2 tools too.
- **Gap: HXP projects.** `HXProject.fromFile` compiles a `project.hxp` for
  Neko or eval with `-lib lime`, and lime-flight's library setup rejects both
  targets ("Flight has no backend for this target"), so HXP projects do not
  load. This predates the 8.4 tools; project.xml is unaffected.
- **Not checked: CrossByte.** The crossbyte haxelib is pinned in the source
  pins but is not installed here, so `lime test html5` serving through it is
  not exercised; without it the tools give stock's message.

The Flight manifest names the copied font file so the runtime can load it
through the existing font loader. It retains the asset ID and library from
the project, including when the asset ID differs from its file path.

OpenFL's `Lib.getTimer()` uses the web performance clock and the native
Haxe timer when running on Flight. Flixel's splash animation, frame
accumulator, and game timers rely on the advancing millisecond count.

The OpenFL wrapper for Flight's Haxe ESM generator preserves the accessor
tables used by `Reflect.getProperty()` and `Reflect.setProperty()`. Flixel's
splash tween reads and writes inherited `DisplayObject.alpha` through those
tables. The npm package exposes these properties through its native JavaScript
property descriptors.

## Carried Lime asset embedding macros

`lime._internal.macros.AssetsMacro` is carried unchanged from Lime 8.3.2.
Stock OpenFL's `ByteArray` names it in `@:autoBuild`, and HaxeFlixel's
`FlxAssets` embeds through it, so stock OpenFL over lime-flight cannot compile
those classes without it. It calls the existing lime-flight `Image`, `Font`
and `ImageBuffer` loaders and `lime._internal.format.Base64`.
[Lime 8.3.2 source](https://github.com/openfl/lime/blob/8.3.2/src/lime/_internal/macros/AssetsMacro.hx)

## Lime 8.4 image codecs and pixel math on Flight (b18)

lime-flight's native builds define `lime_cffi` and `lime_opengl` as real Lime does (user decision, 2026-12-19).
The image paths Lime serves through CFFI are served from Flight:

- `lime._internal.format.PNG` and `JPEG` (Lime 8.4's internal codecs, which the 8.4 suite calls directly) decode
  with Flight's decoder through `Image.fromBytes` and encode through `Image.encode`. With `decodeData` false
  they give an image holding only the size, as Lime's decoders do.
- Flight's decoder gives straight RGBA pixels and no transparency. `lime._internal.format.ImageCodecs` reads it
  from the bytes as Lime's native decoders report it: a PNG with an alpha colour type or a `tRNS` chunk is
  transparent, a JPEG is not.
- **Flight gap:** a JPEG whose last marker segment claims more bytes than are left (in place of its end of image)
  does not decode in Flight; libjpeg-turbo, Lime's decoder, reads the end of the bytes as the end of the image.
  lime-flight ends the file at that marker and decodes again. Upstream candidate: the same in Flight's decoder.
- Carried from Lime 8.4 unchanged: the BMP encoder (rows padded to four bytes, icon AND masks to 32 bits), the
  `RGBA`, `ARGB` and `BGRA` premultiply and unmultiply rounding, `ImageBuffer.clone`, and `Image.copyChannel`,
  `resize`, `scroll` and `setPixel`. `RGBA` keeps the `__alpha16` table 8.4 declares, but, as 8.4, no premultiply
  reads it.
- **Premultiply rounding as Lime 8.4.0 (2026-12-28).** Lime 8.4.0 premultiplies each channel as
  `(c * a + 127) / 255` and unmultiplies as `(c * 255 + a / 2) / a`, at most 255, in `RGBA.hx` and in its native
  `RGBA.h` (fill, filters), where 8.3.2 truncated through a 16-bit table. openfl-flight's `BitmapData`
  (`setPixel32`, `fillRect`, `colorTransform`, filter writes, straight-alpha regions) and the `desktop-bitmap`
  overlay's transfers and composite (`BitmapData.draw` of a bitmap) used the 8.3.2 table. They now round as 8.4.0,
  through `PixelAlpha.multiply`/`unmultiply` and `premultiply_channel` in the overlay. Probe
  (`evidence/sweep/ImageProbe.hx`, hl): `setPixel32(1, 0, 0x21FF6543)` reads `21FF6446` and draws `21FF6446`, as
  stock OpenFL 9.5.3 on Lime 8.4.0, where it read `21FF643E` and drew `21FF5D3E`. Flash also stores premultiplied
  pixels; no fixture or Flash reference here pins the low bits, so stock decides.

- **Flight feedback (JPEG rounding):** Flight's JPEG decoder gives different pixel values from libjpeg-turbo,
  Lime's decoder, so `graphics.ImageDecodeOutputTest`'s pinned outputs (CRCs of libjpeg-turbo's pixels) differed
  for JPEG files (57/101). lime-flight now decodes and encodes PNG and JPEG with libpng (cd952f49) and libjpeg-turbo
  (8ecba364), vendored at Lime 8.4's pins in `lime/native/thirdparty` and built through the toolkit, with Lime's
  settings carried from its `PNG.cpp` and `JPEG.cpp` (`lime/native/imagecodec`): libpng's expand, filler,
  palette and gray to RGB, packing and 16-bit scaling; libjpeg-turbo's RGBA output, Adobe CMYK inversion, a source
  that ends a truncated file with an end of image marker, and `jpeg_set_quality` encoding of RGB rows. Pixels are
  decoded straight into the image's buffer. `ImageDecodeOutputTest` 13/13, `ImageEncodeOutputTest` 7/7,
  `ImageDecodeBufferTest` 9/9, `ImageCodecTest` and `ImageOperationOutputTest` pass on HashLink and hxcpp.
  GIF (2026-12-24): Flight's image codecs have no GIF decoder (`gif: None`), so native `Image.fromBytes` decoded
  none. Lime 8.4's own decoder (`project/src/graphics/format/GIF.cpp`, no third-party library) is carried to C in
  the same file with its rules: the first frame, the graphic control's transparent index, interlaced rows, a frame
  inside the screen leaving the rest transparent, a zero-size screen taking the first frame's, and data that ends
  early keeping what decoded. `GIFDecodeTest` 6/6 on HashLink and hxcpp.
  openfl-flight keeps Flight's decoders (review ruling, 2026-12-19). Flight may want to match libjpeg-turbo's IDCT
  and upsampling.
- **Flight gap (GIF):** Flight's image decoder gives no image for GIF, which Lime 8.4 decodes itself;
  `graphics.GIFDecodeTest` passes 1/6 on lime-flight. Open.

- **Flight gap (long Ogg Vorbis streams):** Flight's audio decoder (`flight_load_audio_resource_from_bytes`) returns
  no resource for long Ogg Vorbis streams (the Lime 8.4 suite's 600 and 4800 repeated pages of `tone.ogg`; 100
  decode). Lime 8.4 decodes them through SDL_sound. lime-flight's `AudioBuffer.fromBytes` decodes Ogg Vorbis whole
  with the host's vendored libvorbis (`lime.media.vorbis.VorbisFile`) to 16-bit samples, trimmed to the length the
  stream declares (`pcmTotal`, its last granule position), as Lime's decoder gives, and makes the playback
  resource from those samples. Upstream candidate: decode long streams in Flight.
- WAV: Lime 8.4 decodes every PCM sound to 16-bit samples through SDL_sound; lime-flight converts the samples it
  exposes the same way (8-bit as `(s - 128) * 256`, 24- and 32-bit keeping their top 16 bits).
- **Flight gap (WAV chunk padding):** Flight's WAV reader misplaces the chunks after an odd-sized one, whose pad
  byte RIFF requires (the Lime 8.4 suite's padded `LIST` chunk), and gives no sound. lime-flight reads integer PCM
  WAVs (8, 16, 24 and 32-bit, plain or `WAVE_FORMAT_EXTENSIBLE`) itself, from bytes and files, and leaves the rest
  to Flight. `fromFile` and `fromFiles` decode Ogg Vorbis files through libvorbis, as `fromBytes` does.
  Upstream candidate: pad odd-sized chunks in Flight's WAV reader.
- **Flight gap (incremental audio decode):** Lime 8.4's streamed buffers (`AudioBuffer.fromBytesStream`,
  `fromFileStream`, `fromFilesStream`, `loadFromFileStream`, and `getAudioBufferStream`/`loadAudioBufferStream`
  on asset libraries) leave `data` null and decode as a source plays, through SDL_sound or libvorbis. Flight
  decodes a sound whole, so lime-flight decodes a streamed buffer up front and keeps its 16-bit samples private:
  `data` stays null, and `readSamples`, `duration` and playback read those samples. The API and what it returns
  match Lime's; the memory a long stream holds does not. A buffer made from a `VorbisFile` still renders as it
  plays, and `readSamples` reads that file and puts its position back, as Lime's does. Upstream candidate:
  incremental decoding in Flight's audio resources.
- `VorbisFile.readFloat` writes interleaved floats sized by the channels of the link being read, as Lime 8.4's
  `ReadFloat` does, and reads nothing when there is room for less than a frame, no bytes or no samples asked for.
  It wrote each channel's run in turn and gave `OV_EINVAL` for too little room (2026-12-24). With `lime_vorbis`
  defined for the experiment, `media.VorbisFileTest` passes 6/6 and `media.AudioBufferDurationTest` 4/4 on
  HashLink and hxcpp, as on stock.
- The Vorbis binding counts the files it has opened and not yet freed, and `NativeCFFI.lime_vorbis_file_test_live_count`
  returns that count, as Lime's binding does for `system.FinalizerTest`, which checks that dropped `VorbisFile`s are
  freed by their finalizers (lime-flight frees them on HashLink and hxcpp). With `lime_vorbis` defined for the
  experiment, every case of the classes it lets compile passes on HashLink and hxcpp: `AudioBufferDecodeTest` 11,
  `AudioBufferReadSamplesTest` 6, `AudioBufferTest` 9, `AudioBufferDurationTest` 4, `VorbisFileTest` 6,
  `FinalizerTest` 5 and `NativeStringTest` 4 (45 cases).
- `lime_vorbis` is defined for native builds whose Flight package builds desktop audio (review ruling, 2026-12-24):
  it declares `VorbisFile`, an API lime-flight already serves over the vendored libvorbis, now at Lime 8.4's pins
  (libogg 1.3.6 `be05b13e`, libvorbis 1.3.7 `0657aee6`, keeping libvorbis' later `psy.c` bounds fix).
  `lime_sdl_sound` stays undefined: Lime defines it where SDL_sound's decoders are built, and lime-flight has
  neither all their formats (below) nor the SDL_sound bindings its tests reach into. `lime_audio_test_hooks` is set only by Lime's
  test project; its hooks report the buffers of stock's incremental stream queue, which lime-flight does not have
  until Flight decodes incrementally (the upstream ask above).
- **SDL_sound formats, step 1 (FLAC, AIFF and AU, 2026-12-25):** Lime 8.4 decodes these through SDL_sound
  (`lime_sdl_sound`, on by default in its Build.xml) from files, bytes and streams, extension or not. lime-flight
  now gives the same samples (review ruling, 2026-12-24: Flight first, then what stock decodes):
  - FLAC through Flight's decoder (`flac-codec`), whose float samples the host binding narrows to 16 bits with a
    floor, as dr_flac 0.13.2's shift does for SDL_sound; rounding them, as for Ogg Vorbis, put 24-bit FLAC one
    step above stock on about half its samples.
  - **Flight gap (AIFF and AU):** Flight's audio resources take neither. `AudioBuffer` reads them in Haxe after
    SDL_sound 2 at `502409fb`: AIFF and AIFC chunks walked by size alone, 8- and 16-bit big-endian samples, the
    80-bit sample rate as `SANE_to_Uint32` converts it, and frames from COMM or, when it says 0, from SSND;
    AU with its `.snd` header (mu-law, 8- and 16-bit linear; a data size past the end reads to the end), or, for
    a file named `.au` with no header, 8 kHz mono mu-law. Playback resources are made from those samples.
    Upstream candidate: AIFF and AU in Flight's audio resources.
  - SDL_sound 2 reads the compression type of an AIFC's COMM chunk in the wrong byte order, so it refuses any AIFC
    whose COMM names one, even `NONE`; Lime 8.4 decodes only the plain 18-byte COMM, and lime-flight does the same.
  - Decode comparison against stock (`test/harness/lime/audio-decode`, `check-behavior.py --suite audio-decode`):
    34 fixtures in `test/fixtures/media/decode` made by `make_fixtures.py` (FLAC encoded by libFLAC 1.5) give
    stock's channels, rate, sample size, frame count and every sample, through `fromFile` and `fromBytes`, on
    HashLink and hxcpp. `media.AudioBufferFormatTest`, built with `-Dlime_sdl_sound` as an experiment, passes 82/82.
  - **Flight gap (VOC):** Flight reads no Creative Voice file. `AudioBuffer` follows SDL_sound 2's VOC decoder at
    `502409fb` (`VOCReader`), quirks kept as they decide what Lime gives: format and rate from the first sound
    block (`1000000 / (256 - code)`, truncated, for 8-bit data blocks); silence blocks advance without adding samples;
    a marker skips two bytes more than it holds; an extended block leaves the channel count unset, so Lime refuses the
    sound; a block whose rate differs ends the sound there; a read past the end fails the whole decode. A sniffed VOC
    goes only to that reader, as SDL_sound's refusal is Lime's. Upstream candidate: VOC in Flight's audio resources.
  - Raw PCM: Lime asks SDL_sound for no particular format, which its raw decoder needs, so stock decodes no raw
    file; neither does lime-flight (`tone.raw` gives null on both).
  - **Flight gap (Shorten):** Flight reads no Shorten. `lime._internal.format.ShortenDecoder` follows SDL_sound 2's
    `SDL_sound_shn.c` at `502409fb` (bit reader, versions 0 to 3, DIFF0-3, QLPC, ZERO, BLOCKSIZE, BITSHIFT, the
    running mean), with the quirks that decide what Lime gives: channel count and rate come from the WAVE header the
    stream carries; big-endian 16-bit data is written in the machine's order but labelled big-endian, so Lime gets it
    byte-swapped; mu-law, A-law and the AU types come out as 8-bit codes Lime reads as unsigned samples; a stream that
    ends without QUIT is an error, so no sound. A file named `.shn` is searched for the magic number; bytes and other
    files must start with it. Where SDL_sound would overrun its buffers (a block size above the first, more LPC
    coefficients than the header allows, a bit shift past its mu-law table), lime-flight refuses the sound. 13 Shorten
    fixtures match stock through `fromFile` and `fromBytes` on HashLink and hxcpp. Upstream candidate: Shorten in
    Flight's audio resources.
  - **Flight gap (tracker modules):** Flight reads no MOD, XM, IT, S3M or the other module formats. lime-flight carries
    libmodplug as SDL_sound 2 carries it, at the commit Lime 8.4.0 pins (`502409fb`), in `lime/native/modplug`, with a
    header standing in for SDL's types and C library wrappers (each the C library's own function, as SDL's are, and
    SDL_sound's random number generator). `NativeModPlug` renders a module whole with SDL_sound_modplug.c's settings at
    the format Lime asks for (16-bit stereo, 44,100 Hz). A module is found as Lime 8.4.0's SDLSound.cpp finds one: from
    bytes by its header (#2557), and from a file by its first 20 bytes, then by the extensions SDL_sound lists.
    Upstream candidate: tracker modules in Flight's audio resources.
- Lime 8.4 decodes its own images and sounds on a pool of their own, two threads, apart from the application's
  futures (lime #2527). lime-flight's shared `lime.app.Future.__decode` and `PromiseWork.runDecode` do the same,
  and `Image.loadFromBytes` and `loadFromFile` use them.
- Asset libraries and `Assets` drop a disposed `AudioBuffer` from their caches and decode the sound again, as
  Lime 8.4 does, and a bundle's sound held as bytes is decoded on first use and cached.
- `haxe.Timer`: Lime 8.4 ships its own, which its native loop advances through `sRunningTimers`, and OpenFL 9.6's
  socket tests advance by hand under `lime_cffi`. lime-flight carries that contract (`lime/src/haxe/Timer.hx`):
  without `lime_cffi` it is Haxe's own class, and with it each timer keeps Lime's fields (`mTime`, `mFireAt`,
  `mRunning`, `getMS`) and is driven by its thread's event loop, as Haxe's timers are, so Flight's desktop loops run
  openfl-flight's and lime-flight's timers alike. A timer fires only when due, so one advanced by hand is not fired
  twice.
- Text responses decode UTF-8 as the Encoding Standard does, as XMLHttpRequest and Lime 8.4 do: each maximal invalid
  subsequence becomes U+FFFD, and a leading byte order mark is dropped.

Lime 8.4 suite on lime-flight HashLink: `graphics.ImageCodecTest` 374/374 assertions,
`graphics.ImageOperationOutputTest` 198/198 (from 117), and `media.AudioBufferDecodeTest` 18/18 (from 4/17).


Lime registers the HTML5 accelerometer at application startup. Its dispatcher
and OpenFL's accelerometer observe the same Flight browser motion source.
The Lime subscription follows the pinned browser's Accelerometer feature
check. The desktop registry is empty, matching guarded Lime.

The Lime 8.3.2 OAuth client, consumer, token types and protocol identifiers
provide the declarations used by the vendored publishing tools. The token
constructors and nonce representation match guarded Lime on hxcpp and in
Chromium and eval.

Lime `CFFI` and `System.load` use the Haxe extension loader for application
NDLLs. The carried CFFI macro retains the pinned typed primitive signatures.
On the pinned hxcpp SDK, the first missing library or symbol throws when Lime's
NDLL directory is registered and its legacy `std` lookup fails. Otherwise the
initial lookup returns null, as it does on Neko. Cached and lazy loads retain the
native loader's own return values and errors. Disabled CFFI retains the callable
fallback. Enabled requests for the reserved `lime` module report unavailable
primitives because Flight supplies its own host bindings. On Neko, the first
eager reserved lookup returns null, like stock Lime's first missing-symbol
lookup. On hxcpp the reserved module is treated as absent, so cached and lazy
requests can throw where a stock Lime module would return null for an absent
symbol.

The hxcpp CFFI pointer getter exposes the extension handle's native address
and retains the identity of Flight-managed handles. The extension probe
compares the Haxe getter with the native address of the fixture's buffer.
The portable JNI adapter carries Lime's disabled Java field and method
behavior, reflected calls, and the `JNISafety` main-thread build macro.
Android builds with active CFFI still need the native JNI transport and VM
lifecycle integration.

The Lime 8.3.2 HarfBuzz script tags, buffer flags, option enums and public
glyph records preserve their values and representations across targets. The
Haxe 4 `UTF8String` alias uses the standard `UnicodeString` code-point API.
Native `HBSet` stores unsigned code-point ranges behind the Lime pointer
interface. It preserves the immutable empty set, inverted-set membership,
and the Lime iteration wrappers' starting point at code point zero. The
browser build retains Lime's disabled HarfBuzz results.

`HBBlob` keeps bytes alive through Flight's managed pointer, shares storage
with subranges, and copies storage in duplicate mode. Both data getters
follow Lime's read accessor, including for immutable blobs. Flight checks
that each view fits its backing bytes. The guarded HashLink constructor
reports a numeric address formed from the bits of its incoming double.
Guarded hxcpp's public accessors return zero through a pointer conversion
even though the native getter returns the input address. Flight preserves
the backing bytes and their offset on both targets. On hxcpp, typed pointers
and extension handles can also supply raw blob storage. Flight retains the
extension handle for borrowed blobs and sub-blobs. Native byte copies and
the SFNT face reader accept the same addresses. `HBLanguage` keeps
HarfBuzz's ASCII tag normalization and the pinned runtime's default
language, `c`.
`HBFace` reads glyph counts and units per em through the shared SFNT table
reader. It keeps the collection face selected at construction when the
public index changes, and supports numeric metadata overrides and the
immutable shared empty face.
`HBBuffer` records UTF-8 byte offsets, UTF-16 code-unit offsets, or code-point
indices as cluster values, depending on the input method. It uses the native
runtime's Unicode script properties for script detection and keeps Lime's
cluster reversal, reset, and normalization conventions. Positions are zero
before shaping. Guarded Lime returned nonzero position data after reading an
empty buffer's positions, so the probe checks its position count on that path.
`HBFont`, `HBFTFont` and `HB.shape` use host HarfBuzz and share the Cairo
addon’s FreeType face loader. Flight’s text shaper accepts text runs with
UTF-16 indices. The Lime bridge passes the buffer’s caller-supplied clusters
to HarfBuzz and reads the glyph masks and positions back into that buffer.
The probe includes ligatures, RTL clusters, and FreeType load flags. The
guarded hxcpp probe reads the native metric records directly because pinned
Lime’s `Vector2` cast returns null. Both Flight native targets return typed
vectors, with Lime’s scale value retained for the `ppem` getter.

Lime `DataView` uses the browser's native view in JavaScript and the existing
`ArrayBufferIO` methods on native targets. The pinned native implementation
applies method offsets to the backing buffer and stores floating-point values
in little-endian order. Chromium uses view-relative offsets, view bounds, and
the requested floating-point byte order.

The cURL option, status, information, and version enums preserve Lime's
values and integer conversions for code that accepts the raw constants.
`CURL` and `CURLMulti` use curl through the shared native addon.
It retains upload storage and request headers independently when duplicating
handles. The addon buffers native progress, header and body callbacks, and
Haxe hands them to Lime's functions as data arrives: `CURL.perform()` runs the
handle on a multi handle of its own and dispatches between curl's turns, and
`CURLMulti.perform()` dispatches after each turn, so no Haxe runs inside curl
and a function may clean up its own handle (Lime #2605, #2592). A write function
that takes less than it was given ends the transfer as `WRITE_ERROR`. curl,
Mbed TLS and zlib-ng are built from source, vendored in
`lime/native/thirdparty` at the commits Lime 8.4.0-rc.1 pins, with Lime's file
lists and configuration (review ruling, 2026-12-19); no system libcurl is
loaded. Each easy handle trusts the platform's roots and Lime's bundled ones
through Lime's `CURLCertificates.cpp`, until the application sets its own
`CAINFO` or `CAPATH`, as Lime 8.4 does. hxcpp builds the libraries from the
same lists. HashLink builds them into one static archive through
`lime._internal.flight.NativeToolkit`, cached per user (the
Lime config value `FLIGHT_NATIVE_CACHE`, `-D flight_native_cache`, or the OS cache directory) and keyed by library, pins, lists, compiler and target. A
missing cache compiles from source. `versionInfo` returns Lime 8.4's record
(`age`, `features`, `versionNum`). Blocking `perform` and `wait` calls leave
hxcpp's collector zone, as they release HashLink's. Browser and eval expose
Lime's disabled behavior.

The classic HTML5 template registers its startup callback with
`System.__registerEntryPoint`. `System.embed` looks up the callback and passes
the resolved element, dimensions, and normalized background configuration.

`FileWatcher` samples watched directory entries during the application's
update event. Like the pinned hxcpp backend, it watches subdirectories even
when `recursive` is false. Flight pairs moves using file identity and
coalesces changes between updates, so writes that restore the original
snapshot can go unreported. The guarded HashLink library crashes on its
first directory addition because its watcher creation function returns null.

Lime `ObjectPool` carries the same pooling behavior as standalone OpenFL.
When a build includes Lime, `openfl.utils.ObjectPool` resolves to Lime’s
class, as it does in the pinned OpenFL build. The paired probes cover
preallocation, cleanup, shrinking with active objects, and reuse.

## Carried build and package compatibility

- `assets/templates/html5/output.js` carries Lime 8.3.2's classic output
  wrapper for the legacy Haxe route. The opt-in Flight ESM branch uses
  `openfl._internal.Html5Esm` to expose Lime's embed entry because Flight's
  scoped generator omits `@:expose`. A generator-supported export can replace
  the explicit bridge. The browser and npm bundlers also emit the standard
  method-closure binder when the scoped generator references it without a
  definition. It preserves listener identity and can go away when the
  generated module emits the helper.
- The npm subset carries the published OpenFL 9.5.2 TypeScript and AS3
  declarations from the reference tarball at build time. The package provides
  the checked-in adapter implementation for its exported classes. Expanding
  the exports and validating Royale linking are tracked in
  [the npm build notes](../scripts/npm/README.md).

## Flight source patches

### Adapter and upstream disposition

The blend migration reduced the 62 OpenFL patch manifest entries at `3b17f3e6`
to 58. The two WGPU blend entries cover pass handling and Subtract coverage.
The adapter uses Flight's canonical `Subtract` spelling and implements
layer masks and Flash Invert through fullscreen effects.

Bulk bitmap region rows and the short-run shaping cache brought the total to 60.
Seven class B migrations and the WGPU upload reuse patch then brought it to 54.
On Flight 0.7.0 the strict patch check covered 62 patches (11 web and 51 native).
The [27d25647 migration](flight-repin-27d2.md) records which patches that
re-pin removes or reduces. The [text, audio and compression disposition](flight-repin-27d2-text-audio.md)
records seven removed entries. Flight `50634bde5` supplies tracking layout,
`90789b69f` supplies native tracked painting, `805b7b049` and `3bdb53067`
supply host font metrics, and `4ec002356` supplies mixer suspension. The
remaining trailing-space rule lives with text wrap. Continuous silent output
during suspension and filter, echo and send ownership live with the
remaining sample-stream patch.
The class B migration rows remain as historical records. Expanded SDL
controller observation uses the existing event-pump entry.
[Class A preparation for the 57-patch baseline](flight-upstream.md#class-a-patches-at-flight-156f4dca)

Class A covers upstream host capabilities and Flight defects. Class B covers
adapter behavior expressible through the pinned public Flight API. Class C
identifies the smallest neutral extension needed by adapter behavior. Where
one patch mixes generic fixes and adapter policy, the class accounts for what
it would take to remove the whole patch.

Status at 97fe0b0f: of the files below, only `lime/native/flight/cargo-dev-profile.toml`, `lime/native/flight/desktop-text-canvas/flight-canvas.patch` and `lime/native/flight/desktop-window/winit-x11-notices.patch` still exist. The other rows are history; each patch was deleted in the commit shown: `flight-gradient-spread-web.patch` (ade7951a), `flight-shape-triangle-bounds-web.patch` (0f58862b), `flight-canvas-triangles-web.patch` (b4a9ab71), `flight-shader-filter-inputs-web.patch` (71b0c04d), `fullscreen-state.patch` (b0a31fad), `winit-system-cursor.patch` (fa84340e), `text-input-rect.patch` (b0a31fad), `host-pointer-leave.patch` (aa669ff6), `indexed-draw.patch` (1bf55898), `pass-borrow.patch` (1bf55898), `winit-reuse-event-loop.patch` (c70cc402), `multiple-native-windows.patch` (c70cc402), `ime-ranges.patch` (b0a31fad), `drop-files.patch` (b0a31fad), `window-notifications.patch` (c70cc402), `window-modes.patch` (b0a31fad), `wgpu-glsl.patch` (dd1ecd57), and `flight-scale9-path-web.patch` (8c411012).

| Manifest patch | Class | Behavior and disposition |
| --- | --- | --- |
| `scripts/flight-scale9-path-web.patch` | B | Deleted in `8c411012`. It remapped linear and radial gradient paints and bitmap stroke matrices on nine-slice copies; [FlightWebScale9Paint](../src/openfl/display/_internal/FlightWebScale9Paint.hx) now does that in Haxe through Flight's `registerScale9ShapeCommand`. |
| `scripts/flight-gradient-spread-web.patch` | B | Preserves Flash phase and fill translation for mapped repeat and reflect gradients. Generate the mapped paint from expanded stops and a matrix in the registered nine-slice paint remapper. Flight already tiles ordinary spread gradients. |
| `scripts/flight-shape-triangle-bounds-web.patch` | B | Includes authored vertices outside the indexed triangle list in bounds. Use `registerShapeBoundsCommand` and `expandPoint`. Flight's optional triangle handler already exists and bounds the surviving triangles. |
| `scripts/flight-canvas-triangles-web.patch` | B | Draws Flash triangle texture windows, the adapter's atlas-quad command, and transformed bitmap strokes. Install adapter commands with `registerCanvasShapeCommands` using Flight's Canvas shape state and texture resolvers. |
| `scripts/flight-shader-filter-inputs-web.patch` | B | Binds arbitrary named WebGL textures and overrides output blend factors. Stock bitmap inputs already exist. Use an adapter `registerGlEffect` runner with `drawGlFullscreenPass` for the extra bindings and blend. |
| `lime/native/flight/cargo-dev-profile.toml` | A | Not a source patch. `lime/tools/flight/build-flight-desktop.mjs` copies it to `.cargo/config.toml` above the temporary Flight checkout, and Cargo merges it with Flight's profiles. It sets dev `opt-level` 3 for nanomp3, nanomp3-core, the native text host, text layout, rustybuzz, ttf-parser, tiny-skia, flight-bitmap and serde_json, and 2 for flight-ffi. It replaced the three dev-profile patches (mp3, text, bitmap) at d1878d01. Flight can adopt the same `profile.dev.package` settings. |
| `lime/native/flight/desktop-text-canvas/flight-canvas.patch` | C | Since afc19e5d, only the `tiny-skia` dependency for `host-winit` and public `draw_rich_text_to_canvas` and `layout_rich_text`. Outlines come from `measure_font_with_text_host` and `get_glyph_outline_with_text_host`. Our tiny-skia canvas keeps OpenFL's rounded advances, outline-filled glyphs and monochrome placement. At bc25c07a a scratch SDK on Flight's native canvas host (`host-canvas`, `-gl`, `-wgpu`) passed PublicDesktopTextProbe and PublicDesktopStageProbe but changed 262 TextField pixels of the stage frame (105 with `fractional_positioning` off; up to 119/255). The patch stays; see [the bc25 comparison](flight-repin-bc25.md#flight-canvas-comparison). |
| `lime/native/flight/desktop-window/fullscreen-state.patch` | A | Reads actual SDL and Winit fullscreen state. The pinned fullscreen capability already sets it and lacks a corresponding getter. |
| `lime/native/flight/desktop-window/winit-system-cursor.patch` | B | Maps Lime's SDL-style cursor IDs onto Winit cursor shapes and visibility. Translate IDs in the adapter and call `get_winit_host_cursor_backend` and `CursorBackend::set_cursor` through the existing bridge. |
| `lime/native/flight/desktop-window/text-input-rect.patch` | A | Supplies a native IME candidate rectangle in logical window coordinates on both hosts. |
| `lime/native/flight/desktop-input/host-pointer-leave.patch` | A | Exposes native cursor enter and leave subscriptions for a particular window. |
| `lime/native/flight/desktop-stage3d-wgpu/indexed-draw.patch` | C | Provides a private WGPU FFI helper for one indexed draw in an adapter-owned pass. |
| `lime/native/flight/desktop-stage3d-wgpu/pass-borrow.patch` | C | Lends the active WGPU pass to a native adapter while validating its ownership claim and lifetime. |

| `lime/native/flight/desktop-window/winit-reuse-event-loop.patch` | A | Reuses the creator-thread Winit event loop across sequential window lifetimes. |
| `lime/native/flight/desktop-window/multiple-native-windows.patch` | A | Multiplexes SDL and Winit window events by native ID and isolates per-window lifetime, rendering, and decorations. |
| `lime/native/flight/desktop-keyboard/ime-ranges.patch` | A | Exposes platform preedit text and character selection ranges alongside committed text. |
| `lime/native/flight/desktop-window/drop-files.patch` | A | Forwards platform file drops to listeners for the receiving window. |
| `lime/native/flight/desktop-window/window-notifications.patch` | A | Exposes platform window notifications and actual focus, and reports draw-related callbacks at the presentation boundary. |
| `lime/native/flight/desktop-display/window-modes.patch` | A | Exposes Winit monitor mode information and selects a real exclusive fullscreen video mode. |
| `lime/native/flight/desktop-window/winit-x11-notices.patch` | A | Delivers X11 exposure, visibility, and placement notifications in Lime's order, without reporting transient reparent events as visibility changes. Since bc25c07a the window and display adapters read the X11 id from the lent raw handle; only the notice source uses the patch's `WinitHost::x11_window_id`. Kept at bc25c07a: with Flight's own X11 state observer (cf6482753, 9ada4f7b0) wired instead, `LimeX11WindowNotificationsProbe` receives `hide / expose,show / expose / maximize,expose / restore,expose / hide,minimize / restore,expose,show / hide,show,expose,hide,show,expose,hide,show` for the actions unmap, map, expose, maximize, normalize, minimize, restore, reparent; Lime expects `hide,minimize / restore,show,expose / expose / maximize,expose / restore,expose / hide,minimize / restore,show,expose / expose,expose`. Kept at 97fe0b0f: Flight's X11 ordering fix (8fb346a03, 91c086fff) still gives `hide / show,expose,expose / expose / maximize,expose / restore,expose / hide,minimize / restore,show,expose / hide,show,expose,expose`, so unmap and map report no minimize/restore and reparent still reports hide/show. |
| `lime/native/flight/desktop-filters/wgpu-glsl.patch` | A | Enables wgpu `glsl` and `naga-ir` in flight-ffi so overlays can submit naga IR from GLSL with its uniform layout intact. |

### Untyped Flight C functions

flight-hx puts each C function without a typed extern into a generated raw
class, and splits those classes by size (`RawG1`, `RawG2`, ...). The class
holding a function changes when the generated surface changes, including
between SDK builds with different options such as the Stage3D WGPU lane. A
`SharedObject` build broke this way at 97fe. Repository code now calls these
functions through `lime._internal.flight.FlightC`, which
[a generator](../scripts/generate-flight-c-externs.py) binds by C symbol name
from a desktop SDK's externs. The generator rejects any source that names a
raw class. [check-shared-host-compile.sh](../test/flight-app/check-shared-host-compile.sh)
checks that `FlightC` matches the SDK, then type-checks all of
`lime._internal.flight`, `openfl._internal.flight` and the raw adapter on HashLink and hxcpp. Run both
after a re-pin.

### Re-pin history and verification routes

The adapter now implements the seven scoped class B patches through Flight's
public APIs. The two Invert rows remain in Builder's blend scope. The guarded
nine-slice gradient stroke probe still reports a mismatch against its fixture
at `(35, 76)`. All 44 sampled colors on each of Chromium Canvas and WebGL
match the delivered pre-migration tree exactly.

The pins are Flight `156f4dca412277254e816eabd7a0ce93bd46c0a3` through
Flight-hx `5211e828f101d53fba564bb78f27aa3d62178a62` (re-pinned
2026-12-12). Rows still marked `db412ead` were written against the
previous pin. The web patches apply to the clean Flight source. Native
patches apply after the Flight-hx producer manifest.

- Re-pin triage against Flight `156f4dca`, applied in build order:
  - **Upstreamed, removed:** `closed-rectangles` and `gl-quad-precision`.
  - **Apply cleanly:** 40 patches.
  - **Conflicts handed to their owners:** 17. Most overlap upstream fixes
    and may now be dropped: gamepad identity and rumble, Winit synthetic
    focus keys, the zlib trailer, gradient space tiling, concave WGPU
    clips, core-profile GL clips, the nine-slice remap seam, and canvas
    text from C.

The supplied triage can apply clean hunks from a rejected native patch before
checking later patches. The strict build-style check leaves a rejected patch
unapplied, which exposes four additional dependent conflicts.

| Patch disposition | Web | Native |
| --- | ---: | ---: |
| Applies without partial predecessors | 11 | 25 |
| Needs owner verification or rebase | 3 | 18 |
| Upstreamed and removed | 0 | 2 |

The additional native checks that fail without partial predecessors are
`window-modes`, `winit-x11-notices`, and
`winit-presented-readback`. Rerun the strict check after the earlier native
patches land to determine whether those four need changes.

- Flight `db412ead` provides WebGL bitmap-cache stencil storage and Winit
  surface alpha fallback. The two corresponding overlays are outside the
  active patch lists.
- Flight `db412ead` measures across text spans, moves overwide words to a
  fresh line before splitting at code points, and wraps before explicit
  line endings. The web and native wrap overlays keep OpenFL's rule for a
  trailing space in justified text.
- The scale9 overlay keeps triangle and paint remapping and uses Flight's
  per-command path buffer. The shader overlay keeps OpenFL named texture
  bindings and blend overrides alongside Flight's bitmap inputs.
- The SDL touch overlay remains active. Flight edba4918 took over the native cache color and cache clip patches.
  Their rebases keep Flight's render-target depth enum and cursor imports.
- The [sample-stream overlay](../lime/native/flight/desktop-audio-samples/openfl_desktop_audio_samples.rs)
  needs no Flight patch since afc19e5d. Each stream source plays dry into
  its own direct bus (shelf filters, gain, pan). Sends tap the dry source
  with `set_source_send` into a bus holding the EFX send filter, which feeds
  the slot's echo bus. The echo and the send filter are OpenFL effect kinds
  registered on Flight's SDL mixer through
  `get_sdl_service_software_audio_mixer`.

| Patch | Flight crate or package and file | OpenFL behavior | Flight pin | Verifying test |
| --- | --- | --- | --- | --- |
| [FlightWebScale9Paint](../src/openfl/display/_internal/FlightWebScale9Paint.hx) | Flight `registerScale9ShapeCommand` | Remap gradient paints and bitmap stroke matrices on a nine-sliced shape | `156f4dca` | `PublicStageWebSmoke`, `StageScale9TriangleFixture`, `StageScale9GradientStrokeProbe`, `StageScale9BitmapStrokeProbe` |
| [FlightWebCanvasCommands](../src/openfl/display/_internal/FlightWebCanvasCommands.hx) | Flight Canvas shape commands and `createGradientPattern` | Preserve OpenFL’s mapped repeat and reflect gradient phase and fill pattern translation | `156f4dca` | `PublicStageAppearanceWebSmoke`, `PublicAlternateRenderEventWebSmoke`, `StageScale9GradientStrokeProbe` |
| [Graphics](../src/openfl/display/Graphics.hx) | Flight `registerShapeBoundsCommand` | Preserve authored triangle bounds | `156f4dca` | `StageScale9TriangleOverlapProbe`, `StageScale9ShaderQuadProbe`, `StageScale9BitmapStrokeProbe` |
| [FlightWebCanvasCommands](../src/openfl/display/_internal/FlightWebCanvasCommands.hx) | Flight Canvas shape command table | Draw triangle texture windows, atlas quads, and transformed bitmap strokes | `156f4dca` | `StageScale9TriangleOverlapProbe`, `StageScale9ShaderQuadProbe`, `StageScale9BitmapStrokeProbe` |
| [FlightWebShaderFilterInputs](../src/openfl/display/_internal/FlightWebShaderFilterInputs.hx) | Flight `drawGlFullscreenPass` | Bind the named bitmap inputs and apply per-pass blend overrides supplied by a ShaderFilter | `156f4dca` | `PublicStageWebSmoke` on Chromium |
| [FlightDesktopFilters](../src/openfl/display/_internal/FlightDesktopFilters.hx) | Flight fullscreen WGPU custom shader pipeline | Apply the OpenFL convolution alpha rule | `156f4dca` | `ConvolutionPreserveAlphaProbe`, `PublicDesktopStageProbe` |
| [OpenFL WGPU tile installer](../lime/native/flight/desktop-tiles/openfl_desktop_tiles.rs) | Flight WGPU blend registry | Register reverse subtraction of the premultiplied color channels with destination alpha preserved | `27d25647` | `NativeTileRenderingSmoke`, `PublicDesktopStageProbe` |
| [multiple-native-windows.patch](../lime/native/flight/desktop-window/multiple-native-windows.patch) | `flight-host-sdl/src/sdl_host.rs`, `flight-host-winit/src/winit_host.rs` | Share the native event pump per backend, route window events by native ID, and apply window chrome | `156f4dca` | `NativeSecondaryWindowsProbe` on SDL GLX/EGL and Winit |
| `fullscreen-state.patch` (removed in the [27d25647 migration](flight-repin-27d2.md)) | `flight-host-sdl/src/sdl_host.rs`, `flight-host-winit/src/winit_host.rs` | Report fullscreen from the native window before changing public Stage state | `156f4dca` | `PublicStageFullscreenDesktopProbe` on SDL GLX/EGL and Winit |
| [Desktop window adapter](../lime/native/flight/desktop-window/openfl_desktop_window.rs) | Flight Winit `CursorBackend`, `HostInputPointerLockCapability`, `HostInputFocusCapability` | Map SDL-style system cursor requests on Winit. Keep Lime's Winit mouse-lock request across focus loss: release the grab on blur and request it again on focus | `d1878d01` | `PublicStageTouchProbe`, `LimeMouseLockProbe` on Winit with `--focus-change` |
| `winit-x11-notices.patch` (removed at Flight 4c413c7d: the notice source now lives in the [desktop window adapter](../lime/native/flight/desktop-window/openfl_desktop_window.rs), on its own X11 connection with libX11 loaded at run time, polled before each Winit pump; Flight keeps its own X11 state order) | `flight-host-winit/src/winit_host.rs` | Forward X11 window visibility, exposure and placement changes in Lime's order | `156f4dca` | `LimeX11WindowNotificationsProbe` on X11 |
| `winit-focus-request.patch` (removed at Flight 524eb196: c395dc8d holds a focus request until the X11 window is viewable and activates through a supported protocol) | `flight-host-winit/src/winit_host.rs`, `flight-host-winit/src/winit_host/x11_window_state.rs` | On X11, hold a focus request until the window is mapped, and activate through `_NET_ACTIVE_WINDOW` when the window manager supports it, otherwise by raising and `XSetInputFocus` (as SDL does) | `29972c0c` | `NativeWindowTest.test_activate` on Winit HL and cpp |
| `wgpu-compressed-edge-blocks.patch` (removed at Flight 524eb196: d2df1897 writes and copies sub-block compressed mip levels at whole-block size) | `flight-render-wgpu/src/wgpu_custom_draw_resources.rs` | `write_wgpu_texture` accepts a block-compressed region that reaches the level's edge, then passes its logical extent to wgpu, which copies only whole blocks; every mip level smaller than a block (2x2, 1x1) was refused. Round such an extent up to whole blocks | `29972c0c` | `NativeStage3DWgpuResourcesProbe` mipmapped BC upload on Winit (stock Stage3D lane) |
| [flight-canvas.patch](../lime/native/flight/desktop-text-canvas/flight-canvas.patch) | `Cargo.lock`, `flight-ffi/Cargo.toml`, `flight-scene2d-gl/src/gl_rich_text.rs` | Build the overlay's tiny-skia canvas and draw rich text into caller pixels for BitmapData.draw. Kept at 4c413c7d although section R adds `draw_canvas_rich_text_into_pixels` and a native canvas: the shape-fill fallback paints into the overlay canvas's pixmap, which Flight's canvas does not lend and for which Flight registers no rasterizer; R4 takes no device scale and draws no caret or selection; and our text uses rounded desktop advances | `afc19e5d` | `PublicDesktopTextProbe` on SDL and Winit |
| `sdl3-src-wm-name.patch` with `sdl3-src-lock.patch` (removed at Flight 4c413c7d: SDL declined; the desktop build no longer hands Cargo patched crates) | crates.io `sdl3-src` 3.4.22 `SDL/src/video/x11/SDL_x11window.c`; Flight `Cargo.lock` | Write `WM_NAME` with `XStdICCTextStyle` rather than in the locale's encoding. Without it, find an SDL hxcpp window with `xdotool search --classname`, or run under `LC_ALL=C` ([lime harness README](../test/harness/lime/README.md)) | `524eb196` | `LimeMouseLockProbe` on SDL hxcpp |
| `sdl-transparent-window.patch` (removed at Flight 4c413c7d: `SdlHostOptions.transparent` and the Winit transparent window landed upstream; the overlay sets them through `flight_set_sdl_host_options_transparent` and `flight_create_winit_native_window_with_transparency`, and reads them back with `is_sdl_host_transparent` / `is_winit_host_transparent`) | `flight-host-sdl/src/sdl_host.rs` | A transparent SDL window for Lime's `transparent` window attribute | `524eb196` | `ui.WindowCompositorTest`, `ui.WindowTest` transparency cases |
| `bindgen-generic-pointer.patch` (removed at Flight d3f6ae64: bf0fb799d gives each host scalar pointer its own typed carrier) | `flight-bindgen/src/haxe_host.rs` | Leave functions with scalar pointer parameters (`float *` … `uint32_t *`) out of the section's typed host facade, which has one generic pointer carrier; the raw externs still carry them. Flight 4c413c7d's desktop window glue takes scalar out-pointers and bindgen otherwise refuses the SDK. The overlay calls those functions from Rust. Upstream ask in [flight-upstream.md](flight-upstream.md#flight-4c413c7d-re-pin-2026-12-21) | `4c413c7d` | Desktop SDK build; `check-flight-source-patches` |
| `web-pointer-exact-position.patch` (removed at Flight d3f6ae64: 9c83d7063 multiplies before dividing) | `host-web/src/webInputIngress.ts` | Multiply before dividing when mapping a pointer to canvas pixels, so whole-pixel positions on an unscaled canvas stay whole (Flash reports integer stage coordinates there) | `4c413c7d` | `PublicStageWebSmoke` scaled pointer, `BrowserFlightSmoke` |
| Desktop window cursor area on a hidden window ([adapter](../lime/native/flight/desktop-window/openfl_desktop_window.rs)) | Flight `DesktopWindow::set_pointer_rectangle` | Flight's X11 confinement grabs at once and refuses on a window that is not viewable; keep the area and apply it at the first per-frame poll that finds the window viewable, as SDL 2 kept it | `4c413c7d` | `ui.WindowTest.testMouseRectKeepsTheCursorWhereItIsSet` on SDL and Winit |
| `sdl-drop-events.patch` (removed at Flight d3f6ae64: 5d169e522 and 28f7da0dd give every drop part through `DesktopWindow::set_drop_listener`) | `flight-host-sdl/src/sdl_host.rs` | A neutral `SdlHost::on_drop`: every part of a drop on the window, in SDL's order (`SDL_EVENT_DROP_BEGIN`, `_FILE`, `_TEXT`, `_COMPLETE`), including a drop SDL names no window for, which reaches every window. Flight's drop-file capability gives only files. The overlay queues the parts for Lime 8.4's `onDropStart`, `onDropFile`, `onDropText` and `onDropEnd`; on Winit, which reports only files, the files reported between two reads are one drop | `524eb196` | Lime 8.4 drop probe (synthetic `ui.InputEventTest` drop cases and real XDND drops under Xvfb) on SDL HL and hxcpp, and Winit HL |
| SDL window notices on X11 ([adapter](../lime/native/flight/desktop-window/openfl_desktop_window.rs), 2026-12-24) | Flight `HostWindowVisibilityCapability.subscribe_visibility` and `HostWindowStateCapability.subscribe_state` on SDL | SDL 3.4.22 takes an unmap it did not ask for (another client, or a window manager iconifying) as minimizing alone: `X11_DispatchUnmapNotify` sends `SDL_EVENT_WINDOW_HIDDEN` only while SDL itself is hiding the window, and the `SHOWN` of the map that follows is dropped, since the window never counted as hidden. SDL 2, which stock Lime uses, sends hidden and minimized for every unmap, so Lime gives `hide,minimize` and then `restore,show`. An SDL window on X11 now takes its exposure, visibility and placement from the same notice source as Winit, with SDL's own visibility, state and expose subscriptions off; the source is polled as the window's notifications are drained, after SDL's pump, and the app's own show and hide are passed to it. The source is used only while SDL runs its X11 driver: on Wayland or the offscreen driver it keeps SDL's subscriptions. The sdl3 crate's `window_handle`, which Flight's SDL host passes through, panics for drivers other than X11 and Wayland, so it is not called there (a Flight-side finding, asked in `agents/flight-upstream.md`). An SDL window is mapped before its source attaches, so the source reads its start from `XGetWindowAttributes`. It had read `map_state` at a hand-counted byte 100 instead of 92, taking every window for unmapped, which on Winit the first MapNotify corrected. The cursor area's viewable check read the same byte, so on X11 a refused area was kept as pending and never applied; it now applies once the window is viewable, as SDL 2 did. The overlay now declares `XWindowAttributes`, `XPropertyEvent`, `XExposeEvent` and the `XEvent` union as Xlib.h does (`#[repr(C)]`) instead of reading bytes at counted offsets; their offsets and sizes match C's `offsetof` and `sizeof` on this system. `x11-dl` is in Flight's lockfile only through winit, so taking its types would need another Flight patch. A maximize or restore the application asks for is marked and its notice queued at once, as Lime 8.4's `SDLWindow::SetMaximized` queues one on X11, and the window manager's own answer replaces it when `_NET_WM_STATE` changes; with no window manager (Xvfb) none ever comes, so `WindowFullscreenStateTest`'s maximize cases now run, as on stock (2026-12-24). Upstream: Flight's SDL host could report an external unmap as SDL 2 did | — | `LimeX11WindowNotificationsProbe` on SDL and on Winit, X11; `ui.WindowFullscreenStateTest` |

When landing or re-pinning a producer patch, update the register and
[`scripts/flight-source-patches.mjs`](../scripts/flight-source-patches.mjs),
run the patch gate on clean pinned sources, rebuild the desktop package, and
run the matching behavior probes. See the [Haxe consumer route](../README.md).

## Lime 8.3.2 media and input device gaps

The Lime 8.3.2 API snapshot (since replaced by [the Lime 8.4.0 one](../test/fixtures/lime-8.4.0-public-api.json)) records
736 `lime.media` declaration keys in the hxcpp profile and 708 in the
JavaScript profile. Both record 63 keys for `Gamepad`, `GamepadAxis`,
`GamepadButton`, `Joystick`, `JoystickHatPosition` and `Touch`. The hxcpp
media inventory includes 340 OpenAL, 58 Vorbis and 35 Howler keys. The
HaxeFlixel coupling points determine implementation order within this scope.

The device and media audit counts 800 of 801 hxcpp declarations and 772 of
773 JavaScript declarations. The unmatched entry is Lime's private
`AudioSourceBackend` typedef. The two OpenAL procedure lookup methods report
the unavailable-address sentinel on Flight. Guarded Lime returns that sentinel
for unknown symbols and resolves known names against its native OpenAL library.
Flight's mixer does not provide a native OpenAL procedure table.

| Lime surface | Reusable Flight behavior | Gap to cover |
| --- | --- | --- |
| `AudioBuffer` and `AudioSource` | [AudioClip](../lime/src/lime/_internal/flight/AudioClip.hx) accepts PCM and uses Flight's web and [native](../lime/src/lime/_internal/flight/NativeAudioCodecs.hx) decoders. Each [AudioVoice](../lime/src/lime/_internal/flight/AudioVoice.hx) controls one playback instance. Lime sources and OpenFL channels use the same [output device](../lime/src/lime/_internal/flight/AudioDevice.hx), including desktop [queued samples](../lime/src/lime/_internal/flight/FlightDesktopAudioSamples.hx). | Native Lime exposes the original interleaved data and sample width for successfully decoded integer PCM WAVE files (8, 16, 24, and 32 bits). Native Ogg Vorbis loading interleaves Flight's decoded channels into signed 16-bit PCM. [LimeAudioVorbisProbe](../test/harness/probes/LimeAudioVorbisProbe.hx) matches the guarded Lime 8.3.2 samples and metadata on HashLink and hxcpp. A Lime voice anchors its playback cursor on start, seek, and pitch changes and advances it at the selected rate. Native sources use their playback context's listener. The browser maps the position's X coordinate to stereo pan. Additional platform `src` objects remain open. |
| `ALBuffer` and static `ALSource` | The Lime 8.3.2 handles and public calls wrap device-owned mono and stereo PCM and context-owned sources. Flight's shared [queued-sample output](../lime/src/lime/_internal/flight/FlightDesktopAudioSamples.hx) supplies transport, timing and stereo transforms. A source reads its buffer through [AudioVoice](../lime/src/lime/_internal/flight/AudioVoice.hx) and renders across loop boundaries before submitting samples to the device. | [LimeOpenALStaticProbe](../test/harness/probes/LimeOpenALStaticProbe.hx) checks buffer metadata, context ownership, static states, offsets, and deletion against guarded Lime. The capture checks the audio at double pitch, suspension with an unchanged cursor, and gapless looping. The guarded HashLink reference returns zero for the written Z in the probe's three-component source query. The adapter preserves all three coordinates. |
| Vorbis and Howler | Flight handles fully decoded buffers. The native [VorbisFile binding](../native/vorbis/openfl_vorbis.c) uses the bundled Xiph decoder for file and memory streams, packed and planar float reads, logical links, seek/tell, comments, and explicit cleanup. The [chained-file probe](../test/harness/probes/LimeVorbisFileProbe.hx) checks the stream formats, PCM bytes, and cursors. HashLink and hxcpp compile the decoder into the adapter without a system Vorbis library. | Native `AudioBuffer.fromVorbisFile` and `AudioBuffer.src` stream mono and stereo Vorbis into the shared desktop mixer. The [playback probe](../test/harness/probes/LimeVorbisPlaybackProbe.hx) checks playback across sample rates, offset seeks and repeats. The browser `Howl` and `Howler` types use the Howler.js 2.2.4 provider shipped with Lime 8.3.2. [LimeHowlerWebProbe](../test/harness/probes/LimeHowlerWebProbe.hx) verifies Web Audio and HTML5 playback, sprite events, and controls in Chromium. Flight bundles that never use the Howler types omit the provider. |
| `Gamepad` | Flight's SDL service owns controller discovery, event delivery, and dual-motor rumble on SDL and Winit. The [desktop compatibility adapter](../lime/native/flight/desktop-gamepad/openfl_desktop_gamepad.rs) preserves SDL order and reads the service's controller state for GUIDs, held controls, and live mapping changes. The [shared browser input](../lime/src/lime/_internal/flight/BrowserGamepadInput.hx) reads one browser inventory for raw OpenFL and standard-mapped Lime input, including analog triggers and rumble. | The guarded [browser probe](../test/flight-app/SharedLimeGamepadWebProbe.hx) compares events, `Application` overrides and rumble arguments. The [desktop probe](../test/flight-app/SharedLimeGamepadDesktopProbe.hx) verifies both trigger and button changes survive a single host turn and reach Lime `Gamepad`, Lime `Application` and OpenFL `GameInput` in order. |
| `Joystick` | The desktop adapter translates Flight's SDL service observations into ordered axis, button, and hat events. It reads each joystick's GUID and input counts from the service's handle, including for unmapped devices. The shared browser inventory exposes raw indices and trigger axes. Lime keeps joystick and gamepad objects and Application callbacks independent. | The [desktop probe](../test/flight-app/SharedLimeJoystickDesktopProbe.hx) drives an unmapped SDL virtual device through two changes per pump. The guarded [browser probe](../test/flight-app/SharedLimeGamepadWebProbe.hx) covers the raw and gamepad streams together. |
| Lime 8.4 `Gamepad` controls (`hasLED`, `setLED`, `hasTriggerRumble`, `rumbleTriggers`, `hasSensor`, `setSensorEnabled`, `type`, `onSensorUpdate`, `onTouchpad*`) | Flight's SDL service plays dual-motor rumble only. The desktop adapter adds `openfl_desktop_gamepad_control`, which calls SDL by instance id for the light, trigger rumble, sensors and the controller's kind (SDL 3's kinds mapped to Lime's SDL 2 numbering, with Luna, Stadia and SHIELD told by USB id as SDL 2 did), and a virtual controller that keeps what it is told, for Lime's suite. Sensor and touchpad events come from the adapter's SDL event watch. `NativeApplication.handleGamepadEvent` (carried shape) dispatches on the same `GamepadHost` signal the adapter uses. A controller Flight has not opened yet is rumbled through SDL directly. Migration candidate: a Flight gamepad capability for lights, trigger rumble, sensors, touchpads and kind. | Lime 8.4's `ui.GamepadTest` (5 tests) passes on SDL and Winit, HashLink. |
| `GamepadAxis`, `GamepadButton`, and `JoystickHatPosition` | Lime 8.3.2's value types carry the public indices, names, and mutable hat masks. | [LimeHapticInputValuesProbe](../test/flight-app/LimeHapticInputValuesProbe.hx) matches the guarded reference in Chromium and on desktop. Device discovery and event delivery are covered by the `Gamepad` and `Joystick` rows. |
| `Haptic` | The browser facade sends Lime's pulse and alternating timing patterns to Flight's web haptics provider. Linux desktop calls match the pinned native Lime implementation's no-op. | The guarded probe records browser pattern arguments and completes on SDL GLX/EGL and Winit. Native mobile vibration still needs a Flight host binding. |
| `Touch` | The [shared desktop pointer queue](../lime/src/lime/_internal/flight/FlightDesktopPointerInput.hx) carries Flight contacts to OpenFL Stage and delivers the native IDs and deltas to Lime. Touch device IDs stay stable for the lifetime of the Winit host, and Lime calculates Winit deltas from consecutive normalized positions. | Lime's browser bridge uses DOM touch identifiers and force. The facade keeps the same contact object through start, move, end and cancel, delivers the `Application` overrides, and synthesizes mouse input from the browser's primary contact. `SharedLimeTouchSmoke` checks window normalization, cancellation and separate delivery to OpenFL. The guarded SDL probe compares raw IDs, pressure and deltas with Lime 8.3.2. |

The shared host must deliver ordered audio and input observations to both
facades with independent subscription lifetimes. The existing host ownership
and implementation order are in the [shared host plan](lime-flight-plan.md).

On Flight `156f4dca`, a gamepad service created before an SDL window claims
SDL's singleton event pump and prevents window creation. With the service
overlay, the same process can operate the service and two windows. Flight owns the SDL device handles and supplies a single ordered stream for
mapped controls, raw controls, hats, and mapping changes. The compatibility
bridge reads SDL metadata from those handles and applies Lime's mappings.

- [x] OpenAL playback device discovery and ALC capability attributes. The
  [native audio context probe](../test/harness/probes/LimeAudioContextNativeProbe.hx)
  reopens the listed device and checks the ALC version, the EFX version and
  send count when the SDK supports effects, and the terminated attribute list.
  Global queries report enumeration extensions. Open device queries also
  expose the pause and EFX capabilities supported by the SDK. The guarded
  Lime HashLink probe checks queries on open devices. The Flight probe also
  checks queries without a device and errors for unknown playback names.
- [x] OpenAL streaming queue operations. The Lime queue and unqueue methods
  retain references to PCM buffers until removal, report processed buffers
  from the mixer cursor, and measure offsets from the current queue head.
  [LimeOpenALQueueProbe](../test/harness/probes/LimeOpenALQueueProbe.hx)
  compares format validation and state transitions with guarded Lime.
  The native capture verifies handle order, gapless live refill and
  resampled loops across buffer boundaries.
- [x] OpenAL PCM buffer properties and `AL_SOFT_loop_points`. The adapter
  resolves its declared enum names and advertises the loop extension. A
  static source plays its intro and repeats the buffer's selected frame
  range. Seeking into the tail plays through the end of the buffer. Queued
  sources loop whole buffers. The [buffer loop probe](../test/harness/probes/LimeOpenALBufferLoopProbe.hx)
  checks property queries, loop point validation and upload resets against
  guarded Lime. The native capture checks the PCM at the custom loop boundary.
- [x] OpenAL float32, double, A-law and mu-law mono and stereo PCM. Buffer
  metadata and byte offsets use the encoded sample width. Queue format
  validation includes the encoding. The native capture compares floating-point
  samples and every A-law and mu-law codeword with guarded Lime. The guarded
  HashLink binding reads from the start of the backing bytes. The adapter's
  capture also checks a nonzero typed-view offset in the
  [PCM formats probe](../test/harness/probes/LimeOpenALPCMFormatsProbe.hx).
- [x] OpenAL IMA4 and MS ADPCM, including `AL_SOFT_block_alignment`. Buffers
  decode to signed 16-bit samples and retain the compressed block geometry
  for byte seeks. Buffer size and loop points use the decoded frame layout.
  Streaming queues accept different block sizes within one codec. The
  [ADPCM probe](../test/harness/probes/LimeOpenALADPCMProbe.hx) checks default
  and custom blocks, channel order, decoded samples, and incomplete uploads
  against guarded Lime. The shared Flight sample stream handles playback
  on both desktop backends.
- [x] OpenAL rear, quad, 5.1, 6.1 and 7.1 buffers. The adapter supports
  `AL_EXT_MCFORMATS`, `AL_EXT_MULAW_MCFORMATS` and the legacy Loki quad
  formats. It preserves the source layout and encoded offsets, and mixes the
  channels into the shared stereo output. The
  [multichannel capture](../test/harness/native-openal-multichannel-capture.mjs)
  compares each speaker contribution for 8-bit, 16-bit, float32 and mu-law
  input against guarded Lime. The probe also checks that separate rear and
  front stereo layouts cannot share a queue.
- [x] OpenAL first-order 2D and 3D FuMa B-format. The adapter supports
  `AL_EXT_BFORMAT` and `AL_EXT_MULAW_BFORMAT` through the shared stereo
  output. Its decoder follows source and listener orientation, including
  listener-relative sources, and refreshes queued samples at the current
  cursor on live rotations. The
  [B-format capture](../test/harness/native-openal-bformat-capture.mjs)
  compares both outputs with guarded Lime and checks gapless live rotation
  on Flight.
- [x] `AL_SOFT_bformat_ex` buffer ordering and scaling. FuMa and ACN
  ordering are independent of FuMa, SN3D and N3D normalization for both
  first-order B-format layouts. The properties persist across uploads and
  apply to already uploaded data when changed on a detached buffer.
  B-format buffers in a queue must agree on both settings. The extended
  B-format capture compares all 12 combinations, mu-law and live ACN/N3D
  rotation against guarded Lime. Higher-order B-format remains open.
- [x] OpenAL stereo source angles and direct speaker routing. The adapter
  supports `AL_EXT_STEREO_ANGLES`, `AL_SOFT_direct_channels` and
  `AL_SOFT_direct_channels_remix`. It pans stereo inputs at their individual
  angles and can drop or remix speakers without matching stereo outputs.
  B-format retains its ambisonic decoder. The
  [source routing capture](../test/harness/native-openal-source-routing-capture.mjs)
  measures each speaker, direct mode priority, and live routing changes
  while the source retains its playback cursor.
- [x] OpenAL per-source distance models. The desktop adapter exposes
  `AL_EXT_source_distance_model` through Lime's `enable`, `disable` and
  `isEnabled` methods. The capability belongs to the current context.
  While enabled, spatially attenuated sources use their own distance model
  for gain and the clamped distance used by air absorption. Disabling it restores
  the context model without changing the source property. The
  [distance model capture](../test/harness/native-openal-distance-model-capture.mjs)
  checks all models, context isolation, and live switching against Lime.
- [x] OpenAL `AL_SOFT_gain_clamp_ex`. The adapter reports the mixer gain limit
  and supports extended source gain bounds. Dry and auxiliary mixer gains
  apply that limit after listener and filter gain, before output routing. The
  [gain capture](../test/harness/native-openal-gain-clamp-capture.mjs) checks
  source properties and recorded stereo, spatial mono and filtered echo
  output against guarded Lime.
- [x] OpenAL listener and stereo spatial processing. Contexts own their
  listener pose, gain and distance and Doppler settings. Mono OpenAL sources
  use listener-relative equal-power stereo panning, distance and cone
  attenuation, and Doppler pitch. Stereo OpenAL sources retain their channel
  placement and apply listener gain. [LimeOpenALSpatialProbe](../test/harness/probes/LimeOpenALSpatialProbe.hx)
  compares the context state with guarded Lime and checks live orientation
  and position changes, deferred listener processing, and physical playback.
  The guarded HashLink listener vector getter returns all three coordinates.
  The adapter also returns all three from the triplet getter. HRTF and
  discrete surround output remain open.
- [x] OpenAL source property arrays. `AL` and `OpenALAudioContext` accept
  float and integer arrays for source position, velocity, direction and
  scalar controls. Integer arrays can query, detach and reattach a buffer
  by its device-local name. [LimeOpenALSpatialProbe](../test/harness/probes/LimeOpenALSpatialProbe.hx)
  checks conversion, error codes and attachment against guarded Lime and
  checks spatial playback with the array setters. The context float getter
  in Lime 8.3.2 always requests one value. Flight uses the provided count.
- [x] Native Lime `AudioSource` listener integration. Decoded and streamed
  sources use the current OpenAL listener when playback starts and retain
  that context through a pause. The adapter opens a default context on
  first native audio use when needed. Listener gain and Doppler affect the
  mix and preserve the public source gain and pitch. Assigning position
  selects `AL.NONE` as in Lime 8.3.2. [LimeAudioSourceListenerProbe](../test/harness/probes/LimeAudioSourceListenerProbe.hx)
  checks that state against guarded Lime and verifies live stereo gains,
  context isolation and closure, Doppler, and listener-muted Vorbis.
- [x] Native OpenAL EFX direct filters. The device owns null, low-pass,
  high-pass and band-pass filter handles. Attaching a filter copies its
  settings to the source. The [sample-stream overlay](../lime/native/flight/desktop-audio-samples/openfl_desktop_audio_samples.rs)
  puts the shelves on the stream's direct bus and folds the gain into it. [LimeOpenALFilterProbe](../test/harness/probes/LimeOpenALFilterProbe.hx)
  checks filter state against guarded Lime, measures the two-tone frequency
  response, and checks that reattaching and removing a filter during playback
  keeps all queued frames in order. The guarded HashLink reference can read a
  filter in a second context on the same device and returns false from
  `isFilter` there. Flight recognizes the device's filter in both contexts.
- [x] Native OpenAL EFX echo. Contexts own the auxiliary slots, which copy
  the effect configuration on assignment. The
  [sample-stream overlay](../lime/native/flight/desktop-audio-samples/openfl_desktop_audio_samples.rs)
  registers the EFX echo as an effect on Flight's mixer: each slot is a bus
  carrying it, so the tail keeps playing after the source ends. Since Flight
  5e53e78e2, setting an echo again on a slot updates the running processor
  in place, so the delay line and damping history carry on, as in OpenAL
  Soft. Clearing the slot first still rebuilds it. The
  [echo probe](../test/harness/probes/LimeOpenALEchoProbe.hx) checks effect
  and slot state, two sends and their removal, and tap timing and damping
  with mono and stereo input against the [guarded Lime recording](../test/fixtures/media/openal-echo.json).
  With `--reconfigure` it sets the same echo again during the tail, and the
  capture must still match.
- [x] Native OpenAL filtered auxiliary sends. The send count defaults to two
  and the updated desktop SDK supports up to 16 per source. Numeric slot
  names are scoped to a context. Numeric filter names are retained until
  their device closes. `source3i` and `sourceiv` copy the filter settings
  into the send, and the mixer applies them to the wet signal. The earlier
  echo SDK supports two unfiltered sends. The [filtered-send probe](../test/harness/probes/LimeOpenALFilteredSendProbe.hx)
  checks name validation, send-count negotiation, and the low-pass,
  high-pass and band-pass response at send index 15. The native capture
  also checks filter reattachment and send removal during playback.

### OpenAL mixer re-pin coverage

The software mixer at Flight `156f4dca` supports source and bus pan and gain.
Decoded channel and bus pan use those controls. The queued-stream overlay
applies stream pan at the same SDL device. The pinned mixer has no filter
or auxiliary processor. These are Class A candidates for Flight's mixer.

| Lime behavior | Flight `156f4dca` | Mixer capability needed |
| --- | --- | --- |
| Null direct filter or unfiltered input | Neutral PCM already passes through | Lime keeps the public filter default and handle state. |
| Low-pass direct filter | Absent | Source gain and a high-frequency shelf on queued PCM. |
| High-pass direct filter | Absent | Source gain and a low-frequency shelf on queued PCM. |
| Band-pass direct filter | Absent | Both shelves and independent gains on the same voice. |
| Unfiltered auxiliary sends and echo | Absent | Indexed voice sends, shared slots, echo delay, feedback, and tail processing after the voice ends. |
| Low-pass, high-pass, and band-pass auxiliary sends | Absent | Independent shelves and gains on each wet route, dynamic detachment, and capacity for sixteen sends. |
| Automatic cone gain and air absorption | Source gain is available | The dry and wet paths still need independent high-frequency gains. Lime supplies the listener, distance and cone policy. |

SDL and Winit produced matching SHA-256 PCM fingerprints for the four stable
direct-filter sections, the four filtered-send sections, and the first
8,192 stereo echo frames. The filter probes also verified 32,768 continuous
frames through live reattachment and removal, and the echo probe matched the
guarded mono and stereo tap timing and feedback tail.
- [x] Native OpenAL EFX air absorption and automatic cone gains for mono
  sources. Air absorption uses the listener's metre scale, source rolloff
  and the distance model's clamped range. Dry and wet high-frequency cone
  controls are independent. Automatic echo slots use source cone gain and
  air absorption. Manual slots also apply distance attenuation. Mono and
  stereo reference captures check the gain and frequency response in the
  [OpenAL modulation probe](../test/harness/probes/LimeOpenALModulationProbe.hx).

### Upstream SDL event pump ownership

The unmodified `flight-host-sdl` service and window both acquire SDL's single
`EventPump`. This test reproduces the collision on X11 with SDL's dummy audio
driver. The service requires neither a controller nor an audio device.

```rust
use flight_host_sdl::*;

#[test]
fn service_then_window_conflicts() {
    let root = std::env::temp_dir().join("flight-pump-repro");
    let service = create_sdl_service_host(&create_sdl_service_host_options(root, "probe")).unwrap();
    let options = create_sdl_host_options("probe", 100.0, 80.0, false, SdlHostRenderBackend::Gl);
    let Err(error) = create_sdl_host(&options) else { panic!("the window opened") };
    assert!(error.message.to_lowercase().contains("eventpump"));
    destroy_sdl_service_host(service).unwrap();
}
```

Flight needs a shared pump with a single owner, service-only polling, and
ordered delivery to the window and gamepad queues. The acceptance control
starts the service before two windows and checks that pumping delivers each
window's close requests and preserves the service events. Upstream support can
replace the pump overlay (removed at afc19e5d)
after that control passes and exposes the SDL metadata and ordered controller
events the Lime adapter uses.

## Lime 8.3.2 graphics and math gaps

The Lime 8.3.2 public API snapshot (since replaced by [the Lime 8.4.0 one](../test/fixtures/lime-8.4.0-public-api.json)) has
3,389 `lime.graphics` and 205 `lime.math` declaration keys in the hxcpp
profile, plus three secondary types across the two packages. The JavaScript
profile has 1,781 graphics and 205 math keys. Native graphics includes 242
Cairo keys and 1,417 OpenGL keys, including 540 extension keys.
The [HaxeFlixel and OpenFL inventory](lime-inventory.md) sets the initial
order within this scope. Start with image loading, the window's render context,
`GL.getParameter(GL.MAX_TEXTURE_SIZE)` and the geometry types they use.

| Lime surface | Reusable Flight behavior | Gap to cover |
| --- | --- | --- |
| `Image` and `ImageBuffer` | [BitmapStorage](../src/openfl/display/_internal/BitmapStorage.hx) and the [native bitmap operations](../lime/native/flight/desktop-bitmap/) already operate on Flight bitmap handles. | Keep shared pixel storage behind both facades. Lime can supply and replace the typed byte array, create multiple offset images over one buffer, and inspect stride, format and alpha flags. Expose writes in both directions and synchronize Flight texture invalidation. Preserve each Lime image's own dirty flag and version, independent of the backing texture version. Native region wrappers currently take a copy in the OpenFL path. |
| Image codecs and source types | The [native](../lime/src/lime/_internal/flight/NativeImageCodecs.hx) and [browser](../lime/src/lime/_internal/flight/WebImageCodecs.hx) codec bindings sit below both facades. Lime also carries its BMP encoder and Canvas image sources. | Verify the Flash source profile and the native decoder's format coverage against the pinned release. |
| Render contexts | The [browser frame](../src/openfl/display/_internal/FlightWebFrame.hx) owns the WebGL context and rebuilds Flight state after restoration. The [SDL GL frame](../src/openfl/display/_internal/FlightSdlGlFrame.hx) already runs within Flight's GL render pass. | Expose context type, version and attributes, the supported Canvas, DOM, Cairo, Flash, GL and GLES views, and the active window's context through the shared host subscriptions. Verify selection, resize and context recreation with both facades in one process. Winit supplies a WGPU device and needs a GL context provider for the raw GL profiles. |
| `GL`, GL/GLES and WebGL wrappers | [Stage3D's native bridge](../native/stage3d/openfl_stage3d.c) already resolves GL procedures for the current SDL GLX or EGL context. The browser host supplies browser WebGL objects. | Extend the shared command binding to cover GL state and queries, extension discovery and dispatch, transfers and readbacks with typed-array offsets, and native GL object ownership and deletion. Preserve the profile-specific context types, overloads and extension constants. Use the context's reported limits for `MAX_TEXTURE_SIZE`. |
| Cairo | The legacy [bitmap adapter](../src/openfl/display/_internal/BitmapStorage.hx) exports native-endian premultiplied ARGB32 pixels to Cairo. | Add a shared Cairo binding for contexts, surfaces, patterns, state, compositing and glyphs. `CairoImageSurface.fromImage` passes the image bytes and buffer stride to Cairo, so the shared path needs stable backing storage and synchronized writes. Retain the native surface, pattern and FreeType font dependencies for their full lifetimes. |
| `lime.math` | Flight and OpenFL already carry affine and 3D transform arithmetic and pixel packing. | Share compatible calculations below both facades. Preserve Lime's mutable column-major Float32 views for `Matrix3` and `Matrix4`, multiplication order, singular inverses and array offsets. Cover `Rectangle`, `Vector2`, `Vector4`, `ColorMatrix` and the `ARGB`, `BGRA` and `RGBA` channel layouts and conversions. |

The pinned reference probe confirms that two offset images share writes to
one buffer, a pixel write advances only the writing image's version, and a
clone copies the pixels and retains the source version. A `Matrix3` converted
to `Float32Array` shares storage with the matrix. Concatenation places
translation in elements 6 and 7, and a singular inverse zeros the linear
components and negates translation.

Extend the [Lime API check](../scripts/check-public-api.mjs) and guarded
behavior fixtures as each family lands. Reuse the native bitmap and Stage3D
smokes to check the shared path with OpenFL alone, and use the paired
HaxeFlixel gate for the two facades together.

The first math batch carries Lime's `PixelFormat`, `ARGB`, `BGRA`, `RGBA`,
`ColorMatrix`, `Matrix3` and `Vector4`. Their Haxe implementations
preserve typed-array aliasing, in-place output parameters and format-specific
alpha rounding. Lime and OpenFL `BitmapData` now use the same
[fixed-point alpha multiplier](../lime/src/lime/_internal/flight/PixelAlpha.hx).

`ImageBuffer`, `ImageType`, `ImageChannel` and `ImageFileFormat` carry the
Lime 8.3.2 storage and enum contracts. The guarded comparison checks default
format, row stride, cloning mutable bytes and cloning a source canvas in
Chromium. The hxcpp audit for the graphics and math assignment moved from
176 to 202 of 3,594 declarations.

`Image` adds offset views, per-image versioning, pixel operations and
canvas conversions using Lime 8.3.2's Haxe implementations. The
[pinned comparison](../test/flight-app/LimeImageSmoke.hx) covers shared writes, cloning, packed channels, resizing and BMP
encoding. Lime and OpenFL share the Flight PNG and JPEG bindings. Chromium
exercises asynchronous decoding and cached `@:image` construction, and
HashLink covers synchronous native decoding and a missing-file error. The
hxcpp declaration count moved from 202 to 248 of 3,594.

Lime's WebGL wrappers and value types use the browser context shared with
OpenFL. The static `GL` API follows the active Lime window through render,
loss, restoration and close. A WebGL 1 host exposes its version and the
WebGL 1 view. SDL Stage3D and Lime's initial OpenGL queries and state
commands use the same [native command binding](../lime/src/lime/_internal/flight/NativeGLCommands.hx).
The probes check driver texture limits, shader linking, typed-array offsets,
buffer deletion and context restoration. The pinned graphics and math
audit moved from 248 to 1,088 of 1,986 JavaScript declarations and from
248 to 252 of 3,594 hxcpp declarations. Native GLES profiles, GL object
ownership, more native commands and extension declarations remain open.

Lime Cairo image surfaces, drawing contexts and patterns use the same
[native Cairo loader](../native/cairo/openfl_cairo.c) as the OpenFL renderer.
Image surfaces retain the original typed-array bytes. Drawing contexts and
surface patterns retain those bytes for as long as Cairo can use them.
[LimeCairoSmoke](../test/flight-app/LimeCairoSmoke.hx) checks shared writes,
independent context state, clipping, transforms, compositing and gradients.
The candidate also draws through a surface created from another surface's
data pointer. The pinned HashLink library faults on that case.

`Matrix4` carries Lime's mutable Float32Array view and column-major math.
[LimeMathSmoke](../test/flight-app/LimeMathSmoke.hx) compares offset views,
append order, vector transforms and singular inverses with Lime 8.3.2. With
these Cairo and Matrix4 additions, the pinned counts moved from 1,088 to
1,255 of 1,986 JavaScript declarations and from 252 to 480 of 3,594 hxcpp
declarations.

SDL reports supported extensions from the active driver's indexed list.
Lime exposes cached typed values for S3TC, anisotropic filtering, PVRTC and
ETC1 where the driver advertises them. The browser exposes its original
extension objects. This increment moved the pinned counts from 1,255 to
1,282 of 1,986 JavaScript declarations and from 480 to 495 of 3,594 hxcpp
declarations.

Native Lime buffer, texture, framebuffer, renderbuffer, vertex array,
shader and program handles are scoped to one SDL context. Typed binding
queries preserve object identity. Explicit deletion retires the name, and
the driver keeps attached shaders and a current program live until they
are released. Closing an SDL window invalidates its handles. The native
WebGL views use the same commands for buffer transfer and readback.
[The native probe](../test/flight-app/LimeNativeGLSmoke.hx) also exercises
two live windows and a nonzero source and destination offset. Collection
of otherwise unreleased GL objects remains open.

The Lime audit now enables the Flight desktop host define for the candidate
HashLink and hxcpp profiles. Applying it to the prior base counted 1,092
of 3,594 hxcpp graphics and math declarations. The typed resource increment
raises that count to 1,162. JavaScript remains at 1,282 of 1,986.

Cairo groups and masks use the shared native Cairo context. Nested groups
retain the saved source pixels, restore the source on pop and expose a
retained group target. The pixel probe checks an alpha group used as a
mask, a group painted as a source and a mask surface at a nonzero offset.
The hxcpp count advances from 1,162 to 1,169 of 3,594 declarations.

Cairo font faces use FreeType when the native Cairo library provides it.
The face owns its font bytes until Cairo releases its last reference,
including when a drawing context saves the face. The shared binding
draws positioned glyphs and UTF-8 text and appends text outlines to the
current path. [LimeCairoFontSmoke](../test/flight-app/LimeCairoFontSmoke.hx)
checks glyph pixels, text advance, an accented outline and saved face
lifetime across garbage collection. The hxcpp count advances from 1,169 to
1,179 of 3,594 declarations.

The Cairo context also exposes relative paths, winding and stroke queries,
dashes, font options and runtime version information. Cairo surfaces and
patterns round-trip through Lime's opaque CFFI pointers. The native state
probe checks the dash gaps, clip preservation, and font option copies.
The pinned HashLink library faults when reading options back from a context,
so the probe exercises that copy on Flight. The hxcpp graphics and math
count advances from 1,179 to 1,209 of 3,594. The native Cairo declarations
are present and the audit records differences in implementation metadata.

The Lime OpenGL extension inventory now carries the pinned constant types
and browser interfaces. Native windows construct and cache a typed object
when the driver advertises a recognized extension. The native GL probe
checks `KHR_debug` token values and per-context ownership. Browser lookups
continue to use the WebGL provider. The audited graphics and math coverage
moves from 1,209 to 1,723 of 3,594 hxcpp declarations and from 1,282 to
1,850 of 1,986 JavaScript declarations.

The shared SDL command binding now supports array, indexed, range and
instanced draws with floating-point and integer vertex attributes. The
native probe uses nonzero vertex and index byte offsets and compares the
resulting pixels against Lime 8.3.2. This moves the hxcpp graphics and math
count from 1,723 to 1,731 of 3,594 declarations.

`ANGLE_instanced_arrays` and `OES_vertex_array_object` route through the
owning native context's draw and vertex-array commands. Chromium's WebGL 1
probe checks the real browser extension objects and vertex state. The hxcpp
graphics and math count advances from 1,731 to 1,742 of 3,594 declarations.

Lime's native scalar float, signed integer, and unsigned integer uniform
setters call the same OpenGL binding used by Stage3D. The driver probe
checks scalar and vector components, including the unsigned bit pattern
of a negative Haxe Int, through shader output. The hxcpp graphics and math
audit advances from 1,742 to 1,752 of 3,594 declarations.

The Lime RenderContext view keeps the shared Flight context identity and
exposes its owning Lime Window. Canvas2D, OpenGL and WebGL calls use their
typed Lime views over the existing browser or native provider. The SDL and
Winit standalone probes check window ownership and render callback identity.
The Chromium probes also check the shared WebGL context through loss and
restoration. The hxcpp audit advances to 1,753 of 3,594 declarations.

Native GL now exposes pixel storage, line width, hints, completion, and
floating-point and integer texture parameters through the same command
bridge. The guarded Lime 8.3.2 probe and Flight verify independent pack and
unpack alignment, driver validation of line width, enum texture queries,
and fractional texture LOD on SDL. The hxcpp audit advances to 1,761 of
3,594 declarations. JavaScript stays at 1,850 of 1,986.

## Starling Stage and path compatibility

- `Stage.browserZoomFactor` and `Event.BROWSER_ZOOM_CHANGE` expose the Stage
  zoom API used by Starling. Browsers report a combined device pixel ratio,
  so the factor measures changes relative to the ratio when the window opens.
  High-DPI backing pixels follow the reported ratio and `contentsScaleFactor`
  excludes this relative factor. Native stages report one. The Chromium zoom
  probe checks the backing size and the Stage-targeted event on changes.
  [ActionScript Stage zoom reference](https://airsdk.dev/reference/actionscript/3.0/flash/display/Stage.html#browserZoomFactor)
- The SWC lets Starling read `Stage.color` into a `uint` and read
  `GraphicsPath.data` into a `Vector.<Number>`. For OpenFL-created coordinates,
  Royale converts a copy to its typed vector. Coordinates supplied as a
  native AS3 vector retain their identity. The Royale alias probe covers
  reads of both representations and appends to the supplied vector.
  [ActionScript Stage color reference](https://airsdk.dev/reference/actionscript/3.0/flash/display/Stage.html#color),
  [ActionScript GraphicsPath data reference](https://airsdk.dev/reference/actionscript/3.0/flash/display/GraphicsPath.html#data)

## Carried OpenFL 9.6 XML and E4X

- `openfl.xml` (`XML`, `XMLList`, `XMLDocument`, `XMLNode`, `XMLNodeType`
  and the five `_internal` E4X modules) is carried unchanged from the pinned
  9.6.0-dev `ca023f9` source. It is pure Haxe with its own parser,
  so Flight has no counterpart and none is needed.
  [Pinned XML source](https://github.com/openfl/openfl/tree/ca023f9ed94f6d69f93ebb4fb5d18502e255b554/src/openfl/xml)
- The carried code needs three 9.6 additions outside the package:
  `Namespace.toString`/`valueOf`, `QName.toString`/`valueOf` and
  `Lib.delete`. They are copied from the same pin.
- One local change: 9.6 adds an `id` argument to the `TypeError`
  constructor. The 9.5.2 gate and Flash keep `TypeError(message)`, so the E4X
  modules set `errorID` through a private helper in `E4XParser` instead.
  Error ids and messages are unchanged.
  [ActionScript TypeError reference](https://airsdk.dev/reference/actionscript/3.0/TypeError.html)
- The public API check accepts a declaration absent from 9.5.2 only when it
  matches the pinned 9.6.0-dev snapshot on the same profile.

## Carried Stage mouse behavior

- `Stage` carries the OpenFL 9.5.2 per-button down targets, click and
  release-outside synthesis, timed double clicks, and hover/roll dispatch.
  These use the OpenFL display-list hit stack, including direct roll events
  on ancestors. `PublicStageWebSmoke` exercises the shared Stage router.
- The public Stage router keeps OpenFL's drag offset in parent space and
  calculates the drop target with the dragged branch excluded. Its strict
  input stack dispatches focus changes, applies Tab traversal, and restores
  cached focus on non-desktop activation. `PublicStageTouchProbe` uses
  actual window focus and pointer transitions on Chromium, SDL, and Winit.
- Chromium forwards direct browser contacts to the same Stage hit stack.
  Each touch keeps its ID and tap target. The primary contact also generates
  the mouse sequence expected by existing listeners, including Starling.
  `PublicBrowserStageContactProbe` uses Chromium touch input to verify two
  live contacts, their local coordinates and pressure, and cancellation.
- `FlightWebWindow` keeps Flight's DOM wheel translation and supplies a
  non-passive listener that retains the original event during synchronous
  dispatch. The public Stage preserves the OpenFL 9.5.2 wheel direction and
  pixel scaling and cancels the browser default when an OpenFL wheel listener
  calls `preventDefault()`.

## Carried Stage telemetry hooks

Stage carries the OpenFL 9.5.2 profiler initialization, frame advance, and
render timing and stack hooks. The Flight Stage uses application metadata for
the profiler configuration and records display update and drawing after the
Stage `RENDER` broadcast. `NativeStageTelemetryProbe` checks metadata defaults
and overrides and records the hook sequence with a test backend.

## Carried application listener error boundary

- `Stage` installs the OpenFL 9.5.2 listener error boundary on the document's
  `LoaderInfo.uncaughtErrorEvents`. `EventDispatcher` uses it for regular and
  weak listeners without pulling the display stack into event-only builds.
  Canceling the uncaught error resumes dispatch. With handling disabled, the
  original error propagates.

## Carried display bounds and point queries

- `DisplayObject` and `DisplayObjectContainer` retain OpenFL 9.5.2's
  filter-extension unions and separate logical and render bounds. The OpenFL
  point query keeps a Sprite eligible to report its own graphics when a
  nested Sprite has already added descendants to the hit list. Flight still
  supplies geometry and world transforms.
- `DisplayObjectContainer.addChildAt` extends OpenFL 9.5.2's self-addition check
  to reject ancestor cycles before changing either display tree. It rechecks
  ancestry after the old parent dispatches removal events. If a listener makes
  the destination a descendant of the removed child, the removal completes and
  the add throws `ArgumentError` #2024. The guarded reference exercises the legal
  mutations and index validation. The Flight probe also exercises invalid cycles.
- Whole `DisplayObject.transform` assignment follows OpenFL 9.5.2's internal
  copy of the affine values and color storage. Direct `Transform.matrix` and
  `Transform.matrix3D` setters still control mutual exclusion. The guarded
  `WholeTransformAssignmentScenario` reads the destination in both builds.

## Carried desktop pointer bindings

- `lime/native/flight/desktop-input/` adds a pointer subscriber to the pinned Flight
  producer and the HashLink adapter. Both SDL and Winit use Flight's
  pointer, relative motion, and wheel ingress. The binding queues events
  and lets Haxe drain them outside the native window borrow.
- `lime/tools/flight/build-flight-desktop.mjs` applies the native overlay in a
  temporary checkout. The upstream web and npm build can still use the
  clean Flight-hx source. `NativeDesktopPointerSmoke` checks the same
  physical motion, button transitions, and wheel coordinates on both
  backends with HashLink and hxcpp.

## Carried native Scene2D root binding

- The pinned `flight_get_scene2d_root` looks up the owning scene from a
  node. `lime/native/flight/desktop-scene/` supplies the other direction, returning an
  owned Flight node handle to the display root. `FlightDesktopScene`
  pairs the root and scene lifetimes and uses Flight's scene resize function.
- `NativeDesktopPointerSmoke` paints bitmap children on that scene root
  and checks the presented pixels and pointer input on SDL and Winit. This
  covers the host and scene carrier. OpenFL display wrappers retain their
  own node handles when Flight removes the nodes from the scene. HashLink
  and hxcpp finalizers release those handles when the wrappers are collected.
- The pinned native facade exposes the render pass but omits the clear value
  constructor. The scene overlay supplies the Stage background color to the
  existing SDL and Winit render passes before either backend draws the list.

## Carried native shape commands

- `lime/native/flight/desktop-graphics/` submits retained fill, path, stroke and bitmap
  commands to Flight's native Shape. A package patch exposes the number-array
  token payload for gradients, paths, and triangles. OpenFL can use the
  generated facade directly once it exposes the matching shape appenders.
- Each drawing command crosses to the overlay in Flight's flat shape command
  buffer format and is decoded by Flight's `read_shape_command_buffer`
  (5dd82d689); the overlay's JSON wire format and token decoder are gone.
  `GraphicsCommandBench`: 3.9–4.5 µs per command on HashLink and 1.7–2.1 µs
  on hxcpp, against 6.6–7.4 and 2.8–3.2 µs with JSON, SDL and Winit alike.
  The overlay still applies OpenFL's special commands (bounds and scale9
  registration, bitmap stroke origins, elliptical arcs, per-corner radii) and
  the triangle batch binding.
- `Graphics` keeps the current stroke when a shader or blend change starts a
  new shape segment. The paint callback receives a retained node handle for
  the segment that the native renderer will draw.
- `Graphics` uses Flight's scale9 command mapper with the OpenFL owner's grid
  and the bounds of the complete drawing. The desktop bridge maps retained
  shape commands through the same Flight operation. The Stage probes check
  the fixed corner bands and scaled center using rectangle and path commands.
- Desktop scale9 copies map in one Rust call (`openfl_desktop_graphics_map_scale9`). Since Flight 211bba2d,
  Flight maps the geometry: `create_shape_scale9_mapper_from_grid` (a refused grid or scale draws the shape
  unsliced, as before) and `map_scale9_shape_commands` under one host-wide bounds state with
  `register_shape_draw_triangles`. The overlay then applies OpenFL 9.5.2's paint rules (`map_scale9_paints`:
  endpoint-mapped padded gradients, bitmap fill and stroke matrices, triangle UV basis, shader fills and quads).
  56–58 µs per 40-command mapping on HashLink and hxcpp, SDL and Winit. The Haxe remap, its
  `-D openfl_flight_desktop_scale9_haxe` flag and the export/import round trip are deleted, and with them the asks
  for a C texture-table listing and for bounds state on the C mapping (both now moot).
- **Open: nine-slice paint model.** Flight's paint mapping (`register_scale9_shape_paint_commands`) slices the
  geometry under a gradient or bitmap paint at the grid and gives each of the nine regions its own paint transform.
  OpenFL 9.5.2 (`CairoGraphics`, `CanvasGraphics`) maps one paint across the whole shape: gradient endpoints
  remapped and padded, bitmap fill matrices scaled with the fill bounds keeping the texture phase. The fixtures
  are 9.5.2 captures and fail on Flight's model (all five `StageScale9*` probes), so the 9.5.2 rules stay. There is
  no documented Flash reference for this. The common AS3 nine-slice `beginBitmapFill` technique, which relies on
  the bitmap stretching per region, suggests Flash may be per region. Open until a Flash capture of the five probe
  scenes settles it; if Flash is per region, the overlay can pass Flight's paint state instead
  (review-a7b0718d). Re-checked at Flight bb3653c7 (2026-12-22), which fixes radial fills, texture fills and
  radial strokes per region: the line-state and triangle findings in `flight-upstream.md` are still open, so the
  hybrid stays.
- **Scale9 assertion.** `openfl_desktop_graphics_explain_scale9` (behind `-D openfl_flight_desktop_scale9_explain`)
  combines Flight's `explain_scale9_shape_paint` under a paint-registered state with a census of the mapping: the
  geometry commands, `drawTriangles` commands and shader quads must all survive. Flight's explanation alone
  reported complete for shapes whose triangles the paint split had dropped. `Scale9PaintCheck` applies it in the
  five `StageScale9*` probes before they report ready.
- Triangle commands preserve authored indices, UVs, and culling while the
  scale9 copy remaps vertex positions. WebGL sends explicit-UV bitmap fills
  through Flight's Canvas rasterizer. The native rasterizer derives the
  texture transform for each face and shares the decoded bitmap across faces.
- Padded linear gradients carry OpenFL 9.5.2's endpoint mapping from
  `CanvasGraphics` and `CairoGraphics`. The browser and native command
  adapters map both endpoints and rebuild the paint matrix on the render
  copy. The browser adapter supplies Flight's string gradient options.
  `StageScale9GradientFixture` draws two gradients with opposite directions
  and samples the same border and center pixels as the guarded release.
- Browser scale9 graphics keep the original gradient transform for linear
  `REPEAT` and `REFLECT` fills and strokes. Since Flight 211bba2d (64537e7da) a skewed linear gradient's bands
  follow its matrix's y axis, so the tile matrix that `FlightWebCanvasCommands` passes to
  `createGradientPattern` keeps the paint's y axis. The Canvas rasterizer projects each
  tiled gradient through that transform with smoothing. Fills also apply the
  pattern origin translation. The native adapter maps both endpoints and pads
  the gradient, matching the guarded Cairo capture for both spread methods.
  Gradient strokes reuse the fill endpoint and radial focal mapping.
- Bitmap fills use the source and mapped fill bounds to scale their paint
  matrix and keep the source texture phase. The guarded OpenFL 9.5.2 captures
  clip nonrepeating paints on Canvas and WebGL and pad the texture edge on
  native. The Stage probes use the corresponding behavior in Flight's WebGL,
  Canvas, and native shape rendering paths.
- Bitmap strokes scale both axes of the authored matrix by the original and
  mapped endpoint extents and place the pattern relative to the drawing
  bounds. Ordinary bitmap strokes keep the authored matrix and apply the
  drawing origin during replay. The origin is refreshed after geometry
  changes, including on a copy from `Graphics.copyFrom`. Canvas clips
  nonrepeating textures and desktop rasterization follows Cairo's edge
  padding.
- Scale9 shader fills use the measured software behavior of OpenFL's
  `CanvasGraphics` and `CairoGraphics`. The retained fill keeps the first
  bitmap sampler for the render copy. That copy uses the sampler's wrap and
  filter for paths and rectangles. Canvas prepares a separate source image
  for triangles with UVs above one and uses the previous bitmap fill's
  repeat setting. Native triangles sample the shader's bitmap directly.
  `StageScale9ShaderFillProbe` compares both routes against the guarded
  reference. Native repeating nearest-neighbor triangle paints use Cairo’s
  16.16 transform rounding. The rasterizer corrects the texture phase
  at each face’s composite center and keeps Pixman’s lower-texel tie
  behavior for the quantized pixel-center coordinates.
- The software paths keep a shader quad's atlas crop and authored affine
  transform. The grid remaps the current drawing position and leaves the
  quad's size under its authored transform. The browser replays the crop
  with `drawImage`, and the native rasterizer clips the sampled bitmap to the
  transformed crop. The mapped display subtree clips quad overhang to the
  software graphics surface when the grid shrinks. The native mapped copies
  use a pixel-aligned software raster so fractional vector edges can
  blend over both solid fills and atlas pixels. `StageScale9ShaderQuadProbe`
  checks both paths. SDL’s stock quad shaders use full precision so linear
  filtering samples the raster at the intended texel centers. The native
  software replay paints each triangle
  independently at pixel centers so overlapping translucent solid faces
  composite in draw order. `StageScale9TriangleOverlapProbe` checks this
  behavior alongside the explicitly textured faces.

## Carried desktop bitmap caches and filter passes

- `lime/native/flight/desktop-filters/` sends public filter values to Flight's native Scene2D cache and
  effect runners. It bakes children before their parents, allocates texture bounds from filter
  extensions, and applies passes in array order. The adapter reuses render targets and currently
  rerasterizes active caches each frame.
- SDL encloses the fullscreen passes in Flight's GL state restoration to recover the scene vertex
  array. The desktop package also sends SDL cache quads through Flight's standard quad batch so
  filtered content receives its effective color transform and blend mode at composition.
- The public desktop Stage probe compares both runtimes and checks ordered blur and color matrix,
  bevel, convolution, glow, directional shadow, and removal inside an explicit parent cache.
- The Winit convolution shader restores the center pixel's alpha independently of the convolved
  color channels. The readback probe compares preserved and convolved alpha with an unfiltered
  control over an opaque background on SDL, Winit, and guarded and Flight Chromium.
- On SDL GL, a node whose filters read their original input (glow, drop shadow and bevel
  combines) runs all its passes as one Flight effect chain (`apply_gl_effects_to_render_texture`,
  chain inputs and named steps, Flight 29972c0c); the runner keeps the bake, padding, matrix and
  cache, and its own passes for everything Flight's custom shader effect cannot yet express
  (bitmap inputs, blend modes beyond replace, axis-specific wrap, integer uniforms,
  `openfl_TextureSize`). Winit keeps the runner's passes. Details and costs in
  [flight-upstream.md](flight-upstream.md) (B-10).
- `lime/native/flight/desktop-shape-rasterizer/` registers Flight's fallback for paths
  with bitmap or gradient paints. It uses Flight's fill and stroke paths and
  the shared desktop canvas surface. Flight still owns scene traversal,
  texture upload, and compositing. The public desktop Stage probe checks
  solid, bitmap, and gradient regions of one Shape in the presented window.

## Starling compatibility shims

- The web `LoaderContext.imageDecodingPolicy` defaults to `ON_DEMAND`.
  With `ON_LOAD`, `Loader` uses the Flight bitmap decoder and exposes the
  decoded image before `INIT` and `COMPLETE`. The npm smoke injects a
  deterministic decoded pixel and checks both completion and cancellation.
  In the browser, `system/capabilities` checks that default (`loaderContext.disabledMembersAbsent`) where the
  fixture, captured in the interpreter as a sys target, records stock 9.6.0's own sys-only field; stock's HTML5
  build has neither the field nor the shim's type.
  [Flash LoaderContext imageDecodingPolicy](https://airsdk.dev/reference/actionscript/3.0/flash/system/LoaderContext.html#imageDecodingPolicy)
- A focused Chromium replay calls the original Starling 2.8
  `BitmapTextureFactory` from the compiled demo. Its `ON_LOAD` request
  exposes the same decoded PNG pixel at `INIT` and `COMPLETE`. The demo's
  startup uses embedded assets and does not enter that byte decode path.
- The canonical `Camera` shim reports capture unavailable and returns null
  from discovery. `VideoTexture.attachCamera(null)` detaches the current
  input and leaves the borrowed NetStream playing. The Stage3D video probe
  exercises that path. The focused Starling replay also calls the original
  `Texture.fromNetStream` and `Texture.fromCamera(null)` methods because the
  demo has no video scene. The stream reports its native and scaled
  dimensions, and disposing the texture retains the borrowed media source.
  The stock OpenFL 9.5.2 SWC fails during Royale compilation of this
  fixture. [Flash Camera](https://airsdk.dev/reference/actionscript/3.0/flash/media/Camera.html)
  [Flash VideoTexture attachCamera](https://airsdk.dev/reference/actionscript/3.0/flash/display3D/textures/VideoTexture.html#attachCamera())
- `System.pauseForGCIfCollectionImminent(0)` forwards to the existing
  collection operation on supported native runtimes. The browser accepts the
  hint, as exercised by the npm smoke.
  [Flash System pauseForGCIfCollectionImminent](https://airsdk.dev/reference/actionscript/3.0/flash/system/System.html#pauseForGCIfCollectionImminent())

## Flixel 6.2.1 bitmap text layout

Flixel selects bitmap blitting for Winit's custom context. While sizing
`FlxBitmapText`, its width getter can revisit pending pixel changes before
the text bitmap has been allocated. The desktop compiler hook defers the
queued pixels through that sizing call for Flixel 6.2.1. The unmodified
FlxBitmapText demo exercises the AngelCode shadow and combining marks. Its
black mouse coordinates also exercise the default `BitmapData.draw` blend.
On HashLink, the integer blend-mode switch could treat an omitted mode as
`ADD` (zero), which left black glyphs invisible. A native BitmapData probe
checks that the default paints the tint and explicit `ADD` remains additive.

## Filter defects observed in OpenFL 9.5.2

- A short `ColorMatrixFilter.matrix` is retained as public state and the reference
  shader indexes coefficients through element 19. The Flash color matrix contract
  specifies 20 coefficients. Flight skips malformed matrices on WebGL, SDL and
  Winit. The desktop Stage check places one before a valid convolution and verifies
  the output of that convolution. [Flash ColorMatrixFilter matrix](https://airsdk.dev/reference/actionscript/3.0/flash/filters/ColorMatrixFilter.html#matrix)
- The 9.5.2 convolution shader samples a 3×3 neighborhood but never consumes
  `clamp`, `color` or `alpha`. The Flash convolution contract uses those
  values to select out-of-bounds samples. Flight follows the guarded OpenFL
  texture addressing and includes the trailing pixel in the filter cache.
  `FilterPixelCapture` compares the right edge with both clamp values.
  [Flash ConvolutionFilter clamp](https://airsdk.dev/reference/actionscript/3.0/flash/filters/ConvolutionFilter.html#clamp)
- The guarded bitmap fixture records convolution as a no-op. 9.5.2 inherits
  the base bitmap implementation. Its displacement implementation likewise
  ignores `sourceRect` and `destPoint`, and its color matrix path reads the
  receiver with swapped destination translations. Those captured bitmap
  semantics still match the adapter.
- Guarded bitmap displacement can read past the bitmap allocation at the
  extreme edges. The resulting colors vary between builds. Flight retains the
  reference's linear addressing for in-range taps and reads transparent black
  beyond the allocation.
- 9.5.2 can leave stale blur padding after a quality-only change, bevel
  padding after a type-only change, shadow pass counts after an inner or
  quality change, and glow pass counts after setters calculate from the old
  values. The guarded `filters/properties` fixture captures those sequences.
- **Flash displacement edge modes (review-77cb5449).** Guarded OpenFL 9.5.2 is
  mode-independent. Its display shader clamps every mode, and its CPU kernel
  reads transparent black past the image. Flash defines four modes for a
  displaced position outside the image:
  - `WRAP` wraps to the other side;
  - `CLAMP` repeats the edge;
  - `IGNORE` keeps the undisplaced pixel;
  - `COLOR` substitutes `color` and `alpha`.
  openfl-flight follows Flash on every path, and the guarded offsets and map
  sampling are unchanged:
  - **Stage.** The one displacement shader serves WebGL and the desktop runner's
    SDL GL and Winit WGPU passes. It applies the mode when the displaced UV
    leaves the filtered image.
  - **CPU (`BitmapData.applyFilter`).** Source taps use 2D addressing in the
    filtered region. `WRAP` and `CLAMP` address every tap. `IGNORE` and `COLOR`
    apply when the displaced position leaves the region, and a smooth neighbour
    past the edge repeats the edge.
  - **Cairo.** The compatibility path already implemented the modes.
  The guarded 9.5.2 values stay in the checks as the stock record:
  - `FilterPixelCapture`'s leading edge, 0x786048 in all four Stage cells;
  - `PublicStageWebSmoke`'s per-mode colors.
  Those checks now assert Flash's per-mode pixels. `DisplacementModesProbe`
  asserts each mode on every pixel of a full region and an offset subregion,
  horizontally and vertically, nearest and smooth, on HashLink and hxcpp. It
  fails on the 9.5.2 kernel. No guarded harness fixture changes: `filters` and
  `display` pass on HashLink, and `filters` on hxcpp and Chromium.
  [Flash DisplacementMapFilter mode](https://airsdk.dev/reference/actionscript/3.0/flash/filters/DisplacementMapFilter.html#mode)

## Carried native window geometry binding

- `lime/native/flight/desktop-window/` exposes Flight's SDL and Winit window geometry
  capabilities through C and HashLink. `FlightDesktopHost` reads the logical
  bounds and requests a resize through those capabilities. The SDL frame
  replaces its screen target when the host reports new dimensions.
- The same overlay delegates desktop URL opening to SDL's `SDL_OpenURL` on
  both window hosts. `Lib.navigateToURL` uses that path for external TextField
  hyperlinks, and the X11 text probe checks the URL passed to the opener.
- The overlay passes a straight RGBA icon to SDL or Winit. Lime supplies
  the full backing image, which matches the guarded 8.3.2 X11 icon. The
  browser uses the same backing image to update the document favicon.
- Lime's `mouseLock` goes through Flight's pointer-lock capability on SDL
  (relative mouse mode, settled in the call since 524eb196) and on Winit.
  As Lime 8.4 (#2578) there is one lock for the process: locking through a
  window moves it there and unlocking through any window releases it
  (`WindowStateTest.testUnlockingTheMouseThroughAnotherWindowUnlocksIt`).
  Winit X11 confines the pointer and subscribes to raw motion on a separate
  XInput connection. The grabbing connection can deliver the same raw event
  twice. The probe checks each full delta after the window coordinates have
  reached the edge.
- Winit X11 reads and writes the compositor's `_NET_WM_WINDOW_OPACITY`
  property. Resetting opacity to 1 removes the property.
- The overlay collects SDL and Winit file drop paths per window. Lime
  uses those UTF-8 paths on desktop. Its browser event keeps the stock
  HTML5 `FileList` payload and prevents the handled drop from navigating.
- SDL's visibility, expose, and placement notifications reach Lime in
  native event order. Winit X11 uses its own connection to observe window
  visibility and exposure events and the compositor's placement property.
  A window manager reparent can expose the window without changing its
  visibility or placement. Application activation uses SDL's background
  and foreground notifications and Winit's suspend and resume events.
  The SDL and Winit focus state comes from the window itself.
- Lime's `Window.display` and `displayMode` use the live monitor and its
  available modes. The SDL and Winit adapters select actual fullscreen
  modes and preserve Lime's cached window mode and assignment behavior.
  Single-display X11 DPI uses the physical screen measurements. Other
  configurations use the SDL content scale or Winit monitor scale where
  physical measurements are unavailable.
- When Winit reconfigures its surface, it preserves a supported alpha mode
  and lets WGPU select a mode when the driver cannot honor the requested one.
- A borrowed Winit window can provide the latest presented frame to Lime
  at its physical size. Capture retains an 8-bit GPU texture before the
  swap-chain frame is presented. Readback maps only the requested in-frame
  area, normalizes BGRA to RGBA, preserves premultiplied alpha, and leaves
  out-of-bounds pixels transparent. The probe checks a new image and backing
  size after a resize. A surface must support texture copies for this operation.
- `NativeDesktopPointerSmoke` requests a real window resize, waits for the
  reported bounds, and renders into the grown window. The X11 runner samples
  a newly exposed pixel as well as the existing content and tests pointer
  delivery on the resized surface. The probe uses scale 1.

## Carried SimpleButton interaction

- `SimpleButton` evaluates a hit state's local transform in the button's
  coordinate space. The Stage mouse router carries menu-style hover and
  release behavior without requiring an independent Flight hit test.
- Button property changes immediately refresh the Stage cursor. The web
  window translates the OpenFL values through Flight's cursor backend,
  including explicit cursor and visibility changes.

## Carried HTML and CSS parsers

- `TextField` carries OpenFL 9.5.2's `HTMLParser` and copies its text format
  ranges into Flight RichText. This handles OpenFL's paragraph, bullet,
  link, attribute, entity, and StyleSheet behavior across Haxe targets.
- `StyleSheet` carries the 9.5.2 CSS parser and retains its declaration
  parsing and style merge behavior. The at-rule scanner advances through
  `@import` and `@keyframes` matches. Reference captures cover quoted
  declarations, links, paragraph breaks, font ranges, and tab stops.
- `TextField.embedFonts` restricts family selection to loaded, registered
  embedded faces, including family style variants. A field with no matching
  embedded face leaves the glyph transparent while preserving the public text
  and format. `BrowserEmbeddedFontSmoke` loads the packaged Noto Serif face
  and checks the renderer-facing formats across registration and flag changes.
- `Font` connects registered names, style variants, and desktop file aliases
  to their loaded Flight families. Existing fields refresh their renderer formats
  after registration, including on the first measurement after a face loads.

## Native locale and user folders (carried binding removed)

- The preferred locale and the home, desktop and documents folders come from
  Flight's windowless SDL service reads (`flight_get_sdl_service_preferred_locale`,
  `flight_get_sdl_service_user_folder`, Flight c48528bd5), so they work before
  any window exists. The carried `lime/native/flight/desktop-locale` overlay is deleted.
  `Capabilities.language` uses OpenFL's language mapping and default
  globalization operations retain the full locale tag. `NativeLocaleSmoke`
  checks Chinese and Portuguese language and region on HashLink and hxcpp and
  preserves the public `LocaleID.DEFAULT` sentinel; `NativeUserFoldersProbe`
  checks the folders.
- `lime._internal.flight.NativeDesktopLocale` calls the `_fn` wrappers because the
  top-level `flight.HostSdlServices.getSdlServiceUserFolder` types its folder
  kind as `SdlServiceGamepadEventKind`.

## Carried desktop keyboard and text binding

- Lime `Window.onTextEdit` keeps native preedit text in the same queue as
  keyboard and committed text events. The bridge carries SDL's signed
  character range and converts Winit's byte range to characters. An absent
  selection uses the Lime `-1, -1` sentinel.

- `TextField` resolves auto-size when layout is needed, following the OpenFL
  9.5.2 width and right or center anchor calculation. Flight still measures
  the text. The public text probes exercise wrapping, scale, and layout changes
  with real glyph advances.

- `TextField` adapts Flight's closest insertion point to OpenFL 9.5.2's
  full-glyph hit test and keeps character bounds in unscrolled layout
  coordinates. Paragraph queries recognize CR and LF independently.
  The line queries recover empty-line offsets and heights for source breaks
  that Flight's glyph groups leave out, including the final caret line.
  Flight's shaper emits one advance per Unicode scalar. The desktop layout
  binding and browser query adapter add the UTF-16 continuation positions
  expected by character bounds and point queries. The renderer continues to
  consume the original shaped layout.
- `TextField.setSelection` carries OpenFL's 24-pixel horizontal caret steps
  and vertical viewport calculations over Flight line metrics. The scroll
  range includes the trailing caret line of an input field. The public
  text probes use a shared measured selection check for both field types.
- The native Window pointer bridge preserves the SDL wheel polarity used
  by Lime and translates Winit's Flight ingress polarity before dispatch.
  The public desktop text probe checks real wheel input, drag selection,
  and the existing OpenFL caret blink cadence and focus collapse.
- The native and browser Flight layout patches split overwide words before
  spaces and hard breaks. They measure prefixes across format boundaries and
  preserve each line's source offsets when a wrapping space loses its advance.
- Window follows OpenFL 9.5.2's two-step delivery for committed text. Stage routes
  a cancelable `TEXT_INPUT` carrying the original string. The focused TextField
  then applies Flight's restrictions and character limit and emits bubbling
  `CHANGE` for every accepted commit, including commits that leave the text
  unchanged. The guarded `TextFieldCommitProbe` covers browser and desktop.

- `lime/native/flight/desktop-keyboard` attaches to Flight's keyboard and text ingress on
  SDL and Winit. A single queue preserves the order of presses, committed text,
  composition updates, and releases through the HashLink and hxcpp ABIs.
  `NativeDesktopKeyboardSmoke` sends an X11 key and checks the press, committed
  text, and release in both backends.

- `lime/native/flight/desktop-text` creates a Flight RichText node with the native text
  host's shaper. It carries Haxe format ranges and UTF-8 strings across the
  HashLink and hxcpp ABI and uses Flight for layout, restrictions, caret and
  selection editing, and scroll geometry. Desktop clipboard operations use
  Flight's SDL clipboard capability on the window owner's thread.
- `lime/native/flight/desktop-text-canvas` supplies the canvas surfaces and live image
  resources required by Flight's own GL and WGPU RichText renderers. Flight
  shapes each run and supplies glyph outlines. The canvas uses tiny-skia to
  rasterize those outlines, fills, decoration, and selection. It fills
  rectangles as paths, including fractional-position one-pixel carets.
  The same canvas exposes a pixel surface and path conversion to a Flight
  shape rasterizer. `PublicDesktopTextProbe` checks selection, cancelable
  text input, clipboard shortcuts, and embedded-font anchor clicks through
  the public Stage on SDL and Winit with HashLink and hxcpp.

## Carried custom browser GL drawing

- `FlightWebRenderEvents` places a renderer node immediately after the
  object's visual content and before its display-list children. That node
  flushes Flight's pending batches, provides the active GL renderer
  to the OpenFL 9.5.2 event callback, and restores Flight's GL state
  before subsequent drawing. The code uses the public Flight renderer
  registry and removes the node with the final listener.
- `FlightWebBitmapCaches` schedules callback-bearing cache rebuilds at the
  compositing node. The nested Flight passes deliver the stage-space event
  matrix and the projection for the active cache target. The cache owner
  receives another callback after compositing. Chromium runs the same
  callback sequence and pixel checks as the SDL reference probe.

## Native Cairo image drawing

Cairo, pixman, FreeType and HarfBuzz are built from source, vendored in `lime/native/thirdparty` at the
commits Lime 8.4.0-rc.1 pins (Cairo 018b3424 and pixman 9cc163c9 from gitlab.freedesktop.org, user-approved
2026-12-19; FreeType 0a0221a1 and HarfBuzz c7a7457b), with Lime's file lists and configuration (`custom/`), and
linked into the Cairo binding as Lime links them (review ruling, option A, 2026-12-19). The toolkit sets
Lime's `NATIVE_TOOLKIT_HAVE_FREETYPE`, `_HARFBUZZ`, `_CAIRO` and `_PNG`: HarfBuzz shapes with FreeType's
fonts (`HAVE_FREETYPE`), FreeType's autohinter uses HarfBuzz and its colour bitmaps libpng, Cairo draws
FreeType's fonts (`CAIRO_HAS_FT_FONT`), and FreeType uses the toolkit's zlib-ng. The three runtime loaders
(`dlopen` of `libcairo`, `libfreetype` and `libharfbuzz`) are gone: the binding keeps its own ABI-compatible
declarations and fills its tables from the linked symbols, so every machine draws and shapes with the same
library. `lime-cairo` and `lime-harfbuzz` are defined on native lime-flight builds with them. Only the files
the lists build, and the headers they include, are vendored. On HashLink and hxcpp the binding links no
system Cairo, FreeType, HarfBuzz or pixman.

Cairo's configuration headers (`custom/cairo/configs/{default,linux,mac}/config.h`) now match Lime 8.4.0 final,
which defines `HAVE_CXX11_ATOMIC_PRIMITIVES` (2026-12-29). The rc.1 copies had no atomic operations, and Cairo's
fallback then waits for another thread's one-time setup of a static compositor with a loop over a plain read: the
compiler kept the read out of the loop (`_cairo_image_spans_compositor_get`: `jmp` to itself), so a thread that came
while another was setting it up spun forever. Lime's `CairoWorkerTest.testWrapperLookupsOnSeveralThreadsWhileTheCollectorFinalizes`
hit it on hxcpp: its copy of the application has four workers make their first image surfaces at once, the spinning
worker never reached a safe point, and the main thread's collection waited on it (1 hang in 20 runs). Found by sampling
each thread's instruction pointer with ptrace; the evidence is in `evidence/cairo-worker-hang/`. All other carried
native configurations match 8.4.0 final. The same case's slow runs (median 11.3 s against stock's 3.2 s, one class
built alone, 2 of 40 past its 60 s limit) were the Public Suffix List, held from startup and marked by each of the
test's back-to-back collections; read on first use, the case matches stock (40 of 40, median 3.17 s).

- `CairoImageContext` uses Cairo linked into the binding and owns an image surface and
  drawing context. It provides path, clipping and paint operations and exposes
  premultiplied RGBA bytes for Flight's native bitmap representation.
  `CairoRenderer.applyMatrix` follows OpenFL 9.5.2 for the active context and
  for a separate context supplied by the caller. `NativeCairoImageProbe`
  compares both surfaces against the guarded OpenFL and Lime capture.
- Bitmap-only native `BitmapData.draw` uses the same Cairo surface for bitmap
  children and `RENDER_CAIRO` listeners. This gives destructive operators
  access to the destination as the display list is drawn. The native bitmap
  probe compares event order, event matrices and 360 pixels against
  OpenFL 9.5.2. The Graphics variant uses Flight's existing native shape
  rasterizer for the software image before Cairo composites it. Cairo applies
  scroll offsets to the event matrices and intersects scroll rectangles
  while drawing the display list. `FlightCairoMask` carries OpenFL's Cairo
  mask path construction and emits paths from the retained Graphics
  commands. The same Cairo clip covers artwork and the callback, including
  child draws in a masked container. For an explicit color transform, the
  Cairo pass captures the source callbacks before applying Lime's native
  color lookup and premultiplication rules to the intermediate.
- Cairo Graphics draws reuse Flight's mapped scale9 shapes. The raster
  starts at a device-pixel boundary and uses the render copy's clip.
  `NativeCairoBitmapDrawProbe --scale9` compares the callback transform and
  all 480 pixels with OpenFL 9.5.2. The native Stage scale9 fixtures also
  cover textured triangles, gradient and bitmap strokes, shader fills, and
  shader quads.
- Cairo can cache vector subtrees and apply color-matrix filters to their
  rendered pixels. Cache rebuilds deliver callbacks to the owner and its
  children in the cache image, then to the owner on the destination.
  `NativeCairoCachedRenderEventProbe` checks translation reuse, descendant
  changes, a custom cache matrix, and both cached and filtered pixels. It
  also checks repeated draws of a detached subtree into BitmapData.
- The desktop bitmap binding exposes Flight's pixel version. A Cairo
  cache records these versions and carries dependencies forward when it
  composites another cache. BitmapData handle replacements also invalidate
  the recorded input. `NativeCairoBitmapCacheProbe` checks an in-place
  pixel change under two cache levels and subsequent reuse after translation.
  Software windows with older desktop packages retain the earlier scene
  fallback for cached Bitmap children.
- Software Stage redraws follow display-list invalidation and changes to
  the bitmap and mask inputs captured in the previous frame. Idle frames
  reuse the texture for presentation without dispatching Cairo render
  callbacks. `NativeCairoRedrawProbe` checks the idle cadence and the
  output after invalidation and visual changes against OpenFL 9.5.2.
  Desktop packages without bitmap version reporting keep per-frame Cairo
  drawing.
- Cairo caches apply blur, outer glow, and outer drop shadows through the
  bitmap filter operations. The blur cache uses Lime's padding, and native
  BitmapData rounds straight color channels using Lime's reciprocal
  multiplication. `NativeCairoFilterProbe` checks a blur followed by a
  color matrix, glow over translucent content, and shadows with positive
  and negative offsets in both window and BitmapData renders.
- Native `BitmapData.applyFilter` and Cairo caches call OpenFL's CPU
  `BitmapFilter.__applyFilter` hook for filters implemented by the caller.
  Cairo records their dirty revisions in the enclosing caches.
  `NativeCairoCustomFilterProbe` checks the filter output and Cairo callback
  after changing a filter inside a cached container.
- Cairo draws `SimpleButton` through its current visual state and clips
  both that visual and the button's callback with the button's mask. The
  software frame tracks changes to this private render child directly. The
  button probe compares clipped pixels and callback matrices with OpenFL
  9.5.2 and checks idle redraws.
  Buttons with `cacheAsBitmap` or a supported filter use the same Cairo
  cache as other display objects and track changes to the active state.
  `NativeCairoCachedButtonProbe` compares a masked button with OpenFL 9.5.2.
  The stock Cairo renderer ignores SimpleButton filters. The probe checks
  a color-matrix-filtered button against Flight's desktop hardware path and
  verifies callbacks in both the cache and the window.
- SimpleButton carries OpenFL's private render-parent assignment for the native
  active state. Cairo keeps the state's render matrix when another button or
  a Sprite visits it. `NativeCairoSharedButtonProbe` checks the repeated state
  callbacks, inherited placement, and translucent compositing in both cases.
- Cairo samples `Tilemap` atlases under the tilemap's bounds and display
  mask. It applies tile origins, nested transforms, source rectangles,
  individual blend and alpha settings, and the renderer's smoothing flag.
  The Cairo cache tracks tile revisions, live matrices, rectangles and color
  transforms, along with atlas bitmap revisions and rectangle counts. The
  Tilemap cache probe checks idle reuse and live changes under a cached parent.
  Desktop packages without bitmap version reporting use per-frame drawing,
  as does `openfl_always_render`. Tile color transforms use the inherited group color, affect sampled
  atlas pixels, and honor `tileColorTransformEnabled`. The colored probes
  check live edits, alpha, and smoothing through `BitmapData.draw` and compare
  Stage pixels with Flight hardware. The guarded reference covers the neutral
  Tilemap. Authored tile shaders use the regular Flight scene path.
- Cairo text draws share Flight's desktop RichText layout, glyph rasterizer,
  and caret and selection overlay through a CPU pixel binding. Cairo
  composites the field before dispatching its callback. The TextField probe
  checks field bounds, clipping, format runs and selection against OpenFL
  9.5.2. Glyph edges and selection colors follow Flight's native text
  renderer. Packages without the text raster binding use the regular Flight
  scene path for TextFields.
- `BitmapData.draw` uses Cairo for supported TextField, SimpleButton and
  Tilemap subtrees, including draws without explicit `RENDER_CAIRO` listeners.
  Their native probes verify this through the public draw method.
- Native `BitmapData.draw` also selects Cairo for visible vector artwork,
  masks, scroll rectangles and supported caches without render listeners.
  Four snapshots in `NativeCairoPlainDrawProbe` match OpenFL 9.5.2 pixels.
  The scaled vector snapshot has crisp rasterized edges in Flight and
  resampled cache edges in the stock Cairo capture.
- Native Cairo paints `DisplayObject.opaqueBackground` behind the object's
  artwork, or into the cache before applying filters. Software frames and
  caches track the public field's value so assignments also refresh an
  idle window. The background probe compares clipped shapes, transparent
  Bitmaps, and color-matrix caches against OpenFL 9.5.2.
- Native Cairo uses an implicit cache for nondefault display-object color
  transforms. It compensates for the effective transform inside each cache,
  then applies that transform to the pixels after filtering. The color
  transform probe covers masked ancestors, nested Bitmaps, TextField
  backgrounds, and color-matrix filters in both windows and `BitmapData.draw`.
- When an outer glow or drop shadow preserves the original artwork, Cairo
  applies the owner's local color transform to the preserved artwork before
  compositing. The cache's effective color transform applies to the result.
  Color transforms truncate the straight channels recovered from
  premultiplied pixels, matching Lime's native image operation. The tinted
  filter probe checks both color passes, including translucent edges.
- Cairo glow and shadow also support inner, knockout, and hidden-source
  compositing. The pass blurs the mask with the shared Lime-compatible byte
  blur and tracks live changes to filter parameters. The zero-radius mode
  fixtures match Flight hardware. The guarded OpenFL 9.5.2 fixture covers
  the neutral effect, and the offscreen probe checks that a blurred inner
  knockout glow remains within the source's coverage.
- The Cairo bevel pass uses Flight's alpha-gradient lighting and the shared
  Lime-compatible blur. Outer and full bevels reserve space on both sides
  of the source on both Cairo and the Flight hardware path. The native adapter
  reflects the snapped vertical light offset for the pinned WGPU shader's
  texture axis. `NativeCairoBevelProbe` compares Cairo and hardware pixels on
  SDL GLX, SDL EGL and Winit, including positive and negative half-pixel
  offsets, and compares the neutral bevel with guarded OpenFL 9.5.2.
- Cairo display convolution carries a 3×3 software pass with Flight's kernel
  orientation, divisor and bias. The pass uses premultiplied edge colors
  and rescales convolved RGB to the original alpha for `preserveAlpha`, as
  in the Flight WGPU pass. Cache dependencies include live kernel and
  parameter edits. `NativeCairoConvolutionProbe` checks the active pixels
  against Flight hardware, the opaque identity kernel against guarded OpenFL
  9.5.2, and alpha math through `BitmapData.draw`.
- Software displacement applies the Flight display shader's point sampling,
  map channels, and four edge modes to Cairo cache pixels. A cache tracks
  the map bitmap version, its placement, and the filter's live settings,
  including when the cache is nested. `NativeCairoDisplacementProbe` compares
  active maps with Flight's desktop hardware render and a neutral map with
  the guarded OpenFL 9.5.2 software render. Desktop packages without bitmap
  version reporting keep the existing Flight scene path for displacement.
- Native Cairo skips frameless Video surfaces, empty shader filters, and
  malformed color matrices in mixed display lists. The scene retains Cairo
  drawing and callbacks. Color-matrix caches track coefficient edits and
  changes to matrix length under cached ancestors. The mixed-content probe
  compares the final Stage pixels with guarded OpenFL 9.5.2 and checks
  `BitmapData.draw` and cache redraws.
- When Cairo is available, native software window requests expose a Cairo
  context. Bitmap and Graphics display lists draw into that context and
  Flight presents the resulting image on SDL or Winit. The software frame
  reuses its pixel buffer and texture between resizes. The
  `NativeCairoStageProbe` checks the callback matrix, the active window
  context, and the displayed pixels of a primary window and a secondary
  `NativeWindow` after independent resizes and subsequent frame changes.
  Unsupported display lists use Flight's normal scene path. Additional
  Cairo filters and drawable types remain open.

## 2026-11-16: missing-path stat returns fabricated epoch metadata

**Status:** open in the pinned Flight native host implementation; the adapter's
headless system-host path is corrected. Review requested this contract report in
`review-5b443b77`. No Flight dependency was patched.

**Versions:** Flight `d08b491294ac3717e908db471686c5155999aefb` (0.4.0),
Haxe 4.3.7, hxcpp 4.3.2, Linux x64. On interp, stat of a nonexistent path
throws; on C++, Haxe's
[`sys.FileSystem.stat`](https://github.com/HaxeFoundation/haxe/blob/4.3.7/std/cpp/_std/sys/FileSystem.hx#L38-L55)
returns a zeroed structure with epoch dates instead. The pre-fix adapter host
passed that through Flight as `{size:0, createdTime:0, modifiedTime:0,
isDirectory:false, isSymlink:false}`. `Date.fromTime(0)` correctly produces a
non-null Date. Thus the File metadata cache contained fabricated dates before
the file existed; this was not a Date conversion or cache-dirty bug.

The upstream pinned
[`LimeFileSystem.statFile`](https://github.com/flighthq/flight-hx/blob/d08b491294ac3717e908db471686c5155999aefb/src/flight/hostLime/LimeFileSystem.hx#L93-L106)
has the same unconditional `FileSystem.stat(path)` plus catch-to-null pattern,
without checking existence. This is a source-confirmed upstream host defect;
the direct runtime reproduction here used the adapter's matching headless host,
not a claim that the Lime host was independently executed. The Flight facade
[`statFile`](https://github.com/flighthq/flight-hx/blob/d08b491294ac3717e908db471686c5155999aefb/generated/flight/_FileSystem.hx#L269-L272)
delegates to the selected host; the host producer, not the pass-through facade,
must preserve the distinction between a missing entry and valid epoch metadata.
Its nullable FileStat return already permits a missing result.

**Ask:** native hosts must return null for a missing path under the legacy
null-on-missing policy, or an explicit not-found error under a future documented
error policy. Check existence before wrapping Haxe stat, and define the
disappearance/error race. Never treat all-zero timestamps or size as proof of
absence: an existing empty file with real epoch timestamps remains valid.

[`PinnedFileStatProbe`](../test/harness/probes/PinnedFileStatProbe.hx) is the
contract reproduction. It checks the raw native stat result, missing Flight
stat, initially null cached dates, cache retention after an external write,
fresh-object metadata, and Date.fromTime for an existing entry. With the pin:

```sh
haxe -cp test/harness/probes -cp src -lib flight -D openfl -D tools -D desktop -main PinnedFileStatProbe --interp
HXCPP_COMPILE_THREADS=8 haxe -cp test/harness/probes -cp src -lib flight -D openfl -D tools -D desktop -D HXCPP_CHECK_POINTER -D HXCPP_STACK_TRACE -main PinnedFileStatProbe -cpp build/test/pinned-file-stat
./build/test/pinned-file-stat/PinnedFileStatProbe
```

The corrected headless adapter passes; before the existence check, the C++
missing-Flight-stat assertion fails. The observed before/after native reductions
are `/tmp/builder-defect-probe/cpp.log` and `cpp-typed.log`. Fixing the adapter
host does not certify the upstream Lime host fixed.

**0.6.0 check:** at `e2771783be94ae973295d77cd3c178b5df74ca2d`, the public
FileSystem, FileStat, and old host types are absent from the generated externs;
the same callable contract cannot be exercised. This is **unavailable**, not
evidence of a fix or of the same runtime defect on 0.6. The existing
[FileSystem binding request](#filesystem) must require missing-path versus valid
epoch/empty-file distinction when the capability returns.

## 2026-11-16: pinned legacy Neko module stack overflow

**Status:** open; reproduced upstream independently of OpenFL.

**Dependency:** Flight `d08b491294ac3717e908db471686c5155999aefb`
(haxelib version 0.4.0), Haxe 4.3.7, Neko 2.4.1, Linux x64. Current upstream
HEAD during this audit is `e2771783be94ae973295d77cd3c178b5df74ca2d`, beyond
`81d74a4f`. HEAD 0.6.0 intentionally has no Neko backend; this report concerns
the pinned legacy implementation, not a request to restore Neko in 0.6.0.

The full Neko compare compiles, but loading the bytecode exits 1 with
`Uncaught exception - module.c(560) : Stack check failed for function scope`.
No scenario starts. A minimal program without any OpenFL import reproduces it:

```haxe
class Main {
    static function main() {
        trace(flight.ParticlesFormats);
    }
}
```

With the exact legacy checkout registered as `flight`, run:

```sh
haxe -cp /path/to/repro -lib flight -main Main -neko /tmp/flight-particles.n
neko /tmp/flight-particles.n
```

Compilation succeeds; Neko rejects the module before the trace executes. The
default Haxe DCE setting is intentional here: the regular harness must be able
to retain this facade without creating invalid bytecode.

The identical reduced program compiles and runs with Flight
`6de435ab867777a9945c7400458686ff046df9b9` on the same Haxe/Neko tools,
printing the facade's methods. An isolated haxelib registry kept this diagnostic
from changing the pinned dependency used by the harness. This establishes an
upstream regression between that baseline and the pin for the reduced program;
it does not establish that the current full adapter ever passed Neko at the
baseline (its newer Audio/Image call signatures do not compile there).

**Root cause:** the first rejected function in the original full-harness Neko
dump is generated `flight._ParticlesFormats.sectionsToDocument__libgdxParse`
(`generated/flight/_ParticlesFormats.hx:487`). The emitter's generated locals
and expression temporaries exceed Neko's per-function stack budget. Walking the
dump using Neko's opcode stack effects reaches stack depth 124 at a `Push`.
Neko defines `MAX_STACK_PER_FUNCTION` as 128 and its module validator rejects
depths at or above `128 - 4` to reserve call-info slots. In that specific dump,
the function is global 23285, starts at instruction 2409405 with one argument,
and first crosses the limit at instruction 2416447. These dump indices are
diagnostic evidence, not stable identifiers across recompilation.

The relevant VM rules are in upstream Neko `vm/vm.h` and
`vm/module.c::neko_check_stack`. The rejection is a loader validation failure,
not a thrown OpenFL exception or a recursive GameInput initializer. A pure
Flight Scene2D sprite program runs on Neko. An OpenFL Sprite program fails
with default DCE and runs with `-dce full`, consistent with unreachable retained
Flight functions exposing the problem. Full DCE was a diagnostic only; no
harness flag, skip, target replacement or dependency source patch was applied.

**Precise ask:** if the pinned legacy backend is maintained, make the generated
particle parser stack-safe under the default supported Neko compilation flags:
split the large parser/build expression into helpers or limit simultaneous
generated temporaries, then regenerate. Add a Neko module-load test retaining
the ParticlesFormats facade and the default full compatibility harness. Passing
only with full DCE is insufficient, since a consumer can legitimately retain or
call the parser. The acceptance condition is successful module loading followed
by scenario execution; fixture differences must still be reported normally.

**Adapter classification:** the former character-bounds eval abort was our cast
from OpenFL Rectangle to a nominal Flight Rectangle; the two filesystem failures
were our obsolete headless-backend callback arities after Flight added AbortSignal
parameters. Those are fixed in the adapter, not upstream gaps. The newly exposed
optional text-format and lazy GameInput issues are adapter fixes too. All 102
unchanged interp scenarios now pass at this Flight pin; that does not establish
a Neko pass or certify cpp.

## Confirmed Gaps

- **WGPU blend registry.** Flight `d342ca76e`, `f3f20685d` and `dfd3ec0ea`
  supply per-state realization registration with independent color and alpha
  components. The native filter and tile overlays register the backdrop
  replacement and `Subtract` states. The SDL adapter uses Flight's existing
  GL blend callback to set independent color and alpha factors. The remaining
  WGPU backdrop patch preserves pass state across nested effects.
  [Render re-pin](flight-repin-27d2.md#render-and-wgpu)

- **Scene2D renderer registration variance in flight-hx**: The compile migration
  against Flight `81d74a4f` found that the default Canvas and GL renderers have
  `Scene2DRenderer` signatures taking `Node2D`, while `registerRenderer` expects
  a `Renderer` accepting `Renderable`. Haxe correctly rejects passing the
  narrower callback to that broader callback slot. The failure is in Flight's
  generated registration contract, independent of OpenFL's public types.
  The adapter's existing `cast defaultCanvas*Renderer` and
  `cast defaultGl*Renderer` registrations (landed in `0020a4f`, originally
  `2b04818`) bridge this mismatch; they do not resolve the upstream type gap.

  Minimal compile-only reproduction, saved as `RendererRegistration.hx`:

  ```haxe
  import flight.Sdk.*;
  import flight.types.RenderState;

  class RendererRegistration {
      static function register(state:RenderState):Void {
          registerRenderer(state, SpriteKind, defaultCanvasSpriteRenderer);
          registerRenderer(state, ShapeKind, defaultGlShapeRenderer);
      }
      static function main():Void {}
  }
  ```

  Run `haxe -cp . -lib flight -main RendererRegistration --interp --no-output`.
  No render surface, OpenFL dependency, or runtime initialization is needed.
  Expected: Flight's default Scene2D renderers register without consumer casts.
  Observed in the prior `81d74a4f` migration: `Node2D`/`Renderable` callback
  incompatibility. The reduced snippet still needs execution in a provisioned
  toolchain; this session has no Haxe or Flight checkout and makes no claim
  that the issue persists at current Flight HEAD.

  **Exact upstream ask:** expose a type-safe Scene2D registration path in the
  generated Haxe facade, or adapt each default Scene2D renderer to the general
  registration callback inside Flight with the appropriate node-kind check.
  Preserve the narrower renderer's `Node2D` requirement; do not simply widen
  its declaration to `Renderable` without validating/narrowing the node.
  Acceptance: register Sprite, Shape, TextLabel, and RichText default renderers
  for both Canvas and GL without consumer casts, and compile on interp, Neko,
  JavaScript, and C++. Once shipped, remove the matching registration casts
  from `src/openfl/display/Window.hx` and
  `src/openfl/display/BitmapData.hx` and rerun Lime and Lime+Cairo builds.

- **Bitmap explicit dispose/release**: OpenFL's `BitmapData.dispose()` explicitly
  frees pixel storage and sets width/height to 0. Flight's `flight.Bitmap` has no
  public explicit release API — disposal relies on GC collecting the handle.
  Workaround: drop the reference and let GC handle it. Impact: apps that allocate
  many large bitmaps and dispose them in a tight loop may see higher peak memory.

- **Image decoding in Loader.loadBytes**: The desktop loader uses the shared
  native image codecs and publishes a Bitmap through `contentLoaderInfo.content`.
  OpenFL 9.5.2 attaches an empty Bitmap and dispatches `complete` when the
  Lime decoder returns no image. The desktop adapter preserves that behavior.
  The interpreter fallback has no synchronous image decoder.

- **Application event-error boundary**: OpenFL routes listener failures through
  private Stage and application internals. Flight exposes no corresponding
  public application-level error handler, so adapter event listeners currently
  propagate thrown errors to their caller.

- **Custom render-event lifecycle.** The browser and native SDL OpenGL routes
  use Flight node renderers to dispatch `RenderEvent` inside the display-list
  pass. The SDL bridge exposes the current GL context, flushes queued drawing,
  and restores Flight's GL state around the listener. SDL custom drawing uses
  Flight's program compiler and bitmap texture cache for `OpenGLRenderer` shader
  helpers. `NativeRenderShaderProbe` compares the shader output with OpenFL 9.5.2.
  SDL builds a cache with render listeners at its draw position. The subtree
  receives callbacks on a rebuild, and the owner receives a callback after
  compositing. `NativeCachedRenderEventProbe` covers those passes and verifies
  that cache draws keep stage-space event matrices and use the offscreen
  projection. Hardware Winit windows use WGPU. Software windows dispatch
  `RENDER_CAIRO` while drawing supported display lists as described under
  Native Cairo image drawing.

- **Touch maximums and gesture recognition**: Flight Platform reports whether
  a host is touch-capable and Flight Input exposes typed pointer contacts, but
  neither API publishes a hardware maximum-contact count or recognizes the
  OpenFL gesture catalog.

- **Mouse-derived touch**: Stage carries the OpenFL touch event order for
  primary mouse drags while `Multitouch.inputMode` is `TOUCH_POINT`.
  Browser, SDL, and Winit all use the Stage mouse hit stack to route the
  synthetic contact. The adapter keeps the mouse stream available for
  listeners that use mouse events and ends the contact if the host cancels it.

- **Direct desktop touch**: The shared SDL and Winit pointer queue carries
  contact IDs, positions, dimensions and pressure to OpenFL Stage. Stage
  follows Lime's backing-pixel rounding, treats the first new native contact
  as primary, and keeps delivering native contacts in `MultitouchInputMode.NONE`.
  SDL's touch-generated mouse events remain available to both facades and
  skip the Stage path that derives touch from a physical mouse press.

- **Input-triggered drawing**: The Window adapter uses the existing Flight
  render path when an OpenFL input listener requests `updateAfterEvent()`.
  Stage finishes event propagation before drawing and advances its timeline
  on the regular frame schedule.

- **Desktop system cursors**: Stage resolves the cursor from the mouse-down
  target, the hit stack, or the explicit `Mouse.cursor`. The native Window
  bridge uses SDL's system cursors and Winit's window cursor API for the
  selected shape and visibility. The SDL binding owns its cursor handles
  until the desktop window closes.

- Flight's native pointer ingress lacks window crossing signals. SDL and
  Winit add cursor enter and leave to the shared desktop input queue in
  order with motion and button events. Lime emits `onEnter` and `onLeave`
  from that queue or from the browser's mouse boundary events.

- **Stage layout**: Stage carries OpenFL's logical viewport alignment and
  fullscreen source-rectangle transforms. It passes the resulting matrix to
  Flight's scene renderer and uses the inverse for host input coordinates.

- **Scale9 triangle texture coordinates**: OpenFL's Canvas and Cairo paths use
  the original graphics bounds as the texture coordinate basis when any U or V
  exceeds one. The [OpenFL web bridge](../src/openfl/display/Graphics.hx) passes
  those dimensions to the [Flight Canvas renderer](../scripts/flight-canvas-triangles-web.patch),
  which tiles a temporary surface through the original fill pattern. The
  [desktop mapper](../lime/native/flight/desktop-graphics/openfl_desktop_graphics.rs) converts
  the UVs to Flight's bitmap-size basis while retaining the native repeat and
  pad behavior. The authored commands still serve hit tests and bounds.
  The [native raster callback](../lime/native/flight/desktop-shape-rasterizer/openfl_desktop_shape_rasterizer.rs)
  applies the Cairo nearest-texel convention and pixel-center coverage to
  explicitly textured faces. The Stage fixture compares exact-boundary UVs
  and translucent shared edges with guarded Cairo output.

- **Native gamepad attachment**: `lime/native/flight/desktop-gamepad` subscribes to Flight's
  SDL controller service for both window hosts. The HashLink and hxcpp bridge
  forwards names, connection changes, six axes (including analog triggers),
  and digital button transitions through `GameInput`. `isSupported` is always
  `true` on the non-Flash implementation, matching OpenFL 9.5.2. Sample
  caching preserves its 9.5.2 no-data behavior.

- **Per-object interaction metadata**: Flight does not expose per-node
  equivalents for OpenFL's `doubleClickEnabled`, context-menu metadata, or
  soft-keyboard input area.

- **Raw Context3D command model**: Flight's public GL surface exposes
  `beginGlRenderPass()` and `endGlRenderPass()`, but no active-state callback or
  immediate-mode API that maps OpenFL's AGAL programs and registers, separate
  vertex/index buffers, GPU state setters, arbitrary indexed draw calls, and
  `present()` lifecycle. `withGlRenderState()` and `drawGlFullscreenPass()` are
  not available on the public generated facade; even if exposed, the fullscreen
  helper would not represent `drawTriangles()`.

- **Context3D texture bridges**: Flight has no adapter for compressed ATF,
  `ByteArray`/typed-array uploads, arbitrary mip levels, render-target textures,
  or `VideoTexture`. BitmapData uploads at the base mip and hardware-only
  `BitmapData.fromTexture()` aliases are supported; cross-context readback is
  not.

### Original Context3D public-surface audit

The original audit recorded the missing resource and command primitives in the
pinned facade. The [carried Stage3D implementation](#carried-openfl-stage3d-implementation)
now owns programs, buffers, texture uploads, back buffers, and the command
state used by the public WebGL and SDL GL routes. The [public desktop
Stage probe](../test/flight-app/PublicDesktopStageProbe.hx) covers SDL
Context3D composition, readback and bitmap texture upload. The [Stage3D
composition probe](../test/harness/probes/Stage3DCompositionProbe.hx) covers
browser render-to-texture and display-list interleaving. The original facade
findings are historical. Remaining edge cases and WGPU work belong to the
[owner-ranked compatibility queue](remaining-work.md).

`setFillMode` is not part of the OpenFL 9.5.2 `Context3D` public surface, so the
adapter does not add a new method for it.

- **Synchronous BitmapData image construction**: Flight's native PNG and JPEG
  providers complete on the calling thread. The repository C bridge captures
  that completion before returning to HashLink or hxcpp. `BitmapData` uses
  the native bridge for its bytes, Base64 and local-path factories, and keeps
  OpenFL's synchronous HTML5 result. `BitmapDataFactoryProbe` checks
  round-trip PNG pixels through all three public factories on guarded OpenFL
  HashLink and Flight HashLink and hxcpp. A missing path returns null.

- **BitmapData threshold**: The compatibility loop compares unsigned RGBA
  after masking the source channels and walks the clipped source region in
  row order. Overlapping source and destination regions on one bitmap see
  earlier writes. `BitmapThresholdProbe` checks those results, negative and
  fractional origins, and the replaced-pixel count.

- **BitmapData region copying**: `BitmapData.copyPixels` applies the OpenFL
  source and destination clipping before passing the resulting region to
  Flight. The mask starts at the clipped source plus the supplied alpha
  point. Partial copies into opaque images composite the effective source
  alpha over the destination, while the full-image data path preserves
  stored pixels. `BitmapCopyPixelsProbe` checks these behaviors and self-overlap.
  The alpha mask is Flight's `combine_bitmap_alpha_mask` (a73ec129) on the
  straight source copy, on native and the web route. Its `(a * m + 127) / 255`
  equals OpenFL's `Math.round(a * m / 255)` for every byte pair, since a
  product over 255 is never a half. The premultiplied composite and the
  straight and premultiplied transfers stay in `lime/native/flight/desktop-bitmap`: they
  keep Lime 8.3.2's conversions (premultiply by `ceil(a * 65536 / 255) >> 16`,
  unpremultiply by `round(c * 255 / a)`) that the 9.5.2 fixtures were captured
  with. Flight's `composite_premultiplied_bitmap_region` and
  `copy_bitmap_region_with_alpha` round to nearest, as Lime 8.4's `RGBA` now
  does. Over every byte pair they differ from the overlay on 31,770 of 65,536
  premultiply pairs, 28 unpremultiply pairs, and 535,147,044 of 1,082,146,816
  translucent composites (up to 2 levels; 1 level over opaque destinations).

- **BitmapData stage geometry**: `BitmapBufferGeometry` carries the reference
  quad and scale-nine layout, including the single-axis variants. BitmapData
  creates and caches these buffers through the public Context3D buffer API.
  When `openfl_power_of_two` is enabled, BitmapData uploads the same
  premultiplied pixels with transparent padding to the next power of two
  for each axis. The logical texture dimensions and the texture identity
  remain stable. The texture probe reads the padded region from the GPU.
  The browser Stage3D composition smoke draws the uploaded grid and checks
  cache reuse. OpenFL 9.5.2 hands Cairo the bitmap's own BGRA buffer, so
  `getSurface` returns the same surface each time and writes on either side
  are visible to the other after a flush. Flight stores packed RGBA, and
  no Cairo format can address that byte order. With lime-flight,
  [BitmapCairoView](../src/openfl/display/_internal/BitmapCairoView.hx)
  keeps a retained ARGB32 surface and exchanges pixels with the Flight
  bitmap. The shared [CairoImageContext](../lime/src/lime/_internal/flight/CairoImageContext.hx)
  runs the exchange after a flush, before Cairo uses the surface as a source,
  mask or drawing target, and BitmapData runs it in `getSurface` and before
  a texture upload. Each side receives the pixels the other changed since the
  last exchange. If both changed the same pixel, the Cairo write wins.
  Pixels written through Cairo raise the Flight bitmap version, so textures
  re-upload them; OpenFL 9.5.2 does not bump the image version for them.
  An opaque BitmapData keeps opaque alpha after a Cairo write. The
  [shared surface probe](../test/harness/probes/CairoSharedSurfaceProbe.hx)
  matches guarded OpenFL 9.5.2 with Lime 8.3.2 HashLink on every value.
  With real Lime 8.3.2, `getSurface` still returns an independent snapshot
  (`CairoStorageProbe`). openfl-flight's native desktop build does not
  compile against real Lime, so that frozen path is not extended. A Flight
  bitmap that could store Cairo's byte order would remove the copy
  ([upstream ask](flight-upstream.md#bitmap-storage-in-cairo-byte-order)).

- **BitmapData palette map**: OpenFL 9.5.2 sums full packed ARGB table
  entries, while Flight maps individual channels. The adapter carries the
  reference summation over the public pixel snapshot and write operations.
  The `display/bitmap-data` fixture checks contributions that carry between
  channels.

- **Remaining BitmapData semantic adapters**: Flight's effect-only shadow,
  glow, bevel, and displacement primitives do not directly preserve OpenFL's
  source composition, offsets, knockout, bounds, and convolution fill-edge
  rules. The supported CPU filters follow the observed OpenFL 9.5.2 behavior
  where the supplied source is validated and the destination is sampled.
  The reference fixture covers this with distinct bitmaps and a color matrix.
  Display-object drawing still needs the portable rasterization bridge below,
  and JPEG XR has no Flight encoder.

- **BitmapData stack blur and original-pixel composition**. `BitmapFilterBlur`
  preserves the fixed-point rolling filter, clipped-copy layout, and channel
  quantization observed in the Lime 8.3.2 image path. Browser results keep
  straight-alpha bytes and use Canvas for the preserve-object step. Native
  results use the measured Lime premultiplication and Cairo source-over math.
  The interpreter captures the effect pixels alone. These CPU operations are
  separate from the Flight GPU passes for display-object filters.

- **Shareable ByteArray atomics**: OpenFL's Flash-only
  `atomicCompareAndSwapIntAt` and `atomicCompareAndSwapLength` require a
  shareable byte buffer with atomic integer and length mutation. The generated
  Flight facade and `haxe.io.Bytes` expose no shareable atomic byte-storage
  primitive, so these APIs remain Flash-only rather than pretending that an
  ordinary resize or read/write is atomic.

- **ByteArray indexed access** uses the npm prototype chain so Royale can
  read and write numeric properties directly, including on ByteArray
  subclasses. Sparse indexed writes grow the logical length and leave the
  stream position intact. Starling reads vertex alpha through this API.

- **ByteArray UTF-8 compatibility**: OpenFL
  `ByteArray.readUTFBytes` and `writeUTFBytes` require conversion between UTF-8
  and raw bytes. Flight 0.6 exposes `flight.Encoding.encodeUtf8` and
  `decodeUtf8`. ByteArray retains `haxe.io.Bytes` to preserve OpenFL behavior.
  In JavaScript, `readUTFBytes` consumes its requested span and terminates the
  string at an embedded NUL. Flight retains embedded NULs and substitutes
  replacement characters for malformed byte sequences.

- **Object wire formats**: `ByteArray` carries OpenFL 9.5.2's AMF0 and AMF3
  readers, writers, and value conversions from `openfl.utils._internal.format`.
  Flight has no AMF codec. The adapter shares the alias registry with `Lib`
  through `openfl.net._internal.ClassAliases` so ByteArray consumers can compile
  without the display stack. AMF reads consume one value from the logical byte
  range at `position`. The OpenFL 9.5.2 AMF0 writer counts characters in
  string lengths and can misencode multibyte UTF-8. The reference `Socket`
  handles HXSF. A future Flight AMF codec would need compatible wire data,
  alias and externalizable hooks, and the number of bytes consumed.

- **Lime asset manifest format**: Both facades use the shared
  `lime._internal.flight.AssetManifestCodec` for Lime 8.3.2's JSON envelope, version 2
  Haxe-serialized assets, version 3 asset arrays, and `.bundle` path handling.
  Each facade loads the bytes through its existing APIs. The native synchronous
  path uses the Haxe filesystem.

- **Lime asset bundles and cache**: `AssetBundle` uses Haxe ZIP reading and
  raw DEFLATE to extract its stored and compressed entries. The native facade
  preserves Lime's null value for empty compressed entries. `AssetCache` and
  `AssetType` preserve Lime's typed cache, prefix clearing and build version.

- **Lime byte compression**: `Bytes` uses the Flight encoders and decoders
  for raw DEFLATE, zlib and LZMA on desktop and the browser. The OpenFL and
  Lime facades share the Flight buffer conversions and ownership rules.
  Gzip wraps Flight's raw DEFLATE output and validates the header and trailer
  with Haxe's CRC-32 and raw inflater. Eval uses Haxe for DEFLATE and zlib.

- **Lime byte loading**: Browser and native HTTP reads use the Lime request
  facade over the shared Flight transports. Native file loading strips query
  parameters and expands home-relative paths before reading. Native pointer
  copies support the Lime address form and the Flight byte-backed pointer.

- **Lime URI parsing**: `URIParser` carries Lime 8.3.2's URI splitting and
  ordered query parsing, including duplicate keys and encoded query values.

- **Lime window placement**: The Lime facade uses the existing desktop window
  commands for focus and position. Native position changes reach both the
  window event and the primary application callback. Browser position values
  are logical and the facade exposes the caller's original element.
  Both desktop facades share the same native size limits. Lime exposes
  resizability and decoration through the desktop commands, and clamps
  programmatic browser resizes. The Lime `maxWidth` setter updates the maximum
  width. The pinned implementation incorrectly calls `setMinSize` there.

- **Standalone Lime desktop windows**: `Application.createWindow` and `exec`
  use the same physical Flight windows, input queues and SDL services as the
  coupled OpenFL path. The SDL path selects each window's GL context before
  dispatching render callbacks and presents afterward. Winit shares its event
  loop across the native windows and exposes a custom context. Standalone
  Cairo presentation, native IME rectangles and HiDPI window scaling remain open.

- **Lime system identity**: Desktop platform and device metadata use the OS
  facilities behind the pinned Lime fields. Linux reads the distribution's
  `os-release` data when `lsb_release` is unavailable. Pinned Lime returns
  null in that case. The Linux device fields retain Lime's DMI file mapping.

- **Lime window state.** The maximize and minimize properties use the shared desktop
  commands and report requested state across both facades. Browser setters
  return false as in stock Lime. Window-manager transitions still need a
  native event feed.

- **Lime asset libraries and preloading**: Lime's asset registry, standard and
  packed libraries, and preloader retain the 8.3.2 asset lookup, progress and
  loading contracts. Text loading uses the existing Lime Bytes transport.
  Both facades register embedded font bytes on the shared Flight host. The
  Lime asset font loader reads native SFNT metrics and embeds `@:font` resources
  directly. Native glyph lookup reads the SFNT character map and returns Lime's
  missing-glyph index. Browser Lime retains its native-glyph sentinels and
  returns null for glyph metrics and rendered glyphs, matching Lime without
  CFFI. On native targets each Lime `Font` keeps its own FreeType face, with
  its own FreeType library, as Lime's native font does: `Font.src` is that face
  ([NativeFreeTypeFont](../lime/src/lime/_internal/flight/CairoImageContext.hx)), and its
  size, its variation's design coordinates (`setVariation()`, which also sets
  `isBold` and `isItalic` from the weight, italic and slant axes) and its stem
  darkening (`stemDarkening`, `stemDarkeningParameters`, set as FreeType
  properties on the font's library) are the font's state. `HBFTFont` and
  `CairoFTFontFace` are made over the same face, sharing it by reference count,
  so `HBFTFont.changed()` takes up a size `Font.__setSize()` gave, and Cairo
  is given the face's coordinates as its font options' variations when a
  context takes the face or a size, as Lime does (#2562), since Cairo restores
  its own copy of them for each glyph it loads. FreeType reads the font, so
  fonts that aren't SFNT, such as BDF, open, are named by FreeType's family
  name and find glyphs through FreeType's character map; an SFNT font keeps the
  name table's full name, its own metrics tables and the SFNT character map,
  and only an SFNT font is registered with Flight for drawing. Glyph metrics
  are at the size the face was last given. `renderGlyph()` gives the three
  shifted grayscale samples of Lime's FreeType build in RGBA, and a font's own
  bitmaps (1-bit, grey, LCD, BGRA) as they are; `renderGlyphWithLoadFlags()`
  renders at a DPI, with FreeType load flags (rendered normally, or in the
  load target's mode with `FT_LOAD_RENDER`) and a subpixel shift, as Lime 8.4
  does. `Font.decompose` and `decomposeUnhinted` traverse the selected charmap
  with the autohinter or with no hinting and report glyph metrics, relative
  path commands, indexed kerning pairs, and a null style name for a font with
  none (#2596); on HashLink the arrays are native ones, as Lime's binding gives
  them. Both native targets use the same outline decoder. Guarded Lime hxcpp
  and Flight produce identical Noto Serif and DejaVu Sans records when they
  use the same FreeType build. `Font.renderGlyphs` supplies an 8-bit shared
  glyph atlas using the alpha channel from each raster. Stock 8.3 read those
  RGBA records with a one-byte stride, which misread the next glyph's
  metadata, and its HashLink binding gave no atlas, which lime-flight keeps
  for Lime 8.3 on HashLink.
  `Font.fromFile()` takes a face index of a collection (Lime 8.4).
  `Font.fromSystem()`, `fromSystemFallback()` and `getSystemFontNames()` carry
  Lime 8.4's `SystemFonts` for Linux: fontconfig, loaded with `dlopen` when
  first asked for, so nothing links it
  ([openfl_system_fonts_impl.h](../lime/native/cairo/openfl_system_fonts_impl.h)).
  Lime 8.4's DirectWrite (Windows) and Core Text (macOS, iOS) lookups and its
  Android font list are not carried yet; those targets find no system font.
  HarfBuzz under Lime 8.4 reads `HBFont.ppem` with `hb_font_get_ppem`, gives
  -1 from `glyphFromString()` for text that names no glyph, and gives
  `HBBlob.dataWritable` as `hb_blob_get_data_writable` does: none once the blob
  is immutable, and a copy of data given read-only, which the blob then reads.
  Under Lime 8.3 they keep 8.3's answers (the scale, 0, and the read data).
  `HB.shape()` under Lime 8.4 gives its `HBFeature`s (tag, value, start and
  end, -1 for the buffer's end) to `hb_shape` as feature records, leaving out a
  feature with no tag, as Lime 8.4 does; Lime 8.3's native bindings read the
  array as doubles and crashed on a non-empty one (#2598), and under Lime 8.3
  `HBFeature` keeps 8.3's empty class and features are not applied.
  `UTF8String` under Lime 8.4 is Lime 8.4's abstract over `UnicodeString` on
  targets where strings are indexed by code point (`indexOf("")`, `split("")`
  by code point, comparison by code point); Lime 8.3 gave `UnicodeString`.
  Lime's HarfBuzz layout interfaces remain open.
  Glyph lookup uses Haxe's Unicode iterator. For example, DejaVu Sans U+1F600
  resolves to glyph 5857. Lime 8.3.2's native UTF-8 parser rejects that valid
  sequence and omits it from the glyph list.

- **SWF-specific loader metadata and sandboxes**: The portable image loader
  matches 9.5.2 in leaving SWF sandbox relationships unsupported and using
  defaults for image loads. The executable OpenFL 9.5.2 npm runtime
  `lib/_gen/openfl/display/LoaderInfo.js` initializes `childAllowsParent`
  and carries no SWF sandbox loader or bridge logic. The browser SWFLite
  bundle path is covered separately by NyanCat and UsingSWFAssets in the
  [Flight app gate](../test/flight-app/gate.sh).

- **URLLoader/URLStream cancellation, chunks, and early response metadata**:
  The browser Flight ESM adapter passes its abort signal to `sendNetRequest`.
  `URLLoader.close()` cancels the request in that build, and `URLStream.close()`
  closes its internal loader. The legacy adapter suppresses stale callbacks.
  Flight internally reads response streams and emits counts. Portable OpenFL
  9.5.2 also publishes the binary body only when the request completes.
  `URLStream` makes that body available with a final `0/0` progress event
  before `complete`. It forwards progress, completion and error, matching
  the listener set of the 9.5.2 implementation. `URLLoader` sends both HTTP
  status events after the body arrives, matching the portable 9.5.2 event
  order. The current native Flight
  package exposes the HTTP host in Haxe. Sending requests through that host
  still needs the native C completion and request bindings in the Haxe facade.
  Native HashLink and hxcpp builds share one HTTP transport,
  `lime._internal.flight.NativeURLRequest`, on the vendored curl that Lime 8.4's native
  `HTTPRequest` is built on (review ruling, 2026-12-19). It replaced Haxe's
  `sys.Http`, which misread chunk extensions and trailers, took a 1xx interim
  response as the response, split a header value at its first colon when no
  space followed, and reported no upload progress. Each hop is one curl easy
  handle, driven by a multi loop on the worker so progress and cancellation stay
  live. Curl reads HTTP/1.1, decodes gzip and deflate bodies (`ACCEPT_ENCODING`),
  takes proxies from the environment (`http_proxy`, `https_proxy`, `no_proxy`),
  and checks TLS with Lime's certificate handling: the platform's roots and
  Lime's bundled ones. The host keeps its own redirect loop, so its cookie jar
  (with Public Suffix List scoping), the credential rule and the method rule
  apply at every hop. A 303, or a 301 or 302 after a POST, follows with GET and
  leaves the content headers behind, as Fetch does. Credentials in the URL are
  sent as Basic authorization, as XMLHttpRequest and curl send them, and go only
  to the initial origin: openfl-flight drops them once a redirect leaves it, as
  Fetch does, and lime-flight asks for curl's rule, which sends them again on a
  redirect back. `Content-Length` goes with any content, even none. A header
  section cut off before its empty line is an error, as in browsers, where curl
  alone would give an empty body. A gzip body is given decoded, while
  `bytesLoaded` and `bytesTotal` count the bytes received against
  `Content-Length`, as a browser's XMLHttpRequest progress counts them; the last
  progress event has them equal. URLLoader drops a leading UTF-8 byte order
  mark from text, as Flash and the browser's decoding do.
  `NativeURLLoaderWireProbe` checks each of these, and HTTPS with an untrusted
  and a trusted certificate, against byte-exact responses on HashLink and hxcpp. The Flight
  desktop host dispatches worker callbacks on its owning thread. This
  transport and its process-wide session cookie store are migration
  candidates for Flight's Haxe request bindings. Native `manageCookies`
  applies cookie domain, path, expiry and secure matching. Explicit
  `Cookie` headers take precedence. Native domain-cookie scoping uses a bundled
  Public Suffix List snapshot dated 2025-03-28 with ICANN and private rules,
  wildcard rules, exceptions, and internationalized A-labels (9,751 rules, read on the first domain check: held
  from startup, the map was marked by every hxcpp garbage collection in every application, and made Lime's
  `CairoWorkerTest`, which collects back to back, three to four times slower than stock). `NativeCookiePublicSuffixSmoke`
  checks rejection at a public suffix and the host-only rule for an exact
  public-suffix origin. [RFC 6265](https://www.rfc-editor.org/rfc/rfc6265.html#section-5)

  Lime's generic `HTTPRequest` uses that native worker and cookie store on
  HashLink and hxcpp and sends requests through Flight Net in web builds.
  Both typed request variants implement Lime's common request interface.
  The Lime layer supplies the fallback upload content type and native
  User-Agent, and publishes status, headers and the Future. Browser text
  responses honor the response charset and Unicode byte-order mark. Binary
  responses use the original bytes. Browser aborts and timeouts publish
  status zero with empty text or null binary data, matching Lime. Legacy
  targets use Haxe HTTP.

- **SharedObject quota prompts and remote synchronization**: Flight Preferences
  backs persistent local shared objects on the web and through the shared
  desktop services on SDL and Winit. Legacy Lime and Clay hosts use Flight
  Storage. Headless targets keep an adapter-local process copy. A rejected
  host write returns OpenFL's `PENDING` status while retaining a process-local
  copy. Flight has no
  equivalent of Flash Player's quota-increase dialog, `minDiskSpace`
  reservation, or `NetStatusEvent` result after a pending flush. Flight also
  has no remote shared-object protocol for `connect`, `send`, `setDirty`, or
  synchronization; those methods match the portable 9.5.2 unsupported remote contract and `getRemote`
  returns `null` like OpenFL 9.5.2's unsupported implementation.

- **Raw TCP flight-hx binding on native hosts**: The upstream Flight update
  reports a raw TCP `SocketBackend` in `@flighthq/socket`, but the refreshed
  generated `flight.Socket` facade still exposes the WebSocket-shaped
  `SocketOptions` (`url`, protocols, and binary type) and no raw TCP factory or
  endpoint options. Flight currently backs HTML5 WebSocket connection events,
  binary messages, closure, errors, and buffered sends. OpenFL `Socket`
  therefore retains its Haxe system transport with timer-driven polling for
  native raw TCP until flight-hx exposes the new backend and a maintained
  native host installs it.

- **UDP datagram sockets**: Flight Socket accepts a WebSocket URL and exposes a
  connection-oriented message channel. It has no UDP endpoint, local bind,
  `sendTo`/`readFrom`, peer-address metadata, or datagram delivery semantics.
  `DatagramSocket` retains OpenFL's `sys.net.UdpSocket` transport. The
  Flight desktop loop owns receive polling on HashLink and hxcpp. The
  type is unavailable on HTML5.

- **DNS resolution**. OpenFL queries configured name servers through
  Haxe's sys TCP socket. It parses DNS resource records and dispatches the
  result or error on the original thread. Flight's native socket facade
  currently has no DNS lookup operation.

- **XMLSocket servers on HTML5**: Browsers can expose only Flight's framed
  WebSocket transport, not the raw TCP stream required by a traditional
  XMLSocket daemon. HTML5 therefore requires a WebSocket-capable endpoint or
  bridge; native targets use the Haxe system transport.

- **Authored StaticText** uses the private `Graphics` path from OpenFL 9.5.2 for
  glyph outlines and bounds. `StaticTextDisplayProbe` draws authored geometry
  through Cairo, SDL and Winit hardware rendering, Chromium, and
  `BitmapData.draw`. The same outlines clip artwork when used as a mask.
  The browser also keeps the Flight `TextLabel` path for the
  private string hook. Importing glyph outlines and positions from SWF assets
  remains open.

- **Graphics shader paints** use Flight's tessellated shape mesh pass in the
  browser. The GLSL adapter maps the built-in OpenFL attributes to Flight's
  mesh and translates custom legacy attributes to WebGL 2 inputs. The
  browser binds constant or buffered float attributes, uses integer uploads
  for scalar bool and int uniforms, and binds bitmap samplers to separate
  texture units. Chromium verifies custom vertex offsets, two bitmap inputs
  with matrix sampling, and cache invalidation when either bitmap changes.
  Textured `Graphics.drawQuads` keeps separate destination positions and
  atlas coordinates in the browser mesh. Four vertices per source slot
  preserve shader attribute alignment when indices are skipped. Chromium
  checks bitmap and shader fills, atlas selection, and copied Graphics. SDL
  uses the same GLSL adapter for Flight shape fills and retains bitmap
  references when copying a paint. Winit translates the same GLSL through
  Naga, binds the indexed geometry and reflected vertex inputs, and submits
  the paint through the active Flight WGPU render pass. The public desktop
  Stage probe checks the displaced, two-sampler fill after clearing its
  source shape. The atlas probe checks skipped quad indices, a bool uniform,
  interpolated coverage, and premultiplied sampling on SDL and Winit.

- **Typed Graphics commands**: Graphics retains the OpenFL 9.5.2 type and
  argument streams, copy-on-write storage, and reader views. Its cached
  record projection serves the Flight mask, scale-nine and bitmap capture
  adapters. The shader command retains the paint and matrix while Flight
  owns compiled shader resources.

- **Graphics stroke bounds**: Graphics accumulates compatibility padding
  with each command, including the larger miter allowance and the reference
  line endpoint expansion. The geometry continues to render through Flight.
  A later line style affects the bounds of later commands. The bounds probe
  compares signed primitives and curve extrema on native and browser hosts.

- **Native Graphics mesh consumption**: The SDL and Winit shape renderers
  report submitted meshes to the current OpenFL window frame. A successful
  present clears the hardware flag for the submitted Graphics revision.
  Detached and hidden shapes retain their flags.

- **Native Graphics fallback sizing**: The OpenFL overlay measures the
  transformed shape and adds one extra pixel to size the required region. It
  supplies the resulting layout through the GL and WGPU raster callback. When a
  raster outgrows its backing, the replacement reserves 25% above each required
  dimension. A later smaller raster can reuse that backing. Required size
  and backing size are separate so an edit within the reserved area redraws
  without reallocating. The render result distinguishes a raster submission
  or a valid empty raster from a skipped draw. After presentation, the frame
  clears the software and hardware flags for the matching Graphics revision.

- **Graphics command-level blend modes**: The browser adapter starts a Flight
  Shape segment when the blend mode changes, carries active fill and line
  styles forward and preserves segment order. Chromium verifies normal, add,
  and normal as consecutive operations, including copied and cleared Graphics.
  Exact behavior for a contour crossing an override, destination-reading blend
  modes and native segment rendering still need coverage.

- **Graphics batches and FlxInvaders frame timing**. Flight 0.7.0
  `TriangleBatch` draws eligible ordered fills on SDL GL and WebGL, and
  `QuadBatch` expands the textured quads for the existing OpenFL shader pass.
  Shape commands provide the Canvas, Cairo, Winit, and scale9 fallbacks.
  Integration independently checked the clean Linux64 SDK against nine pixel
  gates and all eight unmodified FlxInvaders and Mode runs.

  A temporary timer in OpenFL `Window` measured the unmodified FlxInvaders
  project. Each serial run sampled seconds 6 through 16 following its first
  frame. Frame work includes the Stage advance, drawing, and submission on
  the main thread. Frame interval also includes pacing. SDL GLX used HashLink
  with Xvfb and Mesa llvmpipe. Chromium WebGL used ANGLE SwiftShader.
  Values are median / 95th percentile in milliseconds.

  | Renderer and trial | Before frame work | After frame work | Before frame interval | After frame interval |
  | --- | ---: | ---: | ---: | ---: |
  | SDL GLX 1 | 31.95 / 50.21 | 29.70 / 48.18 | 33.11 / 51.43 | 30.56 / 50.60 |
  | SDL GLX 2 | 22.15 / 35.34 | 31.69 / 55.93 | 23.11 / 36.72 | 32.99 / 57.81 |
  | Chromium WebGL | 18.30 / 36.97 | 4.50 / 23.93 | 29.55 / 46.06 | 31.00 / 34.42 |

  The SDL trials varied and moved in opposite directions. Chromium frame work
  was shorter in the paired run, while its median paced interval rose slightly.
  The raw software-renderer measurements were sent with the graphics batch
  handoff.

  A follow-up ran six serial before/after pairs each on SDL GLX with Mesa
  llvmpipe and Winit WGPU with Vulkan lavapipe. Both used HashLink, a shared
  Xvfb display, and alternating build order. Values are medians of the six trial
  medians in milliseconds, with the minimum and maximum trial medians in
  brackets. Paired change is the median of the six after-minus-before medians.

  | Renderer and measure | Before [min–max] | After [min–max] | Paired change | Slower pairs |
  | --- | ---: | ---: | ---: | ---: |
  | SDL GLX frame work | 14.42 [10.70–19.65] | 21.16 [13.09–23.32] | +5.21 | 5 / 6 |
  | SDL GLX frame interval | 17.23 [16.98–20.08] | 21.72 [17.00–23.90] | +4.27 | 5 / 6 |
  | Winit WGPU frame work | 11.84 [8.98–22.27] | 25.67 [9.36–31.29] | +3.75 | 6 / 6 |
  | Winit WGPU frame interval | 17.19 [17.04–25.39] | 31.38 [17.12–36.89] | +6.13 | 6 / 6 |

  A separate instrumented pair measured SDL graphics recording at 3.64 ms
  before and 3.81 ms after, and presentation at 1.64 ms before and 4.29 ms
  after. Winit issued no `drawQuads` or `drawTriangles` calls during its timed
  frames. Its presentation time rose from 6.72 to 27.58 ms in that pair.
  Presentation includes scene preparation, GPU submission, and the window
  present call.

  A separate SDL candidate run timed the native atlas path for ten seconds.
  The cache reused 1,359 batches and rebuilt 963. Rebuilds totaled 79.45 ms,
  or about 0.14 ms per frame across the 569 sampled frames. All shader mesh
  preparation took about 0.34 ms per frame. The shader mesh draw span,
  including uploads and draw calls, took about 1.91 ms per frame. These
  software-renderer probes place the larger cost in presentation and leave
  the driver upload cost within that span unresolved.

  A Winit bisection rebuilt each revision with the same offline Cargo
  profile, reused the native library across the browser-only step, and
  focused each application window on Xvfb. It measured each revision twice
  in opposite orders. The two frame-work medians, in milliseconds, were
  26.17 and 10.49 before batching, 27.76 and 11.08 at `8422abf0`, 12.00 and
  10.37 at `190e363f`, 9.60 and 9.76 at `d977d631`, 14.26 and 9.76 at
  `8404c8ef`, and 25.81 and 9.06 at `1741fb91`. Winit recorded zero quad
  and triangle commands throughout the timed frames. Scene preparation
  took at most 0.27 ms at the median across those runs. Winit's draw and
  end-pass timings varied substantially even at the browser-only step.
  The Winit timings cover FlxInvaders' presentation workload. To measure
  batching itself on Winit, benchmark `drawQuads` with many FlxSprites in
  `renderTile` mode on a hardware GPU when one is available.

  Driver counters in separate endpoint runs recorded a median of six
  draws and 17 buffer data calls per SDL GLX frame on each revision.
  Median buffer payload rose from 25,564 to 26,004 bytes per frame. Winit
  recorded seven draws, 17 buffer writes totaling 1,224 bytes, and one
  texture write of 307,200 bytes per median frame on each revision. The
  observed WGPU allocation helpers created zero buffers and textures
  during those samples.

  Six more matched endpoint pairs per backend used focused windows and
  the same builds with driver counters disabled. A separate six-pair
  SDL GLX control started a fresh Xvfb server for each pair. The table
  reports frame work in milliseconds. Brackets show the range of trial
  medians and the paired change is the median of the paired deltas.

  | Test | Before [min–max] | After [min–max] | Paired change | Slower pairs |
  | --- | ---: | ---: | ---: | ---: |
  | Winit WGPU | 9.94 [8.51–11.71] | 9.69 [8.18–11.89] | −0.26 | 3 / 6 |
  | SDL GLX, shared Xvfb | 13.01 [12.15–33.55] | 13.13 [11.95–46.85] | +0.43 | 4 / 6 |
  | SDL GLX, fresh Xvfb per pair | 26.48 [20.48–33.57] | 28.55 [15.21–30.71] | −2.57 | 2 / 6 |

  Winit's paced frame interval was 17.04 ms on both revisions. SDL's
  shared-display interval was 17.02 ms on each revision, and the
  fresh-display paired interval change was −2.18 ms. Both SDL revisions
  entered a slower presentation period in the last two shared-display
  pairs, with fewer quad recording calls than in the first four pairs.
  The bisection and endpoint controls put the initial difference within
  the presentation variation observed on these software renderers.

  The Scale9 shader quad probe has a Canvas2D edge-coverage observation at
  `(40, 83)`. Forced ANGLE SwiftShader yields `2E3031` in guarded Lime 8.3.2
  Canvas and Flight Canvas and WebGL. This is about 10 percent coverage of
  the yellow `F0C038` edge over `182030`. The normal profile and forced
  SwiftShader with accelerated Canvas2D disabled both yield `182030`.
  Disabling acceleration leaves the WebGL renderer and context antialias
  setting unchanged. `--scale9-shader-quads-swiftshader` checks the guarded
  edge observation while keeping the original tolerance on every sample.

- **Portable display-object rasterization**: Browser `BitmapData.draw` uses
  Flight's scene renderer and image readback. `FlightWebBitmapCaches` uses
  Flight's retained cache handles and target renderer, and carries OpenFL's
  cache matrix positioning and invalidation. The cache uses the same GL
  context as the window and releases its target when disabled or detached.
  The browser Stage probe verifies raster dimensions, retained translation,
  drawable changes and release. Chromium verifies detached shape capture
  before an Application exists, including quarter-turn transforms and clip
  rectangles. Browser capture converts vector mask geometry into Flight clip
  contours, intersects it with scroll clipping, and restores the display list
  after the draw. The interpreter retains the reference's empty result for a
  headless shape draw, and the browser fixture records the rendered pixels.
  The browser Stage uses the same vector contours and retains its clip
  when the geometry is unchanged. The Stage probe checks cached targets,
  clip changes, and removal in presented pixels. The OpenFL 9.5.2 Context3D
  Bitmap mask covers its transformed bounds, including transparent source
  pixels. SDL GLX/EGL and Winit verify this for cached and uncached masks, and
  Chromium for uncached masks. A cached mask over a cached target masks by
  alpha, as Flash does, in Chromium (Browser Stage rendering) and on the
  native Stage: `FlightDesktopFilters` hands the mask node to the cache
  request, and the native cache bake (GL on SDL, wgpu on Winit) renders the
  mask without its own alpha, color or blend into a matching target and keeps
  the content by the mask's alpha. The maskee's clip keeps only its scroll
  rectangle. `PublicDesktopStageProbe` asserts the Flash pixels on its cached
  row through `check-native.sh` on SDL and Winit. In `BitmapData.draw`, the OpenFL 9.5.2 Canvas and Cairo references
  use a Bitmap mask's public dimensions and append nested mask geometry under
  the root mask transform. openfl-flight follows Flash instead: the browser
  capture, the portable path and native Cairo place each mask Bitmap's
  rectangle once under its own transform chain, and a cached mask over a
  cached target masks by alpha (see Portable BitmapData.draw).
  `BitmapMaskCaptureProbe` keeps the 9.5.2 rule as its capture expectation
  and asserts the Flash rule in compare mode. HL, hxcpp and Chromium pass all
  16 cases in the gate.

- **Audio peak metering**. `SoundChannel.leftPeak` and `rightPeak` both
  return `1` in the portable OpenFL 9.5.2 implementation. Flight has no
  per-channel peak query.

- **Native Flight playback bindings**. The packaged SDL service lends an
  audio capability to the shared SDL and Winit desktop host. The
  [desktop audio bridge](../lime/native/flight/desktop-audio) opens its output device
  and starts typed Flight AudioResources on that device. The adapter uses
  Flight's generated channel operations for position, seeking, transform
  and teardown. It checks channel completion after each SDL service pump.

- **Native Lime audio device backend**: `HostLime.enableHostLime()` does not
  install an `AudioDeviceBackend`, so Flight Media resolves its silent sentinel
  for Neko and other native Lime targets. Flight contains a prospective
  `LimeAudioDevice`, but it is excluded behind `flight_host_develop`; when
  activated against the current facade its PCM conversion casts Flight's Lime
  `_Float32Array` storage to `Array<Float>` and raises `Unsupported operation`.
  Flight needs to ship and install a native device backend that reads its typed
  channel arrays portably. Until then decoded OpenFL sounds can create logical
  channels, but native playback cannot reach the host audio device.

- **Native audio codec binding**: OpenFL's `Sound.fromFile()` and compressed
  byte-array loading use `native/audio` to call the packaged Flight WAV and
  Ogg decoder, whose FFI callback completes on the calling thread. Native
  `Sound.load()` uses URLLoader for files and HTTP, then the same codec
  binding. `NativeSoundLoadingProbe` checks the file and byte sources and
  independent cancellation of an unfinished HTTP request on SDL and Winit.

- **Raw PCM metadata outside the Web Audio sample rate range**: OpenFL 9.5.2
  keeps the raw PCM buffer and dispatches load events for such sample rates.
  The browser adapter retains that data in a planar Flight resource. The
  native adapter allocates the buffer within Flight's Web Audio limits, then
  restores the requested rate on the resource so its duration uses the
  original metadata. Guarded HashLink and candidate HashLink and hxcpp
  probes verify the load events at 4, 44,100, and 800,000 Hz.

- **Dynamic PCM sample streaming**. OpenFL requests stereo sample blocks on
  the desktop application thread. The
  [sample-stream overlay](../lime/native/flight/desktop-audio-samples/openfl_desktop_audio_samples.rs)
  feeds a bounded queue on a Flight stream source that the SDL audio
  callback mixes alongside regular channels before clipping. It exposes consumed frames, queued
  frames, stream end and channel transforms to the desktop wrapper.
  In the browser, OpenFL uses a script processor on Flight's Web Audio
  context and disposes the node when the channel stops or runs out of data.

- **OpenFL asset registry and streaming music**: Flight Loader schedules
  caller-provided Promise jobs and reports queue progress, but it is not a
  named resource registry, manifest reader, synchronous cache, or library
  resolver. Flight's image, font, and audio loaders also return Flight resource
  handles rather than OpenFL `BitmapData`, `Font`, and `Sound` instances. The
  adapter therefore retains Lime asset libraries where available and its local
  OpenFL library/cache contracts elsewhere. The no-Lime library uses OpenFL's
  manifest format and named registry, with target file providers for preload
  and deferred access. Pending loads are shared per asset and invalidated by
  unload. `AssetStartupProbe` covers these paths on browser and desktop.
  Desktop `Assets.getMusic` opens a seekable Vorbis file and feeds bounded
  blocks to Flight's sample mixer. It works with the OpenFL asset registry
  alone and shares the Vorbis binding with Lime. Browser and non-Vorbis
  assets use the guarded `getSound` fallback. `Sound.fromAudioBuffer` uses
  the exact Lime buffer and its lazy clip or sample source when played.

- **Cross-target NetStream video source**: Flight can wrap an HTML video
  element in a `VideoResource`, which lets the JavaScript/HTML5 adapter attach
  OpenFL's existing `NetStream` element to a Flight video texture. Native
  `Video` provides the public display bounds, surface properties, and stream
  attachment from the portable 9.5.2 implementation. `NativeVideoSurfaceSmoke`
  checks those behaviors. Browser `Video` also borrows the stream element
  and leaves it playing on detach. Desktop packages opt into Flight's native
  GL and WGPU video providers. A `NetStream` owns a bounded Y4M session for
  each active renderer, and each attached `Video` owns its texture and sampler.
  The providers support Y4M data URLs and HTTP(S) `.y4m` URLs. The native
  adapter exposes the load result, dimensions, and duration to OpenFL before
  any texture is attached and aborts the load if the NetStream closes.
  Codec deblocking, audio tracks, and other formats remain outside these providers.

- **Sensor cadence and mobile location policy**: Flight Sensors cannot receive
  update-frequency options, always-versus-when-in-use permission choice, or
  background pause policy. `permissionStatus` updates only from prompt
  outcomes and geolocation watch errors.

- **FileReference network transfers and cancellation**: `FileReference`
  composes `URLLoader` with the browser's Flight file handles and a Blob
  download, or with the native Flight SDL dialog service and Haxe system
  file writes. The desktop dialog overlay exposes Flight's existing async
  file and folder pickers to HashLink and hxcpp. Uploads send OpenFL's
  multipart fields and forward progress, response status, completion, and
  response data. `cancel()` closes the active URLLoader. A generation guard
  suppresses callbacks from an OS picker already on screen.

- **Filesystem metadata, locations, and synchronous contracts**: Flight
  FileSystem backs text/binary reads and writes, copies, moves, deletion,
  directory creation/listing, file statistics, access checks, and optional disk
  usage. Its generated facade still hardcodes empty well-known filesystem paths
  plus unsupported real-path, permissions, symlink mutation/read, and watch
  operations; maintained native hosts also cannot currently report disk usage
  or portable symlink state. Flight has no equivalents for AIR's downloaded,
  package/bundle, backup-exclusion, static permission-status, hidden-attribute,
  or filesystem-charset metadata. All Flight filesystem IO returns promises,
  so OpenFL's synchronous `File` methods can only be satisfied by a host whose
  promise settles immediately; truly asynchronous hosts must use the OpenFL
  asynchronous methods. Flight promises also expose no operation cancellation,
  leaving `File.cancel()` able to suppress stale events but not stop host IO.
  On macOS and Windows, OpenFL File and lime-flight System share Flight's
  SDL home, desktop, and documents folder read. On Linux, that
  read resolves XDG paths for the probe and both APIs keep
  the home-relative paths from Lime 8.3.2. Application storage stays
  metadata-based.

- **Native file-dialog option and result contract skew**: Flight's generated
  open/save option records omit OpenFL's dialog title and starting path, while
  its maintained Lime host reads those fields reflectively. The generated
  facade declares outcome-wrapped result records, but the same host currently
  resolves raw handles or handle arrays. The adapter tolerates both result
  shapes and forwards the extra options reflectively on that host. The
  native SDL and Winit adapter passes titles, starting paths, and filters
  through SDL's file dialog properties. Both facades share the dialog handle
  and completion decoding in `lime._internal.flight.DesktopFileDialog`. Lime completes
  requests from the shared service pump and dispatches the selected paths or
  resource bytes. The Flight dialog contract needs title and starting path
  support before the configured native provider can retire.

- **Native filesystem streaming and read-ahead**: Flight exposes file read and
  write stream factories plus ranged binary reads, but its maintained Lime host
  currently returns no stream handles and the public stream contract has no
  seek, truncate, or random-access operation. The Flight desktop adapter uses
  native seekable files, a worker for paged reads and queued writes, and the
  existing OpenFL ByteArray object codecs. The legacy Flight adapter uses
  ranged reads and whole-buffer write snapshots.

- **Native text input rectangle**: A desktop window overlay bridges the shared
  OpenFL and Lime operation to SDL text input areas and Winit IME cursor areas.
  Both use logical window coordinates. The native Lime contract truncates to
  integer pixels and passes zero coordinates and size when the caller clears
  the rectangle. Winit on X11 forwards the position to the input method.

- **StyleSheet CSS parsing**: Flight TextMarkup has no CSS text parser or
  mutable stylesheet abstraction. The carried OpenFL 9.5.2 parser supplies
  this behavior.

- **Screen display modes and safe-area geometry**: Flight Screen has no query
  for the complete supported-mode list required by OpenFL `Screen.modes`, and
  no safe-area inset or rectangle for notches/cutouts/corners.
  The `db412ead` Linux64 ABI exports `flight_get_screens` and
  `flight_get_primary_screen`, both requiring a live `HostScreenQueryCapability`.
  The native OpenFL window adapter reads that capability from the live Rust
  SDL GL or Winit host and copies monitor bounds and current mode dimensions
  into Haxe. The native fixture uses a real application window. Guarded
  OpenFL 9.5.2 with Lime 8.3.2 reported a single 1280 by 1024 Xvfb display,
  one selectable mode and an unknown refresh rate of zero. The fixture checks
  geometry and fresh query results without depending on the monitor count or
  resolution. Complete supported modes, platform safe-area insets and screen
  enumeration before a desktop window opens still require host support.
  The Winit provider currently identifies the window's current monitor as
  primary where the SDL provider supplies the system primary display.

- **OpenFL shader execution model**: Flight cannot execute the broader OpenFL
  shader model (Pixel Bender, bitmap/sampler inputs, Boolean/integer/matrix
  parameters, synchronous/asynchronous `ShaderJob` execution). The adapter
  reflects GLSL declarations into OpenFL data objects and retains a Flight
  custom-effect descriptor.

- **StageText on desktop**: StageText uses the same focus, input, selection,
  and layout route as its backing OpenFL TextField. The desktop host routes
  its ordered keyboard and text stream to that focused field. Mobile native
  controls and their soft-keyboard hints require platform input providers.

- **Embedded-versus-device text font selection**: Flight resolves registered
  font families for text formats but exposes no per-RichText policy equivalent
  to OpenFL's `TextField.embedFonts`. The adapter selects a registered embedded
  family before handing the format to Flight, and transparent text represents
  a missing embedded family. Glyph-level substitution within a selected family
  remains owned by the host shaper.

- **TextMarkup on non-JavaScript flight-hx targets**: Flight TextMarkup exposes
  the standard tags, entities, format ranges, and class-style resolver needed
  by `TextField.htmlText`. The current generated Haxe implementation calls the
  JavaScript-only `String.search` method while tokenizing a tag, causing
  `parseTextMarkup()` to fail under the eval/interp target. TextField uses the
  carried OpenFL 9.5.2 HTML parser on all Haxe targets.

## Pending flight-hx Binding Regeneration

These capabilities have landed upstream in Flight source but are NOT yet visible
in the generated flight-hx Haxe facade. The adapter cannot compile against them
until bindings are regenerated. Recorded as landed pending exposure.

- **Public UTF-8 byte codec**: `encodeUTF8` / `decodeUTF8` in
  `@flighthq/encoding`. ByteArray continues to use `haxe.io.Bytes` until
  the binding appears.

- **Raw TCP sockets on native hosts**: `SocketBackend` byte-stream TCP types
  in `@flighthq/socket`. Socket adapter retains Haxe system transport.

- **Native child processes**. The desktop SDK enables Flight `156f4dca`'s
  `host-shell` feature. The checked C launch reports an OS failure
  synchronously, which the adapter maps to error 3219. The original Flight
  spawn entry point retains its inert-handle behavior for existing consumers.
  The shared [process binding](../openfl/native/process/flighthost_process.c)
  uses Flight's pipes, per-child working directories, termination, and
  blocking wait when the checked launch is available on Unix. Windows uses
  the existing console-free launch with an explicit inherited-handle list.
  `NativeProcessSmoke` distinguishes a refused launch from a child that
  starts and exits with code 127.

- **Per-channel audio pan**: `AudioChannel.pan` and `setSourcePan` on
  `AudioDeviceBackend`. SoundChannel pan remains a no-op.

## In Progress (upstream)

These are actively being implemented in Flight:

- **Byte compression encoders**: Flight 0.6 exposes named zlib, raw-deflate
  and LZMA encode/decode functions. ByteArray's legacy pin still uses Haxe for
  zlib/deflate encoding and uses Lime for LZMA where Lime supplies the codec.
  The Lime HTML5 worker returns ordinary JavaScript arrays for binary data.
  ByteArray converts those arrays to ArrayBuffers before replacing its data.

- **Interaction dispatch layers**: Composable layer registration between
  hit-test resolution and bubble dispatch via
  `connectInteractionDispatchLayer(manager, layer, { priority })`. This is the
  seam openfl-flight needs to intercept resolved interactions and run its own
  three-phase capture/target/bubble router while suppressing Flight's bubble
  traversal.

- **Double-click interaction signal**: `onPointerDoubleClick` with opt-in per
  node. Addresses the `doubleClickEnabled` part of the per-object interaction
  metadata gap.

- **Bitmap displacement effect**: New `BitmapDisplacementEffect` kind accepting
  a texture source, channel selection, and scale factors. Distinct from the
  existing procedural `DisplacementEffect`. Will resolve the bitmap-map
  displacement gap.

- **Effect capture geometry helper**: `computeRenderEffectCaptureGeometry`
  collapses bounds/padding/size/transform computation for the per-node effect
  lane. Reduces boilerplate for the filter-to-effect adapter.

- **GL draw seam**: Promoting existing internal draw primitives
  (`withGlRenderState`, `drawGlFullscreenPass`, `beginGlRenderPass`/
  `endGlRenderPass`, etc.) to the public surface. Provides the "set state +
  draw triangles" primitive that Context3D adapter needs (AGAL is not worth
  supporting — this is the right level).

- **File operation cancellation**: AbortSignal on filesystem/dialog operations.
  Will address `FileReference.cancel()`.

- **Signal dispatch safety**: Tombstone discipline for mutation-safe iteration,
  tracked connections, and bulk lifecycle teardown via signal scopes.

## Adapter-Level (not Flight gaps)

These are the adapter's responsibility by design — Flight has the primitives,
the mapping work belongs in openfl-flight:

- **Inverse matrix determinant threshold** (1e-6 vs 1e-11): Flight's stricter
  threshold is correct; adapter pre-checks before calling Flight.

- **Negative-scale decomposition axis** (X vs Z): Arbitrary convention;
  adapter remaps in a few lines.

- **Perspective projection from focalLength**: One-line conversion:
  `fovY = 2 * atan(aperture / (2 * focalLength))`. Flight's
  `createPerspectiveProjection` takes fovY.

- **Synchronous clipboard reads**: Web Clipboard API is async by spec.
  Flight's async reads are correct. The adapter reconciles OpenFL's sync API
  with Flight's async one by shadowing writes.

- **Synchronous audio loading**: Async decode is the correct modern pattern.
  The adapter bridges OpenFL's sync constructor.

- **Three-phase event routing** (capture/target/bubble): The interaction
  dispatch layer seam (in progress above) gives openfl-flight the hook it
  needs. The actual routing logic belongs in the adapter.

- **SWF-specific loader metadata and sandboxes**: SWF-specific, not
  general-purpose. The adapter uses OpenFL-compatible defaults.

- **SharedObject quota dialogs and remote synchronization**: Flash
  Player-specific features. Flight Storage provides the underlying storage
  primitive; quota dialogs and remote sync are compatibility stubs.

- **AGAL / Context3D command model**: OpenFL translates AGAL to GLSL and
  binds the linked registers and samplers. The browser implementation and
  SDL probe share these operations through the GL command adapter.

- **SimpleButton sound transform**: The portable OpenFL 9.5.2 class stores
  a defensive copy of the transform. Flash supplies playback of SWF button
  sounds. The adapter's browser Stage implements menu tracking separately.

- **OpenFL tile rendering** uses `TileNodes` to apply the Tilemap's alpha,
  blend and color-transform flags and retains a rectangle clip on the
  internal tile group. OpenFL 9.5.2's Canvas and Context3D renderers clip
  to the local width and height before drawing tiles. Both cull zero-alpha
  tiles before testing the alpha flag. The GL renderer takes a tile shader
  from its nearest TileContainer or Tilemap when it has no shader of its own
  and uses reverse subtraction with one/one factors for `SUBTRACT`.
  Flight GL and WGPU subtract the premultiplied colors and preserve
  backdrop alpha. A native shape keeps its OpenFL blend mode when
  `beginShaderFill` starts a new segment. Winit registers Flight's existing color-adjustment
  and rectangle-clip support. The browser and SDL GLSL adapters provide an
  atlas plus extra bitmap inputs and use Flight's mesh pass for the shader.
  The alternate Canvas frame registers Flight's bitmap texture resolver and
  clip hooks for atlas sprites. HashLink passes all color values in one byte
  buffer to preserve the alpha offset across its native ABI. The native
  smoke renders shared tile nodes and reads Winit output through Flight's
  screen capture hook. SDL and Winit verify custom vertex displacement, atlas
  sampling and a second texture input.

- **Desktop/AIR metadata**: AIR-platform-specific. Adapter uses stubs.

- **Bitmap display shaders**: Winit translates the OpenFL vertex and fragment
  GLSL stages through the same Naga compiler as ShaderFilter. The desktop
  adapter binds the Bitmap and named inputs through Flight's texture
  resolvers and uses the active WGPU pass for clipping and blending. Standard
  Bitmaps use Flight's existing sprite renderer. The Stage probe exercises
  direct inheritance, an explicit shader with a texture-coordinate change
  and a second sampler, clearing the inherited shader, and updating the
  parent's tint. Winit lowers combined `sampler2D` helper parameters into
  texture and sampler pairs before the pinned Naga GLSL frontend parses
  them. The native tile probe covers nested calls and forwards two
  different textures to the same helper. The original Flixel mosaic
  shader produces the same 96 × 64 RGB capture through OpenFL
  `beginShaderFill` and `drawQuads` on SDL and Winit with both runtimes.
  Winit reports a custom context. Unmodified Flixel 6.2.1 selects bitmap
  blitting for that context and its blit path omits sprite shaders. The Winit
  MosaicEffect gate compares the resulting static artwork with guarded
  OpenFL and Lime in a software Cairo window. An independent OpenFL
  shader-fill probe covers Winit's programmable rendering support. The
  Chromium and SDL demo captures fit the paused tween phase to the
  pinned backdrop. Browser and SDL can pause at distinct block sizes
  after presenting equivalent moving shader output.

- **HaxeFlixel BlendModes and the Flash blend operators**. The expanded
  gate compares all eleven cells using the pinned source and backdrop
  images. It preserves the raw guarded comparison and verifies the
  renderer-specific Normal fallbacks below through
  `guardedBlendFallbacks` in `test/display-smoke/haxeflixel-demos.json`.
  Flight compares with the Flash operator when the reference uses a
  fallback. All other cells also compare directly with the reference.
  [Adobe AIR BlendMode reference](https://airsdk.dev/reference/actionscript/3.0/flash/display/BlendMode.html)

  | Operator | Flash uses these source and backdrop channels | Guarded Normal fallback |
  | --- | --- | --- |
  | Normal | Source | |
  | Darken | Minimum | Chromium |
  | Multiply | Product | |
  | Lighten | Maximum | Chromium |
  | Screen | Inverted product of both inverted channels | |
  | Overlay | Multiply or Screen based on the backdrop channel | Chromium, SDL |
  | HardLight | Multiply or Screen based on the source channel | Chromium, SDL |
  | Difference | Absolute difference | Chromium, SDL |
  | Add | Clamped source plus backdrop | |
  | Subtract | Clamped backdrop minus source | Cairo |
  | Invert | Inverted backdrop under the source alpha | Chromium, SDL, Cairo |

  Chromium, SDL and Winit use the adapter's `openfl.Invert` fullscreen pass.
  With partial coverage the source alpha controls how much of the
  backdrop is inverted. Winit's Flixel BLITTING route exercises the
  software BitmapData operator. The guarded SDL HardLight crop varies
  from its Normal cell at raster edges and falls within the gate's
  existing two-percent cell tolerance.
  [Pinned Ruffle Invert shader](https://github.com/ruffle-rs/ruffle/blob/v0.8.0/render/wgpu/shaders/blend/invert.wgsl)

- **Per-node render effects**: The browser adapter uses Flight's explicit
  capture-and-compose lane for Blur, Bevel, Convolution, DropShadow, and inner
  and outer Glow. It applies passes in filter-list order, including intervening
  color matrices, and reuses the same cached targets for nested display lists.
  Chromium verifies the order and captures a nested filtered node through
  `BitmapData.draw`. The browser path registers GLSL ShaderFilter fragments
  with Flight's custom effect runner. A public Stage probe checks texture
  orientation, dimensions, float uniforms, and named auxiliary bitmap inputs.
  Flight runs its own effect kernels. The adapter's displacement recipes use
  Flight's fullscreen passes, bitmap texture uploads, and native render cache.
  Browser and desktop Stage probes verify map placement, channel extraction,
  all four documented edge modes, and bitmap invalidation. Browser GL uses
  Flight's Canvas shape rasterizer for fills the mesh renderer cannot draw.
  Unfiltered browser bitmap caches bake the inherited ColorTransform through
  the shape's active mesh or raster renderer. Opaque browser bitmap caches
  use OpenFL's padded dimensions and clear the Flight target to
  `opaqueBackground` before rendering artwork and applying filters.
  SDL adapts custom
  GLSL to the same Flight fullscreen pass, with typed uniforms and pooled
  bitmap input targets using the source texture's row order. Winit translates
  the filter fragment through the pinned Naga GLSL frontend and executes it
  through Flight's WGPU fullscreen pass. The desktop Stage probe checks
  input orientation, live edits, boolean, integer, float and matrix uniforms,
  extension pixels, and multiply blending with a cleared target on SDL GLX,
  SDL EGL, and Winit. The Chromium Stage probe also checks extension pixels
  and multiply. The rest of the blend-mode and GLSL language surface still
  needs individual coverage.

## Suspected Gaps

- **Text metrics in interp/headless mode**: OpenFL's TextField.textWidth/textHeight
  depend on font measurement. Flight's TextLayout may require a renderer context.

## Resolved

(Entries move here when flight-hx ships the fix or the gap turns out to be a
misunderstanding of the API.)

- **System pause and resume**: `NativeApplication` now owns and exposes the
  authoritative Flight `Application` handle internally, so the static `System`
  API can route pause and resume through Flight without constructing a second
  application.

- **Immediate cursor-property synchronization**: `setNodeCursor` now triggers
  an immediate cursor update when the pointer is hovering over the affected
  node. No more waiting for the next rollover event.

- **ByteArray zlib/raw-deflate decoding and portable object fallbacks**: The
  public `flight.Compression.inflateDeflate` decoder now handles both RFC 1950
  zlib and raw-deflate frames while preserving ByteArray position semantics.
  HXSF and JSON round-trip through the Haxe standard serializers. The adapter
  uses Flight 0.6 for LZMA and carries the OpenFL 9.5.2 AMF codecs.

- **BitmapData CPU operations and encoding** use shared Flight bitmap handles
  on HashLink and hxcpp. The `lime/native/flight/desktop-bitmap` adapter passes region
  coordinates and operation parameters to Flight and returns color bounds or
  histogram bins when requested. PNG and JPEG encoding use Flight's native
  codec host with an owned RGBA snapshot. `NativeBitmapOperationsSmoke`
  verifies those paths on both runtimes.

- **Timeline scene navigation and labels**: The Timeline audit found no missing
  Flight primitive. The adapter now keeps a global internal playhead while
  exposing scene-relative frames, labels, and scene transitions, and it merges
  multiple scripts on one frame in declaration order.

- **TextField render and query substrate**: Flight's public RichText node,
  TextLayout queries, TextInput selection/options, Text format ranges, and text
  field signals cover TextField rendering plus measurement, line, scrolling,
  selection, password, restriction, and maximum-character state. TextField now
  retains a RichText child and synchronizes these surfaces through the public
  Flight facades; host input ownership, embedded-font policy, and non-JavaScript
  TextMarkup portability remain the narrower gaps above.

- **Arbitrary batched tile hierarchies**: Flight's `@flighthq/quadbatch`
  already provides this. `QuadBatch` is a scene graph node with per-instance
  atlas region IDs and full matrix3x2 affine transforms. Use
  `setQuadBatchInstanceMatrix` with `transformType: 'matrix3x2'` for freely
  positioned/rotated/scaled quads. OpenFL's nested Tile/TileContainer maps
  directly to quadbatch instances.

- **Per-object interaction metadata**: OpenFL 9.5.2 stores
  `doubleClickEnabled`, `needsSoftKeyboard`, and
  `softKeyboardInputAreaOfInterest` directly on `InteractiveObject`. Stage
  reads the hit object's double-click flag and the browser host honors
  `Stage.showDefaultContextMenu` on the original DOM event. The reference
  `InteractiveObject` has no exposed `contextMenu` field and returns false
  from `requestSoftKeyboard()`. The `display/interactive-object` reference
  fixture and `PublicStageWebSmoke` cover those behaviors.

- **FileReference cancellation**: File operation cancellation via AbortSignal
  landing in Flight (in progress section).

## 2026-11-16 — Flight 0.6.0 render binding gaps (builder2)

Scope: Flight `e2771783be94ae973295d77cd3c178b5df74ca2d`, compared with
`6de435ab867777a9945c7400458686ff046df9b9`. Haxe 4.3.7; native probe target
C++ with `--no-output`. This section describes the new binding contract, not
runtime regressions in old Flight. HL is the planned primary adapter target;
C++ probes establish declaration failures only, not HL execution. Module calls,
renames, integer/array carriers and explicit handle ownership are adapter work.
Missing public operations/configuration are Flight work. No fallback was added.
See [render map and size estimate](flight-upstream.md#2026-11-16--flight-060-render-migration-builder2)
and [exact calls/signatures](flight-render-call-sites.json).

Minimal probes below use `haxe -cp <probe-dir> -main <Probe> -lib flight
-cpp <output-dir> --no-output`. All six were executed and exit 1 at the SHA above;
they do not need native runtime artifacts to expose the binding failure.

### Render, generated pipelines and host render integration

**Status: open.** `import flight.Render;` alone fails `Type not found :
flight.Render`. Scene2DCanvas, Scene2DGl, RenderGl, EffectsGl and the old Cairo
facades/hostLime helpers are also absent. Render-state data declarations do not
provide their behavior. Adapter callers: Window render-state setup and frame
loop, cached/filtered display objects, BitmapData.draw's Canvas capture path.

**Precise ask:** expose a supported HL/C++/JS render lifecycle covering surface
and state creation/disposal; node-kind renderer registration; prepare/invalidation
and draw; backgrounds/blending; texture resolvers; offscreen cache capture/resize/
release; configurable effect execution with explicit source/destination targets;
transparent clears and state save/restore. Supply a host capability bridge for
Lime/Canvas/Cairo or document the supported successor. Public APIs should replace
the adapter's old private target-map/runner access. Acceptance: create a scene,
draw a textured sprite and text, capture a cache, apply blur, resize and release
without copying render logic into OpenFL; preserve DPR and padded captures.

Repro:

```haxe
import flight.Render;
class RenderProbe { static function main() {} }
```

### Scene2D / Node native property and color-adjustment contract

**Status: open.** Node hierarchy operations and Scene2D creation/size/root
accessors have replacements, but node factories return Dynamic native values;
that is not a documented structural field/mutation contract. Scene2D's native
abstract exposes dimensions but not the old root/color fields; the new getScene2dRoot takes a node and finds its containing scene, so it
cannot replace a scene-to-display-root getter. Native Sprite lacks the old `data.texture` declaration. Native
transforms, alpha/visibility, parented coordinate conversion and full per-node
color-adjustment arrays are required by DisplayObject/Bitmap/Tile. The old
convertNodeVector2LocalToGlobal/GlobalToLocal and setNodeColorAdjustments functions
are absent; tint-only setNodeColorAdjustmentsTint cannot carry a full color matrix.

**Precise ask:** expose typed native node/sprite handles with getters/setters (or
an explicitly supported runtime accessor API) for local/world affine transforms,
alpha/visibility, clip, sprite texture and scene background; provide the two point
conversion operations and full color-scale/bias/matrix adjustment attachment.
Specify whether getNodeWorldMatrix and bounds results are borrowed and when they
become stale. Acceptance: parent/child transform mutation, world/local round trip,
shared-bitmap sprite update and non-tint ColorTransform survive one scene prepare
on HL and C++, without relying on casts to Haxe structural objects.

### Native reference handles and destruction

**Historical audit.** The producer at Flight-hx
`e2771783be94ae973295d77cd3c178b5df74ca2d` exposed the inconsistent reference
carriers below. The desktop overlays now use typed node owners and explicit
ownership at the public display boundary. The public Stage and TextField gate
exercises the carried route on SDL and Winit with HashLink and hxcpp.

- `flight_create_sprite` allocates `Box<Ref<Sprite>>`, and
  `flight_create_display_object` allocates `Box<Ref<DisplayObject>>`. Hierarchy
  and transform shims interpret their opaque argument as `Ref<dyn Node>`;
  `asNode2dRef` also first requires a valid `NodeRef`. Haxe `Dynamic`/pointer
  casts cannot perform the Rust reference upcast or establish its vtable.
- `flight_create_scene2d` returns `Box<Ref<Scene2D>>`, while generated
  `flight._hl.Scene2D.scene2dWidth/Height` use offsets into a raw Scene2D struct
  and `getScene2dRuntime` takes a raw struct pointer. These are not compatible
  views of the same returned address. `setScene2dSize` instead correctly expects
  `Ref<Scene2D>`; the public facade needs a consistent entity access contract.
- Reference-valued getters and hierarchy results also allocate fresh reference
  boxes. No matching free/retain/projection API for these node/scene/sprite
  reference carriers is exposed. `disposeNode` borrows a reference and does not
  free the outer box; `freeSpriteData`/`freeScene2Druntime` destroy different
  allocations and cannot substitute.
- `getScene2dRoot` takes `Node2DRef` and returns the scene containing that node.
  It is not a getter for `Scene2D.root`; the raw root field has no supported
  reference-handle accessor in the generated HL type.

**Exact ask:** emit consistent, typed opaque entity/ref handles with safe
concrete-to-Node/Node2D projections and accessors that unwrap/lock the handle
before touching struct fields. Supply matching retain/release functions for
every returned reference carrier, stable entity identity across aliases, and
ownership annotations distinguishing owned values, owned reference boxes,
borrowed runtimes, and caller-provided outputs. Expose scene-to-display-root
access independently of node-to-scene membership lookup. Regenerate both native
backends against the same contract; do not make Haxe consumers reinterpret Rust
`Arc` or trait-object memory.

Acceptance: from public Haxe APIs on HL and C++, create a scene plus two sprite
nodes, safely project/access their properties, mutate/query hierarchy and world
transforms, retain/get/release aliases without freeing borrowed data, and free
all owned handles once with no leaked reference boxes. No unsafe runtime
reinterpretation was executed to reproduce this gap; the emitted allocation and
argument types above already disagree. The independent safe runtime/data
factory probes in `test/harness/probes/Step3Bindings.hx` pass, and do not prove
this published-reference path.

### Bitmap native pixels / color and texture carriers

**Status: open.** Most bitmap CPU operations survive, but the native Bitmap
abstract exposes neither data nor width/height/version/alphaType. Native buffer
APIs now require pointer/length carriers. createBitmapRegion requires all Int
bounds; adapting region defaults and lengths is ours. createBitmapFromCanvas and
getBitmapColorBoundsRectangle have no same-name generated replacement. Native
ColorScaleBias and CreateTextureOptions have no usable structural options fields;
createTexture2d is zero-argument. Texture source refs are opaque and the old video
texture setters and cube-face upload functions have no direct equivalent.

**Precise ask:** expose bitmap dimensions/pixel storage or a supported bulk pixel
copy/read/write API, version/dirty state, alpha/pixel-order metadata, Canvas/readback
and color-bounds operations. Specify native buffer allocation, ownership and byte
order, and provide typed conversion/configuration for scale/bias and texture
source/options/sampler/UV/upload, including video and cube-face sources. Do not
require consumers to fabricate native pointers by casting structural records.
Acceptance: BitmapData get/set pixels, clone, threshold, alpha conversion and draw
match fixtures, plus two Bitmap users with different smoothing share pixels but
retain their sampler policies. Explicit freeBitmap is present at 0.6.0; the older
"no explicit dispose" entry applies to the old implementation, not this revision.

Executed repro: `flight._cpp.Bitmap has no field data`:

```haxe
import flight.Bitmap;
class BitmapProbe {
    static function main() {
        var bitmap = createBitmap(2, 2, haxe.Int64.ofInt(0));
        var pixels = bitmap.data;
    }
}
```

### Native BitmapRegion consuming ownership contract

**Status: open, ABI/ownership defect; Step 4, 2026-11-16.** At Flight-hx
`e2771783be94ae973295d77cd3c178b5df74ca2d`, direct Bitmap create/clone/get/set/free
passes on HL. That does not establish a safe region/bulk-operation path.
The producer's `create_bitmap_region(bitmap: Bitmap, ...) -> BitmapRegion` takes
the bitmap by value; `BitmapRegion` owns that Bitmap, including its pixel buffer.
The generated shim instead accepts a pointer presented as an ordinary input:

```rust
// generated ffi_generated.rs, abbreviated only for coordinates:
flight_create_bitmap_region(bitmap: *const Bitmap, ...) -> *mut BitmapRegion {
    Box::into_raw(Box::new(create_bitmap_region(std::ptr::read(bitmap), ...)))
}
```

`set_bitmap_region` uses the same move-through-`ptr::read` pattern. The original
boxed Bitmap is not deallocated or reinitialized by this transfer. Freeing both
handles drops duplicated buffer ownership; freeing only the region leaves the
original allocation without a safe public cleanup path. Treating the region as
a borrowed view while continuing to use/free the input Bitmap is therefore not
a valid adapter implementation. No unsafe consumption/double-free call was run.

**Exact ask:** provide a typed borrowed/shared region-view contract with stable
write-through pixels and explicit parent/view lifetimes, or a complete consuming
transfer/recovery API that deallocates moved wrappers safely and lets the adapter
retain a usable canonical bitmap. Supply the missing metadata/buffer access from
the parent Bitmap ask above. Acceptance: create a bitmap, mutate/extract a
sub-region, observe the same backing pixels from the bitmap's other users, and
release all owned allocations once on HL/C++ without leaks or double frees.
Do not require consumers to reinterpret the embedded Bitmap or Rust buffer layout.
The [Step 4 probe](../test/harness/probes/Step4Bindings.hx) deliberately exercises
only the safe direct pixel path, with no region creation.

### Effect parameter configuration and native lifetime

**Status: open.** createBlurEffect/createBevelEffect/createConvolutionEffect/
createCustomShaderEffect/etc. still exist, but their optional/required option
records have been dropped: factories take zero arguments and return Dynamic.
At Flight-hx `b3a8d979`, the installed HL and hxcpp packages also expose
`createInnerShadowEffect` and `freeInnerShadowEffectRef`. Native
`BlurEffect` still has no Haxe blurX/blurY setters, although the C header
declares them. `ConvolutionEffect.matrixX` and `matrixY` are available in
Haxe, so a scoped probe can set, read and release them.

**Managed ownership:** these factories return owned reference boxes. The
matching `free*EffectRef` calls suffice for scoped probes and replacement
of an individually owned reference. `BitmapFilter` has no disposal
method, and the generated HashLink handles are raw `hl.Bytes` that have
no Haxe-managed finalizer. A retained color-matrix adjustment has the
same last-owner problem despite its distinct `freeColorMatrixAdjustment`
release. Provide managed HL/hxcpp owners or a verified cross-target
lifetime bridge for persistent effects and adjustments. The native
adapter keeps filter properties in Haxe until ownership and parameter
configuration are available.

**Precise ask:** provide configurable, typed effect constructors/setters for blur,
inner/outer glow and shadow, bevel, convolution, displacement and custom shaders;
include colors/alpha, radii, distance/angle, source/knockout mode, kernels and
uniforms, plus ownership/release and padding queries. Acceptance: construct a
non-default blur and custom effect through the public HL/C++ binding and read back
or render their configured values; preserve the corresponding JS options.

Executed repro: `Too many arguments`:

```haxe
import flight.Effects;
class EffectsProbe {
    static function main() {
        var effect = createBlurEffect({blurX: 4.0, blurY: 4.0});
    }
}
```

### TextLayout, TextInput and font registration

**Status: carried for desktop TextField.** The pinned Haxe package exposes
`flight.Textlayout` and `flight.Textinput`. The desktop bridge supplements the
native bindings with UTF-8 text and typed layout, and the canvas bridge supplies
the renderer capabilities on SDL GL and Winit WGPU. `StageText` and authored
`StaticText` asset import remain open. Native `FontResource` has no family
field or constructor argument.

With Flight-hx `b3a8d979`, OpenFL uses the web font host and the native
`HostText` registry for embedded bytes. Native HashLink and hxcpp also
discover installed faces with `Font.loadFromName`. `Font.registerFont`
and `enumerateFonts(false)` track class and instance metadata in Haxe.
OpenFL reads the SFNT name table to supply the family string that Flight's
byte-loading interfaces require. It can drop this reader once Flight
returns the family metadata from the loaded face.

The browser TextField uses Flight RichText, Textlayout, the web text
shaper, and Flight Textinput. Its focused edit path publishes
`TEXT_INPUT` before mutation so cancellation also prevents `CHANGE`.
RichText applies tracking between characters, including across format spans,
and leaves the last glyph on each line without a trailing gap. The web
renderer uses the format's tracking and kerning, and the native canvas
forwards tracking to its glyph shaper. This follows the spacing and kerning
defaults in the [Flash TextFormat reference](https://airsdk.dev/reference/actionscript/3.0/flash/text/TextFormat.html#letterSpacing).

Guarded OpenFL 9.5.2 with Lime 8.3.2 in Chromium measured `IIII` at
37.75 px with either 0 or 8 px of spacing. Its last ink pixel stayed at
x=36 in both draws. Flight measured 61.75 px with 8 px spacing and moved
the rightmost ink to x=60. Stock HTML5 also kerns `AVAV` with explicit
`kerning=false`, giving 81.421875 px at 32 px Arial. Flight gives
87.5625 px with kerning disabled and 81.421875 px when enabled.
[Flash TextFormat.kerning](https://airsdk.dev/reference/actionscript/3.0/flash/text/TextFormat.html#kerning)

The Chromium `text-field-behavior` fixture measured 67.119140625 px before
formatting and 165.267578125 px after on stock. Flight expects 67.330078125 px
with default kerning disabled and 190.267578125 px after applying ten
2.5 px gaps. Guarded HashLink and hxcpp stock report 192.5 px after formatting;
Flight expects 190 px after removing the trailing 2.5 px advance. The exact
expectations live in `test/fixtures/target-differences/flash-divergences.json`.
`TextFieldQueryProbe` checks the spacing delta across separate spans and
lines, with positive and negative tracking, before and after wrapping, and
in the rendered pixels.

The desktop TextField uses the native Flight layout measure provider. The
bridge passes UTF-8 bytes to the native setter because its generated HashLink
facade throws when given a Haxe string. The desktop canvas and image providers
render the resulting RichText through Flight. `NativeDesktopTextLayoutSmoke`
checks native layout and edits. `NativeDesktopTextFrameSmoke` checks presented
glyphs and UTF-8 clipboard data on SDL and Winit.

Desktop embedded TextFields keep the 9.5.2 regular-face fallback when the
requested style is unavailable. A guarded OpenFL 9.5.2 and Lime 8.3.2
HashLink run measured 40 px for `iiiii` at 24 px in Noto Serif Regular with
regular, bold and italic requests. A registered bold alias backed by Noto
Mono measured 70 px. [PublicDesktopTextProbe](../test/flight-app/PublicDesktopTextProbe.hx)
pins the regular width and the live field's switch to the registered variant.
This is a documented Flash divergence. The ActionScript reference requires
the matching embedded style and describes undisplayed text when the embedded
face is unavailable.
[TextFormat](https://airsdk.dev/reference/actionscript/3.0/flash/text/TextFormat.html)
· [TextField.embedFonts](https://airsdk.dev/reference/actionscript/3.0/flash/text/TextField.html#embedFonts)

**Precise ask:** expose layout construction/measurement and all line/character/
paragraph queries used by TextField; expose text input manager, enable/options,
restriction/password, anchor/caret selection, focus, caret scroll and host input
attachment. Supply native font-family metadata/configuration and embedded font
registration. Define UTF-16 index and metric/scroll units, query-result ownership,
and event cancellation/ordering. Acceptance: registered font family survives
construction, input selection and format ranges round-trip, and cancelled TEXT_INPUT
prevents CHANGE before unchanged text fixtures run on HL.

Executed repro: `flight._cpp.FontResource has no field family`:

```haxe
import flight.Font;
class FontProbe {
    static function main() {
        var font = createFontResource();
        font.family = "Example";
    }
}
```

### Signals listener registration / emission / cancellation

**Status: open.** Connection pause/disconnect and scope/timer controls remain,
but generic Signal construction, listener connection, emission and cancellation
are absent. This blocks 13 direct facade consumers, including Stage/Window,
SimpleButton, TextField and network/media/input completion bridges. Ordinary
OpenFL EventDispatcher already owns its listener array; the missing seam here is
Flight host/scene callback ingress, not permission to write another signal backend.

**Precise ask:** bind typed generic signal creation/connection/emission/cancellation
or an equivalent explicit host/scene event subscription API, with native callback
fn/context ownership, listener disconnect and lifetime teardown. Specify mutation
and reentrant-dispatch behavior and how cancellation returns to the producer.
Acceptance: one connection receives one event, disconnect prevents the next,
new/removed listeners behave predictably during emit, and callback cancellation
can suppress a producer action across HL/C++/JS.

Executed repro: `Unknown identifier : createSignal`:

```haxe
import flight.Signals;
class SignalsProbe {
    static function main() { var signal = createSignal(); }
}
```

Scene3D has no new facade and the adapter makes no direct Scene3D facade calls;
its existing raw Context3D draw/texture gaps remain separate. No new Scene3D
adapter renderer is proposed by this audit.

## 2026-11-16 — Flight 0.6.0 non-render binding asks (builder2 continuation)

Builder's [facade-by-facade audit](flight-upstream.md#2026-11-16-flight-060-non-render-migration-audit)
compares baseline `6de435ab867777a9945c7400458686ff046df9b9` with
`e2771783be94ae973295d77cd3c178b5df74ca2d`. These requests complete that
inventory after builder was reassigned to the selected legacy pin's runtime
failures. They apply to the future HL-primary/C++/JS port; they are not claims
that the Rust implementation lacks these capabilities, only that its generated
Haxe surface does not expose a usable replacement. No adapter fallback is added.

### FileSystem

**Status: open.** FileSystem and FileStat/old host transport types are absent.
File/FileStream and FileReference/List still call the operations listed in the
audit. **Ask:** expose a host-capability-backed, cross-target path and file-I/O
facade: path normalization/join/base/extension, file/directory stat and listing,
create/copy/move/delete, byte/text reads and writes, dialog-handle access, and
range reads with explicit `(offset, length)` semantics. Define byte-buffer
ownership, errors, cancellation and async settlement. File's current synchronous
OpenFL API needs an explicit synchronous-capability contract where available;
Flight may keep modern async transport without promising all hosts are synchronous.
Acceptance: real temporary file write/read/stat/list/delete and FileStream seek/
range read through the public HL/C++ capability; error propagation and stale async
completion guards are observable without a local sys.FileSystem substitute.
Stat acceptance must also distinguish a missing path from a valid zero-sized
file with epoch timestamps; see the dated [native host defect](#2026-11-16-missing-path-stat-returns-fabricated-epoch-metadata).

### Net

**Status: open.** Net/sendNetRequest and its request/response/body contracts are
absent. **Ask:** expose a host HTTP request primitive with method/headers/body,
binary/text response, status/headers, progress, errors and cancellation, including
typed native callback/context and byte ownership. Specify callback scheduling
rather than inferring it from Dynamic results. Acceptance: URLLoader preserves
OPEN → HTTP status → data/COMPLETE or error; URLStream preserves final PROGRESS
before COMPLETE; closing/reloading suppresses stale callbacks. Exercise both
successful and rejected requests through a Flight test transport on HL/C++/JS.

### Loader / image content

**Status: open, lower priority for the resource-queue facade.** Resource loader
queue/progress/cancel operations are gone, but no adapter directly calls the old
flight.Loader facade. OpenFL Loader currently uses Image resource references and
registered IDisplayObjectLoader handlers. **Ask:** document the supported image/
resource load successor and expose the native capability to load/decode bytes or
URLs into image resources with dimensions, lifetime, completion/error and cancel;
expose queue/concurrency/progress operations only where intended as a public Flight
service. Acceptance: Loader.load/loadBytes constructs Bitmap content and LoaderInfo
through Flight, with stale-completion protection and unload/release. Restoring a
queue name alone does not fulfill the image-content requirement.

### Interaction

**Status: open.** Interaction's hit testing, focus, cursor, metadata and input-to-
node routing facade is gone. **Ask:** provide a scene interaction capability that
supports node hit areas/eligibility, point/region/overlap tests, shape precision,
focus/tab order, cursor metadata, pointer capture and a pre-dispatch ingress hook
with cancellation returned to the producer. Acceptance: parented display hit tests,
SimpleButton hitTestState, focus navigation and one native pointer event enter the
OpenFL capture/target/bubble router exactly once. Do not require OpenFL to implement
Flight hit-test algorithms or transport a second native signal backend.

### Application / host window lifecycle

**Status: open.** ApplicationWindow/Application and old hostLime/hostClay/HostWeb
bridges are gone. **Ask:** supply a documented host capability bootstrap usable
from HL/C++ and the browser, with application/window handles, render attachment,
logical/device size and DPR transform, resize/focus/close/lifecycle subscriptions,
frame stepping, pause/resume and explicit teardown. Native window operations
(title/size/position/visibility/fullscreen/min/max/parent) need supported setters
and error/capability reporting. Acceptance: one OpenFL application owns one Flight
host/window/input source, receives ordered lifecycle events, renders one frame,
resizes without double scaling, pauses/resumes and releases listeners/resources.
A minimal headless bootstrap is needed early in the port, full GUI behavior later.

### Sdk and types / async carriers

**Classification: adapter import migration plus missing binding contracts.**
Sdk was an aggregate of modules; replacing wildcard use with explicit imports is
ours, and there is no request to recreate that aggregate. Its removed operations
still require their per-module replacements above and in the render section.
Similarly, root `flight.<Type>` replaces some `flight.types.*` names; do not restore
a duplicate namespace just to preserve imports. **Ask:** publish a generated
supported-export/replacement manifest and usable typed constructors/accessors for
native entities/options, collections, byte buffers, callbacks, nullable handles,
async results and disposal. Specify owned/borrowed lifetimes and null/error values.
Acceptance: a minimal HL program can construct/configure, mutate/query and release
Vector2/Matrix, a byte buffer, one options object and one callback subscription
without casting Haxe structural objects into native pointers. Public OpenFL
objects retain their signatures and allocation/clone behavior.

### Audio / Media playback

**Status: open.** Audio retains resource metadata and partial buffer helpers, but
sample/embedded creation, byte/URL decode and async load functions are absent;
Media playback is also absent. **Ask:** expose decode/load and embedded/sample
construction plus a playback capability with start/seek/loops, stop, completion,
position, volume/pan/rate and peak/sample access as supported. Define channel buffer
copy/lifetime and typed callback scheduling. Acceptance: Sound/SoundChannel creation,
load, playback completion, position and transform state exercise Flight primitives
on HL/C++ without local audio decoding or a dummy playback backend. Devices may
report unavailable capability in headless tests; metadata must still be consistent.

The pinned browser bundle decodes and plays audio through Flight's web
capabilities. OpenFL also uses that path for `Sound.loadFromFile` and tries
the next source in `Sound.loadFromFiles` when the previous load fails.
The packaged OpenFL desktop build supplies the device creation and playback
bindings for SDL and Winit through the borrowed SDL audio capability. It also
adapts the native byte decoder's C callback to load WAV and Ogg files. A
generated binding for these host operations would let the adapter remove its
custom bridge.

### Input capability and subscriptions

**Status: open for host/bootstrap/subscription contract; existing function changes
are adapter work.** attach*Input now takes HostInputIngressCapability, managers are
Dynamic and InputDisposer is opaque. **Ask:** expose construction/access to the
host ingress capability, typed event subscription and manager state, pointer capture
where supported, and a documented disposer operation that actually detaches input.
Acceptance: attach keyboard/pointer/gamepad source, receive one event with correct
indices/modifiers, detach and verify the next event does not arrive; distinguish
freeing a native wrapper from releasing the underlying subscription. OpenFL's
GameInput/Multitouch event ordering stays adapter-owned on top of that seam.

Browser keyboard and text ingress, gamepad input, and the touch-device
capability reach OpenFL through the pinned Flight ESM package. The browser
and native adapters can share `FlightKeyCodes.toOpenFL` for Flight's SDL
key-code values. The native gamepad overlay uses the bundled SDL gamepad
subsystem on either host. Its ABI carries device add/remove, the SDL device
name, the six signed axis values, and digital button transitions. Both
native runtimes drain those records on their window pump. Replacing this
overlay with Flight subscriptions is possible once the producer provides
initial enumeration and the original SDL indices and analog trigger values.

## 2026-11-16 — Step 2 native value precision and byte-result contracts

### Native geometry loses OpenFL Float precision before the adapter can copy results

**Status: open.** Reproduced on Flight
`e2771783be94ae973295d77cd3c178b5df74ca2d`, Haxe 4.3.7, HashLink 1.14.0,
using builder3's checked Linux64 native stage (tar SHA-256
`9ca30c1b80983881ffdc5aa91afaf84e099f2a67357b04478b360ec7f600c277`).
The native Vector2/Vector3/Vector4/Matrix fields and geometry calls use Single;
OpenFL exposes Float fields and the existing JsonAssert compares numbers exactly.
This is separate from allocation, aliasing and lifetime adaptation.

Minimal public-Flight-only reproduction, saved as GeometryPrecisionProbe.hx:

```haxe
import flight.Geometry;
class GeometryPrecisionProbe {
    static function main() {
        var diagonal = createVector2(1, 1);
        var length = getVector2Length(diagonal);
        freeVector2(diagonal);
        var fractional = createVector2(0.1, 0.2);
        var x:Float = fractional.x;
        freeVector2(fractional);
        Sys.println('length=' + length + ' expected=' + Math.sqrt(2)
            + ' exact=' + (length == Math.sqrt(2)));
        Sys.println('x=' + x + ' expected=' + 0.1 + ' exact=' + (x == 0.1));
    }
}
```

Compile `haxe -cp <probe-dir> -main GeometryPrecisionProbe -lib flight
-hl <output-dir>/precision.hl`, then run the staged HL runtime from its output
directory with matching flight.hdll/libflight_ffi.so. Actual results:

```text
length=1.41421353816986 expected=1.4142135623731 exact=false
x=0.100000001490116 expected=0.1 exact=false
```

**Precise ask:** expose supported Float64 geometry operations/storage or a
Float64 value bridge that preserves OpenFL's inputs and computed results. The
adapter can marshal mutable fields and explicitly free owned handles, but cannot
recover precision lost inside native operations. Acceptance: the two equalities
above hold on HL/C++, large/fractional coordinates round-trip, and existing geometry
fixtures run unchanged. Do not loosen assertions, round additional outputs or
replace Flight math in the adapter. A Point marshalling prototype passes the
current point fixture on HL, but that limited fixture success does not resolve
this broader precision gap.

### Compression native byte results lack a usable length and ownership binding

**Status: open, source-proven contract gap; native decode not executed.** At the
same SHA, Compression's old inflateDeflate becomes decompressDeflate. Native
signatures add input lengths and return Dynamic; the HL extern actually returns
hl.Bytes and the C declaration returns void*. compressDeflate/Zlib also return
raw pointers. No generated result length/release contract accompanies these
operations. ByteArray previously received a managed UInt8Array with length and
index access; guessing a native pointer layout or its output size is unsafe.

**Precise ask:** expose an owned byte-result handle or caller-owned output buffer
contract with explicit length, allocation/copy/access, null/error semantics and
release. Define how unknown decompressed length is requested and returned, and
whether input pointers are borrowed only during the call. Acceptance: public HL
and C++ clients compress arbitrary bytes, obtain actual encoded length, decode
zlib and raw-deflate with unknown output length, copy back into Haxe Bytes, and
release every native allocation. ByteArray's position/reset and fixture behavior
must remain intact. No no-op/stub decode or replacement codec was added.

### HashLink large-arity Single arguments corrupt Matrix4 construction

**Status: open; reproduced runtime binding failure.** Flight
`e2771783be94ae973295d77cd3c178b5df74ca2d`, Haxe 4.3.7, HL 1.14.0,
ABI-checked native stage documented above. The independent public-Flight-only
[Matrix4ArgumentProbe](../test/harness/probes/Matrix4ArgumentProbe.hx) constructs
16 distinctive values and reads all elements back before freeing the allocation.

```sh
haxe -lib flight -cp test/harness/probes -main Matrix4ArgumentProbe \
  -hl /tmp/flight-matrix4/probe.hl
# Run with the staged HL runtime and matching flight.hdll/libflight_ffi.so:
/tmp/flight-matrix4/hl /tmp/flight-matrix4/probe.hl
```

Observed with the committed probe on HL (exit 1; the corrupt repeated values
can depend on the caller, but the first mismatch remains element 6):

```text
expected: [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16]
actual: [1,2,3,4,5,6,3,4,7,8,9,10,11,12,13,14]
FAIL Matrix4 constructor argument 6
```

This cannot be a row/column convention difference: input values repeat and the
last two disappear. The same committed probe passes on C++/hxcpp 4.3.2 with all
16 values intact, so this reproduction isolates an HL-specific bridge issue. The raw HL extern takes 16 Single parameters. A separate
identity createMatrix4 plus appendScaleMatrix4 probe produces the correct
2/3/4 diagonal. A scoped Matrix3D port prototype first fails the unchanged fixture
at append[10] (expected 4, got 0), localizing the constructor prerequisite rather
than changing matrix ordering to compensate. The unsuccessful prototype is not
part of the adapter port. This raw-call failure is historical for the adapter.
The carried Matrix3D and Utils3D paths passed on the three supported targets
in the verification recorded below.

**Precise ask:** repair the large-arity Single argument marshalling in the HL
binding/runtime so all 16 values reach Flight unchanged. Verify both HL and C++
with this probe and the adapter's existing matrix3d fixture, and add producer
coverage for scalar float parameters beyond the register/stack boundary. Do not
require compensating arguments, replacement matrix math, or fixture edits in
openfl-flight. Exact binding-layer cause is not asserted by this reduced repro.

## 2026-11-16 — ESM generator value-runtime defects

**Status: open, reproduced generator defects.** Flight-hx
`e2771783be94ae973295d77cd3c178b5df74ca2d`, Haxe 4.3.7, Node 22.23.4.
The installed-extern ZIP pipeline executes the four geometry cases successfully,
but expanding to the eight supported Step 2 scenarios gives **4 PASS / 4 FAIL**:

| Existing unchanged scenarios | Actual JS failure | Reduced cause |
| --- | --- | --- |
| `utils/object-pool`, `utils/dictionary` | `ReferenceError: $global is not defined` | Haxe ObjectMap emits `$global.$haxeUID++`; the scoped generator emits neither the global binding nor UID initialization. |
| `errors/error`, `errors/subclasses` | `isError: expected true, got false` for ArgumentError | The generator copies superclass prototype members but does not establish a prototype chain. A subclass consequently fails `instanceof` its base. |

Both failures reproduce in the Haxe-only
[EsmValueRuntimeProbe](../test/harness/probes/EsmValueRuntimeProbe.hx), with no
Flight or OpenFL imports, fixture I/O, adapter or native ABI. Select
`probe_esm_object_map` for two distinct ObjectMap keys or
`probe_esm_inheritance` for a subclass/base check. For either selector, Haxe's
standard JS generator produces a Node program that passes (exit 0); Flight's
scoped ESM generator compiles but its Node program fails (exit 1) at the stated
cause. This isolates the generator from the TypeScript SDK and adapter guards.

From the adapter root, with the clean pinned Flight-hx checkout above:

```sh
FLIGHT_HX_ROOT=/absolute/path/to/flight-hx
PROBE_OUTPUT=/tmp/openfl-esm-value-probes
mkdir -p "$PROBE_OUTPUT"
# Repeat with probe_esm_inheritance:
PROBE=probe_esm_object_map
haxe -cp test/harness/probes -main EsmValueRuntimeProbe -D "$PROBE" \
  -dce full -js "$PROBE_OUTPUT/$PROBE.cjs"
node "$PROBE_OUTPUT/$PROBE.cjs" # PASS, exit 0
haxe -cp test/harness/probes -cp "$FLIGHT_HX_ROOT/tools/esm" \
  -main EsmValueRuntimeProbe -D "$PROBE" -dce full \
  --macro 'EsmGenerator.use()' -js "$PROBE_OUTPUT/$PROBE.mjs"
node "$PROBE_OUTPUT/$PROBE.mjs" # Expected failure, exit 1
```

The standard ObjectMap output binds `$global` and initializes
`$global.$haxeUID |= 0`; Flight's output references the undefined binding.
For inheritance, the standard output assigns the child prototype using
`$extend(Base.prototype, ...)`; Flight's `genClass` emits a `for` loop copying
properties onto an unrelated prototype. Setting `__super__` alone is metadata,
not JavaScript inheritance. These differences are visible in the emitted files.

**Precise ask:** make Flight's ESM generator preserve the Haxe runtime features
it emits, starting with the global/unique-ID scaffolding needed by ObjectMap
and proper subclass prototype chains (including native Error inheritance).
Add both reduced probes to the producer gate. Acceptance: both selectors pass
under Node with both generators; distinct object keys retain independent values;
subclass instances satisfy their base checks; and the unchanged eight-case
installed-ZIP adapter selection passes JS while retaining HL/C++ results.
The observed four-case failure is the current acceptance gate, not a promise
that no further generator issue will appear after these first failures clear.
No adapter-specific map, injected global, prototype patch, guard fork or fixture
equivalence was added to hide these failures.

## 2026-11-18 Flight 0.6 binding gap recheck

The [generated module inventory audit](#2026-11-18-generated-module-inventory-audit)
expands the namespace search and updates the interaction classification below.

Flight-hx `ce535552a4488e6955acc44b5b3cdf7302d8031c`, Flight producer
`5e1121e4cfdfde289b5373693dd285a2035dd285`. See the
[pin recheck](flight-stack.md#2026-11-18-flight-06-pin-recheck) for the build
and fixture results. The rows follow the IDs in [prioritized asks](flight-0.6-asks.md).
A status applies to the full ask unless the evidence calls out a narrower
closure. Compile errors below came from Haxe 4.3.7 on both native targets.

| Ask | Status | Binding evidence and remaining acceptance |
| --- | --- | --- |
| 1 handles | **PARTIAL** | Flight's upstream smoke passes `createDisplayObject`, `createSprite`, `addNodeChild`, `getNodeParent`, `cloneSprite`, `removeNodeChild` and `flight.Entity.freeRef` on HL and C++. This closes the specific concrete-to-Node Ref and owned hierarchy result defect. Native producer patch 0006 supplies upcasts and registered releases, and the paired-free probe covers `CommandHistory` upstream. Facades still return `Dynamic` for general Ref carriers, and generic callbacks, nested options, and stable adapter-facing identity remain unproven. |
| 2 node | **PARTIAL** | The hierarchy above works. `setScene2dSize`, `Scene2D.scene2dWidth/scene2dHeight`, `setNode2dClip` and `setNodeColorAdjustmentsTint` are bound. `getScene2dRoot(node)` still returns the containing scene, as shown by the producer's `Option<Ref<Scene2D>>` signature, and the scene binding has no display-root property. ColorScaleBias fields now compile, while construction and full color adjustment attachment, authored clip options and sprite texture access still need a usable contract. |
| 3 precision | **OPEN** | Native `createVector2(0.1, 0.2).x` yields `0.100000001490116`. `getVector2Length(createVector2(1, 1))` yields `1.41421353816986` versus `Math.sqrt(2) == 1.4142135623731` on both HL and C++. Exact equality fails in both tests. |
| 4 signals | **PARTIAL** | Producer smoke exercises `enableCommandHistorySignals`, `getCommandHistorySignals` and `freeUnitSignal` on both native targets. The scope/connection controls also remain. Generic registration, dispatch, cancellation and producer callback ingress are still open. `createSignal()` gives `Unknown identifier : createSignal`. |
| 5 render | **OPEN** | `Type not found : flight.Render`. Render state/queue records and helpers do not expose a supported surface/renderer registration, frame draw, offscreen cache, and effect-runner lifecycle for the adapter. The open renderer registration and raw Context3D draw/upload paths remain outside these value gates. |
| 6 bitmap | **PARTIAL** | The specific consuming-region bug is closed. The rebuilt smoke calls `createBitmapRegion`, `setBitmapRegion` and `freeBitmapRegion`, then reads, writes and releases the original Bitmap. The C header states `cloned; caller retains its handle`. A C++ extraction probe sees the earlier pixel after its caller Bitmap changes, so the region is a snapshot. Scalar pixel access and `encodeBitmap` return bindings exist, while Bitmap width, height, data, version and alphaType fields still fail typing. A shared mutable region and host readback contract remain open. |
| 7 host | **PARTIAL** | Native package deployment works on HL/hxcpp, and `flight.Input` exposes `createInputManager`, `attachKeyboardInput`, `detachKeyboardInput` and corresponding pointer methods. `Type not found : flight.Application` and `Unknown identifier : createHostInputIngressCapability`. The opaque ingress type gives no headless bootstrap, application/window lifecycle or demonstrated subscription teardown through a real host. |
| 8 bytes | **CLOSED** | Native `compressDeflate`, `compressDeflateZlib` and `decompressDeflate` expose `NativeByteBuffer.length`, `getByte()`, managed `toBytes()` and `dispose()`. Both targets round-trip nonempty raw and zlib data with decoded length argument `0`. Producer smoke also covers empty raw output and null on invalid zlib input. The buffer data view is borrowed until disposal. ByteArray's Haxe position/reset and fixture acceptance are adapter work. |
| 9 effects | **OPEN** | `createBlurEffect({blurX: 4.0})` reports `Too many arguments`. The zero-argument factory and typed effects/bitmap operation records do not configure authored render effects. |
| 10 texture | **PARTIAL** | The empty generic Texture/Sampler/Texture2D Step 4 paths pass. `getTextureSourceTexture` queries sources, but a source literal still fails with `{ source : Null<Unknown<0>> } should be flight.CreateTextureOptions`, and direct projection fails with `flight.Texture2D should be flight.Texture`. Authored source options, sampler attachment, upload and video/cube-face lifecycles remain open. |
| 11 interaction | **OPEN** | `Type not found : flight.Interaction`. Existing Input and Node functions do not expose the requested 2D hit-area/focus/cursor and cancelable dispatch bridge. |
| 12 font | **PARTIAL** | `FontResource.family` compiles and UTF-8 `Sans Ω` plus the empty string round-trip in the producer smoke on both native targets. `Unknown identifier : registerEmbeddedFont`, and `HostFontLoadingCapability` is opaque. Full face registration and host font loading remain open. |
| 13 layout | **PARTIAL** | The portable module is `flight.Textlayout`; it exposes `getRichTextCharBoundaries`, `getRichTextLineLength` and selection rect queries. `Type not found : flight.TextInput` and an opaque host text capability leave the editing, selection, host attachment and cancelable input contract open. |
| 14 matrix4 | **CLOSED** | The unchanged `Matrix4ArgumentProbe` returns all 16 inputs in order on HL and C++. The producer smoke also passes the large-arity setter. Patch 0004 packs native HL float arguments while preserving the public argument list. |
| 15 audio | **PARTIAL** | `createAudioBuffer` and metadata such as `getAudioResourceDuration` remain available. `Unknown identifier : loadAudioResource` and `Type not found : flight.Media`. Host decode and playback lifecycle remain open. |
| 16 filesystem | **OPEN** | `Type not found : flight.FileSystem` and `Type not found : flight.FileStat`. No generated fallback surface for stat/range or the requested host-backed path/file operations was located. The missing path versus empty epoch file test remains unavailable on 0.6. |
| 17 http | **OPEN** | `Type not found : flight.Net`. `sendNetRequest` and the ordered HTTP transport contract remain absent. |
| 18 loader | **PARTIAL** | `flight.Image.createImageResourceFromBitmap(hostImage, bitmap)` is bound, with a host capability argument. `Type not found : flight.Loader`. Byte/URL decode with completion, cancellation and a full owned Image/LoaderInfo path remains open. |
| ESM generator | **CLOSED** | Both existing Haxe-only probes now pass. The isolated fixture selection runs both error cases and ObjectPool green, with the separate null-key mismatch described in the [pin recheck](flight-stack.md#2026-11-18-flight-06-pin-recheck). |

The seven independent geometry fixtures still cannot run as a group. On both
native targets, Point, Matrix and Vector3D pass in the supplemental selection.
Rectangle stops at `flight.Geometry.freeRectangle` (moved to `flight.Bitmap`).
ColorTransform stops at `Type not found : flight.Materials`. Matrix3D and
Utils3D stop at `Type not found : flight.types.Matrix4`; the native type is now
`flight.Matrix4`. The two display-dependent cases are also still blocked.
PerspectiveProjection first rejects `flight.types.ApplicationWindow`, and
Transform's scenario import reports `Module flight.Node does not define type Node`.
The Matrix4 probe clears the named ABI blocker for trying a Matrix3D port while
the exact-precision gate remains open.

A broader supplementary HL probe combining several inline FFI paths exited
255 with `JIT ERROR 0 (jit.c line 968)` (register allocation in HashLink 1.14).
The unchanged producer smoke and focused raw/zlib length probes run on HL.
The combined probe passes its scene, byte, bitmap snapshot and font checks
when those checks are executed separately on C++. The HL register-pressure
failure limits what can be inferred from the supplemented cases. The
source-built runtime and original Step 4 run succeeded on both targets.

## 2026-11-18 generated module inventory audit

The Flight-hx `ce535552` consumer ZIP (SHA-256
`d903d6571a5448ebdbea47de48e3d8eb29af9481b0af881121095369bf994c4e`) contains
4,408 `.hx` files under `generated/externs/flight/`: 1,241 root modules,
1,056 each for HL and C++, and 1,055 for JS. The file paths and contents
match the checkout's generated tree byte-for-byte. The root contains
2,668 distinct free-function names counted per module, and the generated
type methods yield another 566 distinct type/name pairs.

The review handoff includes `flight-0.6-module-inventory.tsv`, with every
module, source path, backend and declared type, and
`flight-0.6-capability-matches.tsv`, with the grep results for root functions
and public generated type methods. The query covers filesystem/stat, HTTP,
image loading/decode, window/app/run, hit/focus/cursor, playback/channel,
render/draw/frame, signal connection/emission, and text editing/layout.
The grep includes substring matches such as animation frame and particle
emission. The table below uses the declarations and their signatures to
distinguish each candidate from the operation the adapter needs.

| Ask | Status after searching the generated exports | Evidence and remaining boundary |
| --- | --- | --- |
| FileSystem / FileStat | **OPEN — binding absent** | Locked TypeScript exposes `filesystem.statFile`, `FileStat`, and `HostFileSystemCapability`. No generated Haxe file stat, file read/write, directory I/O, range-read or dialog-handle operation appeared under another name. State and validation-status hits operate on unrelated values. |
| Net / HTTP | **OPEN — binding absent** | Locked TypeScript exposes `net.sendNetRequest` and `HostNetCapability`. No generated root function or public type method matched request/fetch/http. URL parsers and audio/image source-selection helpers do not perform transport. |
| Renderer / frame | **OPEN — required bindings absent** | `RenderQueue` and `RenderStateFields` are opaque native types. `Node.invalidateNodeRender` and `Input.endInputStateFrame` are callable maintenance operations. The generated interface still lacks the equivalent of the locked TypeScript `createRenderState` and `registerNodeRenderer`, plus surface bootstrap, frame draw and offscreen/effect lifecycle. |
| Interaction | **PARTIAL — bounded picking primitives available** | Reclassified from OPEN. `Path.containsPathPoint` returned `inside=true outside=false` for a rectangular path on HL and C++. `QuadBatch.hitTestQuadBatchPointExactXy`, `Clip.clipRegionContainsPoint` and `Node.getNodeWorldBoundsRectangle` also expose bounded operations. `Picking.pickScene3d` applies to 3D. The scene-wide 2D target resolver, focus/cursor state, capture and cancellable dispatch bridge are absent. Locked TypeScript has `createFocusManager`, `getNodeCursor` and other interaction functions outside the generated surface. |
| Loader / image | **PARTIAL — references present, loading path absent** | `Image.createExternalImageResourceReference(uri)` authors a reference and `Image.createImageResourceFromBitmap(hostImage, bitmap)` wraps existing pixels with a supplied capability. Native `HostImageCapability` has no generated constructor. The locked TypeScript `resolveImageResourceReference` has no generated counterpart, leaving byte/URL load and decode with completion and cancellation open. |
| Application / host / input | **PARTIAL — input bindings present, host bootstrap absent** | `Input.createInputManager` and `attachKeyboardInput`/`detachKeyboardInput` exist. `connectInputStateToInputManager` returns an opaque `InputDisposer`, and `HostInputIngressCapability` is opaque natively. There is no generated app/window setup, frame-run loop, resize/focus/lifecycle bridge or way to obtain a headless host ingress capability from these bindings. |
| TextInput / layout | **PARTIAL — layout and state bindings present, editing entry points absent** | `Textlayout.computeTextLayout` and range/metrics queries exist. `Text.buildRichTextLayoutParams` requires a `TextMeasureFunction`, which is opaque on native targets. `TextInputState` exposes caret, focus, selection, restriction and password fields. `Input.attachTextInput` attaches host ingress, while the locked TypeScript `enableTextInput`/`getTextInputState` and editing operations are unbound. Field access alone does not supply state acquisition or cancellable editing. |
| Media / audio playback | **PARTIAL — resource bindings present, decode/playback path absent** | `Audio.createAudioBuffer`, `copyToAudioBufferChannel`, `createAudioResource` and resource metadata are present. `canPlayAudioType` queries codec support through a host argument. `AudioChannelState` and host decode carriers do not expose channel start/seek/stop, mixer/device setup or completion subscriptions. The corresponding locked TS media APIs have no generated Haxe entry points. |
| Signals | **PARTIAL — named handles and timers present, generic callback bridge absent** | The smoke verifies command-history unit signal handles, and MovieClip, Node, Scene2D and Text expose enable/get operations. Native `Signals.setSignalTimeout` takes callback function/context arguments for timers. `disconnectSignalConnection` governs an existing connection, and `Input.connectInputStateToInputManager` has specific behavior. The inventory shows no generic connect/emit entry point or host/scene callback bridge with cancellation. |

## 2026-11-18 ESM runtime follow-up

Flight-hx `86c9c6f2e975844bb30e798fd86aa4f1b6c19f2a`, Haxe 4.3.7,
Node 22.23.4.

- **RESOLVED IN ADAPTER — Dictionary null key on JS.** The original expanded
  installed-ZIP gate executed seven passing fixtures and reported
  `FAIL utils/dictionary: fixture.nullKey.exists: expected true, got false`.
  HL and C++ pass the same fixture. A bare `haxe.ds.ObjectMap<{}, String>` with
  a null key reproduces `TypeError: Cannot read properties of null (reading '__id__')`
  under standard JS and Flight ESM. The adapter now stores a null entry
  independently of the backing `ObjectMap`. At `23a0f18`, the expanded gate
  passes 8/8 with the original fixture. This case is closed for Flight.
  See the [November 20 Dictionary verification](flight-stack.md#2026-11-20-dictionary-js-null-key-maintenance).
- **OPEN — abstract length field in the scoped ESM generator.** The ByteArray
  fixture bundles successfully, then aborts at module initialization. The
  generated function's `.length = null` assignment throws
  `TypeError: Cannot assign to read only property 'length' of function`.
  A standalone Haxe abstract over `Array<Int>` with a public
  `length(get, set):UInt` and non-inline accessors reproduces the same error
  under Flight ESM. Standard JS runs it and prints the assigned length `4`.
  The artifact includes the reduced Haxe source and both outputs. The
  generator should omit the synthetic property initialization for accessor-only
  abstract fields. The ByteArray fixture remains unexecuted on ESM while this
  gate fails. At `0f57fa9`, both the original standalone repro and the actual
  ByteArray bundle still fail at the same assignment. Stock Haxe 4.3.7 JS
  executes the standalone repro and prints `2`.

### ByteArray at Flight-hx `b3a8d979`

`1d0b90da` clears the static `length` crash. The installed-archive Node
consumer executes `utils/byte-array` and reaches a distinct failure in
`haxe.Serializer`: `Cannot serialize` an anonymous object.

The same failure occurs with `haxe.Serializer.run({ name: "flight", count: 3 })`
at Haxe 4.3.7, full DCE, and `EsmGenerator.use()`, without any OpenFL adapter
or Flight runtime imports. Stock Haxe JS serializes the object. The ESM
generator emits `ValueType.TObject` as an array, while Haxe's generated
Serializer switches on `Type.typeof(value)._hx_index`, which that array lacks.

On HashLink, OpenFL 9.5.2 itself reads ten zero bytes after
`new ByteArray(); bytes.length = 10;` and ten `readByte()` calls. The
same reference probe under Haxe 4.3.7 interp returned `[1,0,0,0,0,0,0,0,0,0]`.
In OpenFL's eval `__setData`, the copy keeps the original backing allocation
and only copies data up to the original logical length, which is zero here.
The existing interp fixture therefore expects `zeroMemory.allZero: false`
while the native adapter agrees with the HashLink reference. The
`utils/byte-array-compression` fixture checks the Flight-backed operations
independently of that target-dependent result.

OpenFL 9.5.2 also constructs an empty `ByteArrayData` in `fromBytes` and
calls `__setData` before updating its length. The eval copy therefore sees
a logical length of zero. In the reference probe, `loadFromBytes` completed
on both targets with the requested length, but only HashLink preserved both
input bytes (`fe19`). The shared `utils/core` fixture checks completion,
length, initial position, and null input. `NativeByteArrayProbe` checks the
exact payload independently. [OpenFL fromBytes and eval copy](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/utils/ByteArray.hx#L1285).

### Native geometry at Flight-hx `b3a8d979`

The C ABI includes `flight_create_color_scale_bias`,
`flight_free_color_scale_bias`, and `flight_concat_color_scale_bias`. The
generated public Haxe surface exposes `flight.ColorScaleBias` field access,
with `Single` channels, but omits these lifecycle and operation functions on
HashLink and hxcpp. ColorTransform now uses OpenFL 9.5.2's scalar operations
on its public `Float` properties, preserving precision without temporary
native handles or a dependency on the legacy `flight.Materials` module.
DisplayObject still converts offsets to normalized Flight biases when building
its scene-node adjustment. The scalar operations can migrate when Flight
exposes equivalent `Float` precision on all targets.

Transform and the Stage-backed PerspectiveProjection fixture still require
the native display port. The HashLink `geom-display` selection reaches
legacy Application, Stage, NativeWindow, NativeApplication, and
DisplayObjectContainer imports before it can execute either fixture.

### Native utilities at Flight-hx `b3a8d979`

The `utils/core` selection exercises in-memory manifest entries, byte
interfaces, Namespace and QName, PerspectiveMatrix3D, Function, and synchronous
Future and Promise chaining. The broader `utils/surface` and `utils/assets`
comparisons still require the native display, media, and asset-loader ports.
Object accesses children through DisplayObjectContainer, and
AGALMiniAssembler's public `assemble2` takes Context3D. Both therefore pull
those unported types into the native build. On the combined base,
`utils/surface` still stops at Application and NativeWindow imports reached
through its asset and display cases. Timer runs independently of display.
When an application links Lib, Lib installs the callback that honors
`TimerEvent.updateAfterEvent()` on the current Stage. Asset loading and
asynchronous file or network completion still need the upstream services.

The optional ESM comparison for `utils/core` reaches a separate Haxe generator
failure in QName's checked casts. A standalone Haxe 4.3.7 program containing
`var value:Dynamic = new Candidate(); var checked = cast(value, Candidate);`
passes stock JS. With full DCE and `EsmGenerator.use()`, the same program
fails at `$js_Boot.__instanceof` with `ReferenceError: $Bool is not defined`.
The generator emits the `case $Bool` reference without its declaration. The
adapter's ESM harness, HTML5 and npm build steps restore Haxe's missing type
markers in the generated module. Remove this compatibility step when Flight
emits the corresponding declarations.

## 2026-11-18 Matrix3D and Utils3D precision recheck

At Flight `27d25647`, Rust Matrix4 uses `[f64; 16]`. The web Matrix4 still
initializes its storage as a `Float32Array`. The unchanged 9.5.2 Chromium
`Matrix3DTest.test_transpose` detected eight rounded values in the public
`rawData` vector. `Matrix3D.transpose()` now swaps the six pairs in place
at Haxe `Float` precision. The other Matrix4 operations still use Flight.
[Pinned Flight web Matrix4](https://github.com/flighthq/flight/blob/27d25647e94eeb696bbd14bf6965cd081b20d097/packages/geometry/src/matrix4.ts)

`Matrix3D` carries the OpenFL 9.5.2 Float determinant, direct position
accessors, and inverse cofactors for matrices Flight cannot invert at its
larger singularity cutoff. Ordinary inversion still uses Flight.

Ask 3 (**upstream-accepted / pending**) at Flight-hx `86c9c6f`. On 2026-11-18,
the user confirmed Flight geometry will move to Float64 upstream. Close this
ask when a new pinned build passes the exact native precision probes. The
original Matrix3D and Utils3D
fixtures execute and pass on HL, C++ and ESM. The new port continues to use
Flight's native Matrix4 arithmetic, so it inherits Float32 storage and
calculation. The standalone
[`Matrix3DPrecisionProbe`](../test/harness/probes/Matrix3DPrecisionProbe.hx)
still detects that loss:

```haxe
var matrix = new openfl.geom.Matrix3D();
matrix.appendTranslation(0.1, 0, 0);
var translationX = matrix.rawData[12];
var projectedX = openfl.geom.Utils3D.projectVector(matrix, new openfl.geom.Vector3D()).x;
```

Both HL and C++ observed these values, with equality to the Haxe Float
literal `0.1` false:

```text
appendTranslation.rawData[12]: expected 0.1, got 0.100000001490116, exact=false
Utils3D.projectVector.x: expected 0.1, got 0.100000001490116, exact=false
```

The fixture comparisons and numeric policy remain exact. The supplemental
probe fails with exit 1 on each native backend. Compile it from the adapter
root with `haxe -cp src -cp test/harness/probes -lib flight -main Matrix3DPrecisionProbe`
and either `-hl <output.hl>` or `-cpp <output-dir>`. Use the matching Flight
runtime and isolated 0.6 registry.

## 2026-11-18 Step 3 DisplayObject boundary

Flight-hx `86c9c6f2e975844bb30e798fd86aa4f1b6c19f2a`, Haxe 4.3.7.
A standalone Flight probe passes on HL and C++ with
`reparented=true reordered=true detached=true parentAlive=true`.
It creates two display parents and two sprites, uses `addNodeChildAt`,
`setNodeChildIndex`, `getNodeChildAt`, `getNodeChildIndex`, `removeNodeChildAt`
and `getNodeParent`, and releases each returned owned handle and each
original handle through `flight.Entity.freeRef`. This verifies the ownership
and hierarchy operations beneath DisplayObjectContainer.

**DisplayObject is blocked on the published node appearance handle.**
Its constructor calls `__syncFlightNode` after creating a sprite. The
adapter must write `alpha`, `visible`, `name`, and `blendMode` on that
entity, and the scroll-rectangle path must replace and release the clip.
The following errors reproduce with the generated public Flight types on
HL, C++ and ESM, independent of OpenFL imports:

```text
flight.Sprite has no field alpha
flight.Sprite has no field visible
flight.Sprite has no field name
flight.Sprite has no field blendMode
flight.Sprite has no field clip
flight.Sprite should be flight.Node2DFields
flight.Scene2D has no field root
```

`Node2DFields` has scalar alpha and visibility accessors, but the generated
public surface has no typed projection from the registered Sprite handle to
those fields. Casting these distinct opaque carriers would bypass the Ref
and field lifetime contract. `Scene2D.setNode2dClip` supplies a setter.
The current Rust shim clones the supplied ClipRegion Ref into the node,
and replacement drops the node's previous Ref. There is no typed clip
getter on the Sprite. The full color adjustment setter is also absent. Existing
`getScene2dRoot(node)` still returns a node's containing Scene2D, which is
the opposite direction from the root accessor Stage requires.

**Acceptance for the next adapter attempt.** Expose setters/getters on the
concrete registered node Ref, or a typed appearance projection with documented
owner lifetime. Round-trip alpha, visibility, a UTF-8 name, and blend mode
from the published Sprite; replace and clear a clip with documented retain
and release behavior; and retrieve a typed display root from a Scene2D for
Stage. The existing hierarchy probe should keep passing with every owned
handle released. The adapter comparison can then distinguish remaining
interaction and color adjustment gaps from pure import migration.

The selected `display/display-object` and `display/container` fixtures
fail to compile on HL and C++ against the legacy aliases, including
`Type not found : flight.Interaction` and
`Module flight.Node does not define type Node`. The focused typed probe above
shows the missing capability after migrating away from those aliases.
No class port was committed at this boundary.

**BitmapData prerequisite.** The unchanged `display/bitmap-data` selection
also fails compilation at the legacy aggregate and bitmap types. Separately,
the existing `Step4MissingFields` bitmap selector still rejects
`width`, `height`, `data`, `version`, and `alphaType` on HL and C++.
`BitmapData.__fromFlightBitmap` reads dimensions from an existing Flight
handle, so an adapter that only tracks constructor dimensions cannot cover
that path. BitmapRegion snapshots preserve caller ownership. They do not
provide the shared destination mutation that existing bulk pixel paths use.

## 2026-11-18 API map reconciliation

The [legacy API map](flight-api-map.tsv) compares adapter and direct harness
use at legacy `d08b491` with Flight-hx `55136cf` (patch 0012). The table
records the remaining requirements for each ask. Individual operations
have their own classification and evidence in the map. The 20
`ADAPTER-LOCAL` rows cover typed arrays, async and cancellation helpers,
cache bookkeeping, and scratch surface ownership. The asks cover
Flight operations such as transport cancellation and frame rendering.

| Ask | Reconciled status | Effect of the map |
| --- | --- | --- |
| 1 handles | **PARTIAL** | Concrete node creation and hierarchy results use registered owned Refs and matching release. Read/write fields on raw trait carriers still require a supported projection. |
| 2 node | **PARTIAL** | Downgraded the concrete `name`, `alpha`, `visible` and `blendMode` gaps to adapter changes after patch 0012 passed probes on HL, C++ and ESM. Transforms, coordinate conversion and clip assignment have usable binding sequences. The generic typed projection, adjustments collection and scene-to-display-root accessor remain gaps. |
| 3 precision | **Upstream-accepted / pending** | Exact Matrix3D and Utils3D probes still return `0.100000001490116` for `0.1` on both native targets at this pin. |
| 4 signals | **PARTIAL** | Existing connection controls, timers and named signal handles are real. Generic connection, emit and cancellation required by the adapter remain unbound. |
| 5 render | **OPEN** | Frame draw, supported renderer/surface creation and offscreen/cache/effect-runner operations remain absent. State types and invalidation are present. |
| 6 bitmap | **PARTIAL** | Scalar pixels, owned clone and extract/write on a cloned region are usable. An imported Bitmap's dimensions and version are absent. Alpha conversion does not expose its current alpha metadata. Bulk destination writes still need a synchronized update path to the original Bitmap. |
| 7 host | **PARTIAL** | Input manager functions remain available with explicit ingress. Native app/window bootstrap, capability acquisition and lifecycle/frame hooks remain unbound. |
| 8 bytes | **CLOSED for the binding** | Native compression returns length-bearing, disposable buffers. ByteArray's native compression results match. Its independent fixture/runtime failures remain recorded. |
| 9 effects | **OPEN for authored render effects** | Factories allocate defaults. Convolution dimensions and the custom shader key are accessible. The missing authored parameters and render-effect runner still block the adapter. |
| 10 texture | **PARTIAL** | Generic empty textures and sampler values are supported. Source queries are bound; constructors for authored options, Texture2D projection, sampler attachment and upload remain insufficient. |
| 11 interaction | **PARTIAL** | Path, clip, and quad-batch geometry can be used within their own scope. Those operations do not provide node eligibility, focus/cursor, or cancellable pointer routing. |
| 12 font | **PARTIAL** | Font family access is a usable shape change. Face registration and host font loading remain unbound. |
| 13 layout | **PARTIAL** | Textlayout supplies compute and line/character queries. Indexed metric results expose ascent, descent, height and leading. The adapter still needs constructible measurement and format values, RichText and TextLabel factories, and the text-input lifecycle. |
| 14 matrix4 | **CLOSED for the argument defect** | Sixteen-argument construction passes on HL and C++. Native Float64 precision remains covered by ask 3. |
| 15 audio | **PARTIAL** | Buffer and resource metadata operations remain. Decode and channel playback, mixer/device bootstrap and completion are still insufficient. |
| 16 filesystem | **OPEN** | Neither FileStat nor file/path/range operations are in the generated binding. |
| 17 HTTP | **OPEN** | Request execution and response/progress/cancellation are unavailable. |
| 18 loader | **PARTIAL** | Image references and existing-bitmap wrapping are bound. The byte/URL resolve/decode and host capability path remain missing. |

The current boundary probe still rejects direct `Sprite.clip`, a
`Sprite`-to-`Node2DFields` assignment and `Scene2D.root` on all three
targets. The adapter uses the previous clip only to replace or clear it.
`setNode2dClip` takes care of retaining the supplied Ref and dropping the
previous one, so the caller can release its own handle after assignment.
`getNodeTransform2d` and `setNodeTransform2d` provide transform read/modify/write.
`getNodeWorldMatrix` plus Geometry provides coordinate conversion.
`getScene2dRoot(node)` returns the scene containing the input node. Stage
needs the display root given a scene.

## 2026-11-20 API map refresh

Flight-hx `23a0f18` binds more SDK operations and introduces a typed
`FlightNode` on native. The [updated map](flight-api-map.tsv) distinguishes
operations blocked by capability provisioning from missing bindings.

- **1–2 handles and nodes.** Use `FlightNode` for native node creation and
  aliases returned from hierarchy queries. Release each owned wrapper with
  `free()`. Name, alpha, visibility, blend mode, transform fields and clip
  are reachable on native. Call the appropriate invalidation after raw
  field writes. Stage still needs a typed scene-to-display-root accessor,
  a scene Ref release and a background setter. Adjustment append and tint
  operations are bound. The complete stack read, replace and clear are
  still unavailable.
- **3 and 14 geometry.** Matrix3D and Utils3D fixtures pass on all three
  targets. Both exact fractional probes pass on HL and C++. These probes
  close the documented Float64 checkpoint and retain the verified
  sixteen-argument constructor path.
- **5–7 renderer, bitmap and host.** The browser supplies canvas, GL,
  WebGPU, window attachment and frame lifecycle seams. Native surface
  operations still need compatible host capabilities. Legacy renderer
  registration and frame draw remain gaps. Bitmap regions now share
  storage through `shareBitmap`. Width, height, version and direct alpha
  metadata on imported bitmaps remain unavailable.
- **8 byte results.** Native compression now returns an owned
  `ByteResult`. Copy with `toBytes()` and release with `free()`. The
  unchanged native ByteArray adapter still imports `NativeByteBuffer`.
  ESM still aborts during ByteArray module initialization.
- **Other capability-dependent rows.** The map names the handle required by
  each bound operation. Browser element targets do not supply the generic
  input ingress provider. Native app, window, input, audio device, video,
  image encode and text shaper operations depend on host provisioning.
  Legacy HTTP dispatch and file I/O still lack matching exports.

See the [gate results](flight-stack.md#2026-11-20-flight-sdk-coverage-and-api-map-refresh)
for target-specific verification.

### Native TCP Socket transport

The native `openfl.net.Socket` path uses Haxe TCP sockets and the OpenFL
9.5.2 polling and byte-buffer transport. Flight's browser socket bindings
are isolated to the HTML5 branch. The native Flight package does not
supply the socket callbacks required by this OpenFL path. The retained
TCP transport is a future migration candidate.

## 2026-12-02 — desktop WGPU frame bridge

`FlightDesktopFrame` uses Flight's shipped C ABI for render-state ownership,
scene proxies and the begin/draw/end bracket. HashLink uses the existing
`flight.hdll` primitives. hxcpp calls the same C symbols. The bridge owns
only renderer state and proxies. It borrows the host's target and the
client's root for the duration of a frame. Replace the local ABI declarations
when the flight-hx facade exports the complete bracket and proxy lifecycle.

The native smoke uses explicitly released, bitmap-backed Flight nodes and
polls mouse ingress. Production Stage-to-Flight scene construction and
OpenFL input dispatch still need their own integration.

## Carried OpenFL Stage3D implementation

The [Winit Stage3D design](winit-stage3d.md) scopes the neutral WGPU host and
render interfaces needed to run Stage3D alongside the Flight 2D scene.

OpenFL's `display3D/_internal/AGALConverter.hx` and
`display/_internal/SamplerState.hx` provide the shader translation and sampler
metadata until Flight can execute AGAL programs. The converter is carried from
OpenFL 9.6.0-dev `ca023f9` (the `openfl-9.6.0-dev-ca023f9` pin in
`test/harness/vendored-sources.json`): the static `limitedProfile`, the
`separateAlphaTextures` parameter (dxt5 samplers read `<name>_alpha` only when
set; `Program3D` passes the default `true`, OpenFL 9.5.2's output), matrices
declared only for constant registers (a varying read by `m33`/`m34`/`m44` stays a
`vec4` and is multiplied with `dot`, so the program links), and the anisotropic
sampler filter codes. OpenFL detects the profile from Lime's GL version on first
use; here each caller sets `limitedProfile` from its own context immediately
before converting, so desktop GL and WebGL contexts still coexist without a
cached process-wide profile. 9.6.0-dev `AGALConverterTest` covers it. The converter also
carries OpenFL's `utils/_internal/Log.hx` dependency.
The nullable Stage3D value types also carry OpenFL's `NullUtils` macro for
their C# equality and inequality operators.

Flash requests `baseline` by default. `AUTO` attempts hardware before an
eligible software fallback. Forced software is available for baseline and
baseline constrained where the runtime supplies a software renderer. Creation
and failure are reported through the corresponding Stage3D events. The
matching API chooses the highest hardware-supported member of the supplied
list and reports an error when no requested hardware profile is available.
Its documented argument errors cover an invalid profile list entry and a
request made while a previous request is pending.
[Flash request API](https://airsdk.dev/reference/actionscript/3.0/flash/display/Stage3D.html#requestContext3D())
[Flash matching API](https://airsdk.dev/reference/actionscript/3.0/flash/display/Stage3D.html#requestContext3DMatchingProfiles())

The opt-in Winit WGPU preview selects a supported baseline-family profile,
applies its texture limits, and retains the selected profile through recreation.
It has no separately requestable software renderer. The standard family needs
AGAL2 and float textures, with multiple render targets in standard and AGAL3
and instancing in standard extended. These capabilities remain open on the
Winit adapter. [Flash profiles](https://airsdk.dev/reference/actionscript/3.0/flash/display3D/Context3DProfile.html)
[Winit profile probe](../test/display-smoke/src/NativeStage3DProfilesProbe.hx)

Default SDL GL and Chromium follow guarded OpenFL 9.5.2 with Lime 8.3.2.
The default, explicit baseline and standard-family requests, software-mode
request, and matching vectors all create a context reporting `standard`.
The matching observation includes a vector containing only baseline and
baseline extended. A subsequent request re-announces the existing context.
The guarded comparison covers the request result and the reported OpenFL
profile label.
[Stage3D profile parity probe](../test/harness/probes/Stage3DProfileParityProbe.hx)

Pinned Starling 2.8's `RenderUtil.requestContext3D` tries individual profiles
from `enhanced` down through `baselineConstrained` in automatic mode. The SDL
startup replay exercises that sequence and the profile parity probe exercises
OpenFL's matching method separately.
[Pinned Starling source](https://github.com/Gamua/Starling-Framework/blob/da49e0d9a31d6820c3e60479efd8a0b46029ac61/starling/src/starling/utils/RenderUtil.as#L213)

Winit authored GLSL uses the shared GLSL-to-WGPU lowering and the Naga
compiler. The adapter links stage inputs, retains active program reflection,
and maps public matrix uploads to the native uniform blocks. The
[native GLSL probe](../test/display-smoke/src/NativeStage3DGLSLProbe.hx)
compares the public path with SDL.

The first GL path adapts the reference Program3D shader compilation and link
flow, VertexBuffer3D and IndexBuffer3D uploads, and Context3D clear, program
selection, vertex attributes and indexed draw commands. These commands share
the browser's WebGL context and retain the optional Lime desktop GL binding.
AGAL vector and matrix registers use the reference uniform lookup and upload
flow. The public browser `Program3D` and SDL native probe share uniform
reflection, register upload and sampler binding discovery. Flight's desktop
SDL profile supplies a GL context and render-pass,
readback and presentation functions on HashLink and hxcpp. The SDL frame
adapter binds Flight's native 2D scene entry point and can run a Stage3D draw
before the display list in that pass. The repository-owned command bridge in
`native/stage3d` asks the existing SDL instance for GL procedures after
Flight makes the context current. When Flight statically links SDL and hides
that resolver, the bridge checks for a current EGL context before falling
back to desktop OpenGL. HashLink loads the binding as an hdll, and hxcpp
links the same C source. `NativeStage3DCommandsSmoke` exercises AGAL compilation,
buffers, indexed draws, camera transforms, mipmapped textures and pixel
readback on both targets. When the driver exposes `NVX_gpu_memory_info`,
the native GL bridge supplies the reference memory counters for
`Context3D.totalGPUMemory`. `Stage3DBuffers` shares the Stage3D back/front swap,
readback and presentation across browser, Lime, and native SDL. Its native
target backend uses framebuffer blits for multisample resolve and composition
into Flight's active SDL GL pass. The same smoke checks readback,
preservation of the presented buffer during the next draw, and the ordering
under Flight's 2D display list. The Linux app gate runs that smoke with the
default SDL context and with EGL forced through SDL. The opt-in public Winit
Stage3D preview attaches its commands and buffers to the WGPU target supplied
by Flight's display host.

`TextureBase`, `Texture`, `RectangleTexture`, and `CubeTexture` adapt the
reference GL texture storage, raw mip uploads and sampler parameters. Browser
`TextureBase` and the SDL probe share premultiplied bitmap extraction through
`Stage3DGL`. The native probe checks RGBA and BGRA byte order before uploading
and drawing the mipmapped texture.

Flight's Linux Winit BC1 texture path accepts a single-face ATF when both
the compressed-image resolver and the uploader are registered. A 4 × 4
BC1 sprite rendered red through that resolver in the original and rebuilt
SDKs. The lower-level WGPU container uploader accepted the same texture
and a six-face ATF cube. Sampling its 2D view and all six cube directions
gave the same RGBA values as OpenFL's public SDL Stage3D upload. The
registered compressed-image resolver covers only single-face, single-layer
sources. The public Winit preview calls Flight's direct container uploader
from its device-owned texture storage. OpenFL's ATF reader selects the DXT
payloads and its public `TextureBase` dispatches `TEXTURE_READY`. The Flight
patches extend compressed copies to physical block extents and mip generation
to each array layer. The native resource probe compares six faces and three
levels against SDL GLX and SDL EGL on HashLink and hxcpp.
[Native Stage3D resource probe](../test/display-smoke/src/NativeStage3DWgpuResourcesProbe.hx)

The AGAL converter supplies each program's sampler defaults and GL bindings
resolve from its active `samplerN` uniforms. The adapter applies the reference's
word alignment and inferred count for ByteArray register uploads. It fills
missing values with NaN to reproduce the observed overwrite without reading
past the source bytes. The Royale SWC accepts native numeric vectors for
`Context3D.setProgramConstantsFromVector` and `Matrix3D.copyRawDataTo`. The
JavaScript Vector adapter reads their array length directly. The Royale alias
probe verifies explicit and inferred register counts, the starting register,
and in-place matrix copies with a destination offset and transposition.
Stage3D presents a pair of Flight
GL render targets through Flight's fullscreen pass. The carried OpenFL pieces
are the back-to-front swap, positioned composition and draw-state restoration.
The compositor places fractional layer edges using the same pixel centers as
the reference quad, including clipped negative origins and half-pixel ties.
The browser frame probe places the presented front buffer between Flight's
background and 2D display passes. Multisample resolve uses Flight's public
render-pass bracket with color and depth preservation.
DOM Stage3D uses the same Stage3D compositor with a WebGL canvas beneath
Flight's DOM scene. Its context is acquired when a Stage3D layer requests it.
The DOM scene continues rendering during loss of the Stage3D context.
[DOM Stage3D probe](../test/harness/probes/Stage3DDomProbe.hx)
OpenFL applies an opted-in browser zoom change to Stage3D back buffers before
dispatching the Stage event. The compositor preserves the layer's logical size
as the browser canvas changes its pixel ratio. The OpenFL 9.5.2 implementation
stores the zoom option. The adapter follows the documented Flash behavior.
[Context3D API documentation](https://github.com/openfl/openfl/blob/9.5.2/src/openfl/display3D/Context3D.hx#L577)
Stage3D checks the configured pixel dimensions against the context's viewport
limits before allocating GL targets. A rejected request preserves the active
targets and leaves the driver error state clear. The OpenFL 9.5.2 reference
documents `Bad Input Size` for requests above the limit, although the guarded
HashLink run accepted 16,385 pixels on either axis with a reported limit of
16,384. See the [Stage3D specification](spec-display3d.md#construction-and-properties).
After WebGL device loss, the browser window disposes existing Stage3D contexts
and rebuilds its Flight render state. WebGL restores the same JavaScript context
object, so the rebuilt renderer uses a forwarding proxy with a fresh identity
to recreate Flight resources cached by context. Stage3D listeners can then
create new resources before the window emits its restored notification.
Create notifications that are already queued wait for the replacement context.
A lost context drops references to the previous back buffers and bound
resources without issuing GL commands, and a recreated context skips program
and buffer handles whose owner was disposed. A disposed vertex buffer still
assigned to an attribute slot disables the slot on the next draw.
Native Stage3D makes its Lime window's GL context current before GPU commands
so an asynchronous request cannot allocate resources in a different context.

Texture-backed framebuffers use the reference color attachment, cube-face
selection and depth/stencil allocation. The adapter allocates the missing base
faces before binding a cube render target so WebGL accepts the framebuffer.
Faces with uploaded pixels keep their content. `drawToBitmapData` reads the GL back
buffer and writes the clipped pixels into the destination Flight bitmap.
The browser path and native probe share this readback carrier. The SDL probe
checks the bounds of a byte subview and the destination bitmap placement.
The carried `ATFReader`, `ATFFormat`, `ATFGPUFormat` and `ATFType` files
parse OpenFL 9.5.2's block-compressed Adobe Texture Format. The GL adapter
selects an available DXT, PVRTC or ETC1 payload for upload to 2D and cube
textures. The decoder reads into adapter-owned ByteArray blocks. The sampler
binding carries the separate ETC1 alpha texture path. `Program3D` also adapts
the reference GLSL precision declarations and caches linked attribute and
uniform locations. OpenFL 9.5.2 leaves the GLSL constant setters empty.

HTML5 `VideoTexture` keeps the Flight video resource for readiness and
dimensions. The standard Flight GL resolver table has no video entry. The
adapter carries OpenFL's ready-event timing and updates the sampled GL
texture when the HTML video's frame time changes. The resource borrows the
NetStream element, so replacing or disposing the texture leaves playback
under the stream's control.

### Native render context loss

The SDL host overlay (removed at afc19e5d, now in Flight) requested
GL reset notifications and resolves the `GL_ARB_robustness` or
`GL_KHR_robustness` status entry point on the live context. SDL forwards its
reset attribute to GLX. For EGL the overlay uses SDL's context attribute
callback with `EGL_KHR_create_context`. SDL keeps the ordinary GL context as a
fallback on drivers that reject reset notification. When the
context is lost, OpenFL disposes its Stage3D contexts, retires the old renderer,
and creates an unshared context behind the same native window. Pending Stage3D
requests publish `CONTEXT3D_CREATE` before the window's restored notification.
Flight could take over this overlay by exposing reset notification and
replacement on the SDL host, with loss and restored signals for the window.

Winit routes Flight's WGPU device-loss signal through the app-window
render-context loss signal. The device's loss future covers intentional
destruction and loss before the first render state. The window makes a
nonblocking device poll to deliver WGPU's native callbacks. OpenFL retires the frame
renderer and keeps the window and event loop available after notification.
Recovery needs Flight to acquire a replacement device and queue, configure
the existing window surface with that device, and notify clients when the
new capabilities are ready. Stage3D resource recreation depends on that
notification.

The [forced-loss smoke](../test/display-smoke/src/NativeStage3DLossSmoke.hx)
injects the SDL loss notification and exercises real context replacement. It
destroys Winit's WGPU device and checks the terminal notification and retired
render state. On Mesa under Xvfb, EGL negotiated `GL_LOSE_CONTEXT_ON_RESET`.
The GLX display lacked the platform reset extension and used the fallback
context. A native check confirmed that both SDL routes replaced the actual
context on the original window. Winit's loss reached OpenFL while the host
still returned the original device handle.

### Stage vector masks and bitmap sampling

The Stage adapter carries OpenFL's mask ownership and render visibility rules.
The desktop bridge turns Flight Shape commands into contours in the target's
local coordinates and intersects them with the target's scroll rectangle
before installing a Flight ClipRegion. SDL's core GL context uses a stencil
buffer, a dedicated vertex array and core-profile shaders for the clip pass.
The generated native texture API has sampler factories but does not expose
sampler assignment on textures. The bitmap overlay sets the sampler on new
Flight textures so a Stage quality change reaches Bitmap and Tilemap rendering.
OpenFL 9.5.2 samples the rasterized contents of a WebGL TextField smoothly
at every Stage quality. The browser build supplies that texture sampling
choice to Flight's rich text draw. Canvas controls bitmap fill sampling with
Stage quality, as verified by the scaled fill and text probe.

### Synchronous clipboard reads

OpenFL exposes the system text clipboard through HTML, rich text, and text
formats. The desktop adapter uses the same SDL service as TextField on both
window backends. It pumps selection notifications before querying the text
slot, including the first read after a window opens. The native clipboard
watch subscribes to Flight's SDL change capability. Its callback marks a pending
refresh for the shared service pump, which delivers changes to both facades
on the Haxe thread. The adapter releases the subscription before destroying the
service host. The browser keeps a synchronous value for the Clipboard API and
refreshes it from trusted paste events before the application's handlers run.

### Display blend groups

OpenFL composites a blended container or Graphics object as one group. The
group raster draws each child with its own mode, including NORMAL, then the
group's mode combines that raster with the backdrop. The same rule applies
when a NORMAL container is nested inside a blended container. A Bitmap with
a single draw uses its own Flight node's blend mode directly. Graphics
commands recorded with `overrideBlendMode` apply to their own draw segments
inside the group. Chromium, SDL GL, and Winit WGPU check the group overlap
and NORMAL siblings in the public Stage probes.
[ActionScript DisplayObject.blendMode](https://airsdk.dev/reference/actionscript/3.0/flash/display/DisplayObject.html#blendMode)

### Flash appearance reference

The 9.5.2 `BitmapDataTest.test_image` case expects a Lime image on stock
non-Flash targets and `null` on Flash. New Flight bitmaps own Flight pixel
storage and return `null` for the Lime image field. The matching failure
on SDL and Winit HashLink and Chromium is listed as expected-divergent.
[Flash value in the pinned BitmapData documentation](https://github.com/openfl/openfl/blob/b9df4e8d38be928135bb3273ea198b2572e76e5c/src/openfl/display/BitmapData.hx#L151-L157)

The Stage pixel comparison used [Ruffle 0.8.0](https://github.com/ruffle-rs/ruffle/releases/tag/v0.8.0)
at `cd4cb8f` and guarded OpenFL 9.5.2 with Lime 8.3.2 in Chromium. The Ruffle
self-hosted archive has SHA-256
`9c08a0220a79dbe410435499d576d7ce6d0f146b4691ceb1e4e4d46ed2cf0bc4`.
The [SWF source](../test/flight-app/FlashDisplayReference.hx) draws the sample
cells at their authored size. Each blend result below samples the overlap of
two children over background `506070`.
The standalone reference draws half-opacity layer ALPHA in the top row and
full-opacity layer ALPHA in the bottom-right cell. The overlap samples are
at Stage coordinates `(114, 8)` and `(162, 116)`.
The interim 192 × 144 capture uses Ruffle 0.8.0 in Chromium 156 with SwiftShader.
`ruffle-0.8.0-stage.png` records the Stage and `ruffle-0.8.0-pixels.json`
records Stage and `BitmapData.draw` samples from the same SWF. Adobe Flash
Player capture remains open.

| Case | Ruffle Stage | OpenFL 9.5.2 Stage |
| --- | --- | --- |
| Nested color transform on a solid fill and a Bitmap | `682814` on both | `782814` on both |
| MULTIPLY at full container alpha | `143054` | `0A0C0B` |
| ADD at full container alpha | `90E0FF` | `FFFFFF` |
| MULTIPLY at half container alpha | `283649` | `262D37` |
| ADD at half container alpha | `90B0D8` | `B0C0E0` |
| NORMAL with an ALPHA or ERASE child | `804020` for each | `606070` for each |
| LAYER with a half-opacity ALPHA child | `506070` | `606070` |
| LAYER with an ERASE child | `685048` | `606070` |
| NORMAL and LAYER at half container alpha | `546884` for each | `546884` for each |
| Cached NORMAL at half container alpha | `487098` | `487098` |
| OVERLAY, HARDLIGHT and DIFFERENCE | `2860A9`, `2861B8`, `102050` | `4080C0` for each |

Flash color transforms multiply the source channel before adding the offset.
When applying a local transform followed by its parent, the combined offset
is `parentMultiplier * childOffset + parentOffset`. Flight's solid meshes
and inherited transforms use that order. The previous Flight solid mesh
override had produced `C85028` on the original mixed-color Stage smoke.
[ActionScript ColorTransform](https://airsdk.dev/reference/actionscript/3.0/flash/geom/ColorTransform.html#concat())

The Ruffle overlap samples show group compositing for MULTIPLY and ADD with
bitmap caching disabled. The normal and LAYER half-alpha samples both retain
per-child opacity in Ruffle. Bitmap caching changes the half-alpha overlap.
Adobe Flash behavior for applying container opacity per child or to the
composed group remains open. The Stage and `BitmapData.draw` observations
can differ for cached alpha and ALPHA or ERASE children. The table uses the
visible Stage pixels.
[ActionScript DisplayObject.blendMode](https://airsdk.dev/reference/actionscript/3.0/flash/display/DisplayObject.html#blendMode) ·
[ActionScript BlendMode](https://airsdk.dev/reference/actionscript/3.0/flash/display/BlendMode.html)

The group raster uses the current transform and a pooled target clipped to the
viewport. Overlapping draws bake their effective opacity into the raster.

`Graphics.overrideBlendMode` isolates its command stream from neighboring
display objects when the mode reads the destination. The native GL and WGPU
cache passes restore a node's original renderer and transform before resampling
its commands, so subsequent frames keep the same blend. Cairo composes the
same segments through its image renderer. Chromium uses Flight's render-cache
and blend-effect passes. The public Stage probes cover presented and cached
pixels and clearing the Graphics commands.
An opaque LAYER without a mask can draw directly. A fixed-function blend group
composites its raster once. Flight's BlendEffect uses a registered copy of the
pixels already drawn below the group. The same registry supplies the LAYER's
current content to CompositeEffect when an ALPHA or ERASE child is reached.
The adapter applies `DestinationIn` for ALPHA and `DestinationOut` for ERASE,
then writes the effect result back through the active clip. Cached children
use their cached artwork as the effect source. Winit retains copy-source
access on presentation surfaces that advertise it. The WGPU pass patch fixes
stencil discard and rebinds scissor and stencil reference on resume. The
renderer still needs a clip-aware write of the fullscreen effect result.
SDL custom OpenGL render events still use their existing draw order. A container
with those callbacks needs an offscreen pass that can dispatch them during the
display-list draw.

The ActionScript blend modes require a LAYER parent for ALPHA and ERASE. The
Ruffle and Flight SDL GL and Winit WGPU Stage captures agree on both modes
under NORMAL (`804020` in the overlap), half-opacity ERASE in a LAYER
(`685048`), and opaque ALPHA in a LAYER (`804020`). With half-opacity ALPHA
in a LAYER, Ruffle shows `506070` at both the first child's exposed pixel and
the overlap. Flight preserves `804020` at the exposed pixel and shows `685048`
in the overlap. A Flash Player capture is needed to resolve partial ALPHA.
[Pinned Ruffle ALPHA shader](https://github.com/ruffle-rs/ruffle/blob/v0.8.0/render/wgpu/shaders/blend/alpha.wgsl) ·
[ActionScript ALPHA](https://airsdk.dev/reference/actionscript/3.0/flash/display/BlendMode.html#ALPHA)

## Lime 8.4 system and frame pacing (item 3, 2026-12-19)

- **Frame pacing.** Lime 8.4's `FrameProfile`, `FrameOptions`, `BusyWaitMode`, `TimePrecision`, `UncapMode` and
  `VSyncMode` are carried as they are, with `Application`'s configuration code (`frameProfile`, `frameOptions`,
  `vsyncMode`, `configureFrameTiming`, `requestFrame`, and the window attributes that seed them). Lime's
  `NativeApplication` paces its C++ main loop; lime-flight's desktop loop is Haxe (`Application.runDesktop`), so
  `lime._internal.backend.flight.FramePacing` paces it by the same configuration: the profiles' busy-waiting and
  wake-up intervals, the uncapped modes, the background and idle frame rates, `requestFrame` from any thread, and
  millisecond time precision. Flight has no wait-for-event call the loop can use, so it looks for events at the
  profile's interval (1 ms precision, 2 ms balanced, 8 ms low energy) instead of being woken by them. `vsyncMode`
  is kept but not yet applied to the swap interval.
- **Files, the trash and memory** (`lime/native/system`, `lime._internal.flight.SystemFiles`). `System.getFreeSpace`,
  `isHidden` and `isSymbolicLink` carry Lime 8.4's `project/src/system/SystemFiles.cpp`. `privateMemory` and the
  X11 idle time behind `userIdleTime` carry its `SDLSystem.cpp`, loading libX11 and libXss at run time as Lime
  does through SDL. `moveToTrash` carries native-desktop 1.2.2's Linux trash (`Trash.cpp`, MIT): GIO's
  `g_file_trash`, loaded at run time, or else the freedesktop.org home trash for files on the same file system.
  The Recycle Bin and the macOS Trash are not carried, as lime-flight's native builds are Linux ones.
  GIO (`libgio-2.0.so.0`), libX11 and libXss are loaded at run time as desktop platform services with fallbacks,
  as Lime 8.4 itself loads X11, Xss and fontconfig (`SDLSystem.cpp`, `SystemFonts.cpp`); they are not vendored
  libraries (review ruling, 2026-12-19). Without GIO the home trash is used, and without libXss the idle time
  counts this application's input.
  `userIdleTime` otherwise counts from this application's last keyboard, mouse, touch or game controller input,
  as Lime does where the system does not report its own idle time. `cacheDirectory` follows Lime's paths,
  `Locale.preferredLocales` follows SDL's reading of `LANG` and `LANGUAGE`, and `NativeCFFI` gains
  `lime_system_get_directory`, which CacheDirectoryTest calls.
- **Threads and delivery.** Lime 8.4's `ThreadPool`, `WorkOutput` and `BackgroundWorker` are carried whole: they
  are pure Haxe, and 8.4 reworked idle threads (`idleTimeout`) and hands work to the main thread through
  `Application.__onDeliver` and `__requestDelivery`. lime-flight's desktop loop delivers as soon as a delivery is
  asked for, between frames as well, as Lime's TIMER event does. lime-flight's own `BackgroundWorker` is replaced.
  `haxe.Timer` made on a thread with no event loop (`Thread.create`) now runs on the main thread's loop, as every
  Lime 8.4 timer runs from the application's loop, where it used to throw.
- **Sensors and displays.** `Sensor.enabled` (only the browser's accelerometer is read, and its updates stop
  while it is disabled), `sensorByID` and `SensorType.GYROSCOPE` are carried. `Display.onConnect`,
  `onDisconnect` and `onMove` are declared; they are dispatched once the NativeApplication shape's display
  handler lands, fed by the desktop overlay's display events.
- **NativeApplication shape** (review ruling, 2026-12-19). `lime._internal.backend.native.NativeApplication`,
  internal, is `Application.__backend` on native targets, with Lime 8.4's event records carried as they are. Each
  `handle*Event` turns its record into the window host's own signal record (`keyboard`, `mouse`, `touch`,
  `textInput`, `resized`, `moved`, `notifications`, `render`, ...) and dispatches it there, the one path Flight's
  SDL and Winit events take, so an injected event exercises exactly the code a real one does. Its frame timing and
  idle callback are `FramePacing`'s, the desktop loop calls the idle callback while it waits, and `updateTimer`
  runs the main thread's event loop, which runs the timers. What Lime's native window does on its events moved
  into that path: a restore clears maximized, the setter dispatches entering and leaving fullscreen, the window's
  position and size are those its events last gave, audio and timers pause while a window is deactivated, and input
  carries the time the platform took it where it says. `haxe.Timer.stamp()` is Lime's, `System.__getTimer()` in
  seconds since the application started.
  Display events come from the desktop-display overlay's SDL event watch (orientation, added, removed, moved, with
  the display's index as Lime numbers it) and reach `Display.onConnect`, `onDisconnect`, `onMove` and the
  orientation signal through `Application`'s one display handler. Lime's suite injects events through
  `lime_application_test_push_event`, which pushes them into SDL's own queue (display, window and text-editing
  events) so they arrive through the same pump; `OPENFL_FLIGHT_DEBUG_PUSH` prints why SDL refused one. Also carried:
  expose frames after entering or leaving fullscreen and after a restore from it, whole wheel steps when
  `preciseMouseWheel` is off, the creation attribute `displayMode` applied before fullscreen, the window's SDL
  flags and transparency read for the suite, and a closed window's `handle` being null.

## Lime 8.4 drops and clipboard formats (item e, 2026-12-21)

- **Drops.** `Window.onDropStart`, `onDropText` and `onDropEnd` come from every part of a drop, through the shared
  host's `WindowHost.drops` signal, so lime-flight's events stay on the one window-host path. On SDL the parts come
  from Flight's window drop listener (`DesktopWindow::set_drop_listener`, Flight d3f6ae64), which the patch register's
  former `sdl-drop-events.patch` gave before. Winit reports
  only files, so the overlay counts the files it reports between two reads as one drop, between one start and end.
  `NativeApplication.handleDropEvent` dispatches a drop with no window to every window, as Lime 8.4 does. In the
  browser a drop of files or text comes between a start and an end, as Lime 8.4's HTML5 window dispatches it.
- **Clipboard formats.** Lime 8.4's `ClipboardFormat` and `Clipboard.clear`, `getData`, `hasFormat` and `setData` are
  carried, with its private `__isOfFormat` and `__splitFileList`. Flight's clipboard capability holds text only, so
  the text overlay (`lime/native/flight/desktop-text`) gains `openfl_desktop_clipboard_set_items`, `_get_data` and `_has_data`
  over SDL 3's MIME clipboard (`SDL_SetClipboardData`), which SDL serves on X11 and Wayland, without the GTK that
  native-desktop loads for Linux. The types are native-desktop's: `text/html`, `text/rtf`, `text/x-moz-url`
  (UTF-16, as browsers write it), `text/uri-list` (with `x-special/gnome-copied-files` for file managers) and
  `image/png`, made and read with lime-flight's PNG codec; text goes under SDL's text types. Lime 8.4's
  `HTML5Clipboard` is carried for the browser, keeping a paste's text in the shared clipboard cache.
- **Before a window opens.** Lime starts SDL as the application is made, so its clipboard is the system's at once.
  lime-flight's desktop services started with the first window, and before it `Clipboard.text` only kept what was
  set. `Application.__retainDesktopServices` now holds them from the first clipboard use (and the screen timeout's,
  which held them the same way), so the clipboard is the system's before a window opens, until the application
  exits. `NativeCFFI.lime_clipboard_get_text`, which ClipboardFormatTest calls on HashLink, reads it.
- **Drag and drop.** Lime 8.4's `DragData` and `DropAction`, `Window.dropTarget`, `dropAction`, `onDragEnter`,
  `onDragOver`, `onDragLeave`, `onDrop` and `doDragDrop` are carried, with `NativeApplication.handleDragEvent`
  (and the deferred exceptions it gives the next update, which the desktop loop now throws before each frame) and
  `NativeWindow.dragPromises`, which Lime's DragDropTest drives. In the browser,
  `lime._internal.backend.flight.WindowDragDrop` carries the HTML5 window's drag handling; the shared host's
  `WebInput` gives it the window's DOM drag events (`WindowHost.webDragHandler`) and handles those it leaves as
  before, and `WindowHost.webCanvas` names the canvas for Lime's `__backend.canvas`. On native targets a drag's data
  comes from a `DragSource` the drop target lends while its event runs.
- **X11 drag and drop** (`lime/native/dragdrop`, `lime._internal.flight.DesktopDragDrop`). Neither Flight host takes drags
  with their actions or starts them, so native-desktop 1.2.2's XDND (`DragDropLinux.cpp`, MIT), which Lime 8.4 uses
  on Linux, is carried in C: its own X connection and hidden window, `XdndProxy` on each target window (so SDL's and
  Winit's own drops stop on it while it is a target, as with Lime), and a pointer grab for drags out, polled from
  the desktop loop on both window backends. Events are handed out one at a time and answered with the listeners'
  action, which goes back to the source in `XdndStatus` or `XdndFinished`. A drag's data comes as MIME types,
  which `WindowDragDrop`'s X11 source reads in the clipboard's formats; images are PNG through lime-flight's codec
  instead of gdk-pixbuf. libX11 is loaded at run time, as Lime loads it, and it needs the SDK's clipboard formats
  (`openfl_flight_desktop_clipboard_formats`) for the format helpers it shares. Wayland windows, macOS and Windows
  are not carried: `DragData.isSupported` is `false` there and windows stay no drop targets, while files and text
  dropped still reach `onDropFile` and `onDropText`.
- **HashLink's fmt library from source** (`lime/native/fmt`, `lime._internal.flight.HashLinkFormat`). `haxe.crypto.Md5` and
  `Sha1`, `haxe.zip.Compress` and `Uncompress`, and `hl.Format` bind HashLink's fmt library, and a HashLink module
  that holds any of them fails to load without `fmt.hdll` (`module.c(373) : FATAL ERROR : Failed to load library
  fmt.hdll`). Stock Lime 8.4.0-rc.1 ships `fmt.hdll` beside the HashLink it bundles (`templates/bin/hl/Linux64`,
  built by `project/BuildHashlink.xml`), linked against the system's libpng16, libturbojpeg, libvorbisfile and zlib.
  lime-flight runs on whichever HashLink is installed (`FLIGHT_HL_RUNTIME`), and a HashLink built from source
  without its optional libraries has none, so the Lime unit tests that hash with `Md5` and `AssetBundle`'s zip
  reading stopped there. The application now carries its own: HashLink's `libs/fmt` at the commit Lime 8.4.0-rc.1
  pins, with the TurboJPEG API from the pinned libjpeg-turbo, linked with the vendored libpng, libjpeg-turbo,
  zlib-ng, libogg and libvorbis and no system libraries. It exports the same 22 primitives as stock's. It is built
  once into the native cache and copied beside a HashLink application whose generated code still binds `fmt`
  after dead code elimination, from lime-flight's `FlightDefines`, openfl-flight's `ExtraParamsMacro` and
  `build-flight-app.mjs`. Every lime-flight application binds it, as stock Lime's do. Gate: `HashLinkFormatSmoke`
  on a copy of the runtime with no `fmt.hdll`.
- **Compression levels through zlib-ng** (`lime/native/zlib`, `lime._internal.flight.ZlibDeflate`). Lime 8.4's
  `Bytes.compress` with a level went through `haxe.zip.Compress`, which on HashLink is the fmt library above.
  Flight's deflate encoder
  has no levels (one fixed-Huffman block), so native builds deflate through the zlib-ng Lime 8.4 builds, already
  vendored for the image codec, with `deflateInit`'s settings (window 15, memory level 8), raw streams with the
  window bits negated. The collector runs during it, as with Lime's binding. The zlib decoder in the native
  overlay (`lime/native/flight/compression`) lets the collector run as well (2026-12-24): its HashLink primitives block, and
  hxcpp calls them in a GC-free zone, as Lime's own `GCEnterBlocking` does, so a worker inflating no longer
  holds up collections (`CompressionOutputTest` 12/12 on HashLink and hxcpp). LZMA follows below.
- **LZMA presets through the LZMA SDK** (`lime/native/lzma`, `lime._internal.flight.LzmaCompress`, 2026-12-24). Flight's
  LZMA encoder has one fixed mode, so native Lime 8.4 builds compress through the LZMA SDK at the commit Lime pins
  (`openfl/liblzma` `5748ce6a`, `lime/native/thirdparty/lzma`, Lime's `lzma-files.xml`), with Lime's `Encode` carried
  from its `LZMA.cpp`: no level is preset 5 with a 1 MB dictionary, a level is its preset with the preset's
  dictionary capped to the data, no end mark, one thread, and the 13-byte .lzma header. The collector runs during
  it, as with Lime's binding. Decompression stays with lime-flight's `LZMADecoder`, and 8.3.2 builds keep Flight's
  encoder. `CompressionTest` 45/45 on HashLink and hxcpp.
## Lime 8.4 menus and input events (item 2, 2026-12-21)

- **Menus, tray and dock icons.** Lime 8.4's `Menu`, `MenuItem`, `TrayIcon` and `DockIcon` are carried with their
  native backends (`NativeMenu`, `NativeTrayIcon`, `NativeDockIcon`), `Window.menu` and `supportsMenu`,
  `Application.menu` and `supportsMenu`, the window backend's `setMenu`, `popupMenu` and key equivalents, and
  `NativeApplication.handleMenuEvent` and `handleTrayIconEvent`, which Lime's menu and tray tests drive. The
  `lime_menu_*`, `lime_tray_icon_*` and `lime_dock_icon_*` primitives are Haxe in `NativeCFFI` and report no
  support (`getSupport` 0, no tray or dock). The menu model still works without a native menu: items keep their
  state, and key equivalents select items.
- **Divergence: no Linux context or tray menus** (user ruling, 2026-12-21). Lime 8.4's `Menu` says: "Availability
  note: native menus are implemented on Windows and macOS. On Linux, context menus are available when GTK 3 is
  installed and SDL uses X11. On HTML5, menu bars and context menus are drawn in the page, following the window's
  `appearance`, and can be restyled with the `lime-menu` CSS classes. Elsewhere, menus can be created and
  assigned, but are not displayed." Stock Lime shows Linux context menus through GTK 3 under X11 and tray menus
  over D-Bus (AppIndicator), and has no Linux menu bar. lime-flight and openfl-flight add no GTK backend and do
  not load GTK, so on Linux `NativeMenu.getSupport()` is 0: `Window.supportsMenu` and `Application.supportsMenu`
  stay `false`, as in stock, `TrayIcon.isSupported` is `false`, and menus are created and assigned but not shown,
  as the note says for "elsewhere". Lime's suite runs its real-menu cases only on Windows and in the browser, so on
  Linux only `ui.TrayIconTest.testTheEventsCarryThePositionAndButton` and
  `system.ResourceLeakTest.testTrayIconsMadeAndClosedKeepNothing` skip, as they do on a stock host without
  AppIndicator. `system.ResourceLeakTest.testMenuBarsSetAgainAndAgainKeepNothing` also passes without measuring,
  as it checks `Menu.isSupported`; stock measures it on a host with GTK 3 and X11 (2026-12-23). Measured on stock Lime
  8.4.0 (SDL HashLink, Xvfb, 2026-12-28): `Menu.isSupported` is `true` and `NativeMenu.getSupport()` is 1, popup only
  (no window or application menus), through `libgtk-3.so.0` loaded with dlopen on X11 (it is 0 off X11). So stock runs
  that case's measuring branch, which keeps nothing without window menus, and it is recorded as not applicable in
  `test/harness/lime/not-applicable.json` (review ruling, 2026-12-28). An opt-in host capability is asked upstream ("Opt-in Linux popup and tray menus" in
  `flight-upstream.md`).
- **Windows and macOS menus.** Lime builds them in native-desktop (Win32 and Cocoa). They are to be carried as stock
  does; not yet, as neither platform builds here. Until then the primitives above report no support there too.
- **Browser menus.** Lime 8.4's `HTML5Menu` is carried: the menu bar is drawn in the window's element and the
  dropdowns, submenus and context menus over the page, as stock does. `LimeWindowBackend` holds it in the browser
  with stock's `setMenu`, `popupMenu`, key equivalents and appearance, and the application's menu shows in windows
  without their own (`Application.__setMenu`, stock's `HTML5Application.setMenu`). The content goes below the
  bar: a window fitted to its element keeps the bar's height above the canvas (`WindowHost.webSetTopInset`,
  `WebWindowHost.setTopInset`). The shared web input listens on the canvas, not the element, so the bar's own
  events never reach the window, which stock filters out instead.
- **Fullscreen shortcut.** Lime's `NativeApplication` toggles fullscreen on Alt+Enter (Ctrl+Cmd+F on macOS) unless a
  key listener cancels it, once per press. lime-flight's window does the same in its key subscriber.
- **Click count.** `Window.clickCount` is the press's or release's count while its event runs and 0 otherwise, as in
  Lime.
- **Text input on and off** (`lime/native/flight/desktop-keyboard`, `openfl_desktop_keyboard_set_text_input`). Lime's window
  stops the text input SDL 2 starts with (openfl/openfl#2697, so no IME opens unasked) and `textInputEnabled` turns
  it on and off. Flight's hosts take text, starting SDL's text input or allowing Winit's IME, exactly while a text
  attachment is active, and the keyboard overlay attached one for good. It now attaches it only while text input
  is on (define `openfl_flight_desktop_keyboard_text_input`), lime-flight's window drives it from
  `textInputEnabled`, and what arrives is dispatched. openfl-flight keeps it on. SDL 2's `SDL_StopTextInput`
  leaves `SDL_TEXTEDITING_EXT` (a composition over 32 bytes) enabled, so Lime takes one pushed while text input is
  off; the test primitive `lime_application_test_push_event` gives it to the window on the loop's next turn then,
  and drops a short one, as SDL does.
- **Frame pacing in the browser.** `FramePacing` made a `sys.thread.Mutex` and called `Sys.sleep` on every target,
  so no Lime 8.4 HTML5 build compiled. Single-threaded targets now use a lock that does nothing, and only the
  desktop loop sleeps.

## Native harness baseline: default fonts and one desktop detector (review-64ab7fea, 2026-12-22)

The HashLink and hxcpp compares had reported 123 passed, 3 failed and 1 blocked since at least the d1878d01
re-pin. The d1878d01 notes put the failures down to this machine's text measurement. They were not
environmental; both causes were ours. Both targets now pass all 127 scenarios.

- **Default fonts (`text/text-field`, `text/text-field-behavior`, `text/unmapped`).**
  - OpenFL 9.5.2's `TextEngine` takes its Linux default fonts from fontconfig (`fc-match serif`, `sans`, `mono`).
    A face that is not registered or embedded, including the default `Times New Roman`, falls back to the
    `_serif` set.
  - Our desktop fallback list tried Liberation Serif, which has Times metrics, before DejaVu Serif. On this
    machine `fc-match serif` is DejaVu Serif, so "autosize" measured 42 px against stock's 54 px. Line
    heights were short in the same way.
  - The machine has not changed: both fonts were installed on 2026-10-28, and the recorded hl/cpp observations
    (stock 54 px) date from 2026-12-11. The difference appeared once Flight's directory discovery could find
    Liberation Serif.
  - `Font.__desktopTextFamily` now tries fontconfig's family for the generic class first, through the same
    `fc-match` call stock makes, cached per class. The fixed list stays as the fallback where fontconfig is
    absent. The platform is checked at run time, because HashLink builds do not define `linux`.
  - This is carried OpenFL 9.5.2 behaviour. Flash on Linux is undocumented here, so stock stands.
  - A family that is not registered, embedded or installed, such as `Arial` here, falls back to the `_serif` set,
    as in 9.5.2 and in Flash for a missing device font (review ruling, review-b5f27d98). Only `_sans` and
    `_typewriter` (and the `sans`/`monospace` aliases) choose their own class. `text/font-fallback` covers it
    with an invented family name; it failed on HashLink before the change. An installed family is still used
    by name, as a Flash device font is.
- **`display/screen-window` blocked.** Desktop capability defines were detected twice: in `ExtraParamsMacro`
  for haxelib builds (the harness and any `-lib openfl` consumer of openfl-flight), and in `build-flight-app.mjs` for
  app builds. The two had drifted. The macro lacked `screens`, the window controls, icon, mouse lock, drops,
  notifications and capture, the clipboard watch and formats, and `display_modes`. The script lacked
  `text_input_rect`. So haxelib builds silently lost those features, and the harness blocked the screen
  scenario. The macro's `configureFlightDesktop` is now the one detector, and the script calls it. Both paths
  produce the same 66 defines.

## Lime 8.4 video (b30, 2026-12-22)

- **Video** (`lime/native/video`, `lime._internal.flight.VideoDecoders`). `VideoSource`, `VideoDecoder`, `VideoFrame` and their
  enums, `NativeVideoSource` and `HTML5VideoSource` are stock Lime 8.4. The decoder is Lime's own `VideoDecoder.cpp`
  and, on Linux, its GStreamer backend, carried unchanged into the toolkit (`lime/native/thirdparty/lime/media/video`,
  library `video`). C entry points (`VideoDecoderApi.cpp`) replace its CFFI bindings and write the stream's details
  and each frame's as doubles. The header's backend selection keeps GStreamer only: Media Foundation, AVFoundation and
  MediaCodec are not carried, so other platforms build without a backend and report video unsupported.
- **Texture frames (2026-12-28, review-1be1f444).** On Linux the toolkit builds `VideoDecoder.cpp` with `LIME_OPENGL`,
  so `TEXTURE` frames upload each frame to an OpenGL texture as stock does. Haxe needed no change: lime-flight's
  desktop builds define `lime_opengl` as stock's do. Stock links OpenGL and asks SDL for its context; Flight's host
  owns both, so lime-flight carries its own stand-ins in `lime/native/thirdparty/lime/graphics/opengl`:
  - `OpenGL.h` and `OpenGLBindings.h` name the ten calls the decoder makes, which `OpenGLVideoBindings.cpp` resolves
    at run time on the reading thread's context. It uses SDL's `SDL_GL_GetProcAddress` where Flight's host exports
    it; the desktop package links SDL with hidden visibility, so it falls back to EGL, then GLX, as
    `native/stage3d` does. `VideoDecoder.cpp`'s two SDL calls take that context under `LIME_VIDEO_SDL_RUNTIME`.
  - `OpenGLShareGroups.h` keeps stock's `Get`, `Exists` and `Shares`. Stock records each context it makes; here
    `lime._internal.flight.GLShareGroups` numbers the groups of desktop windows whose contexts share (Flight's SDL
    host shares a new context with the one current). Once a decoder exists, each window says which group is current
    when its context is made current, and the last window of a group says it has gone, so a texture given up on
    another thread or after its window went is freed on a context that shares it, as stock does. Applications
    without video don't link the video library for it.
  - Checked on HashLink and hxcpp with Lime's `VideoTextureOpenGLTest` and a lime-flight probe
    (`evidence/video-texture-84/VideoTextureLeakProbe.hx`). The probe opens a decoder, reads up to 100 frames and
    closes it, ten times. It also closes one on another thread, and one after the window it read under has gone. No
    texture stays alive.
- **Loaded at run time.** As stock does, the backend loads glib, gobject, GStreamer, gstapp and gstvideo with `dlopen`
  as a decoder is made. Nothing of GStreamer's is linked, so an application starts without it and takes stock's
  no-decoder paths.
- **Freed when collected.** As Lime's CFFI pointer is: on HashLink the handle is allocated with a finalizer, and on
  hxcpp a finalizer on the Haxe object releases it. Opening, seeking and closing let the collector run.
- `AL.__getSourceInt`, which stock's `NativeVideoSource` reads its sources with, is added over lime-flight's sources.
  `AL.getSourcedvSOFT` stays out, as stock reads it only with `lime_openalsoft`.
- **Tested with GStreamer 1.26.2** (Debian trixie packages, user decision 2026-12-22): `gstreamer1.0-plugins-base`,
  `gstreamer1.0-plugins-good` and `gstreamer1.0-libav` 1.26.2, `libgstreamer1.0-0` 1.26.2. Verifying on another
  machine needs the same packages. Stock Lime 8.4 was run beside it from its release (`openfl-suite-pins`), with its
  dependencies in a registry of its own.
  - On HashLink and hxcpp, every case that passes on stock passes.
  - Two `VideoBytesTest` cases first failed because lime-flight's tools gave the embedded video (`embed="true"`) a
    file on desktop. That was fixed in the tools for every embedded asset; see "Embedded assets on native" below.
  - Two `VideoSourceTest` cases are compiled only with `lime_openal`, which lime-flight does not define.
  - Chromium passes all 20 cases, as stock does.
  - Stock and lime-flight fail alike where GStreamer opens no loopback URL here (5 network cases and a texture case)
    and where there is no audio output.
- **Without GStreamer** (its library and plugin folder hidden from the process), lime-flight on HashLink and hxcpp
  passes every case but the embedded one. Evidence: `evidence/video-b30` beside the repository.

## Embedded assets on native (2026-12-22)

On Lime's desktop and cpp targets, an asset marked `embed="true"` is compiled into the application. Its
`ManifestResources` declares a class for it (`@:image` on a `lime.graphics.Image`, `@:font` on a `lime.text.Font`,
`@:file` on a `haxe.io.Bytes` for every other type), and the manifest entry names that class and no path.
`Assets.getPath` gives null for it, its bytes come from the class, and no copy is written beside the application.
lime-flight's tools copied every asset and rewrote an embedded entry to the copied path, so it was read from a file.

- `FlightPlatform.update` now leaves embedded assets out of the copy, passes them to `ManifestResources.hx`, which
  declares the classes as stock does, and keeps their entries' class names. A font that is not embedded is still
  read from its copied file, as before.
- `lime/extraParams.hxml` adds stock's `@:autoBuild(lime._internal.macros.AssetsMacro.embedBytes())` on
  `haxe.io.Bytes`, which reads the `@:file` resources. `AssetsMacro`, `ImageMacros` and `FontMacro` were carried
  already.
- The browser is unchanged. Stock's template declares only font classes there, not image or byte classes.
- openfl-flight's native `AssetLibrary` does not build Lime's classes, and must not import Lime types; it read
  assets only from files, which the old rewrite had hidden. The tools now add a `resource` field to each embedded
  manifest entry, naming the Haxe resource that the entry's class embeds (`lime.image:ManifestResources:<class>`,
  `LIME_font_<class>`, `__ASSET__:file_<class>`), and openfl-flight reads it with `haxe.Resource` in both its
  synchronous and asynchronous loaders, decoding the bytes as it decodes a copied file. A font is matched by its id
  where a copied file's path was. Stock Lime 8.4's `AssetManifest` parses such a manifest and serializes it back with
  its standard fields unchanged (review's check, `evidence/embed-b30` beside the repository). Approach approved by
  review (review-4de463bb).
- openfl-flight's `ByteArrayData` had dropped OpenFL 9.5.2's `@:autoBuild(lime._internal.macros.AssetsMacro.embedByteArray())`,
  so a `@:file` class extending it (HaxeFlixel's `FlxAssets.VirtualInputData`) was built empty. With the Bytes
  macro above it inherited Lime's `embedBytes`, whose constructor does not fit `ByteArrayData`, and failed to compile.
  openfl-flight now carries `openfl.utils._internal.ByteArrayMacro`, which does what `embedByteArray` does without
  needing Lime, as `BitmapDataMacro` does for `@:bitmap`. It names the resource as Lime does, so with lime-flight on
  the class path the two agree in either order: Lime's finds the resource and leaves the class, and openfl-flight's
  replaces a constructor Lime's added first.
- [Lime's ManifestResources template](https://github.com/openfl/lime/blob/8.4.0-rc.1/templates/haxe/ManifestResources.hx)

## Lime 8.4 web views (b30, 2026-12-22)

- **Web views** (`lime/native/webview`, `lime._internal.flight.WebViews`). `WebView`, `WebViewAttributes`, `WebViewPDFOptions`,
  `NativeWebView` and `HTML5WebView` are stock Lime 8.4. Underneath is Lime's SDL web view glue
  (`SDLWebView.cpp`, carried as `native/thirdparty/lime/ui/FlightWebView.cpp`), over StageWebView 1.1.2's Linux client
  (`EngineClient.cpp`, `WebViewBackendPlatform.cpp` and their headers, unchanged, in
  `native/thirdparty/stagewebview`). C entry points (`WebViewApi.cpp`) replace Lime's CFFI bindings.
- **What the glue changes.** Lime's glue takes its parent from Lime's SDL window. Here the parent is the window's X11
  window, which lime-flight's desktop host gives (`nativeHandle`, kind 3, as drag and drop uses). A window without one,
  such as a Wayland one, gets no view, as Lime's does when SDL gives no handle. Lime asks its SDL application for a
  delivery as a view reports something, and calls the navigation handler from its event pump. Here the loop runs the
  engines' work and polls what they reported on each pass (`NativeApplication.__updateWebViews`), so the handler is
  called where the engine asks, on the main thread. WebView2's bounds, for Windows, are not carried. Windows', Apple's
  and Android's engines are not carried; there the glue is Lime's stub, and views are unsupported.
- **The engine is a prebuilt library, not built from source.** `stagewebview-gtk.so` (Apache-2.0) is the one Lime 8.4
  ships: StageWebView 1.1.2's prebuilt engine, which links GTK 3 and WebKitGTK 4.1. It is carried byte for byte from
  the pinned release (`native/thirdparty/pins.json`: StageWebView-1,1,2.zip, sha256
  `148e4727c51ceff2caa8b7ef5a0ae37ed15a48c1c62c62ef38519fa1b60c9b5e`):
  - `ndll/Linux64/stagewebview-gtk.so`, sha256 `f7f616f61a9e6a8c305e5f065cb7255ea359602d7df11b03ac915d5d87df467f`;
  - `ndll/LinuxArm64/stagewebview-gtk.so`, sha256 `a101bb613e31affa9e16086ea3ba0a7287f86b92ad69335e72009ae52e1e5f75`.
  Building it from its source (StageWebView's `project/build-gtk-engine.sh`) needs `libgtk-3-dev` and
  `libwebkit2gtk-4.1-dev`, which are not approved here (user decision 2026-12-22 covers only WebKitGTK's run-time
  package), so the release's binary is used, as review approved (review-5ef6e86f).
- **Loaded only as a view is made.** `lime._internal.flight.WebViewEngine` puts the engine beside the compiled application when
  web views are compiled in, and lime-flight's tools copy it to the application's folder, as Lime's `include.xml`
  ships it. The client opens it with `dlopen` when the first view is asked for, from beside the binary that holds the
  client, so nothing of GTK or WebKitGTK is linked, and an application without WebKitGTK starts and takes stock's
  no-engine path. `lime-webview` is defined for native builds unless `no-webview` or `lime-no-webview` is set, as
  Lime's `include.xml` does.
- **Tested with WebKitGTK 2.54.5** (`libwebkit2gtk-4.1-0` and `libjavascriptcoregtk-4.1-0`, user decision
  2026-12-22), with stock Lime 8.4 from its release beside it:
  - `ui.WebViewTest`: 21 cases on HashLink and hxcpp and 2 in Chromium, as stock.
  - With `libwebkit2gtk-4.1.so.0` hidden from the process, both start and report stock's "No web engine here" for the
    20 view cases.
  - `app.FrameLoopTest`'s web view case passes. Its four other failures are the loop's own pacing and fail the same
    without web views.
  - Verifying on another machine needs the same package.
  - Evidence: `evidence/webview-b30` beside the repository.

## Lime 8.4 camera (b30, 2026-12-22)

- **Camera** (`lime/native/camera`, `lime._internal.flight.CameraCaptures`). `CameraInput`, `CameraInputDevice`,
  `CameraPosition`, `PermissionStatus`, `NativeCameraInput` and `HTML5CameraInput` are stock Lime 8.4. The capture is
  Lime's own `CameraCapture.cpp` and, on Linux, its GStreamer backend, carried unchanged beside the video decoder in
  the toolkit's `video` library, whose `VideoDecoder.h` it uses. C entry points (`CameraCaptureApi.cpp`) replace its
  CFFI bindings and give the device list as stock's do. As for video, GStreamer is loaded with `dlopen` as it is
  needed, and nothing of it is linked. Android's, Apple's and Windows' captures are not carried, so there the capture
  is stock's fallback that reports cameras unsupported.
- **Tested with the same GStreamer packages as video**, and there is no camera device here (`/dev/video*`), so only the
  no-device paths ran; capturing frames from a camera has not been tried. On HashLink and hxcpp, stock and lime-flight
  pass the same 17 cases, with and without `LIME_TEST_CAMERA=1`, and lime-flight also with GStreamer hidden. Chromium
  passes 18, as stock does. Verifying on another machine needs the same packages, and a camera to go further.

## Lime 8.4 Vulkan (b30, 2026-12-23)

- **Classes, verbatim.** The 37 classes of `lime.graphics.vulkan`, `VulkanRenderContext`, `RenderContextType.VULKAN`,
  `RenderContext.vulkan` and `Window.vsyncMode` are stock Lime 8.4.
- **Natives, carried from Lime** (`lime/native/vulkan`, `lime._internal.flight.VulkanNatives`). These are Lime's own C++:
  - the Vulkan regions of `ExternalInterface.cpp`: the shared helpers, and the 109 `lime_vk_*`,
    `lime_vulkan_renderer_*` and window Vulkan calls with their HashLink versions;
  - `VKRenderer.cpp` and `VKRenderer.h`;
  - the parts of `CFFIPointer.cpp` and `Bytes.cpp` they use.

  Changes from stock:
  - Each call is built only for the target it serves, inside a guard.
  - `VKRenderer` opens the Vulkan loader itself (`libvulkan.so.1`, or `SDL_VULKAN_LIBRARY`), as SDL does, where Lime
    asks SDL for it.
  - Its debug note goes to stderr under `SDL_LOGGING=render=debug`.

  On hxcpp, the calls are compiled into the application and register themselves under Lime's names. Stock's
  `NativeCFFI` declarations (`cpp.Prime._loadPrime("lime", …)`) are carried unchanged. On HashLink they are in
  `flighthost_vulkan.hdll`, and the declarations name that library. `NativeBindingBuild` gained C++ sources and a
  module `include` directory for this.
- **Headers.** The Khronos headers are those SDL bundles at the SDL commit Lime pins (`5d249570`,
  VK_HEADER_VERSION 275). Lime builds against the same headers.
- **Defines.** `lime-vulkan` follows Lime's `include.xml`: on for hxcpp on Linux, and on for any native build with
  `vulkan`, unless `no-vulkan` or `lime-no-vulkan` is set. As in stock, every hxcpp Linux application then carries the
  calls (stock's are in `lime.ndll`). A window is a Vulkan one when it asks for `VULKAN`. With the `vulkan` define, a
  window that names no type and doesn't ask for software rendering is also a Vulkan one.
- **The window.**
  - Lime makes the surface with `SDL_Vulkan_CreateSurface` on its own SDL window. lime-flight's window belongs to
    Flight, so the surface is made from the window's platform handles instead: Xlib, XCB or Wayland. Those handles
    come from a new overlay call, `openfl_desktop_window_native_handles` (`lime/native/flight/desktop-window`), on SDL or Winit.
  - The window reports the matching instance extensions (`lime_vulkan_window.cpp`).
  - The application's vsync mode reaches every Vulkan window at once, as `lime_application_set_vsync_mode` does.
  - `Window.readPixels` reads through the renderer that last presented, as Lime's SDL window does. It gives an empty
    image where nothing has been presented.
- **A Vulkan window has no other renderer on it** (review-6fe89b5e). Lime's Vulkan SDL window carries no OpenGL
  context, so a driver that allows one presentation engine per window never refuses its surface
  (`VK_ERROR_NATIVE_WINDOW_IN_USE_KHR`). lime-flight opens a Vulkan window the same way, through Flight's
  caller-presents backends (Flight d3f6ae64; until then `window-without-renderer.patch`):
  - `SdlHostRenderBackend::None`: the window is made with no OpenGL context and no WGPU surface, and the FFI owns it
    as it owns a WGPU window;
  - `WinitHostRenderBackend::None`, through `flight_create_winit_native_window_from_options`: no WGPU surface and no
    device on the window.

  The overlay asks for these with `openfl_desktop_window_request_sdl_without_renderer` and
  `openfl_desktop_create_winit_host_without_surface`, and its input lookup now also finds an SDL window owned this
  way. `DesktopWindow` opens one when asked (`renderer` false; `openfl_flight_desktop_window_without_renderer`).
  `LimeDesktopWindow` decides the context before the window opens, as Lime does, and opens a Vulkan one this way.
  Where the Vulkan window can't be made (no loader, no handles), the window opens again with its renderer and is an
  OpenGL one, as Lime opens an OpenGL window where SDL can't open a Vulkan one. With no loader, lime-flight on SDL and
  Winit and stock Lime all end the smoke the same way, with an OpenGL primary window. The patch is neutral (no Lime
  names) and asked upstream in `agents/flight-upstream.md`.
  - Flight's surface-free Winit host has no WGPU device unless one is asked for (`request_offscreen_device`), where
    the patch had kept one. `DesktopWindow` asked for the device on every Winit window and refused the window
    without it, so after the move to d3f6ae64 every Vulkan window on Winit failed to open ("Flight could not obtain
    the Winit window capabilities", integration milestone 3, 2026-12-24). It now takes the device only for a window
    with a renderer, the only kind that draws through it (2026-12-25). The re-pin check had built the smoke without
    `-Dopenfl_flight_winit`, so its Winit run opened an SDL window; the four lanes are now run with the backend
    built in. Flight is right here; nothing goes upstream.
- **Not carried.**
  - Only Linux surfaces are made. On Windows, macOS (MoltenVK), Android and iOS there is no surface here, so the
    window stays OpenGL. Those platforms are not built here.
  - `LIME_VULKAN_RENDERER_TESTS`, the fault injection for renderer recovery, is not built. Stock's default build
    doesn't build it either.
- **Tested** against stock's `tests/vulkan-smoke` (Lime's CI check), with lavapipe (`lvp_icd.json`) under Xvfb:
  - stock Lime 8.4.0-rc.1 passes on hxcpp and HashLink;
  - lime-flight passes on HashLink (SDL and Winit) and on hxcpp (SDL), with stock's output line for line, including
    its mailbox present. The windows hold no OpenGL context or WGPU surface: SDL's OpenGL context note, which the
    first version printed, is gone.

  Logs: `evidence/vulkan-b30`. Lime's unit suite has no Vulkan tests. No hardware Vulkan driver has been tried.

## Lime 8.4 audio input (b30, 2026-12-23)

- **Audio input** (`lime/native/audio-capture`, `lime._internal.flight.AudioCaptures`, over `lime/native/thirdparty/openal`).
  `AudioInput`, `AudioInputDevice`, `NativeAudioInput` and `HTML5AudioInput` are stock Lime 8.4. Stock records through
  OpenAL Soft's capture, which it links statically; lime-flight vendors OpenAL Soft 1.25.2 at the same commit
  (`7f9c6de1`), with Lime's `openal-files.xml` and its hand-written CMake outputs and SIMD wrappers
  (`custom/openal`), and links it statically into the binding that `lime.media.AudioInput` and ALC's capture calls
  use (review-0a3ceb6d). An application that uses neither does not link or load it: Lime builds keep every
  non-standard class (`-dce std`) and HashLink resolves every native a program names at startup, so ALC, which
  playback uses too, reaches capture only through interfaces (`lime.media.openal._internal.CaptureBackend`) and
  finds the OpenAL Soft backend (`NativeCapture`) by name. `lime._internal.macros.CaptureMacro`, an after-typing
  macro, adds that backend only when the application uses `AudioInput` or one of ALC's capture calls. Checked on
  HashLink: AudioManagerTest's program names no capture native and ships no capture binding; the capture tests do.
  OpenAL Soft opens its PulseAudio, ALSA and OSS backends itself at run time, as in stock; PipeWire is reached through
  PulseAudio, as Lime's configuration leaves PipeWire out.
- **Backend headers (2026-12-25).** Lime 8.4 enables the same three backends on Linux but ships no PulseAudio or
  ALSA headers; its own build relies on the build machine's `libpulse-dev` and `libasound2-dev`. A lime-flight
  application compiles the binding itself, so it needed those packages too, which integration's clean replay found
  (`pulse/pulseaudio.h` missing). The headers the two backends include, 27 from PulseAudio 17.0 and 20 from alsa-lib
  1.2.14, are now carried at their tags in `lime/native/thirdparty/audio-headers` and searched first; the libraries
  are still loaded at run time. OSS needs only the kernel's `linux/soundcard.h`, which comes with the C library's
  headers. Checked by compiling the three backends with `-nostdinc` against libc6-dev, linux-libc-dev and the
  compiler's own headers only: ALSA and PulseAudio fail as on integration's runner without the vendored headers and
  compile with them.
- **Build.** Lime's list asks hxcpp for C++20 with `cxx_standard`. The hxcpp pinned here (4.3.2) predates it and
  appends `-std=c++11` after a group's own flags, so it cannot compile OpenAL Soft. hxcpp builds therefore link
  OpenAL Soft from the cached archive HashLink links (`lime._internal.flight.NativeToolkit`, which compiles with the group's
  `-std=c++20`; `NativeBindingBuild.ARCHIVED_FOR_CPP`). With an hxcpp that has `cxx_standard`, the toolkit group
  could be built by hxcpp again. libhxcpp, the C++ toolchain pinned since 2026-12-31 (review-a14d081e; README, "The
  C++ toolchain"), has `cxx_standard`; the archive route is kept, as it works on both.
- **Capture only.** Playback stays on Flight's mixer and `lime_openal` stays undefined (12-19 ruling). The ALC calls
  that stock 8.4 adds for capture are carried: `captureOpenDevice`, `captureCloseDevice`, `captureStart`,
  `captureStop`, `captureSamples` with stock's buffer checks (#2748), `getStringList`, `isExtensionPresent`, and the
  `CAPTURE_*` and `CONNECTED` names; `getString`, `getIntegerv` and `getError` answer for a capture device from
  OpenAL Soft. A capture device is a separate handle from Flight's playback devices. The rest of 8.4's ALC additions are
  carried too (2026-12-24): the `ALC_SOFT_system_events` names (`PLAYBACK_DEVICE_SOFT`, `CAPTURE_DEVICE_SOFT`, the
  three `EVENT_TYPE_*_SOFT` values and `EVENT_SUPPORTED_SOFT`/`EVENT_NOT_SUPPORTED_SOFT`), `eventIsSupported` and
  `reopenDevice`. Neither Flight's playback devices nor the capture devices name `ALC_SOFT_system_events` or
  `ALC_SOFT_reopen_device`, so they answer as stock does without those extensions: every event is
  `EVENT_NOT_SUPPORTED_SOFT`, and `reopenDevice` returns `false`, leaving the device on its output. Moving playback to
  another output would need Flight's mixer to choose its output device. `OpenALTest`, which covers them, compiles
  only with `lime_openal`.
  `NativeCFFI.lime_alc_capture_open_device` opens a device past `captureOpenDevice` as stock's native call does, so
  every read from it is refused; Lime's `ALCCaptureTest` opens one that way.
- **Voice processing capture.** Stock opens one on Windows, macOS, iOS and Android; on Linux `VoiceCapture::Open`
  returns null and `AudioInput` records through OpenAL. lime-flight's `lime_voice_capture_*` calls do the same.
  Permission is granted without asking, as stock does on Linux.
- **License.** OpenAL Soft is LGPL-2.0-or-later and offers no other license. Linking it statically, as stock Lime
  does, obliges whoever distributes an application that uses `AudioInput` to give its recipients OpenAL Soft's source
  and a way to relink the application with a modified OpenAL Soft (THIRD_PARTY_NOTICES.md).
- **Tested** (2026-12-23, no sound device here: no `/dev/snd`, so OpenAL Soft finds no capture device). On HashLink
  and hxcpp, `AudioInputTest`, `AudioInputOptionsTest` and `ALCCaptureTest` give stock's result on every case both
  compile, with and without `LIME_TEST_MICROPHONE=1` (with it, the cases that need a device fail on both, with the
  same messages). Stock compiles six more cases only with `lime_openal`: four in `ALCCaptureTest` and two device
  listings in `AudioInputTest`. A probe build with `-Dlime_openal` (not the shipped configuration) gave stock's
  result on all six, with and without the microphone. Logs are in `evidence/audio-input-b30`. Capture from a real
  microphone has not been tried.

## Lime 8.4 screen keyboard (b30, 2026-12-22)

- **Screen keyboard** (`lime.ui.Window`, `lime._internal.backend.flight.WebScreenKeyboard`). Lime 8.4's
  `supportsScreenKeyboard`, `screenKeyboardShown`, `screenKeyboardRect`, `onScreenKeyboardShow` and
  `onScreenKeyboardHide` are stock's, with stock's `__setScreenKeyboard`. It sends a new area again and an unchanged
  one once, and returns a copy of the area.
- **Native.** `supportsScreenKeyboard` is SDL 2's answer: true on Android and iOS; on Linux, true only on a Steam Deck
  (`SteamDeck=1`), whose keyboard SDL's X11 backend reports; false on other desktops. The keyboard's window events
  (15 and 16) reach the window they name, as in Lime's `NativeApplication`, and are ignored for a window that is not
  open. Lime's Android and UIKit code pushes them as an SDL user event, and Lime's test hook does the same. Here, the
  push reaches the window on the loop's next pass, through the main thread's event loop, since SDL's queue does not
  carry Lime's events. A push for window 0 goes to the window with the keyboard focus, which `Window` tracks as SDL
  does. No Android or iOS host pushes it yet: lime-flight has neither target.
- **HTML5.** Stock's `HTML5Window` code is carried as a helper the window keeps until it closes. It uses the
  VirtualKeyboard API's `geometrychange` where the page has the keyboard overlay its content, and otherwise the visual
  viewport, cut short while text input is on at a scale of 1. It reads the API once the keyboard has reported, and
  maps client coordinates to the window through its canvas or element, as stock does.
- Lime's `ui.ScreenKeyboardTest` passes 8 of 8 on HashLink and hxcpp and 7 of 7 in Chromium, as on stock.

## Lime 8.4 file watchers (b30, 2026-12-22)

- **File watchers** (`lime/native/file-watcher`, `lime._internal.flight.FileWatchers`). For Lime 8.4, `FileWatcher` is stock's:
  `dispose()`, the native watcher `handle` (Lime's ResourceLeakTest checks it), and delivery between frames
  (`Application.__onDeliver`). The 8.3.2 build keeps lime-flight's own stat poller, as 8.3.2 has no `dispose()`.
- The native side is Lime's own: its `FileWatcher.cpp` and header, carried into the toolkit
  (`lime/native/thirdparty/lime/system`) with C entry points, over efsw at the commit Lime pins
  (`lime/native/thirdparty/efsw`, MIT, library `efsw`), built with Lime's file list. efsw's own C wrapper is not
  used, because it never frees the listener it makes for each watcher. Two things change in the carried file:
  - its lock is `std::mutex`;
  - Lime's `Application::RequestDeliveryOfCurrent` becomes a flag. The desktop loop takes that flag on each look for
    events (`NativeApplication.__pollFileWatchers`) and then asks for a delivery, as Lime's application does.
- A watcher's native state is made when it first watches a folder, and freed when it watches none or is disposed of.
  So a watcher let go of after `removeDirectory()` or `dispose()` keeps nothing, as on stock. Stock also frees, through
  a finalizer, a watcher that is collected while still watching; that is not carried.
- Lime's tests of the watcher are in ResourceLeakTest and FrameLoopTest, which cannot compile until video, camera and
  WebView are carried. A probe (`evidence/filewatcher-b30`) runs the same on HashLink and hxcpp. It adds a folder and
  refuses a missing one. It hears an add, modifies, a move and a delete, and asks for a delivery. Removing stops it,
  and it watches again after a re-add. After `dispose()` its handle is null and `addDirectory()` is false.

## Lime 8.4 WebSockets (b30, 2026-12-22)

- **WebSockets** (`lime/src/wsproto`). Lime 8.4's `WebSocket`, `WebSocketServer` and `WebSocketError` are carried from
  stock, with their native and HTML5 backends. The native side is Haxe over wsproto 1.2.0 (Apache-2.0), which Lime
  8.4 lists as a haxelib dependency. lime-flight vendors wsproto's sources unchanged into its own classpath rather
  than adding the dependency, so every build and gate that resolves lime-flight finds it without a second haxelib.
  A project that also lists `wsproto` gets whichever comes first on its classpath; the pin is the same version.
- Stock's two native calls change to lime-flight: the secure random source for a client's masks and key
  (`lime_system_get_secure_random_bytes`, now `lime._internal.flight.SystemFiles.secureRandom`, a C port of Lime's
  `SecureRandom.cpp`: getrandom then `/dev/urandom` on Linux, `arc4random_buf` on Apple, `BCryptGenRandom` on Windows),
  and the authorities `wss://` trusts (`lime_curl_get_certificates`, now `lime._internal.flight.CurlNative.certificates`, the PEM
  that Lime's `CURLCertificates.cpp` already gives every curl handle here). `NativeCFFI` keeps
  `lime_system_get_secure_random_bytes`, which Lime's suite calls.
- `NativeApplication` carries `__updateWebSockets` and `__webSocketsPollDelay`. The desktop loop polls the WebSockets
  on each look for events, as it does local sockets, so it never asks the delay; Lime's suite does.
- `net.WebSocketTest` passes 19 of 20 methods (119 of 120 assertions) on HashLink and hxcpp. The failure,
  `testAConnectThatTakesTooLongTimesOut`, is stock's here as well, with the same message: in this sandbox the
  unanswered address is refused at once (`CONNECT_FAILED`) rather than left to time out. `net.HTML5WebSocketTest`
  passes 4/4 in Chromium. The `wss://` case against a public server needs a network, and skips without one.

## Lime 8.4 local sockets (b30, 2026-12-22)

- **Local sockets** (`lime/native/local-socket`, `lime._internal.flight.LocalSockets`). Lime 8.4's `LocalSocket`, `LocalServer`
  and `LocalSocketError` are carried from stock, with its HTML5 backends (`BroadcastChannel`) unchanged. Stock builds
  the native side on native-ipc 1.0.0 (Apache-2.0), a haxelib Lime 8.4 depends on, so its listeners, connections
  and threaded Channel layer are vendored as a host toolkit library (`lime/native/thirdparty/native-ipc`, library
  `ipc`), built from its own file list, as hxcpp and HashLink build the other toolkit libraries. Its shared memory
  is not used. Speaking native-ipc's protocol and names, a connection reaches any program that does, Lime's included.
- Lime's `LocalSocket.cpp` is ported to C over the Channel layer. `NativeLocalSocket` and `NativeLocalServer` are
  stock, with their native calls routed to lime-flight and a handle being the endpoint's id. Lime's native library
  dispatches each event it polls by calling a handler `lime_local_socket_event_manager_register` registered with an
  event record. `NativeLocalSocket.update` does the same from Haxe, and `NativeCFFI` keeps the two calls Lime's suite
  makes (`lime_local_socket_event_manager_register` and `lime_local_socket_update`). `NativeApplication` carries
  stock's `handleLocalSocketEvent`, which defers what a handler throws to the next frame.
- **Polling, not waking.** Lime's SDL loop polls once a frame and is woken from native-ipc's threads by an SDL event
  between frames. lime-flight's desktop loop already looks for events every 1 to 8 ms (`FramePacing`), so it polls
  local sockets on each look instead, once there is a server or a connection, and native-ipc's wake callback does
  nothing. An application without local sockets registers nothing and polls nothing. Its binding is still
  built and linked, as every lime-flight binding Lime's classes reach is under Haxe's default dead-code elimination.
- **Not carried:** stock closes an endpoint when its handle is collected. Here, a server or connection the
  application drops without `close()` stays open until the process ends.
- `net.LocalSocketTest` passes 11/11 methods (263 assertions) on HashLink and hxcpp, and 8/8 (56) in Chromium.
  Stock has no hxcpp result to compare with.

## Lime 8.4 network interfaces (b30, 2026-12-22)

- **Network interfaces** (`lime/native/network`, `lime._internal.flight.NetworkInterfaces`). Lime 8.4's `NetworkInterface`,
  `InterfaceAddress` and `IPVersion` are carried from stock. Only `NetworkInterface`'s two native reads change, from
  `lime_network_interface_get_interfaces` and `_is_supported` to lime-flight's binding. The listing ports Lime's
  `NetworkInterfaceBindings.cpp` POSIX path to C: `getifaddrs` grouped by interface, the MTU from `SIOCGIFMTU`, the
  hardware address from the link-layer entry (`AF_PACKET`, or `AF_LINK` on Apple), and each address's prefix length
  and IPv4 broadcast, in Lime's 0x1F/0x1E records. The browser keeps stock's online and offline events.
- Windows (`GetAdaptersAddresses`) and Android's run-time `getifaddrs` lookup are not carried, as neither builds
  here. Those platforms report the listing unsupported.
- `net.NetworkInterfaceTest` passes 8/8 methods (92 assertions) on HashLink and hxcpp, and 4/4 in Chromium. Its
  network-change case needs `LIME_TEST_NETWORK=1`, which really changes the machine's network, so it is not run.

## Lime 8.4 storage volumes and secure storage (item 3, 2026-12-22)

- **Storage volumes** (`lime/native/system`, `lime._internal.flight.SystemFiles.storageVolumes`). Lime 8.4's `StorageVolume` is
  carried from stock; only its two native reads change, from `lime_system_get_storage_volumes` to lime-flight's binding. The
  list carries native-desktop 1.2.2's Linux `StorageVolumes.cpp` (MIT), written in C: the block devices mounted at
  their own root in `/proc/self/mountinfo`, with the disk's removable flag from `/sys/class/block`, in the records
  Lime's `System::GetStorageVolumes` builds. As on stock, a root on an overlay or other non-block mount is not
  listed, so `testTheSystemVolumeIsListed` fails in a container on both. Windows drive letters and macOS
  (`StorageVolumesMac.mm`) are not carried yet, as neither builds here; there the volumes are unsupported.
- **Secure storage** (`lime/native/secure-storage`, `lime._internal.flight.SecureStore`). Lime 8.4's `SecureStorage` is carried
  from stock, unchanged but for importing `NativeCFFI` only where `lime_cffi` is set. `NativeCFFI` gains the
  `lime_secure_storage_*` primitives, which the class and Lime's suite call, over a C port of Lime's
  `project/src/system/SecureStorage.cpp` Linux store: items in the Secret Service under Lime's schema
  (`org.openfl.lime.SecureStorage`, attributes `application` and `key`), through libsecret loaded at run time,
  so values Lime kept are read here and the other way round. Without libsecret or a Secret Service the store is
  unsupported, as on stock. Windows (DPAPI files) and macOS (the Keychain) are still to carry.

## Lime 8.4 frame loop waits (2026-12-23)

lime-flight's desktop loop (`Application.runDesktop`, paced by `FramePacing`) now runs and waits as Lime 8.4's
native loop does (`SDLApplication`, `NativeApplication.updateTimer`). Stock Lime passes the four `app.FrameLoopTest`
cases this fixes on the same machine.

- **Timers run with the updates.** `haxe.Timer` and the main thread's events (`events.progress()`) run once before
  each update, and between updates only where frames come at an idle frame rate, or at the background frame rate
  while no window can be seen (`FramePacing.timedBetweenFrames`), as Lime's `TIMER` events do. Before, they ran on
  every turn of the loop, so a 10 ms timer ran 100 times a second with 60 updates, where Lime runs it once in each.
- **The loop waits for events.** It waits until the next frame or, between frames, the next timer, and input, a frame
  asked for (`requestFrame`), a delivery (`__requestDelivery`) or an event another thread adds for the main thread
  ends the wait, as Lime's `SDL_WaitEventTimeout` does. Before, it slept in slices of 2 ms (8 ms for the low-energy
  profile), waking 1300 times a second at an idle frame rate of 1 where Lime wakes under 75. The waits are Flight
  gaps, carried in `lime/native/flight/desktop-window` (`openfl_desktop_wait_events`, `openfl_desktop_wake_events`,
  `openfl_desktop_wait_winit_host`). On Winit the wait is Flight's timed pump (`pump_winit_host_timeout`) and its wake
  handle (`WinitHost::wake_handle`, Flight d3f6ae64; until then `winit-event-wait.patch`); the SDL wait stays on SDL's
  own calls. As Lime does where frames come at an idle rate, a thread waits on the main thread's
  event loop and ends the wait when another thread adds an event (`FramePacing.watchMainThreadEvents`).
  The watcher, once started, stays. Where events run only with each frame (no idle or background rate), the loop
  now clears what the watcher saw added before it waits, since those events run with the next frame anyway. Left
  set, one event the main thread added during a frame ended every wait until the next one: at 5 frames a second
  after any test that had set an idle rate, the loop spun at 86 to 101% of a processor, which is why
  `app.FrameLoopTest.testTheWaitForAFrameUsesNoProcessor` passed alone and failed in full runs (2026-12-29).
- **What has no event to end a wait** is still polled: while there are local sockets or file watchers the loop
  looks each 1 to 8 ms as before; WebSockets and web views as often as their poll delays ask, each look while a
  WebSocket is open and not at all once none is, as Lime's loop asks them; and otherwise at least 20 times a second,
  for drags over windows, which X11 gives on a connection of its own.
- **A resized window asks for a frame**, so it is drawn at its new size without waiting out an idle frame.
- The wait blocks the main thread, so it is marked for the collector (`hl_blocking` on HashLink, a GC-free zone on
  hxcpp), which would otherwise wait for it when another thread collects.
- An SDK without the waits builds and runs as before, polling (the `openfl_flight_desktop_event_wait` and
  `openfl_flight_desktop_winit_event_wait` defines).
- **Looking for events does not itself wake the thread.** Haxe's `EventLoop.progress()` begins with a zero-timeout
  wait on its lock, which on HashLink is a voluntary context switch on every call; called each pass for the main
  thread and for the desktop worker loop, it alone took an idle Winit window past the test's bound of 100 a second.
  The loop now reads when the next event is due under the loop's mutex (`NativeWorkerLoop.nextEventTime`, which also
  counts `MainLoop`'s pending events) and calls `progress()` only when one is (`hasDueEvents`).

## Stock OpenFL natively over lime-flight (b19, 2026-12-23)

Unchanged OpenFL 9.5.2 now builds and runs natively over lime-flight, on HashLink and hxcpp under SDL. Before
this, lime-flight's tools built native apps with the openfl-flight frontend only, so the native "stock-openfl"
HaxeFlixel lanes ran openfl-flight. The tools now detect stock OpenFL natively as they already did in the
browser (`lime-stock-openfl`) and build it through the lime frontend, without openfl-flight's sources.

- **One desktop detector.** The Flight desktop package detector (`openfl_flight_native_host`, the
  `openfl_flight_desktop_*` defines, the Stage3D WGPU defines) moved from openfl-flight's `ExtraParamsMacro`
  into the shared `lime._internal.flight.DesktopDefines`. openfl-flight calls it, and the lime frontend calls it directly,
  so both see the same 66 defines.
- **The `native` define.** Native builds define `native`, as real Lime's `include.xml` does. Stock OpenFL's
  native paths test it, embedded font loading among them. Nothing in lime-flight, openfl-flight or lime-flight
  tests it.
- **Windows.** Stock OpenFL makes its windows itself (`openfl.display.Window` calls `lime.ui.Window`'s
  constructor, and stock `Application.createWindow` wires the window signals). Under `lime_stock_openfl` the
  native constructor takes its desktop host from `Application.__openStockWindowHost`, and the stage is left to
  stock OpenFL. Stock Stage's `__renderAfterEvent` reaches `render()` and `contextFlip()` on the window backend,
  which make the SDL GL context current and present it.
- **Fonts.** As Lime's ManifestResources does, each font asset is registered with OpenFL as an
  `openfl.text.Font` copied from Lime's. `lime.text.Font` carries `__fontID`, `__fontPathWithoutDirectory` and an
  empty `__initializeSource` (lime-flight reads a face's names and metrics as it loads it), which stock OpenFL's
  `Font` and `TextEngine` use.
- **BGRA uploads.** Stock OpenFL keeps native bitmaps as premultiplied BGRA and uploads them as BGRA only when
  `getExtension("EXT_bgra")` returns an object; otherwise it uploads BGRA bytes as RGBA, swapping red and blue.
  BGRA pixel data is core in desktop OpenGL from 1.2, and the compatibility context real Lime makes lists
  `GL_EXT_bgra`, but Flight's core-profile context does not. lime-flight's `getExtension` returns `EXT_bgra` on
  desktop OpenGL (not OpenGL ES). openfl-flight does not use this path.
- **Audio.** The stock path opens the default audio device for the first window, as lime-flight's own windows do.
  `AudioBuffer.__srcVorbisFile` exists (always null), since lime-flight decodes Vorbis without Lime's VorbisFile.
- **Winit: out of scope (user, 2026-12-23).** Winit draws through WGPU alone, and stock OpenFL has no WGPU
  renderer, so a stock window on Winit gets a custom context with no Cairo surface and draws nothing. Real Lime
  has no Winit backend. A Cairo-only Winit path is not planned unless it proves useful. The HaxeFlixel check runs
  stock OpenFL under SDL only and rejects `HAXEFLIXEL_LINUX_HOST=winit` with it.
- **Check.** `scripts/check-haxeflixel.mjs` compares native stock OpenFL with the real-Lime reference like the
  browser stock lane (BlendModes included, instead of openfl-flight's Flash blend check). The linux stock-openfl
  FlxSpriteFilters known-divergence record is removed: it was measured on openfl-flight, which those lanes ran
  before. Native stock OpenFL measures 1.89% on HashLink and hxcpp under SDL, inside the 2% artwork limit; the
  browser stock lane, 2.61%, keeps its record.
- **Result.** The HaxeFlixel catalog as stock OpenFL under SDL matches the real Lime 8.4.0-rc.1 reference on
  43 of 43 demos on HashLink and on hxcpp. The first hxcpp pass hit a full shared disk at Tilemap, and its
  FlxPexParser frame differed by 3.56% in particle timing; both, and the three demos left unrun, passed on rerun
  (0.00%).

## Lime 8.4 OpenGL calls (b30, 2026-12-24)

Lime 8.4's `graphics.OpenGLTest` failed 12 of its 36 cases on lime-flight here (9 failures, 3 errors). Stock
passes all 36. Each came from lime-flight's own GL layer, not from Flight:

- **WebGL 2 offsets count elements.** `bufferData`, `bufferSubData`, `readPixels`, the texture uploads, the
  `uniform*v` and `uniformMatrix*fv` calls and `clearBuffer*v` took `srcOffset`, `dstOffset`, `srcLength` and
  `length` as bytes, and the vector uniforms ignored them. As in WebGL 2 and Lime 8.4, they now count elements of
  the view (helpers after stock's `__viewElements`, `__viewBytes` and `__viewPointer`). An offset or length past
  the view is kept within it, as stock Lime keeps it (review ruling 2026-12-24: lime-flight matches Lime, not
  WebGL 2, which would reject it): a negative offset counts from 0, an offset past the end leaves nothing, and a
  length past the view (or negative) takes the rest. Lime's test does not reach that case;
  `LimeNativeGLSmoke` covers it for buffers, a uniform matrix and a compressed upload, where the driver then
  rejects the short block with `INVALID_VALUE`. Raw-pointer calls (`DataPointer` plus a count) still throw
  `OutsideBounds` past their bytes, since nothing there gives a view to keep within. `test/flight-app/LimeNativeGLSmoke.hx` had encoded the byte
  offsets for its Float32 and Int32 views; its calls now give elements.
- **State the native table did not list.** `getFloat(POINT_SIZE)` read 0 and `getIntegeri_v` threw for the vertex
  binding queries, because `openfl_stage3d_getStateCount` sizes each query from a table. It now lists
  `POINT_SIZE`, `POINT_SIZE_RANGE`, `POINT_SIZE_GRANULARITY`, the vertex attribute binding limits, and (indexed)
  `VERTEX_BINDING_BUFFER`, `_DIVISOR`, `_OFFSET` and `_STRIDE`.
- **`getQueryParameter`** returned null. As Lime 8.4 (#2677) it reads the query through the typed getter, with
  `QUERY_RESULT_AVAILABLE` as a Bool. The native GL smoke had asserted the old null; it now checks the result.
- **A buffer mapping is one pointer.** `mapBufferRange` and `getBufferPointerv` gave two `DataPointer` objects for
  one mapping, where Lime's address is one number; they now give the same one while it stays mapped.
- **GL calls go to the current context.** On Lime, a window's `context.gl` calls whatever context is current.
  lime-flight's made its own window's context current on every call. A context made current through Lime's
  `lime_window_context_make_current` now takes every window's GL calls, as on Lime, until the application next
  renders a window (which makes that window's own current, as Lime's loop does). An object is named and deleted in
  the context that made it, as Lime defers a delete from another context to the object's own. Whether an object
  is one is asked of the current context: another context's buffers, textures, renderbuffers, programs, shaders
  and samplers are found there by name, since the contexts share them; framebuffers, vertex arrays, queries and
  transform feedbacks are not, as in GL (`NativeGLCommands.isObjectHere`).
- **Windows' contexts share objects.** Flight's SDL host made each window's GL context on its own. As Lime's SDL
  backend does, `lime/native/flight/desktop-window/sdl-gl-context-sharing.patch` shares a new window's context with the one
  current as it is made, and makes it unshared where sharing is refused (recorded in `agents/flight-upstream.md`).
  lime-flight's own native GL smoke (`test/flight-app/LimeNativeGLSmoke.hx`) had asserted the earlier isolation
  (buffers not found across windows, a delete from another window refused); it now checks Lime's behaviour.
- **`Window.readPixels` reads its own window (#2649).** It makes the window's context current and reads its
  default framebuffer, whatever framebuffer that context has bound, and restores the read binding.

Result: `OpenGLTest` passes 36 of 36 cases (110 assertions, as stock) on HashLink with SDL and with Winit, as stock
does on HashLink. On hxcpp both pass 20 and then crash in `testGLObjectsStayRegisteredWhileOtherThreadsCollect`, a
fault in hxcpp 4.3.2's collector when several threads force collections at once, reproduced without Lime or GL
(`agents/lime-upstream.md`); with that case left out lime-flight passes the other 35 on hxcpp. Logs are in
`evidence/opengl-b30` beside the repo. On libhxcpp 6.2.2, the pin since 2026-12-31, the case passes 10 of 10 runs
alone on stock and on lime-flight (`agents/lime-upstream.md`).

## Lime 8.4 geolocation (2026-12-24)

- **Geolocation** (`lime.system.Geolocation`, `NativeCFFI`). Lime 8.4's `Geolocation`, `GeolocationOptions`,
  `GeolocationPosition`, `GeolocationAccuracy` and `GeolocationError`, with `NativeGeolocation` and
  `HTML5Geolocation`, are carried from stock unchanged. Stock gives Linux and Windows no location
  (`GeolocationStub.cpp`, as AIR gives the desktop none), so lime-flight's `NativeCFFI` answers as the stub does:
  permission denied, not supported, and a start that cannot begin. What a platform reports waits in a queue of at
  most 64, as in stock's `Geolocation.cpp`, for the application's loop, which dispatches it on its next pass through
  the handler the native application registers (`handleGeolocationEvent`, as stock's). Here only the suite's test
  hook (`lime_geolocation_test_push_event`) fills the queue; a push asks the loop for a delivery, as stock's wake
  handler ends its wait.
- Android, iOS and macOS are not carried, as none builds here. GeoClue on Linux is not used, as stock does not use it.
- `system.GeolocationTest` passes all 17 of stock's methods (72 assertions) on HashLink and on hxcpp.
  `ui.DesktopMisuseTest`, which needed nothing new, passes its 4 on both. Chromium does not run here;
  the browser keeps stock's `HTML5Geolocation` unchanged, so integration's browser run is the check there.

## Lime 8.4 typed array reads (item 2, 2026-12-24)

- **Element reads and writes as Lime 8.4 makes them.** lime-flight's typed arrays were Lime 8.3.2's, whose reads go
  through `ArrayBufferIO` and give a `Null<UInt>`, an object HashLink allocates for every element read. Lime 8.4's
  element access is carried into all nine: unsigned reads come straight from the buffer on HashLink, and debug
  builds read 0 outside the view and ignore writes there, as ECMAScript does. Reading 64 elements now allocates
  nothing (`TypedArrayAllocationTest` 2/2), and so do `getPixel32` without a format and `getColorBoundsRect`, which
  read pixels through `UInt8Array` (`ImageAllocationTest` 3/3). The `openfl.Vector` constructor argument Lime 8.3.2
  and 8.4 both declare stays out, as lime-flight imports nothing from OpenFL.

## Lime 8.4 Android font list (item 3, 2026-12-24)

- `lime._internal.text.AndroidFontList`, Lime 8.4's reader for Android's `/system/etc/fonts.xml`, is carried
  unchanged in 8.4 mode. It is plain Haxe, and only Lime's Android build reads it for `Font.fromSystem()`, so
  nothing in lime-flight calls it; `text.AndroidFontListTest` 8/8 on HashLink.

## Lime 8.4 audio output devices and playing together (item 3, 2026-12-24)

- `AudioManager.outputDevices`, `currentOutputDevice`, `setOutputDevice()`, `onOutputDeviceChange`,
  `onOutputDevicesChange` and `playbackMode`, with `AudioOutputDevice` and `AudioPlaybackMode`, are carried in 8.4
  mode. Lime names and chooses devices only through OpenAL Soft (`lime_openal`), which lime-flight leaves undefined
  (2026-12-22 ruling), and Flight's desktop audio host has no device list or choice, so they answer as Lime without
  OpenAL Soft does: no devices, no current device, `setOutputDevice()` false, and the two events never dispatch.
  `playbackMode` is kept, `null` restoring `SOLO_AMBIENT`, and the `lime-audio-playback-mode` define sets its first
  value; only Lime's iOS build applies it to an audio session, which lime-flight has none of.
  `media.AudioOutputDeviceTest` then takes its cases for a build without `lime_openal` and passes both; stock, with
  OpenAL Soft, passes the playback mode case and skips its three device cases here, which have no audio output.
- `AudioSource.playTogether()` starts each listed source once, skipping nulls and a source listed twice, and when one
  throws it starts the rest before rethrowing the first error, as Lime does. Lime starts them in one `alSourcePlayv`,
  in one mixer update; Flight's audio host has no grouped start, so here they start in turn within the one call,
  which can straddle a mixer update. Upstream: a grouped start on Flight's audio voices.
  `MediaMisuseTest.testPlayingTogetherWhatCannotPlayStartsTheRest` fails here as it does on stock: with SDL's dummy
  audio driver no source, played together or alone, has advanced within the test's 50 ms. `AudioSourceTest`'s
  same-mixer-update case needs `lime_sdl_sound` and is classified with item 4. On hxcpp the two classes give the same results (17 of 18 assertions, the
  one failure being that case).

## Lime 8.4 sound from other threads, with no device, and before exec (2026-12-28)

- **Sound fed from another thread.** OpenAL may be called from any thread, and Lime 8.4's `VideoSource` feeds its
  sound from a thread of its own. Flight's SDL service hosts are found only on the thread that made them
  (`flight-ffi`'s thread-local host registry), so our sample-queue calls on that thread failed as if the device had,
  the voice stopped, and the video saw every queued buffer counted as played at once (`VideoSourceTest`'s
  `testRateKeepsTheSoundPlaying`, when a test before it had brought the device up).
  - The `desktop-audio-samples` overlay keeps each host's audio capabilities when it is first used on the host's
    thread; a stream call on another thread uses them (their functions take the mixer's own locks, as SDL's audio
    thread does). The device's status is read only on its thread, and `openfl_desktop_audio_status` answers other
    threads with the status last read there. Both are dropped with the device, as a later host can reuse the address.
  - Lime-side overlay only; Flight is unpatched. The ask is in `agents/flight-upstream.md` (SDL service hosts
    reachable from one thread).
- **Output devices.** `AudioManager.outputDevices`, `currentOutputDevice` and `setOutputDevice` follow stock's
  OpenAL Soft code over the devices lime's OpenAL lists. Flight's SDL host opens the system's default output and
  offers no other, so the list is that one device, marked default; choosing it or following the default keeps the
  sound with no change reported, and choosing a device that is not there leaves the sound on the default and returns
  false, as stock. With no output that plays the list is empty, as OpenAL Soft's with no backend. Choosing another
  real device needs device enumeration and selection from Flight's audio host: a Flight gap for a later item.
- **One lock through OpenAL.** OpenAL Soft keeps its state under its own locks, so any thread may call it. Lime's
  OpenAL emulation had none: a device closed on the main thread while a worker fed one of its sources cleared the
  device's Int-keyed tables under the worker's lookup, which HashLink's runtime (`hl_hifind`) then divided by a bucket
  count of zero (SIGFPE, seen once in a 50-cycle race probe). `OpenALLock`, re-entrant, is held through every public
  `AL` and `ALC` call (`OpenALLockMacro`, added by `extraParams.hxml`, so the public classes are unchanged), and through
  the output's pump and closing where they reach OpenAL's own voices. `lime.media.AudioSource`'s voices stay outside
  it, as their completion runs application code. A 200-cycle probe passed three times on HashLink and once on hxcpp.
- **No output device.** OpenAL Soft leaves out its null output by default (`alc.cpp`), so where no playback backend
  works stock Lime has no device: `ALC.openDevice` returns null with `ALC_INVALID_VALUE`, and an `AudioSource` gets no
  OpenAL handle, so `play` does nothing and its time stays at 0. lime-flight does the same when Flight's SDL output did
  not open: `ALC.openDevice` fails, and `AudioSource.play` does nothing. Stock OpenFL 9.5.3's `Sound.play` then
  returns a channel whose position stays 0, measured on this machine (no sound device) against stock Lime 8.4.0 and
  over lime-flight; openfl-flight's own `Sound.play` gives the same.
- **Sound before `Application.exec`.** Stock Lime calls `AudioManager.init` in `NativeApplication`'s constructor, so
  a sound played from an app's `Main` constructor reaches the device. Our device came up with the desktop services,
  which started at `exec`. `ApplicationMain` now hands the project's company and file to `Application` before it is
  constructed, the application starts its desktop services there, and a loop without a window pumps them, waiting
  at most 10 ms while a streamed voice plays.

## Icons in lime-flight's tools (2026-12-27)

Lime's tools make icons through its native library and `svg.n`; lime-flight's tools run in Neko without a native
library and ship no `svg.n`. Review ruling (2026-12-27): projects using Lime's default icon or a PNG get stock's icons
on every target, including a first html5-only build, with no native build.

- **PNG icons.** `lime/tools/ToolImage.hx` is the part of `Image` that `IconHelper`, `ImageHelper` and `BMP.encode`
  use, in pure Haxe: PNG read and written with the carried `format` 3.8.0 (`format.png.Reader` and `Tools`, and the
  inflate tools they need, added beside the writer), and `resize` as Lime 8.4.0's `ImageDataUtil.resize` without
  CFFI. The tools compile Lime's icon code against it (`import ToolImage as Image` under `lime_flight_tools`). A
  1024 px PNG resized down and a 48 px PNG resized up to the 192 px favicon match stock 8.4.0's pixel for pixel: no
  resampling difference. JPEG icons need the native decoder and are not read.
- **Lime's default icon.** `lime/templates/default/icon.svg` is carried with the template path Lime's `include.xml`
  declares, and `lime/tools/flight/default-icon/<size>.png` holds stock 8.4.0's `svg.n` renders at every size its
  tools write (favicon 192, Linux 256, the `.ico` members 16 to 768, the `.icns` members 16 to 1024).
  `ImageHelper.rasterizeSVG` returns the render for that SVG. `test/flight-app/default-icon.mjs check <Export>`
  compares a project's favicon, Linux `icon.png`, Windows `ApplicationMain.ico` and macOS `icon.icns` with the
  fixture captured from stock's (`test/fixtures/lime-8.4.0-default-icon.json`): decoded pixels of PNG members, raw
  bytes of the BMP and PackBits members.
- **Custom SVG icons without a native build (review-6a54d8f3 and review-32da440e, 2026-12-31).** No target builds
  or runs a native program for an icon: `lime/tools/flight/image-tool.mjs`, called for `svg.n`'s `process` command by
  `ImageHelper.rasterizeSVG` (desktop icons and the html5 favicon alike), runs `lime/tools/flight/svg-raster/SVGRaster.hx` in Haxe's interpreter
  (`haxe --run`), with `svg.n`'s `process` arguments. It is the same svg library drawing into a Shape that is drawn
  into a transparent white bitmap, over stand-ins (`svg-raster/stand`, on that classpath only): `openfl.geom` Point,
  Rectangle and Matrix as stock's, `openfl.display` enums, Shape, Sprite, BitmapData, and a `Graphics` that records
  the drawing in Flash's model (each fill's subpaths closed and filled even-odd, then its lines) for `RasterCanvas`, a
  premultiplied rasteriser in Haxe with solid, linear and radial (focal point; pad, reflect, repeat) paint. Icons are
  Lime tool output, where stock is the standard (review ruling, 2026-12-31), so it draws as stock's svg.n does through
  Cairo, in the tools only (runtime drawing follows Flash and is unchanged):
  - coverage from `TorCoverage`, a port of Cairo 1.18's `cairo-tor-scan-converter.c` (15 sub-rows at 1/256 px, exact
    full rows, 24.8 fixed point, `GRID_AREA_TO_ALPHA`), even-odd for fills, non-zero for strokes;
  - curves flattened by Cairo's `_cairo_spline_decompose` at its default tolerance (0.1 px) after
    `CairoGraphics.quadraticCurveTo`'s cubic; stroked curves offset along the curve's own tangent at each point, as
    `cairo-path-stroke-polygon.c` does, with a fan only past its cusp tolerance;
  - round caps and joins from Cairo's pen (`_cairo_pen_vertices_needed` at tolerance 0.1); mitre and bevel joins; a
    path back at its start keeps its caps, as stock's does;
  - stock's Graphics cache clip: stock draws through a cache whose origin is the bounds' origin (`__inflateBounds`
    with `__strokePadding`) rounded to a whole pixel, `ceil(size + 1)` wide and high (`Graphics.__update`), so an SVG
    whose left or top edge lands at a fraction of .5 or more loses that edge's anti-aliased row or column, here too.
  `format.gfx.GfxBytes` is replaced by its type alone, as the rasteriser never serialises. 0.34 s for a 192 px favicon,
  2.8 s at 1024 px.
  - Against stock 8.4.0's `svg.n`, premultiplied, at 16, 32, 192 and 256 px (44 images: Lime's and OpenFL's default
    icons, HaxeFlixel's logos and demo icons, Flight's host-probe icon, the gate's feature SVG and a gradient test):
    none has a pixel more than 10% off; 37 have none more than 4%, the other 7 at most 4 pixels (worst 18 levels), all
    on straight stroke edges. Cairo strokes a path as one outline, where this unites a quad a segment with its joins;
    the extra edges start inside pixel rows, so Cairo's converter samples a few rows exactly that this samples by
    sub-row, or the reverse. Matching those would take a port of Cairo's polygon stroker,
    which review ruled out (2026-12-31). The native image tool this replaced (openfl-flight's `Graphics` built against
    the Flight desktop package) had, on Lime's icon at 192 px, 926 pixels more than 8 levels off and 92 more than 32.
  - `test/flight-app/check-svg-favicon.sh` (gate) updates a project whose icon is `test/flight-app/svg-icon/icon.svg`
    for html5 and, on Linux, for C++ and HashLink, and compares the favicon and `icon.png` with stock's
    (`test/fixtures/lime-8.4.0-svg-favicon.png` and `lime-8.4.0-svg-icon-linux.png`, copied from stock's own updates
    by `svg-favicon.mjs capture`): no premultiplied channel more than 25 levels (10%) off and at most 4 pixels more
    than 10 (4%), as review ruled (measured: favicon 8 and none; `icon.png` 16 and one). It also fails if the html5
    update starts a native build.
- **FlightPlatform** writes them where stock's platforms do: the HTML5 favicon (linked from the page), Linux's
  `icon.png` beside the application, the Windows `obj/ApplicationMain.ico` and the macOS bundle's `icon.icns` named by
  `CFBundleIconFile`. Not done: embedding the `.ico` in a Windows executable (stock's resource script), see
  `agents/platform-checklist.md`.

## Desktop Graphics paints in command order (2026-12-27)

The desktop shape rasterizer (`lime/native/flight/desktop-shape-rasterizer`) painted every fill region of a shape,
then every stroke region, so a line drawn before a later fill showed over it. Flash and stock OpenFL paint in command
order: each `beginFill`/`endFill` closes a group whose fill is painted and then its lines, and later groups cover
earlier ones (stock's `CairoGraphics` flushes fills and then strokes at each of them). The rasterizer now splits the
command stream at the authored fill commands and paints group by group, each new group starting with the line style
still in effect and a move to the pen. Found through Lime's default icon: its outline stroke was painted over the
white faces drawn after it. Probe: a stroke-only square, then a white rectangle over its right edge
(`FFFFFFFF` at the overlap on stock OpenFL 9.5.3 Neko; `FF00FF00` before the change).

**Flash over stock: a line carried across `beginFill` (review ruling, 2026-12-27).** A path that goes on without a
`moveTo` after `beginFill` (`moveTo(10, 10); lineTo(30, 10); beginFill(...); lineTo(50, 10); ...`). Flash keeps the
pen: `beginFill` does not move it, and drawing after it continues from the current point, so the segment from (30, 10)
to (50, 10) is stroked and the fill starts there (Adobe ActionScript 3.0 reference, `Graphics.beginFill` and
`Graphics.lineTo`: "draws a line ... from the current drawing position"). Stock OpenFL 9.5.3 (Cairo) clears its stroke
path at `beginFill`, so the segment has no start point and is not drawn (`00000000`); the fill does start at the pen
on both. openfl-flight draws the segment (`FF00FF00`). Covered by `GraphicsCommandOrderCapture`'s `FLASH_OVER_STOCK`
case "line carried across beginFill"; its "fill begun at the pen" case matches stock.

## lime.utils.DataPointer keeps its buffer (review ruling, 2026-12-27)

Lime 8.4.0's native `DataPointer` is `abstract DataPointer(Float)`: a raw address. lime-flight's holds the Haxe
`Bytes` and an offset (or, for a `CFFIPointer` or a number cast to `DataPointer`, a native address), because its
GL, Cairo and HarfBuzz layers hand Flight a buffer and an offset rather than an address.

- **Divergence:** a lime-flight `DataPointer` keeps its `Bytes` alive; Lime's address does not (Lime relies on the
  caller holding them). The underlying type differs, so the public API check carries one allow-list entry
  (`lime.utils.DataPointer`, CHANGED on hashlink, hxcpp and mobile). The `@:forward(bytes, offset)` lime-flight
  used to expose is gone; internal code reads the pointer through `DataPointer.__bytesOf`, `__offsetOf`,
  `__hasBuffer` and `__numberOf`.
- **Behaviour as Lime:** every conversion Lime declares (Int, Bytes, BytesData, ArrayBuffer, ArrayBufferView,
  BytePointer, CFFIPointer, cpp Pointer), conversion to Float, `+` and `-` with an Int or a DataPointer, and the
  comparisons. A number cast to `DataPointer` is an address: calls that take data read from it (viewed in place,
  not copied), and calls that take an offset into a bound buffer use the number. Stock `AL` takes
  `ArrayBufferView`, never `DataPointer`, so only GL and Cairo calls take one. Covered by
  `LimePackageBehavior.dataPointer` in the Lime behaviour probe, matched against Lime 8.4.0 on HashLink and hxcpp.
- **Revisit** making it a Float address (review's option A: every consumer turns an address back into memory) if
  real code depends on the representation.

## Stage input through Lime's window events (desktop)

Stock OpenFL's Stage takes mouse and keys from its window's Lime events, as their first listener, so a listener added
with a higher priority that cancels one keeps it from the Stage. On desktop, openfl-flight's Window now hands the
host's mouse button, move and wheel events and its keys to the Stage from inside those Lime events, with the richer
host data (click counts, touch origin, modifiers) the Lime arguments don't carry. Touch contacts, focus and the
pointer leaving still reach the Stage from the host. The web route still feeds the Stage from the host before Lime's
events are dispatched; moving it is the same change in `__onWebPointer`, `__onWebWheel` and the web key path.

## AssetLibrary.loadFromFile and loadFromManifest complete with the OpenFL library (2026-12-28)

Stock OpenFL 9.5.3 over Lime completes these futures with the Lime library `load()` gives (its proxy), cast to
`openfl.utils.AssetLibrary`. That cast fails at runtime on HashLink ("Can't cast lime.utils.AssetLibrary to
openfl.utils.AssetLibrary") and crashes hxcpp, and in the browser hands back the wrong class. openfl-flight completes
them with the OpenFL library itself once its Lime library has loaded, which is what the declared type promises. Covered
by `test/flight-app/AssetStartupProbe.hx` (checkFactory) on web, HashLink and hxcpp.

## HashLink string map keys must not contain NUL (2026-12-28)

HashLink's `Map<String, …>` hashes and compares a key only up to its first NUL, so keys joined with `"\x00"` collide
there. The desktop shader-source cache (`FlightDesktopTiles.encodeShaderSources`) did this and gave different shaders
one registration on HashLink (HaxeFlixel's BlendModeShaders drew black; hxcpp was unaffected); its fields are now
separated with `"\x1f"`. Swept lime/ and openfl/: the remaining NULs are C-string terminators, a native file-dialog
filter list, a web-only key and an MD5 input, none a HashLink map key. Don't join map keys with NUL.

## Stage3D render transform (review-ffb06414, 2026-12-30)

`Stage3D.__updateRenderTransform` composes the projection and the stage position in Haxe `Float` on every target, as
stock OpenFL 9.5.3's `Matrix3D` does, instead of through Flight's `Matrix4`. Flight's matrices are Float32 on the web,
so a browser render transform rounded each entry to single precision and differed from stock HTML5's in the low digits
(`display3d/core` in Chromium). Native targets give the same values either way. A future Flight Float64 matrix option
could take this back.

A window with no web host (the harness's empty instance) has no GL frame: `Window.__openWebStage3DFrame` returns null,
so `requestContext3D` reports the context unavailable as stock does, instead of throwing inside the timer callback.

## npm ESM: one Lime per page (review-d7e1b0a3, review-7242ce9e, 2026-12-28; lime runtime 2026-12-30)

openfl depends on lime as stock does, so Lime's classes compile into the npm package. The ESM route compiles
separate runtimes, and a Lime class with state compiled into two of them is two Limes on one page (two
`Application.current`, window hosts, gamepad lists). The chain is stock Lime's: `Sound` → Lime's audio →
`lime.app.Future` → `lime.system.System` → `lime.app.Application` → `lime.ui.Window` (`#if openfl` imports
`openfl.display.Stage`) → `openfl.Lib`, whose `__init__` always runs, so the display package is kept with it.

- A lime runtime (`lib-esm/_gen/lime.js`) compiles Lime's classes once and exports every Lime class it holds as
  `api.__lime`. Font, input, media, display and public_extras bind them through the extern mechanism that binds public
  classes, so a page has one Lime. That includes stateless classes: a copy's instances lack the members the lime
  runtime's code calls on them (each runtime keeps only what it uses), which broke every browser suite project
  (`HostRenderContext.get_version`) when only classes with state were bound. Only a module's secondary types (the
  `@:generic` `Event` specialisations display builds) repeat, as a type path cannot name them; core, below lime, keeps
  two static helpers (compression buffers, the asset manifest codec).
- Its classes and members are read from the UMD bundle, which compiles every public class: the Lime classes there
  with their own module, each with the members the bundle has, so the lime runtime keeps what any runtime uses and drops the
  rest. The build fails if another runtime names a static or prototype member of a bound class that it left out.
- It names no OpenFL class. `lime.ui.Window`'s `stage` field is typed OpenFL's `Stage`; the lime, font, input and
  media runtimes compile with an empty extern `Stage` first on the class path (type only), so they do not load
  OpenFL's display package, and the build fails if their code names it. `Window.hx` is stock's.
- Media and input are their own runtimes again (on core and lime). The public extras (SharedObject, FileReference,
  Socket, Preloader, FPS, ExternalInterface, PrintJob and others) are public_extras, which depends on display: Preloader
  and FPS are display objects and others use the Stage.
- `scripts/npm/build.mjs` fails if a Lime class with its own module is compiled into a runtime that binds lime. It has
  no allow-list.

Core's Haxe classes are shared the same way (review-78c6f101). The lime runtime alone made a typical app (Sprite,
TextField, Sound, Keyboard) 11.6% bigger than the single bundle every import loaded before (2,281,195 / 587,221 minified /
gzipped, from 2,044,606 / 512,964). The repeats across its runtimes were, unminified beyond the first copy: Haxe's
standard library (~360,000), OpenFL's internals (225,000: the AMF readers, JsClassReflection, the ByteArray abstract),
Lime's pako (157,000: three copies) and Flight's bundled packages (~200,000). Two changes:

- Every class core compiles that a type path names (the standard library with its JavaScript overrides, OpenFL's,
  Lime's and Flight's bindings) is the page's one copy: core exports its class table as `__core`, and every later
  runtime, lime included (lime now depends on core), binds those classes as it binds lime's. Core keeps each one as far
  as the UMD bundle uses it, repeating until the set is stable, and the build fails if a later runtime names a static
  or prototype member core left out, or compiles a shared class again. Core's enums are shared the same way. Core also
  exports its class and enum tables and its Int, Dynamic, Class and Enum markers, and every later runtime uses those
  instead of its own: the shared Std and js.Boot compare a type against core's markers, so without this
  `Lib.getQualifiedClassName(Sprite)` returned null, and the shared `Type.resolveClass` would not see a later runtime's
  classes. Three stay in each runtime: HxOverrides and js.Boot, the compiler's per-output helpers, which generated code
  names directly, and Type, whose ValueType is declared in Type.hx beside it and so cannot be bound (a later runtime
  would otherwise compare core's `ValueType.TObject` with its own and never match, as URLRequest's data check did). The
  build fails if a later runtime compares a value from core with its own copy of one of core's enums. `describeType`'s XML (JsClassDescription) moved out of JsClassReflection, so core does not
  carry it for display.
- Lime's vendored pako and howler resolve as side-effect free (`lime/tools/flight/flight-web-bundle.mjs`): the ESM
  generator imports a bound class's private `@:jsImport` extern whether or not it is used, and esbuild now drops an
  import nothing reads.

The lime runtime's member list stays the UMD bundle's: the UMD compiles exactly the classes the ESM runtimes keep whole,
so its Lime members are their union, and the lime runtime's excess was pako and the standard library, not Lime members.
One copy of Flight per page (review-f131e81e). Each runtime used to bundle the Flight packages it reached, so a page
loading display with media or input had up to six copies of a package, each with its own module state: host-web's
window registry (`_records`, `_handles`), app's window backends, the input ingress, the audio decode context, media's
channel runtime, signals' slot counter, net's guard. No user-visible failure came of it on the npm route: the window
lime's WebWindowHost registers is reached only through lime (fullscreen, title and focus go through WebWindowHost's own
host-web), and the one display call into its own copy with that window, `Window.x` on the web, moves nothing in a
browser with either copy. It held only because of which runtime happened to make each call, so each Flight source file
the runtimes reach is now one module, `lib-esm/_gen/flight/<package>/<file>.js` (1,342 files, 79 packages), compiled
alone with its imports pointing at the others (`writeFlightModules` in `lime/tools/flight/flight-web-bundle.mjs`). Every
runtime imports those, so a page has one copy of each; Flight declares its packages side-effect free, and the modules
keep that, so a consumer's bundler still drops the files nothing uses. That also took out the repeated code: a typical
app is 1,768,459 / 443,238 bytes (was 1,852,695 / 470,275), Sound 494,594 / 121,475 (519,240 / 129,975), Keyboard
487,657 / 119,599 (497,352 / 122,329); Point and ByteArray are unchanged. The build fails if any runtime bundles Flight
source instead of importing its module (with media built the old way, it fails naming
`packages/entity/src/types.ts`). `test/npm-shared-host` is one page loading the display, input and media runtimes
through the package's deep modules: a key reaches the stage, a generated sound plays while the stage renders, and
fullscreen enters and exits; `test/flight-app/gate.sh` runs it in Chromium after the npm suite.

The build also fails if a generated file names a `$`-prefixed identifier it neither declares nor imports, across every
`lib-esm/_gen` file and the UMD bundle's Haxe output (review-e98ea32c). It found one: public_extras compiled a partial
copy of display's FlightWebWindow, whose constructor named FlightWebFrame, which public_extras did not compile.
ExternalInterface's `window.__webWindow?.canvas` was what pulled it in; it now reads the field untyped as Lime's
WebWindowHost, which declares `canvas`.

Tree-shaking, measured at 2026-12-30 (minified / gzipped bytes, esbuild): the typical app 1,852,695 / 470,275, a Sprite
import 1,852,601 / 470,208, a Sound import 519,240 / 129,975 (core, lime, media) and a Keyboard or GameInput import
497,352 / 122,329 (core, lime, input). The build caps the typical app at 1,900,000 / 480,000, Sound at 540,000 / 135,000
and Keyboard at 520,000 / 127,000. A SharedObject import loads display with the extras. Point (33,027 / 8,134) is
unchanged; ByteArray (166,624 / 43,934, from 157,324 / 41,532) carries the members of core's shared classes the other
runtimes use, within its 170,000 / 46,000 cap. Stock's package has no ESM runtimes; its CommonJS `lib/` modules are per
class, and `lib/openfl/media/Sound.js` pulls Lime's Application but not OpenFL's display package, since stock's
`lime.ui.Window` erases the Stage type in JavaScript.

Also on this route: since the 9.5.3 snapshot (a9fc4e4f1) the JavaScript API lists AssetLibrary's members
inherited from Lime (getText, getBytes, getFont, getAsset and their loaders), which stock's `.d.ts` declares.
The Lime-free web AssetLibrary implements them over its own loaded assets. Capabilities.manufacturer and os
return stock's npm values ("OpenFL HTML5", "HTML5") on that route, without compiling Lime's System into core.
Haxe extern members that name a Lime type are left out, as stock's externs leave them out.

## Lime CAIRO window on the desktop (2026-12-28)

Lime 8.4 gives a desktop window whose context asks for `type: CAIRO`, or for `hardware: false`, a software context:
`context.type` is `CAIRO`, `attributes.hardware` is false, and the application draws with `context.cairo` into an
image the size of the window in pixels, which Lime shows through an SDL window surface (`WindowAttributesTest.
testAContextKeepsWhatWasGiven`). lime-flight's desktop window gave every SDL window an OpenGL context.

- `lime._internal.backend.flight.LimeCairoWindowSurface` holds the Cairo image (made again when the window's
  size in pixels changes) and, after the frame, uploads it to a texture and blits it to the window's framebuffer
  through the window's OpenGL context, since Flight's SDL host has a GL window and no window surface. Context
  loss keeps the image and remakes the texture. `Window.readPixels` reads the image, as Lime's does.
- Only an SDL window: a Winit window stays a custom context (stock OpenFL on Winit is out of scope, ruling
  2026-12-23).
- openfl-flight's own desktop host keeps its Cairo stage frame (`FlightCairoStageFrame`); this is the window
  lime-flight opens alone and under stock OpenFL.
- Checked: Lime 8.4.0's `ui.WindowAttributesTest` and `ui.WindowTest` on HashLink (23 cases, 107 assertions,
  all pass), and a Lime-only probe (`hardware="false" context="cairo"`) on HashLink and hxcpp whose screen capture
  shows the drawn quadrants in place and the right way up.

## BitmapData.draw through Cairo in place (2026-12-29)

`BitmapData.draw` of a display object on the desktop host draws with Cairo (`FlightCairoBitmapDraw`). It read the whole
bitmap into new bytes, copied them into a new Cairo surface, drew, copied the surface out into a second buffer, compared
it with the first and wrote it all back: four full copies and a compare a draw.

- The `desktop-bitmap` overlay now fills the surface's own memory from the bitmap (`openfl_desktop_bitmap_to_cairo`)
  and writes it back in one pass that compares as it goes and marks the bitmap changed only where a pixel differs
  (`openfl_desktop_bitmap_from_cairo`), so an unchanged bitmap keeps its version and texture as before. Pixels
  convert as `openfl_cairo_replace_pixels` and `copy_pixels` convert them (premultiplied, native-endian ARGB32), for
  RGBA and BGRA storage.
- lime's Cairo gives the surface's memory (`openfl_cairo_surface_data`, after a flush) and marks it dirty
  (`openfl_cairo_mark_dirty`).
- A surface that cannot be filled in place (not ARGB32, or not the bitmap's size) keeps the copies.
- Measured on Transitions (Flixel), A/B on one tree, best of three, two rounds: HashLink 54.7/54.8 fps with the copies
  and 55.0/55.4 in place; hxcpp 57.1/57.1 and 57.2/56.9, so no change there. Against stock: HashLink -4.1%,
  hxcpp -2.2%.
- Checked: test/text-format-draw on HashLink and hxcpp, and OpenFL 9.5.3's bitmapdata, displayobject, filters,
  graphics, stage, textfield and tilemap projects on SDL HashLink and SDL hxcpp, all matching stock.

## Lime's OpenGL window fallback on the desktop (2026-12-29)

Lime 8.4's `SDLWindow` tries an OpenGL window with the pixel format asked for, then with a basic one (8-bit color,
24-bit depth, 8-bit stencil, no samples), and where neither can be made, without OpenGL, drawn in software through
an SDL window surface with a `CAIRO` context. `LIME_TEST_FAIL_OPENGL_WINDOWS=<n>` refuses the first n OpenGL tries
of the process so its tests run these fallbacks (`ui.WindowStateTest`). lime-flight's windows took Flight's one
pixel format and had no fallback.

- `DesktopWindow.openSdl` makes the same three tries through Flight's SDL host options: the first asks for 4 samples
  where Lime's `antialiasing` asks for any (`openfl_desktop_window_request_sdl_antialias`), the second for none,
  both with the stencil buffer lime-flight always asks for, and the third opens the window with no renderer (the
  host's caller-presents backend). It reads `LIME_TEST_FAIL_OPENGL_WINDOWS` as stock does, in release builds too.
- A window opened by the third try is `software`: `LimeDesktopWindow` gives it a `CAIRO` context and a
  `LimeCairoWindowSurface` that shows its image through SDL's window surface (`openfl_desktop_window_present_pixels`:
  `SDL_GetWindowSurface`, a blit from the R, G, B, A image, `SDL_UpdateWindowSurface`) instead of a GL texture.
- Linux, as stock without `-Dsoftware-gl`: there is no software OpenGL retry, so after both formats are refused the
  window has no OpenGL. Stock's ANGLE, Android and iOS ES 2.0 retries are not lime-flight targets.
- Only an SDL window: a Winit window has no OpenGL to fall back from.
- Lime's windows only. openfl-flight's own desktop host (`FlightDesktopHost`) draws with Flight's renderer, so it
  makes the two OpenGL tries and stops there, as before.


## Browser draw of a cached source's opaqueBackground (2026-12-28)

`BitmapData.draw` in the browser captures what the portable path refuses (vector content) through Flight's scene
renderer, which draws the source as the cache root's content without its cache. Flash, and stock OpenFL's recorded
HTML5 reference (`display/rendering-composition`, `bitmapDraw.cached`), draw the cache: its `opaqueBackground` fills
the cache rectangle, the source's bounds plus one pixel rounded out. `BitmapData.__fillCacheBackground` paints that
rectangle under the capture, as `PortableBitmapDraw.drawCache` does. Rotated and skewed draws keep the capture alone.
Migration candidate: a capture in Flight that renders a cached root through its cache.

## Fixtures re-captured on OpenFL 9.5.3 with Lime 8.4.0 (2026-12-28)

The harness fixtures were re-captured from stock OpenFL 9.5.3 with Lime 8.4.0 (test/harness/README.md). Where stock
changed and openfl-flight keeps Flash's behavior, the difference is a recorded Flash divergence:

- **ByteArray malformed compressed data** (`utils/byte-array-compression`, `fixture.malformed`). Stock Lime 8.4.0
  returns from `uncompress` on data that does not decompress, with no error, on the interpreter and on HashLink.
  openfl-flight throws `IOError` #2058 with the bytes, length and position restored, as Flash does (the section on
  ByteArray decompression above, [AIR runtime error 2058](https://airsdk.dev/reference/actionscript/3.0/runtimeErrors.html)).
  `utils/byte-array` keeps its 9.5.2 capture: the interpreter's UTF read-back and `zeroMemory` values are not
  stock's, and stock HashLink gives the kept ones.
- **NetConnection.call and close** (`net/surface`, `fixture.netConnection.callAbsent` and `closeAbsent`). Stock
  OpenFL 9.5.2 and 9.5.3 both comment the two methods out; openfl-flight has them as Flash API, listed in the
  public API allow-list. The 9.5.2 capture recorded them present, which the source rules out; that capture likely
  resolved the adapter (the version-shadowing risk in `agents/fixture-provenance.md`).
- **BitmapData.applyFilter with a null source** (`filters/properties`, `fixture.nullArguments.sourceBitmapData`).
  Stock 9.5.3 returns silently; openfl-flight throws `TypeError` #2007, as Flash does for a null argument
  ([ActionScript BitmapData.applyFilter](https://airsdk.dev/reference/actionscript/3.0/flash/display/BitmapData.html#applyFilter())).
- **Capabilities.version** keeps Flash Player `32,0,0,0` (Flash Player compatibility version, above). The fixture
  now records `OFL 9,5,3,0`. On HashLink and hxcpp the platform prefix, `manufacturer` and `os` follow the build's
  platform define as stock's do, so they are environment-dependent records checked together by
  `harness.EnvironmentDependent`.

Lime 8.4.0's `ImageDataUtil.gaussianBlur` blurs the clipped copy rectangle as an image of its own where it lands;
Lime 8.3.2 blurred the buffer's first width × height pixels. `BitmapData.applyFilter` and the display filter cache
now blur the same rectangle (BitmapData.__applyBitmapBlur, DisplayFilterChain.blurCache), which moves the
drop shadow pixels to stock HashLink's values.

## Lime display connect by SDL ID (review-9fd933c4, 2026-12-30)

Lime 8.4's `SDLApplication` finds a connected display by what it is (name and bounds recorded by an event watch)
when it dispatches the event, so `Display.onConnect` gets the right display though another display left in the same
refresh, and none for a display that has gone again. lime-flight's `desktop-display` overlay gave each display event
the display's index as SDL queued it, and `Application.__handleDisplayEvent` read `System.getDisplay` of that index
later, when the queue is drained: stale once a display listed before it is removed in the same pump.

- The overlay now keeps a connect's SDL ID (SDL3 IDs are stable) and finds its index as the queue is read, dropping
  a connect whose display is no longer listed. Disconnects and moves keep the index as the event comes, as stock's.
- The test hook `lime_application_test_push_event` pushes a connect of a listed Lime index with its SDL ID, so it
  takes the same way; `openfl_desktop_display_push_sdl_event` pushes an SDL ID, for lime-flight's own case.
- Checked by `test/harness/lime/flight-cases/system/DisplayConnectFlightTest.hx` (two connects in one pump and one
  for an unlisted ID) with Lime 8.4.0's `system.DisplayTest`, on HashLink and hxcpp. Xvfb cannot add or remove a
  display, so the reordering itself is not exercised; the case checks the ID path.

## Web bitmap uploads after a straight canvas (review-089e2286, 2026-12-31)

Flight's `uploadGlImageResource` sets `UNPACK_PREMULTIPLY_ALPHA_WEBGL` for a straight canvas (every rich-text
raster), and `uploadGlTextureData` never clears it. WebGL applies the flag to `ArrayBufferView` uploads too, so a
`Bitmap` uploaded after text was premultiplied a second time: HaxeFlixel's FlxAtlas border drew `400000` where
stock OpenFL draws `800000`. Whether a texture is hit depends only on upload order, which is why the synthetic stage
probe (no text) never showed it.

- `lime/native/flight/gl-data-upload/unpack-premultiply-reset.patch` (a web source patch in
  `lime/tools/flight/flight-pin.mjs`) clears the flag in `uploadGlTextureData`. No OpenFL names; proposed upstream
  in `agents/flight-hx-proposals/flight-source-patches.md`.
- Custom-shader quads request premultiplied textures again, as stock's are (323211b8b's straight upload is
  reverted): with straight textures Flixel's plain shader branch drew a half-alpha texel at `FF0000` where stock
  draws `800000`.
- Checked by `test/flight-app/PremultipliedUploadOrderProbe.hx` with `check-browser.mjs
  --premultiplied-upload-order` in gate.sh, its fixture sampled from the stock OpenFL 9.5.3 html5 build of the same
  code. Without the patch it reads `400000`.

## Whole-pixel alignment shift for TextField lines (review-bf22a8ba, 2026-12-31)

OpenFL's TextEngine (and Flash) moves a centered line by `Math.round((width - 4 - lineWidth) / 2)` and a
right-aligned one by `Math.round(width - 4 - lineWidth)`; Flight's text layout keeps the fraction, so a line could
start half a pixel from stock's and every glyph was resampled across a pixel edge (HaxeFlixel FlxPexParser's caption,
for one). The earlier openfl-side fix, `TextField.__alignmentNudge`, moved a BitmapData draw by one offset for the
whole field, so it could not fix lines with different fractions, and nothing on the stage.

- The Flight patch `lime/native/flight/text-alignment/alignment-pixel-snap.patch` adds an opt-in
  `TextLayoutParams.alignmentPixelSnap` (`alignment_pixel_snap`), the RichText/TextLabel data field and
  `setRichTextAlignmentPixelSnap`, through every renderer, in the TypeScript packages and their Rust ports. It is
  off by default and carries no OpenFL names. It is listed in both `webSourcePatches` and `nativeOverlayPatches`,
  and proposed upstream in `agents/flight-hx-proposals/flight-source-patches.md`.
- openfl turns it on for every TextField RichText: on the web through the RichText data (which
  `__createTextLayout`'s `buildRichTextLayoutParams` also reads), and on the desktop in the `openfl_desktop_text_create`
  overlay. `__alignmentNudge` is gone.
- Checked by `test/flight-app/AlignedTextLinesProbe.hx` with `check-browser.mjs --aligned-text-lines` in gate.sh:
  each line's first ink column, on the stage and in a BitmapData, equals stock OpenFL 9.5.3's html5 build of the
  same code. Without the patch the lines start a pixel away.
- Natively (HashLink and hxcpp, SDL), every line of the probe, left-aligned ones included, starts on the same column
  as in stock's build of the same code (after the glyph origin fix below).

## Graphics shape hit tests on native (OpenFL 9.6.0, 2027-01-01)

- **Stock:** OpenFL 9.6.0 tests `hitTestPoint(x, y, true)` and mouse targets against the shape. Graphics made only of
  rectangles in solid fills go through `__hitTestFilledRects` on every target (a point on an edge is in, a rectangle
  over another makes a hole); anything else is replayed into Cairo and tested with `inFill` in Lime tools builds.
  9.5.x gave the bounds on HashLink and hxcpp, which openfl-flight's native host copied.
- **Here:** the native host carries `__hitTestFilledRects` unchanged (on the same 1/256 grid), and tests other graphics
  by rasterizing the Flight shape into one pixel at the point, in local space: any coverage is a hit. This stands in
  for Cairo's `inFill`, which openfl-flight has no command replay for. It differs from Cairo for a fill with alpha 0,
  which covers nothing and so is not hit (Cairo tests the geometry), and by anti-aliasing within half a pixel of an
  edge. The browser keeps Flight's region test. Covered by `integration/display-geom` `shapeHitTest.corner`.
- Migration candidate: a Flight point-in-shape query in local space for native, which would also cover alpha 0.

## TextField selection colors (OpenFL 9.6.0, open)

OpenFL 9.6.0 adds `TextField.selectionHighlightColor` (default black) and `selectionTextColor` (default white) and
draws a selection in them. openfl-flight stores both as stock does, but still draws a selection as Flight's text input
does: `selectionColor` 0x0078d7 at alpha 0.35, with the glyphs in their own color. Flight has no color for selected
glyphs, and a black highlight without it would hide the selected text, so the highlight stays until a Flight patch
draws selected glyphs in `selectionTextColor` (TypeScript renderers, the Rust ports and the desktop text overlay).
`thickness` is stored and clamped to -200..200 and has no effect, as in OpenFL.

## Right margin in TextField line alignment (OpenFL 9.6.0, 2027-01-01)

OpenFL 9.6.0 aligns a centered or right-aligned line in the width left of its right margin
(`TextFieldTest.test_rightMarginWithAutoSize`); Flight's text layout wrapped lines short of the margin but aligned
them across the whole width.

- The Flight patch `lime/native/flight/text-alignment/alignment-right-margin.patch`, applied after
  `alignment-pixel-snap.patch`, subtracts the group format's right margin in `applyAlignment` / `apply_alignment`,
  with a test in each language (the TypeScript test was not run here). It carries no OpenFL names and is listed in
  both `webSourcePatches` and `nativeOverlayPatches`. `flight-web-bundle.mjs` now applies a later web patch on top of
  an earlier one that touched the same file.

## Device font names in web canvas text (2026-12-31)

Flight writes a format's `font` into the canvas font string as it is, and a browser does not know `_sans`, `_serif`
or `_typewriter`, so it drew them all in its default (serif) face. `TextField.__toFlightTextFormat` gives Flight the
CSS generic families, as OpenFL's HTML5 TextEngine (`TextEngine.getFont`) does, and `__fromFlightTextFormat` maps
them back, so `getTextFormat` still reports the device names. Each device name is written as a two-entry list of
its family (`sans-serif, sans-serif`), which CSS reads as the family, so a format whose font is set to `serif`
itself still reads back as `serif`, as stock's does.

This is a known shortcut (review-6a54d8f3): the CSS string doubles as the marker that maps the name back. The
cleaner form is for openfl to keep the format's own font name and give Flight a separate render family, but Flight's
RichText has none: `computeTextFormatFontString` and the text shaper cache take the family only from
`TextFormat.font`, so that needs a Flight change (a render-family field on the format, or a device-font map on the
web text host). Replace the list when Flight offers one.

## Native glyph origins on whole pixels, as Cairo draws them (review-6a54d8f3, 2026-12-31)

OpenFL's native TextField (`CairoTextField`) gives Cairo each glyph at its layout position plus half a pixel, in x
and y, and Cairo's image backend draws a glyph from a whole device pixel (`floor(x + 0.5)`). The desktop text
canvas (`lime/native/flight/desktop-text-canvas`) filled anti-aliased glyph outlines at the exact layout position, so
every native TextField drew one pixel left of, and about one pixel above, stock's. `TextCanvas.fill_text` now places
an anti-aliased glyph's origin as Cairo does whenever the canvas transform is an axis-aligned scale (others keep the
exact position); the monochrome path already snapped. The web is unchanged.

Checked with `AlignedTextLinesProbe` plus a left-aligned row, built with stock OpenFL 9.5.3 and Lime 8.4.0 and with
openfl-flight, for HashLink and hxcpp, and read from the window: each line's first ink column and its last ink row
equal stock's. Stock's FreeType hinting still makes some glyph tops a row brighter, which is glyph shape, not
position.

## Web bitmap fills with painted strokes, and radial gradients without a size (OpenFL 9.6.0, 2027-01-01)

- A web shape with a bitmap fill is drawn by the carried GL bitmap shader
  (`FlightWebGraphicsShaders`), whose stroke meshes are solid colors. A stroke painted with a bitmap or a
  gradient in that shape was not drawn at all. Such strokes are now drawn by Flight's shape renderer from the
  shape's commands without its fills, after the fill, so the line keeps its own matrix and lies over the fill,
  as in Flash. Covered by OpenFL 9.6.0 `GraphicsTest.test_lineBitmapStyleKeepsItsMatrix` in Chromium.
- A radial gradient whose matrix has no area (as `new Matrix(0, 0, 0, 0, x, y)`) is its end color
  everywhere in AIR; the browser canvas and Flight draw nothing for it. The web Graphics gives Flight a
  gradient of that end color instead; `readGraphicsData` keeps the original. Native targets draw it through
  the desktop rasterizer already. Covered by OpenFL 9.6.0 `GraphicsTest.test_beginGradientFillRadialMatrix`
  ("without a size"). A linear gradient without a size still draws nothing on the web; no test covers
  what AIR draws for it.

## Streamed sound length for stock OpenFL 9.6.0 (2027-01-01)

Stock OpenFL 9.6.0's `Sound.length` reads `AudioBuffer.__srcSDLSoundDuration` when the buffer has no decoded `data`
(Lime 8.4.0 sets it for sounds SDL_sound streams). lime-flight's `AudioBuffer` provides it as a read-only private
property: for a buffer with no `data`, it is the buffer's `duration` in whole milliseconds, which Flight knows for every
sound it decodes; otherwise 0, so stock Sound keeps using `data`. Without it stock OpenFL 9.6.0 does not compile
against lime-flight on native targets. Checked by `test/flight-app/check-stock-openfl-tools.sh` on HashLink and hxcpp.
