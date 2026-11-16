# Flight update integration matrix

## Revision provenance

Integration source baseline: `cce9263`. The requested compile migration originally
identified as `2b04818` is already integrated as `0020a4f`: renderer callback casts,
Float color scale/bias literals, and cursor methods. Builder3 confirmed the mapping;
the integration clone contains the corresponding changes. The HTML5 device scale
root transform fix is already integrated at `cce9263`.

Flight SHA tested by this integration session: **none**. Neither `haxe`, `haxelib`,
nor an installed flight-hx checkout is available in the execution environment.
Consequently it is unknown whether Flight HEAD has moved past `81d74a4f`.
`81d74a4f` is the requested reference revision, not a locally verified dependency.

Historical results supplied by review: 102/102 compare on Flight `6de435ab`;
HTML5 conformance 24 pass / 0 fail / 3 xfail / 5 skip at adapter `cce9263`.
The latter report does not identify its Flight SHA. These are historical reports,
not results of the matrix below.

## Current local matrix

All counts are unavailable; blocked targets have not passed or failed scenarios.

| Target | Compiles? | Pass / fail | First blocker |
| --- | --- | --- | --- |
| Interp compare | Unknown | — / — | `haxe` unavailable |
| Neko | Unknown | — / — | `haxe`, `haxelib`, and `neko` unavailable |
| JS | Unknown | — / — | `haxe` unavailable; Node alone cannot compile Haxe |
| C++ | Unknown | — / — | `haxe` and `haxelib` unavailable |
| Lime | Unknown | — / — | `haxe` and `haxelib` unavailable |
| Lime+Cairo | Unknown | — / — | `haxe` and `haxelib` unavailable |
| Timeline navigation | Unknown | — / — | `haxe` unavailable |
| HTML5 conformance | Unknown | — / — | `haxelib` unavailable; samples checkout absent |

## Reproduce once dependencies are available

Resolve the installed Flight checkout with `haxelib path flight`, then record its
full `git rev-parse HEAD` before and after the matrix. Run from the repository root:

```sh
haxe test/harness/compare.hxml
haxe test/harness/compare-neko.hxml
neko build/test/harness-neko.n
haxe test/harness/compare-js.hxml
haxe test/harness/compare-cpp.hxml
./build/test/harness-cpp/Main
haxe test/harness/compare.hxml -lib lime:8.3.2
haxe test/harness/compare.hxml -lib lime:8.3.2 -D lime_cairo
haxe test/harness/timeline-navigation.hxml
bash test/conformance.sh html5
```

`compare-js.hxml` is compile-only (`--no-output`); it supplies no JS runtime parity
count. HTML5 conformance builds samples and supplies no browser runtime parity
count. The conformance script clones samples when absent, so that step needs
network authorization in this workspace.

`haxelib.json` currently uses the project's existing unversioned Flight dependency;
CI likewise installs Flight Git HEAD. No git-ref dependency convention is present,
and no verified full Flight SHA is available here, so no speculative manifest pin
has been added. Before claiming a reproducible tested stack, record a verified full
Flight SHA here and use that checkout for every target. Never recapture fixtures
to resolve a Flight-update failure; classify adapter changes or document upstream
gaps in `flight-gaps.md`.

## Source-only import inventory

This inventory groups explicit Flight imports by first module segment. Wildcard
`Sdk` imports also expose free functions; import counts are not call counts.
No upstream semantics or runtime behavior has been verified.

