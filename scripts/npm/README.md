# OpenFL 9.5.2 npm compatibility package

Use Node 22 and Haxe 4.3.7. Prepare the pinned Flight-hx checkout with
`npm ci` and `npm run rehydrate`. Extract the published OpenFL 9.5.2 npm
archive into a separate directory, with its `package.json` at the root.

Build desktop SDKs used for integration gates offline with a fresh Cargo
target directory. The locked dependency cache can be reused.

Check free space on both `/tmp` and the workspace before each run. Keep the
gate inputs and the two most recent verified SDKs. If space runs short,
remove only old generated build or scratch files owned by the integration
run. Report any remaining shortage to review.

Finish the native builds and catalogs before starting the npm gates below.
If an overlapping run times out, record it as a procedure error and rerun
the gates in order.

```sh
export FLIGHT_HX_ROOT=/path/to/flight-hx
node scripts/npm/build.mjs "$FLIGHT_HX_ROOT" /path/to/extracted/openfl-9.5.2
node scripts/check-public-api.mjs /path/to/extracted/openfl-9.5.2 build/npm/npm-public-api-diff.txt --npm-artifact build/npm/openfl
node scripts/npm/smoke.cjs build/npm/openfl
node scripts/npm/check-stage3d.mjs build/npm/openfl
export ROYALE_HOME=/path/to/royale-asjs
node scripts/npm/build-swc.mjs build/npm/openfl
node scripts/npm/check-royale.mjs build/npm/openfl
node scripts/npm/check-royale-rest.mjs build/npm/openfl
(cd build/npm/openfl && npm pack)
```

The artifact uses the `openfl` package name for local compatibility testing.
It includes the normal `dist/openfl.js` and `dist/openfl.min.js` names,
the published CommonJS modules and declarations under `lib/openfl`, and
corresponding ESM modules and declarations under `lib-esm/openfl`. The API
gate checks published module paths and TypeScript declarations in each format.
CommonJS root and deep module
imports share the same constructors. The browser bundles initialize the
`openfl` global. Haxe compiles the classes with `openfljs`, which retains
JavaScript property accessors. The smoke covers JavaScript subclassing and
the callable superclass constructor used by Royale-generated code.

Runtime exports cover Vector, two- and three-dimensional geometry, standalone
event types and dispatch, Timer, AssetManifest, Font and its enums, ByteArray, and ByteArray's
encoding, compression, and endianness constants. ByteArray supports AMF0,
AMF3, and LZMA in both CommonJS and browser bundles. `ByteArray.loadFromFile`
and `AssetManifest.loadFromFile` report URL loading progress and errors through
the returned Future. The SWC build uses Royale 0.9.12 and the shipped
AS3 declarations for the published modules.

## Royale acceptance

The SDK needs compile-time Flash-compatible AS3 signatures and a mapping from
the generated JavaScript to the replacement OpenFL runtime. Validate that
mapping with the SDK's actual Royale configuration, including property
access, superclass initialization, and constructor identity across imports.
The package builds `dist/openfl.swc`. A standalone Royale 0.9.12 consumer
compiled an AS3 class extending `openfl.geom.Point` with the SWC on its
external-library path. Chromium executed the generated subclass using
Royale's Closure bootstrap and the local `dist/openfl.js` bundle.

## ESM and CommonJS identity

Use `openfl/lib-esm/openfl/index.js`, package barrels, or deep paths such as
`openfl/lib-esm/openfl/geom/Point.js`. They all re-export the same ESM classes.
The `dist/geom.mjs` and `dist/byte-array.mjs` paths also use those ESM classes.
The CommonJS deep modules and npm main share the CommonJS constructors.

The published 9.5.2 tarball references two AssetLibrary files in `sideEffects`
and omits `lib-esm/`. The openfl-js generator produces separate CommonJS and
ESM implementation trees, and the published UMD main and deep CommonJS
Point have distinct constructors. The Flight package follows the reference's
separation of entry styles and uses distinct ESM and CommonJS constructors.

