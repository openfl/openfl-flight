# OpenFL upstream proposals

## Keep implementation tests behind a define

9.6.0-dev (`ca023f9`) adds `#if !flash` tests that read OpenFL's private implementation:
`Graphics.__renderTransform`, `__worldTransform`, `__update` and `__hitTestFilledRects`,
`DisplayObject.__hitTest` with its six-argument signature, `GlowFilter`/`DropShadowFilter.__initShader`
and the shader's `uColor`, `Context3D.__bindGLArrayBuffer`/`__bindGLElementArrayBuffer` with raw GL
buffer queries, `Program3D.__getAlphaSamplerUnits` and the static `AGALConverter.limitedProfile`.
`#if !flash` cannot tell a public-API test from an implementation test, so any other implementation
of the OpenFL API (here openfl-flight) fails to compile the whole project, and every public-API case
in graphics, filters and stage3d is lost with it.

Proposal: put implementation tests behind a define (for example `#if openfl_internal_tests`, set by
OpenFL's own test projects), or in a separate `tests/internal` project, so the public-API projects
compile against any implementation. openfl-flight meanwhile removes the listed methods from its
temporary copies (`test/harness/openfl-suite/internal-tests.json`) and reports them as not
applicable.

## Soft keyboard event types and deactivation name

OpenFL `9.6.0-dev` at `ca023f9` declares `SOFT_KEYBOARD_ACTIVATING` and
`SOFT_KEYBOARD_DEACTIVATE` as `EventType<KeyboardEvent>`. Their documentation
describes `SoftKeyboardEvent` payloads, and `SOFT_KEYBOARD_ACTIVATE` already
uses that event class. The deactivation value is `softKeyboardDectivate`.

Proposed correction is to use `EventType<SoftKeyboardEvent>` for both
constants and spell the deactivation value `softKeyboardDeactivate`. Add
an assertion for the literal and compile a typed listener using each
constant to cover the payload contract.
[Pinned SoftKeyboardEvent source](https://github.com/openfl/openfl/blob/ca023f9ed94f6d69f93ebb4fb5d18502e255b554/src/openfl/events/SoftKeyboardEvent.hx)

## PerspectiveProjection uses a source-only constant in its tests

`PerspectiveProjectionTest.test_fieldOfView` and `test_focalLength` read
`PerspectiveProjection.TO_RADIAN` to calculate an expected value. The
published 9.5.2 npm Haxe declarations omit that field, so the entire `geom`
project fails to compile as a package consumer. Use `(Math.PI / 180.0)` in the
expected calculation. Keeping the same multiplication order preserves the
existing exact-value assertions. [9.5.2 PerspectiveProjection test](https://github.com/openfl/openfl/blob/b9df4e8d38be928135bb3273ea198b2572e76e5c/tests/geom/src/PerspectiveProjectionTest.hx)

## Tests that the published npm Haxe externs cannot compile

These 9.5.2 test projects do not compile against the Haxe externs in the
published `openfl@9.5.2` npm package, so they fail for stock as well as
for openfl-flight on that route. Each is either missing from the externs or
depends on Lime, which the npm package does not provide.

| Project | Declaration the test uses | Extern state |
| --- | --- | --- |
| `application` | `Lib.encodeURIComponent`, `Lib.decodeURIComponent` | Absent |
| `displayobject` | `lime.ui.Touch` in `InteractiveObjectTest` | Lime type |
| `filesystem` | `openfl.events.FileListEvent` | Absent |
| `globalization` | `DateTimeFormatter`, `DateTimeNameContext`, `DateTimeNameStyle` | Absent |
| `nativewindow` | `lime.system.System` in `Tests.hx` | Lime type |
| `socket` | `DatagramSocket`, `DatagramSocketDataEvent` | Absent |
| `stage`, `textfield` | `Stage.application`, `Stage.window` | Absent |
| `textfield` | `openfl.text._internal.TextEngine` | Internal type |
| `tilemap` | the eight-argument `Tile` constructor | Fewer arguments |
| `utils` | `openfl.utils.QName`, `openfl.utils.Namespace` | Absent |

Proposal: guard Lime and internal uses with `#if lime` or `#if !openfljs`,
and regenerate the npm externs from the Haxe sources so the declarations
match. [PerspectiveProjection](#perspectiveprojection-uses-a-source-only-constant-in-its-tests)

openfl-flight now completes its package's externs at build time against the
9.5.2 public API snapshot and its bundle
([scripts/npm/haxe-externs.mjs](../scripts/npm/haxe-externs.mjs)). It also
ships `QName` and `Namespace` as public modules. On its npm route the
application, globalization, tilemap and utils projects build, and so do the
filesystem, socket and textfield projects with their Lime and sys-only cases
reported not applicable. The Lime and internal uses remain upstream's to guard.

## BitmapData image depends on the pixel storage provider

`BitmapDataTest.test_image` expects a Lime image on every non-Flash route
that defines `lime`. Its Flash branch expects `null`, the value documented
for Flash Player. A new bitmap backed by Flight also reports `null` for
the Lime image field. [Pinned BitmapData documentation](https://github.com/openfl/openfl/blob/b9df4e8d38be928135bb3273ea198b2572e76e5c/src/openfl/display/BitmapData.hx#L151-L157)

Select the assertion based on whether the runtime supplies a Lime pixel
buffer. The `colorTransform` test can keep its public pixel assertions on
every backend and exercise direct `image.premultiplied` changes in a Lime
pixel-storage case. [Pinned BitmapData tests](https://github.com/openfl/openfl/blob/b9df4e8d38be928135bb3273ea198b2572e76e5c/tests/bitmapdata/src/BitmapDataTest.hx)

## BitmapData.applyFilter filter modes

`BitmapDataTest.test_applyFilter` filters an opaque red source into a white
target and expects red. That matches Flash, and openfl-flight passes it, but
the case is skipped on every route, so it guards nothing. Proposal: enable it
and add cases that follow the Flash documentation:
- a blur from a non-empty source into a fresh transparent target is non-empty;
- an inner glow leaves pixels outside the source alpha untouched;
- an outer glow keeps an opaque interior;
- knockout clears an opaque source;
- `DropShadowFilter.hideObject` draws no object pixels;
- the three `BevelFilter` types differ.
OpenFL 9.5.2's CPU path would fail all but the first, because it samples the
destination and ignores these modes.
[Filter sampling and modes](flight-gaps.md#flash-bitmapdata-filter-sampling-and-modes)

## npm constant modules disagree with the runtime

The published `openfl@9.5.2` npm package exports some constant modules with values that its own
runtime never stores or compares:

| Module | Published values | Runtime values |
| --- | --- | --- |
| `openfl/display/StageAlign` | "topLeft", "bottomRight", … | Flash's "TL", "BR", …: `Stage.align` stores and returns these (the openfljs `StageAlign` abstract) |
| `openfl/display3D/Context3DWrapMode` | "clamp_u_repeat_y", "repeat_u_clamp_y" | "clamp_u_repeat_v", "repeat_u_clamp_v", which `Context3D` compares and its own `.d.ts` declares |

So in JavaScript `stage.align === StageAlign.TOP_LEFT` is false on a fresh stage, and setting
`stage.align = StageAlign.TOP_LEFT` stores a value the stage does not recognize. The published Haxe
externs repeat the module values, so Haxe code meets the same problem.

openfl-flight's package exports the runtime values in both the modules and the externs. Its build
fails if any enum module disagrees with the value the openfljs runtime compares against.

Proposal: generate the npm constant modules and externs from the openfljs abstracts, as
`StageScaleMode` and the other modules already are, instead of listing their values by hand.

## The npm route follows Flash where the 9.5.2 tests assert Haxe behavior

On the npm (openfljs) route, OpenFL behaves like Flash in places where the 9.5.2 tests assert
the HTML5 Haxe target's behavior:

| Behavior | npm, as in Flash | Tests expect | Flash reference |
| --- | --- | --- | --- |
| `Lib.getQualifiedClassName` names | "openfl.display::Sprite"; primitives "int", "Number", "Boolean", "String"; "null" | "openfl.display.Sprite", "Int"/"Float"/"Bool", null | [getQualifiedClassName](https://help.adobe.com/en_US/FlashPlatform/reference/actionscript/3/package.html#getQualifiedClassName()) |
| `Lib.getQualifiedSuperclassName` | "Object" for a class whose superclass is Object | null | [getQualifiedSuperclassName](https://help.adobe.com/en_US/FlashPlatform/reference/actionscript/3/package.html#getQualifiedSuperclassName()) |
| `ByteArray.defaultEndian` | big-endian | little-endian | [ByteArray.endian](https://help.adobe.com/en_US/FlashPlatform/reference/actionscript/3/flash/utils/ByteArray.html#endian) |
| `Vector.unshift(3, 4)` | inserts 3 then 4 in order: `[3, 4, …]` | `[4, 3, …]` (one at a time) | [Vector.unshift()](https://help.adobe.com/en_US/FlashPlatform/reference/actionscript/3/Vector.html#unshift()) |
| `ByteArray.length` grown after shrinking | the earlier bytes return, as the test's own comment says Flash and AIR do | zeros | [ByteArray.length](https://help.adobe.com/en_US/FlashPlatform/reference/actionscript/3/flash/utils/ByteArray.html#length) |

A Haxe consumer of the npm package passes `Int` as an anonymous object with no name, so
`getQualifiedClassName(Int)` cannot name it.

Proposal: guard these assertions with `#if !openfljs` (or `#if (flash || openfljs)` for the Flash
values), as several tests already do with `#if !flash`.

## ApplicationDomainTest expects a child domain to see no definitions

9.6.0-dev's `ApplicationDomainTest` asserts that `new ApplicationDomain(ApplicationDomain.currentDomain)`
returns null from `getDefinition("openfl.display::Sprite")` and `getDefinition("openfl.display.Sprite")`, and false
from `hasDefinition`. 9.6.0-dev's `ApplicationDomain` implements that with `if (parentDomain != null) return null`.

Flash documents the opposite: a child domain can see its parent's classes, and class lookup goes to the parent
first. [ApplicationDomain](https://help.adobe.com/en_US/FlashPlatform/reference/actionscript/3/flash/system/ApplicationDomain.html)
OpenFL 9.5.2 agrees: its `getDefinition` resolves the class whatever the domain, which the openfl-flight fixture
`system/capabilities` records as `childApplicationDomain.hasDefinition("openfl.system.System") == true`. The test's
own comment ("why doesn't flash throw a reference error here?") shows the expected value was not confirmed on Flash.

openfl-flight keeps the 9.5.2 and documented Flash behavior, and records the two 9.6 assertions as expected
failures.

Proposal: confirm the child-domain result on the Flash Player and AIR runtimes. If a child domain resolves its
parent's classes there, as documented, revert the `parentDomain != null` early returns and the test's null/false
expectations.