| Module | Adapter files | Example caller |
| --- | ---: | --- |
| `Adjustments` | 2 | `src/openfl/display/DisplayObject.hx` |
| `App` | 3 | `src/openfl/desktop/NativeApplication.hx` |
| `Application` | 4 | `src/openfl/desktop/NativeApplication.hx` |
| `Audio` | 1 | `src/openfl/media/Sound.hx` |
| `Bitmap` | 3 | `src/openfl/display/BitmapData.hx` |
| `Clip` | 1 | `src/openfl/display/DisplayObject.hx` |
| `Clipboard` | 2 | `src/openfl/desktop/Clipboard.hx` |
| `Compression` | 1 | `src/openfl/utils/ByteArray.hx` |
| `Device` | 1 | `src/openfl/system/Capabilities.hx` |
| `Dialog` | 3 | `src/openfl/filesystem/File.hx` |
| `Effects` | 6 | `src/openfl/display/Shader.hx` |
| `FileSystem` | 4 | `src/openfl/filesystem/File.hx` |
| `Font` | 1 | `src/openfl/text/Font.hx` |
| `Geometry` | 7 | `src/openfl/display/DisplayObject.hx` |
| `HostWeb` | 14 | `src/openfl/desktop/Clipboard.hx` |
| `Image` | 1 | `src/openfl/display/Loader.hx` |
| `Input` | 2 | `src/openfl/ui/GameInput.hx` |
| `Interaction` | 4 | `src/openfl/display/DisplayObject.hx` |
| `Log` | 1 | `src/openfl/utils/Assets.hx` |
| `Materials` | 1 | `src/openfl/geom/ColorTransform.hx` |
| `Media` | 3 | `src/openfl/media/Sound.hx` |
| `Net` | 2 | `src/openfl/net/URLLoader.hx` |
| `Node` | 10 | `src/openfl/display/Bitmap.hx` |
| `Path` | 1 | `src/openfl/display/Graphics.hx` |
| `Platform` | 1 | `src/openfl/system/Capabilities.hx` |
| `Power` | 1 | `src/openfl/desktop/NativeApplication.hx` |
| `Scene2D` | 5 | `src/openfl/display/DisplayObject.hx` |
| `Screen` | 2 | `src/openfl/display/Screen.hx` |
| `Sdk` | 2 | `src/openfl/display/BitmapData.hx` |
| `Sensors` | 1 | `src/openfl/sensors/Accelerometer.hx` |
| `Shape` | 1 | `src/openfl/display/Graphics.hx` |
| `Signals` | 13 | `src/openfl/desktop/NativeApplication.hx` |
| `Socket` | 1 | `src/openfl/net/Socket.hx` |
| `Storage` | 1 | `src/openfl/net/SharedObject.hx` |
| `Text` | 3 | `src/openfl/text/StageText.hx` |
| `TextInput` | 2 | `src/openfl/text/StageText.hx` |
| `TextLayout` | 1 | `src/openfl/text/TextField.hx` |
| `Texture` | 9 | `src/openfl/display/Bitmap.hx` |
| `TextureAtlas` | 2 | `src/openfl/display/Tile.hx` |
| `Types` | 1 | `src/openfl/utils/ByteArray.hx` |
| `Video` | 2 | `src/openfl/display3D/textures/VideoTexture.hx` |
| `_internal` | 8 | `src/openfl/display/BitmapData.hx` |
| `hostClay` | 14 | `src/openfl/desktop/Clipboard.hx` |
| `hostLime` | 16 | `src/openfl/desktop/Clipboard.hx` |
| `types` | 46 | `src/openfl/desktop/Clipboard.hx` |

Prioritize these semantic boundaries once Flight source is available:

- `Window.__createFlightRenderState`: render-state defaults, DPR root transform,
  resolver host arguments, cache preparation order, and effects target clearing.
- `BitmapData`: renderer callback variance, color-scale Float fields, bitmap region
  mutation and return ownership. Compare pixel output without changing fixtures.
- `geom/Matrix.hx` and other geometry wrappers: clone/return allocation versus
  shared Flight objects, in-place mutation, null/default transforms.
- `Signals` users in Application, NativeWindow, sensors and networking: callback
  ordering, cancellation, listener removal during dispatch, and lazy host creation.
- `Node`, `Scene2D` and `Interaction` callers: parent/child mutation, coordinate
  transforms, bounds freshness and input event propagation after scene changes.

These are inspection priorities, not reported defects. Builder and builder2 own
non-render and render runtime audits respectively; avoid duplicate adapter fixes.