Each public class has one owning ESM runtime (`lib-esm/_gen/<runtime>.js`): its
deep module exports that runtime's class, and every runtime that depends on the
owner binds to it instead of compiling a copy, so `instanceof` holds whichever
module created an instance. Runtimes depend only on earlier ones: core;
lime (on core); geometry-2d (Point, Matrix, Rectangle, with no dependency); geometry-3d
(Matrix3D, Utils3D, Vector3D, which share core's `Vector`); font, input and
media (each on core and lime); display; and public_extras, which needs
display (Preloader and FPS are display objects).

The lime runtime holds Lime for the page. Font, input, media and display each
reach Lime's state (`lime.app.Application` through Lime's `Future` and
`System`, the gamepad hosts, the font registry), and a copy compiled into each
would be a second Lime. The lime runtime compiles Lime's classes once, and the
others bind them by the extern mechanism that binds public classes, through its
`api.__lime`: stateless ones too, since a copy keeps only the members its own
runtime uses and the lime runtime calls others on its instances. Which
classes and members it keeps is read from the UMD bundle, which compiles every
public class, so it keeps what any runtime uses. It names no OpenFL class:
`lime.ui.Window` types its `stage` as OpenFL's `Stage` (`#if openfl`, as
stock's), and the lime, font, input and media runtimes compile with an empty
extern `Stage` in its place, which their code must not use. The build fails if
a Lime class with its own module is compiled into a runtime that binds lime, if another
runtime names a static or prototype member of a bound Lime class that the lime
runtime left out, or if the lime runtime names OpenFL. A class an earlier runtime
already constructs belongs to it (`runtimeOwnerOverrides` in `build.mjs`), as
the errors and core events do. Each runtime keeps the classes it owns whole.
The build fails if a public class is compiled into any runtime other than its
owner. The consumer build checks that each narrow entry retains only its
expected runtime module. The esbuild metafiles in `bundle-report.json` also
check Lime's inputs against the reference: openfl depends on lime as stock
does, so Lime's Haxe classes compile in as they do into stock's `lib/_gen/lime`
and `dist/openfl.js`, and a JavaScript file Lime vendors (pako, howler) is
allowed only where the OpenFL 9.5.2 package depends on the same library. Point
and ByteArray consumers omit Font, input, audio and 3D geometry code. Sound and
Keyboard consumers load core, lime and media or input, and no display; the build
checks both. A SharedObject import loads display with the public extras (see
`agents/flight-gaps.md`, "npm ESM: one Lime per page").

| ESM consumer | Runtime files the bundler sees | Minified bytes | Gzip bytes |
| --- | --- | ---: | ---: |
| Point from geometry barrel | geometry-2d | 33,033 | 8,140 |
| ByteArray deep import | core | 166,636 | 43,951 |
| Point and ByteArray | core, geometry-2d | 200,010 | 51,897 |
| Keyboard deep import | core, lime, input | 487,657 | 119,599 |
| Sound deep import | core, lime, media | 494,594 | 121,475 |
| Sprite deep import | core, lime, geometry-2d, geometry-3d, font, input, media, display | 1,768,365 | 443,146 |
| Sprite, TextField, Sound and Keyboard | the same as Sprite | 1,768,459 | 443,238 |

A deep module (`lib-esm/openfl/<package>/<Class>.js`) imports its owner runtime, and each runtime imports the runtimes it
binds, so a bundler sees exactly the runtime files in the table's second column: the owner's chain, and nothing else.
Flight's code is not in any runtime: each Flight source file a runtime uses is one module under
`lib-esm/_gen/flight/<package>/`, which every runtime imports, so a page has one copy of Flight's state (its window
registry, input listeners, audio context), and the bundler keeps only the files the page uses.
Every display class (Sprite, TextField, Stage, Bitmap) loads the whole display runtime and the runtimes before it, so any
display import costs the same. Core also holds the page's one copy of the Haxe classes a type path names (the
standard library, OpenFL's and Lime's internals): it exports them as `__core`, and every later runtime binds them, so a
runtime uses core's class table and type markers and carries only its own classes, plus Type, HxOverrides and
js.Boot, which every output needs its own of (`agents/flight-gaps.md`,
"npm ESM: one Lime per page"). The build caps the Sound, Keyboard and typical-app consumers as well as Point and
ByteArray.

