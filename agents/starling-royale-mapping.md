# Starling 2.8 Flash definitions in Royale

The pinned unmodified Starling 2.8 `Demo_Web` fails in Royale 0.9.12 before
JavaScript is emitted. The paired gate scored Flight 22/23 and OpenFL 9.5.2
17/23. The same 87 unresolved Flash definitions appear on both sides.
Integration owns the shared toolchain mapping while the user chooses an approach.

## Installed SDK

- The compiler's `-help advanced` and option-specific help expose
  `-compiler.allow-import-aliases`, which enables aliases declared in AS3
  imports. The available options have no package-wide AS3 alias or definition
  substitution setting. Enabling import aliases on the unmodified demo still
  reports all 87 missing Flash names.
- `-compiler.namespaces.namespace` and its JavaScript form register MXML
  namespace manifests. `external-library-path` and `js-external-library-path`
  resolve definitions supplied in a SWC. They do not rename definitions.
- The active `frameworks/js-config.xml` loads `js.swc` and `GCL.swc` as
  external libraries and links `LanguageJS.swc`. No installed SWC catalog
  supplies the required `flash.*` definitions. The installed `airglobal.swc`
  and `playerglobal.swc` are byte-identical to `js.swc`. The SDK's
  `frameworks/build.xml` describes these as fallback copies for a JS-only
  install. Even a genuine Flash declaration SWC would need a browser runtime
  mapping.
- A user-supplied SDK can be evaluated with the pinned demo and a small
  identity probe. Ask for the exact SDK and configuration that bind Flash names
  to OpenFL types. The installed SDK provides no such configuration.

## Definitions reported by Royale

The comparison is against the built `dist/openfl.swc` catalog. A counterpart
means the same package suffix and member name under `openfl.*`. It establishes
that a symbol exists, leaving signatures and runtime behavior to be checked.
The last row includes package-level functions.

| Flash package | Same-named OpenFL counterpart | Absent |
| --- | --- | --- |
| `flash.display` | Bitmap, BitmapData, BitmapDataChannel, DisplayObject, DisplayObjectContainer, GradientType, GraphicsEndFill, GraphicsPath, GraphicsPathCommand, GraphicsSolidFill, IGraphicsData, Loader, LoaderInfo, Shape, Sprite, Stage3D, StageAlign, StageScaleMode | |
| `flash.display3D` | Context3D, Context3DBlendFactor, Context3DCompareMode, Context3DMipFilter, Context3DProfile, Context3DProgramType, Context3DRenderMode, Context3DStencilAction, Context3DTextureFilter, Context3DTextureFormat, Context3DTriangleFace, Context3DWrapMode, IndexBuffer3D, Program3D, VertexBuffer3D | |
| `flash.display3D.textures` | RectangleTexture, TextureBase, VideoTexture | |
| `flash.errors` | EOFError, IllegalOperationError | |
| `flash.events` | ErrorEvent, Event, EventDispatcher, HTTPStatusEvent, IOErrorEvent, KeyboardEvent, MouseEvent, ProgressEvent, SecurityErrorEvent, TouchEvent | |
| `flash.geom` | Matrix, Matrix3D, Point, Rectangle, Vector3D | |
| `flash.media` | Sound, SoundChannel, SoundTransform, Video | Camera |
| `flash.net` | NetStream, URLLoader, URLLoaderDataFormat, URLRequest | |
| `flash.system` | Capabilities, LoaderContext, System | ImageDecodingPolicy |
| `flash.text` | AntiAliasType, Font, FontStyle, StyleSheet, TextField, TextFieldAutoSize, TextFormat, TextFormatAlign | |
| `flash.ui` | Keyboard, Mouse, MouseCursor, Multitouch, MultitouchInputMode | |
| `flash.utils` | ByteArray, Dictionary, Endian, describeType, getDefinitionByName, getQualifiedClassName, getTimer, setTimeout | |

There are 85 counterpart symbols and two gaps. Additions or shims for the
gaps need separate validation against what Starling actually calls. This is
the initial compiler diagnostic set. Successful name resolution can expose
further signature errors.

## XML

The stock config omits the installed `frameworks/js/libs/XMLJS.swc`, which
defines `XML` and `XMLList`. `LanguageJS.swc` already defines `QName` and
`Namespace`. The baseline log contained 29 errors mentioning XML or XMLList.
Adding `-library-path+=…/XMLJS.swc` reduced that count to zero and exposed
two dependency warnings for Royale debugging helpers. Adding
`-library-path+=…/CoreJS.swc` removed both warnings. The retry still failed
on the same Flash definitions. The compile experiment did not execute
Starling or exercise XML at runtime.

