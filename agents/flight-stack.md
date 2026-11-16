# Flight update integration matrix

## Revision provenance

Adapter baseline: `cce9263`, including compile migration `0020a4f` (originally
`2b04818`) and HTML5 root device-scale fix `cce9263`. Builder3's renderer variance
gap documentation is integrated. No fixtures were recaptured or changed.

Flight revision tested: **`e2771783be94ae973295d77cd3c178b5df74ca2d`**, full-history
checkout at `/home/agent/flight-hx`, registered with `haxelib dev flight`.
HEAD has moved past `81d74a4f0bd8b92891929059e70cbc106502ee50`; history also
contains `6de435ab867777a9945c7400458686ff046df9b9`.

Toolchain: Haxe 4.3.7, Neko 2.4.1, Lime 8.3.2, hxcpp 4.3.2. OpenFL samples
checkout is available. `/etc/sandbox-persistent.sh` preserves PATH and HAXELIB_PATH.

Flight 0.6.0 replaced its transpiled Haxe implementation with Rust-generated
externs (`78ccc15c6`). Its package macro deliberately rejects interp/Neko and
requires `flight_esm` for JS. Its old class facades and `flight.types` handles are
absent or changed. This is a deliberate upstream migration, not evidence that
fixtures should change. Native runtime libraries are not supplied by the Git clone.

## Current local matrix

Every harness command below exited 1 before scenario execution. Scenario pass/fail
counts are unavailable (zero executed); compile failures are not scenario failures.
All runtime parity rows remain **BLOCKED**.

| Target | Compiles? | Scenario pass / fail | First failure |
| --- | --- | --- | --- |
| Interp compare | No | — / — | Flight has no backend for this target |
| Neko | No | — / — | Flight has no backend for this target |
| JS | No | — / — | Flight on JS requires flight_esm and an ESM build pipeline |
| C++ | No | — / — | BitmapData.hx:5: Type not found: flight.Sdk |
| Lime (interp harness) | No | — / — | Flight has no backend for this target |
| Lime+Cairo (interp harness) | No | — / — | Flight has no backend for this target |
| Timeline navigation | No | — / — | Flight has no backend for this target |
| HTML5 conformance | No | 0 pass / 24 fail / 3 xfail / 5 skip (sample builds) | Flight on JS requires flight_esm and an ESM build pipeline |

Builder3's BitmapData import-order correction is integrated. The additional JS
probe with `-D flight_esm` now passes that parser boundary and exits 1 at
BitmapData.hx:5: `Type not found: flight.Sdk`, followed by removed internal array
and handle types. This is not an exhaustive ESM migration assessment.
The corrected conformance reporter exits 1 with **0 pass / 24 fail / 3 xfail /
5 skip** across 32 HTML5 sample projects. These are sample build counts, not
scenario or browser runtime counts. First failure: BunnyMark, Flight's ESM
requirement. Directly building BunnyMark independently also exits 1 with the same
message. The old reporter's 26 pass / 0 fail / 1 xfail / 5 skip output was invalid.
Builder2's reporting correction is integrated; its nine isolated regression tests
pass after excluding host BASH_ENV/ENV startup hooks from test subprocesses.

## Reproduce

Run from the repository root with the exact Flight checkout above:

```sh
haxe test/harness/compare.hxml
haxe test/harness/compare-neko.hxml
haxe test/harness/compare-js.hxml
haxe test/harness/compare-cpp.hxml
haxe test/harness/compare.hxml -lib lime:8.3.2
haxe test/harness/compare.hxml -lib lime:8.3.2 -D lime_cairo
haxe test/harness/timeline-navigation.hxml
haxe test/harness/compare-js.hxml -D flight_esm
bash test/conformance.sh html5
```

Logs for this session are under `/tmp/flight-matrix/`; this location is ephemeral.
`compare-js.hxml` is compile-only (`--no-output`). HTML5 conformance builds samples;
neither establishes browser runtime parity. Lime rows use the existing interp
harness with Lime enabled; they do not establish native Lime compilation.

`haxelib.json` retains the existing unversioned dependency. No git-ref manifest
convention exists here; this full-SHA record identifies the tested stack without
pinning consumers to an incompatible revision. Runtime artifacts and the matching
ESM pipeline must also be recorded before claiming a reproducible working stack.

Historical review reports: 102/102 compare on Flight `6de435ab`; HTML5 conformance
24 pass / 0 fail / 3 xfail / 5 skip at adapter `cce9263` without a stated Flight
SHA. Neither is a current HEAD result.

## Pin-first recovery (in progress)

User decision: restore a green pre-0.6 stack first, then plan the 0.6 port with
HashLink as the primary harness host and C++/JS ESM secondary. No adapter port or
harness retargeting changes are part of this recovery.

Independent checks against the current adapter:

| Flight revision | Interp compare result |
| --- | --- |
| `784896110310f426bddb2066c8a649d4e50c0f64` (parent of Rust replacement) | Compile fails: flight.Bitmap/Sdk missing; transpiled UInt8ClampedArray requires JS runtime |
| `6de435ab867777a9945c7400458686ff046df9b9` (historical baseline) | Compile fails: Sound AudioPlayOptions and BitmapData ImageFormat argument mismatch |
| `d08b491294ac3717e908db471686c5155999aefb` (last legacy implementation) | 81 scenario passes, 2 filesystem scenario failures, then uncaught index-out-of-bounds after text/style-sheet; incomplete suite |

The separate timeline-navigation harness **passes** at `d08b4912`; this does not
make its incomplete full compare green.

**No new green SHA has been established.** Historical 102/102 cannot be reused
against the current adapter. Builder3 is locating the newest compatible revision;
integration will independently verify it before labeling any stack pinned/green.
No manifest pin, fixture changes, API workaround, or fallback backend was added.

Local recovery checkout (currently the failing legacy tip, not a recommended pin):

```sh
git -C /home/agent/flight-hx worktree add --detach /home/agent/flight-pre-migration d08b491294ac3717e908db471686c5155999aefb
haxelib dev flight /home/agent/flight-pre-migration
haxe test/harness/compare.hxml
```

The checkout is separate from `/home/agent/flight-hx`, which remains at the tested
0.6 HEAD. Do not mistake haxelib's active recovery checkout for the 0.6 matrix.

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