The build caps the Point consumer at 40,000 minified bytes and 10,000 gzipped
bytes and the ByteArray consumer at 170,000 minified bytes and 46,000
gzipped bytes as display APIs are added. The combined entry retains both compilations
and their Haxe helpers. The build writes full UMD and consumer measurements
to `bundle-report.json`.

## AS3 extern compatibility

The SWC build applies these intentional deviations from openfl-js 9.5.2.
Each substitution requires the original declaration to occur exactly once.

- `OpenGLRenderer.gl` is declared as `WebGLRenderingContext` instead of
  `*`. Royale can assign the Flight WebGL2 context to a variable using the
  common WebGL API without generating a failing runtime coercion. AS3 callers
  assigning it to another type may need an explicit cast. The returned WebGL2
  context and the Haxe and JavaScript APIs are unchanged.
- `MovieClip` is dynamic, matching Flash and allowing AS3 to access named
  timeline instances directly.
- `VertexBuffer3D.uploadFromVector`, `IndexBuffer3D.uploadFromVector`, and
  `Context3D.setProgramConstantsFromVector` accept `*` in the SWC so both
  OpenFL vectors and Royale's native AS3 vectors can supply the indexed data.
- `Matrix3D.copyRawDataFrom` and `Matrix3D.copyRawDataTo` accept both vector
  forms in the SWC. The Haxe signatures retain their `Vector` types.
- `Stage.color` allows AS3 callers to read a `uint` and set a nullable
  background color. The SWC also exposes `Stage.browserZoomFactor` and
  `Event.BROWSER_ZOOM_CHANGE`.
- `GraphicsPath.data` accepts Royale's `Vector.<Number>` and OpenFL's
  existing vector type. Royale copies an OpenFL-created vector when an AS3
  caller assigns it to a typed `Vector.<Number>` variable.

## Haxe extern compatibility

The package ships the Haxe externs from `lib/` of the published openfl 9.5.2
package, so Haxe projects built with `-D openfljs` compile against it. The
published externs hide or misstate some 9.5.2 public API that the bundle has,
which is a defect in the package rather than part of the contract (review
ruling, 2026-12-18). [haxe-externs.mjs](haxe-externs.mjs) completes them at
build time, keeping the published files and their documentation:

- It adds each member of the OpenFL 9.5.2 JavaScript public API snapshot
  (`test/fixtures/openfl-9.5.3-public-api.json`) that an extern lacks. The
  declaration comes from the snapshot, so it cannot drift. The build fails if
  the bundle lacks a member the snapshot lists. A member whose type the package
  ships no extern or module for, such as `TextField.styleSheet`, is reported
  and left out.
- It replaces a signature the published extern truncates, such as `Tile`'s
  constructor without `originX` and `originY`.