## Generated compatibility layer

A compiler-level name mapping to the existing OpenFL definition would share
both AS3 type identity and the emitted JavaScript constructor. An optional
compatibility SWC can instead declare the required `flash.*` signatures while
a JavaScript bridge binds those names to the existing OpenFL exports before
the generated program loads. Use the OpenFL extern inputs to generate the
declarations, with an explicit list of signature differences, interfaces,
constants, and package functions. Maintain this layer in OpenFL's toolchain
and keep upstream Starling sources untouched.

- Subclasses create different constructors and split type identity.
  A `flash.display.Sprite extends openfl.display.Sprite` instance can be
  an OpenFL Sprite, while an existing OpenFL Sprite fails `instanceof` the
  subclass. Separate wrappers for DisplayObject and Sprite can also break
  assumptions about the Flash inheritance tree. Do not use subclasses as
  transparent aliases.
- Re-exporting the existing constructor can preserve JavaScript
  `instanceof` in both directions for the same loaded OpenFL entry. Royale's
  AS3 `is` checks, coercion, arrays of typed objects, and reflection also
  need tests. SWC declarations that define separate AS3 classes can still
  split compile-time assignability even when emitted constructors are equal.
  Include cross-namespace assignments, values returned by Stage APIs,
  subclasses constructed from Royale, and function calls in the proof.
- The SWC build retains `JSModule` metadata. That metadata is a candidate
  to direct emitted references to the existing export, but it does not by
  itself establish AS3 alias semantics. Inspect the emitted Closure names
  and dependency order in a small experiment. If a browser bootstrap is
  needed, bind explicit namespaces before the compiled application runs and
  preserve existing globals.
- Keep the openfl-js CommonJS, ESM, UMD, and existing declaration paths
  intact. An AS3-only compatibility SWC and explicit browser bootstrap do
  not require adding Flash names to public npm `.d.ts` files. If Flash
  aliases are offered as a public JS import, use dedicated entrypoints and
  re-export declarations with the existing types. Verify identity within
  each entry format and preserve the existing cross-format contract.
- The root npm `sideEffects` lists the CommonJS and ESM AssetLibrary paths.
  Preserve those entries. An opt-in JS module that installs aliases on
  global objects would need its own side-effect entry if bundled. Pure
  re-export modules need no such entry. Keep an explicitly loaded browser
  bridge out of the default bundles unless the public contract changes.

## Identity spike outcome

Both stock SDK builds with a generated `[JSModule]` declaration rejected
assignment in both directions between `flash.geom.Point` and
`openfl.geom.Point`. Moving the declaration into the same SWC did not
change Royale's type identity.

The compiler name-resolution overlay passes the identity probe with both
a sidecar alias map and an embedded map. No Flash class definitions are
added. AS3 assignments, `is`, `as`, coercion, typed Vector and Array values,
reflection, Stage return values, Royale-derived classes, and JavaScript
`instanceof` use the same constructor. The committed probe also checks a
qualified Flash name. The selected build embeds the generated map in
`dist/openfl.swc`. Hash comparison showed that the UMD, CommonJS, ESM,
declarations, and package manifest are byte-identical before and after
the SWC build.

### Remaining Starling signature differences

| Contract | Royale or OpenFL SWC result | Owner |
| --- | --- | --- |
| `ArgumentError`, `Error.errorID`, and Error subclass coercion | Missing AS3 global or incompatible Royale built-in and OpenFL errors | Integration |
| `RegExp.exec()` used as an Array | Royale declares `RegExpResult` | Integration |
| `Context3D.setProgramConstantsFromVector`, `Matrix3D.copyRawDataTo` | OpenFL SWC uses `openfl.Vector`, Starling passes `Vector.<Number>` | builder |
| `GraphicsPath.data` | OpenFL SWC returns `openfl.Vector`, Starling expects `Vector.<Number>` | builder2 |
| `Stage.color`, `Stage.browserZoomFactor`, zoom event | SWC color is `Object`; the factor and event are absent | builder2 |
| `LoaderContext.imageDecodingPolicy` and `ImageDecodingPolicy` | Missing property and type | builder3 |
| `Camera` and `VideoTexture.attachCamera` | Missing type and method | builder3 |
| `System.pauseForGCIfCollectionImminent` | Missing method in the SWC | builder3 |
| Direct embedded font | Royale rejects the upstream embed | builder3 |

Starling reaches the two absent classes at compile time. No shim was
added in this batch. If needed by acceptance, shims belong in the OpenFL
namespace with the compatibility shim API allow-list reason and a
Flash behavior reference.