- It removes a public member that neither the snapshot nor the bundle has, such
  as `Keyboard.NEXT`. It keeps one the bundle has even when the snapshot omits
  it, because macros and the openfljs build add members the snapshot cannot see
  (a shader's inputs, `Stage.element`).
- Every inline constant takes the value openfl-flight compiles for the bundle
  with `-D openfljs`, read by a compile-time probe. For example `StageAlign`
  uses Flash's `"TL"`, which `Stage.align` returns, and `Context3DWrapMode`
  uses `"clamp_u_repeat_v"`.
- It generates externs for public types that the package ships as modules but
  the published package has no extern for, such as the `globalization` classes.
  It also generates the interfaces and enums that generated members name.
- `ByteArray` becomes OpenFL 9.5.2's abstract over `ByteArrayData`, the class
  the module exports. That gives it array access and the same conversions.

- `Vector` keeps 9.5.2's abstract with its `haxe.Rest` overloads, `ofValues`
  and constructor defaults. Setting a fixed vector's length throws Flash's
  RangeError #1126 and keeps the length; JavaScript callers set the array's
  length directly, which cannot be intercepted.
- `Dictionary` is 9.5.2's abstract API over the runtime Dictionary, so object
  keys are compared by identity (weakly when asked), as in Flash. The published
  extern stored entries on a plain object, where two objects collided.

**Vector element defaults.** Flash fills a grown `Vector.<int>`,
`Vector.<uint>` and `Vector.<Number>` with 0 and `Vector.<Boolean>` with false.
On npm a vector is a JavaScript array with no element type, so the Haxe extern
picks the constructor by element type (`@:multiType`, as OpenFL's own Haxe
Vector does). The constructor records the default on the array as a
non-enumerated `__default` (`VectorData.__create`), the length setter fills with
it, and copy, concat, filter, slice and splice keep it (`VectorData.__like`).
A vector made from JavaScript or AS3 carries no element type, so its new
elements are still `undefined`.

Every extern module must then type-check, and the build writes what changed to
`haxe-externs-report.json` beside the package. Further substitution:

- `PerspectiveProjection.TO_RADIAN` is restored as a `@:noCompletion` inline
  constant. It is public in the 9.5.2 Haxe API, and the upstream `geom` tests
  read it, but the published extern comments it out. The value is inlined at
  compile time, so the runtime module needs no field.
  [OpenFL test proposal](../../agents/openfl-upstream.md#perspectiveprojection-uses-a-source-only-constant-in-its-tests)

## SWF asset exporter

```sh
npx openfl process assets/library.swf bin/js-debug/assets/library.bundle
```

`openfljs process` is an alias for the same command. The package includes
the MIT-licensed Node exporter from the pinned OpenFL 9.5.2 build input.
It uses `pako` and `jpeg-js` as npm dependencies. The exporter runs
independently of the browser runtime. Use `AssetLibrary.loadFromFile` in
the application to load the resulting bundle.

## Published package and AS3 comparison

```sh
node scripts/npm/audit-package.mjs /path/to/reference/package /path/to/packed/candidate package-audit.json
node scripts/npm/check-as3-samples.mjs /path/to/openfl-samples-as3 /path/to/generator-openfl /path/to/packed/candidate build/as3-acceptance --reference=/path/to/reference/package
```

Include `--starling=/path/to/starling-v2.8.tar.gz` to add the official
Starling 2.8 demo to the same score. The gate verifies the archive against
`test/harness/starling-2.8-source.json`, compiles the unmodified standalone
`Demo_Web` entry with Royale against `dist/openfl.swc`, and checks for Starling
root creation and then a main menu attached after asset loading in Chromium
if compilation succeeds. The Flash alias run
retains `Embed` metadata so Starling can read source URLs and MIME types. Select just this entry by
passing `starling/v2.8` after the options. The score is written to
`result.json` and Royale diagnostics are retained in each entry's
`compile.log`.

Pass `--starling-exercise` to run the independent Chromium visual and
input checks on the candidate. The gate writes `starling/v2.8/exercise/result.json`
with the menu screenshot, asset-based pixel observations, mouse and touch
attempts, time to the first changed frame, exceptions, and Back results.
A failed exercise makes the command fail while the paired score continues to
count the main-menu criterion. The pinned menu uses Verdana TextFields for
its button captions and driver label. The TextFields scene uses the bundled
Desyrel bitmap font.


The acceptance gate links the Royale SDK's `frameworks/js/libs/XMLJS.swc`
and `CoreJS.swc`. XMLJS supplies the AS3 `XML` and `XMLList` types, and
CoreJS supplies the debugging helpers they use. These libraries come from
the local `ROYALE_HOME` checkout.

Pass `--flash-aliases` with `--starling` to exercise the Flash namespace
mapping. The SWC build uses Python 3 to add an alias map generated from
its OpenFL definitions. The acceptance gate compiles a small Royale
0.9.12 resolver overlay using the SDK's compiler sources and the JDK
compiler module. Set `ROYALE_COMPILER_SOURCE` if the matching
`royale-compiler` checkout is outside the SDK's parent directory.
The reflection metadata overlay adds public declared constants to
`ROYALE_REFLECTION_INFO().constants()`. Entries include declared type,
read-only access, the declaring class, and retained metadata. The keys
use Royale's `|` prefix for static members. Class records in
`ROYALE_CLASS_INFO.names` include `isFinal` and `isDynamic`.
The Flash `describeType` import resolves to an ActionScript bridge that
serializes the OpenFL reflection document and constructs an XMLJS `XML`
value. Haxe and JavaScript consumers keep the existing OpenFL XML type.
The E4X iteration overlay uses Royale's XML element indices for
`for each` and `for in` over XMLList expressions, including filters,
descendants, attributes, wildcard children, and typed method results.

The Dictionary lowering overlay maps both AS3 spellings to the npm
`openfl.utils.Dictionary` constructor. It preserves object keys in
bracket operations, membership, deletion, compound updates, and loops.
Typed arrays, vectors, strings, E4X values and sealed classes retain the
existing lowering. Erased receivers take a runtime class check before
ordinary JavaScript property access. [Adobe AVM Dictionary implementation](https://github.com/adobe-flash/avmplus/blob/master/core/DictionaryGlue.cpp#L719)

On this workspace, Node 22.23.0 measured a 139.49 ms median for ten
million ordinary bracket reads and 175.48 ms through the bridge (1.26×).
Both medians use nine alternating runs after warm-up, over 1,024 plain
objects and two alternating keys.




Both packages in a paired Starling run use that resolver and the
candidate's alias map. The ordinary AS3 entries use the stock compiler.

The overlay's separate `royale/embed-compatibility.patch` handles Class-valued
Flash embeds. It supports TTF and OTF with the usual font MIME types. It emits the font bytes
into JavaScript and creates an OpenFL Font subclass. The browser runtime uses
the existing FontFace loader to install it. Constructors expose the requested
name, style and embedded/CFF type. Register the class before using its name in
a TextField with `embedFonts=true`. `unicodeRange` is accepted and currently
loads the full font. Flash-compatible glyph subsetting remains open.
The flash-aliases probe checks registration, enumeration, metadata and
Chromium glyph pixels.

The alias map resolves the global AS3 `Error` and `ArgumentError` names to
the same OpenFL classes used by `IllegalOperationError`. The overlay also
replaces Royale's `RegExpResult` declaration with an Array subtype, matching
what the browser returns from `exec()`. It keeps the SDK files intact and
uses the replacement declarations only for Flash compatibility compiles.
Binary and XML embeds construct independent ByteArray instances. Java ImageIO
decodes PNG, JPEG and GIF at compile time, so each Bitmap has its dimensions
and pixels immediately. GIF embeds use the first frame. MP3 embeds construct
a Sound and use the browser's asynchronous audio decoder. SWF symbol embeds
remain open. The compiler records Royale Language as an eager dependency
when a static field initializer emits a reference to it.
For inherited accessors it suppresses the Closure declaration that would
read the property on the subclass prototype. Royale's descriptor already
references the inherited getter or setter function. The Chromium probe checks
getter-only, setter-only and paired overrides across three classes.
Use `--flash-aliases --royale-reflection` to also check class names and
definition lookup for a Royale-defined class and instance.

Add the original AS3 Flixel Mode demo with
`--flixel=/path/to/as3-flixel.tar.gz --flixel-mode=/path/to/as3-mode.tar.gz`
and `--flash-aliases`. The source archive pins are in
`test/harness/vendored-sources.json`. Use `flixel/mode` to select this
entry alone. A successful browser run must create a Flixel state.
Mode uses Royale's non-strict setting by default. Pass `--mode-nonstrict`
to state it explicitly or `--mode-strict` to reproduce the strict diagnostics.
The overlay guards Mode's unresolved comparison reads against accidental
lookups on the browser Window.

Run `node scripts/npm/check-royale.mjs build/npm/openfl --flash-aliases`
to check assignment, casts, reflection, Stage return values, and
constructor identity in the browser. The resolver emits canonical
`openfl.*` references. JavaScript consumers keep their existing entrypoints.

The audit lists every file and SWC entry and compares manifest fields.
The candidate distributes the compatibility runtime, the SWF exporter, and
linked source maps with gzip and Brotli variants of the minified bundle.
The required gate runs all 22 AS3 projects and the standalone Royale ByteArray
consumer. For the two SWF samples, each package generates its own bundles
before Chromium checks the resulting display and the NyanCat animation.

The paired comparison passed 22 of 22 projects on Flight and 17 of 22 on
OpenFL 9.5.2. The reference failures were HerokuShaders, UsingSWFAssets,
and the three Stage3D samples.
