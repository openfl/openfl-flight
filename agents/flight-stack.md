# Flight update integration matrix

## Flight-hx `b3a8d979` stock verification

The [runtime recipe](flight-runtime.md#current-flight-hx-pin) records the
producer, stock extern ZIP digest, and desktop profile commands. These
results use Haxe 4.3.7, Node 22.23.0, and the installed Linux64 stock package
with HashLink 1.14 and hxcpp from Flight-hx's locked toolchain.

| Gate | Result |
| --- | --- |
| Legacy interp at `d08b491` | 102/102 |
| Installed ESM default and expanded | 4/4 and 8/8 |
| Installed HL and C++ original comparisons | 9/9 on each |
| Matrix3D and Utils3D fixtures | 2/2 on HL, C++, and ESM |
| Matrix3D exact precision probe | HL and C++ return exactly `0.1` for both checks. ESM returns `0.10000000149011612` for both. |
| ByteArray | HL and C++ reach the existing `fixture.zeroMemory.allZero` mismatch. ESM reaches the scenario and fails anonymous-object serialization. |
| Step 4 native lifecycle probe | All four remaining groups pass on HL and C++. A separate create-and-release probe also passes for owned text layouts on both targets. |
| Flight-hx surface and web gates | Pass. The web gate resolves 3,991 compatibility imports and checks 481 public SDK entry points. |

Flight-hx `1d0b90da` clears the ByteArray module-initialization crash.
The [serialization reproducer](flight-gaps.md#bytearray-at-flight-hx-b3a8d979)
isolates the remaining ESM failure in the generator.

## 2026-11-20 TypeScript-generated ESM re-pin

Flight-hx `0f57fa94671ac4e2f465757da9ae74e7f8a74c1a` still locks the
TypeScript and Rust producer at `c52653a12e10251ab93970f71a6bc0c4dcbe21fa`.
The range from `23a0f18` contains one commit, `feat(bindings): generate Haxe
externs from the public TypeScript SDK`. Patch `0018` adds SDK generation.
`tools/esm` changes three files with 111 insertions and 38 deletions.
The new `flight/esm` tree adds 887 files with 65,349 lines and records 481
public SDK entry points. The existing `flight/_js`, `flight/_hl`, `flight/_cpp`
and handwritten library trees have identical Git IDs at both pins. The native
API map therefore stays at its verified declarations. The [current runtime
recipe](flight-runtime.md#current-flight-hx-pin) records the package
and build pins.

The [combined ESM audit](flight-api-esm-coverage.tsv) incorporates the
[subsystem review](flight-api-esm-slice-0f57fa9.tsv) and
[browser provider evidence](flight-api-esm-browser-providers-0f57fa9.tsv).
**271 of 276** previous SDK-only rows now have Haxe ESM declarations. Two
previously absent rows also close at the declaration level. `flight.esm.Signals`
provides the package namespace and `Effect` provides a structural render-effect
base with `kind`. The latter omits the SDK's symbol-keyed runtime field.

| Area | SDK-only → extern | Absent → extern | Current extern | SDK-only | Absent |
| --- | ---: | ---: | ---: | ---: | ---: |
| Application, window and hosts | 16 | 0 | 40 | 0 | 3 |
| Audio and video | 8 | 0 | 17 | 0 | 1 |
| Bitmap, textures and display3D | 6 | 0 | 16 | 5 | 0 |
| Display, graphics and rendering | 124 | 1 | 141 | 0 | 17 |
| Filesystem and dialogs | 40 | 0 | 43 | 0 | 1 |
| Filters and effects | 0 | 0 | 8 | 0 | 0 |
| Geometry and materials | 12 | 0 | 13 | 0 | 0 |
| Input, sensors and signals | 24 | 1 | 34 | 0 | 0 |
| Network and sockets | 10 | 0 | 19 | 0 | 0 |
| Other adapter services | 3 | 0 | 3 | 0 | 0 |
| System services | 2 | 0 | 11 | 0 | 0 |
| Text and fonts | 26 | 0 | 39 | 0 | 1 |
| **Total** | **271** | **2** | **384** | **5** | **23** |

The public ESM declarations now cover `Render.prepareScene2DRender`,
`Scene2DCanvas.renderCanvasScene2D`, `Scene2DGl.renderGlScene2D`, binary and
text `Filesystem` read and write and `statFile`, `Net.sendNetRequest`,
`Dialog.showOpenFileDialog`, `Text.createRichText` and `Text.createTextLabel`,
all 19 audited `TextFormat` fields, `Signals.connectSignal`, and `Scene2D.root`.
Generated browser provider declarations now cover all 53 previously identified
host-dependent rows, up from five. The focused installed-archive consumer links
the selected render, I/O, dialog and provider exports. It exercises scene root,
text factories and fields, and connect, emit and disconnect for a generic signal.

The five SDK-only rows are the four individually typed `ImageChannel` members
and the structural `TextureLike` contract. The generated `Bitmap.ImageChannel`
object exposes runtime values through `Dynamic`. The generated `TextureLike`
is also `Dynamic`. The 23 `ABSENT` rows are listed individually in the audit.
They cover legacy Lime, Clay and Cairo hosts, retired renderer and pipeline
entries, legacy module rows, and the old host and window backend contracts.

New `flight.esm` paths are JS-only. A comparison of 13,435 named root-entry
values finds 10,391 without a public HL/C++ declaration of the same package
family and member name. This is a name inventory across root entry points,
including SDK re-exports. The render, filesystem, net, dialog, text factory,
and generic signal operations above have no matching native entry points in
the original API map. Individual operations may have partial native alternatives.

| Gate | Result |
| --- | --- |
| Flight-hx `gate:surface` and `gate:web` | Pass. The latter checked 3,089 compatibility imports and 481 public SDK entry points. |
| Adapter ESM default and expanded | 4/4 and 8/8 |
| Original native comparisons | HL and C++ 9/9 each |
| Matrix3D and Utils3D fixtures | HL, C++ and ESM 2/2 each |
| Matrix3D exact precision probe | HL and C++ return exactly `0.1`. ESM returns `0.10000000149011612` for both checks at `23a0f18` and `0f57fa9`. |
| Legacy interp at `d08b491` | 102/102 |
| ByteArray | ESM still aborts at module initialization. HL and C++ reach the existing `fixture.zeroMemory.allZero` mismatch. |

The exact ESM precision probe follows the existing JS `Matrix4` path, with
`Float32Array` storage in the locked TypeScript producer. The standalone
ByteArray reduced abstract reproducer still throws
`TypeError: Cannot assign to read only property 'length' of function`.
The error also occurs in a bundle that links `flight.esm.Compression`.
Stock Haxe JavaScript prints `2` for the same reduced source. See the
[upstream generator issue](flight-gaps.md#2026-11-18-esm-runtime-follow-up).

## 2026-11-20 Dictionary JS null-key maintenance

Object-key `Dictionary` instances on JavaScript now keep the null entry
separate from Haxe's identity map, which tries to read `__id__` on null.
The expanded installed-ZIP ESM gate at Flight-hx `23a0f18` passes **8/8**,
including the original `fixture.nullKey` assertions. A focused probe
passes on both stock Haxe 4.3.7 JS and Flight ESM. It covers storing a null
value, iterating and removing the null entry, copying and clearing the
map, and wrapping a caller's existing `ObjectMap`.

| Gate | Result |
| --- | --- |
| Legacy interp at `d08b491` | 102/102 |
| Original native comparisons | HL and C++ 9/9 each |
| Matrix3D and Utils3D | HL, C++ and ESM 2/2 each. Both exact native probes pass. |
| ESM default / expanded | 4/4 and 8/8 |

The separate ByteArray checks still reach the `fixture.zeroMemory.allZero`
mismatch on HL and C++. ESM ByteArray still exits at module initialization
when the generator assigns to the function's read-only `length` property.
See the [open generator issue](flight-gaps.md#2026-11-18-esm-runtime-follow-up).

## 2026-11-20 TypeScript SDK versus Haxe ESM coverage

The [ESM coverage audit](flight-api-esm-coverage.tsv) examines all 412
`MISSING`, `PARTIAL` and `BOUND-NEEDS-HOST` rows at Flight-hx `23a0f18`.
The locked TypeScript producer `c52653a` exposes public SDK operations
for many of the Haxe gaps. The generated Haxe ESM gate resolves the
imports the generated surface already declares.

| Area | ESM extern | SDK only | Absent |
| --- | ---: | ---: | ---: |
| Application, window and hosts | 24 | 16 | 3 |
| Audio and video | 9 | 8 | 1 |
| Bitmap, textures and display3D | 10 | 11 | 0 |
| Display, graphics and rendering | 16 | 124 | 18 |
| Filesystem and dialogs | 3 | 40 | 1 |
| Filters and effects | 8 | 0 | 0 |
| Geometry and materials | 1 | 12 | 0 |
| Input, sensors and signals | 9 | 24 | 1 |
| Network and sockets | 9 | 10 | 0 |
| Other adapter services | 0 | 3 | 0 |
| System services | 9 | 2 | 0 |
| Text and fonts | 13 | 26 | 1 |
| **Total** | **111** | **276** | **25** |

The census followed the `package.json` root and subpath exports of
169 public `@flighthq` packages. esbuild enumerated 34,438 named-value
occurrences across 492 entry points, including re-exports. The audit
records source signatures for named imports and separately identifies
TypeScript types and fields. Of the 276 SDK-only rows, 148 point to
runtime values and 128 to types or fields. A focused consumer imported
and initialized 22 selected SDK values through Flight-hx's pinned
bundler. The census treats third-party dependencies and generated WASM
loaders as external and does not exercise individual host services.

An ESM extern row identifies a declaration. The TSV also retains the
original Haxe status and the current JS signature, since a declaration can
still omit arguments or depend on a host. For example, the eight effect
factories take authored options in TypeScript and zero arguments in Haxe
ESM. The browser SDK provides at least one required capability for 53 of
the 64 host-dependent rows. Five of those rows have a matching Haxe browser
provider in the audit. The rows identify each provider. The generic
`@flighthq/signals` connection is SDK-only, and Haxe already exposes the
specialized `Interaction.connectInteractionSignal` on JS.

Extern-generation candidates for Flight-hx:

- Frame draw and setup through `@flighthq/scene2d-canvas.renderCanvasScene2D`,
  `@flighthq/scene2d-gl.renderGlScene2D`, `@flighthq/render-gl.beginGlRenderPass`
  and `@flighthq/render.registerNodeRenderer`.
- Filesystem read, write and stat through `@flighthq/filesystem`. HTTP
  dispatch through `@flighthq/net.sendNetRequest` and dialog launch through
  `@flighthq/dialog.showOpenFileDialog`.
- Browser capability values through `@flighthq/host-web`, including
  `webHostFileSystem`, `webHostNet`, `webHostInputIngress` and
  `webHostTextShaper`.
- RichText and TextLabel factories through `@flighthq/text`, authored
  `TextFormat` fields through `@flighthq/textformat` and the
  `Scene2D.root` field through `@flighthq/scene2d/contract`.

## 2026-11-20 ByteArray result carrier maintenance

At Flight-hx `23a0f18`, native ByteArray copies the owned `ByteResult`
into Haxe bytes and frees the carrier after success or a copy exception.
HL and C++ compile and execute the ByteArray scenario. Each reaches the
existing `fixture.zeroMemory.allZero: expected false, got true` mismatch.
All five compression subresults match the fixtures on both targets.
The ownership probe verifies an absent result, an independent copy,
and a single release after success or a synthetic read exception.

| Gate | Result |
| --- | --- |
| Legacy interp at `d08b491` | 102/102 |
| Original native comparisons | HL and C++ 9/9 each |
| Matrix3D and Utils3D | 2/2 on HL, C++ and ESM. Both exact native probes pass. |
| ESM default / expanded | 4/4 and 7/8. Expanded still fails `fixture.nullKey.exists`. |
| ESM ByteArray | Node aborts at module initialization before the scenario. |

The upstream evidence includes two minimal Haxe programs pinned to
`23a0f18`. An abstract with a `length(get, set)` property reproduces the
generator assigning `null` to the implementation function's read-only
`length`. Stock Haxe JavaScript executes that program successfully.
A separate `ObjectMap` reproduces the Dictionary null-key failure in
both stock Haxe 4.3.7 JavaScript and Flight ESM. The JS standard library
tries to read `__id__` on a null key.

## 2026-11-20 Flight SDK coverage and API map refresh

Flight-hx **`23a0f18d10267f4c1c87dc6231c45760a4def1d8`** reports **0.6.0**
and locks the Flight TypeScript and Rust producer at
`c52653a12e10251ab93970f71a6bc0c4dcbe21fa`. The generated provenance and
Linux64 dev manifest agree on all three patches.

- `0015-workspace-lock.patch`
- `0016-esm-host-seams.patch`
- `0017-binding-carriers-and-fields.patch`

The [refreshed map](flight-api-map.tsv) covers the same 849 legacy symbols as
`c3fb7e3`. The current index has 59,932 declarations in 6,728 generated files.
The signature comparison identified 109 usage rows whose prior targets changed
or disappeared. The merged review includes the required host capability type
on each `BOUND-NEEDS-HOST` row.

| Status | `c3fb7e3` | `23a0f18` |
| --- | ---: | ---: |
| SAME | 1 | 1 |
| MOVED | 0 | 3 |
| RENAMED | 0 | 0 |
| RESHAPED | 294 | 404 |
| SPLIT/MERGED | 9 | 9 |
| PARTIAL | 101 | 119 |
| MISSING | 424 | 229 |
| ADAPTER-LOCAL | 20 | 20 |
| BOUND-NEEDS-HOST | 0 | 64 |

| Gate | Result |
| --- | --- |
| Linux64 dev runtime and HashLink bridge | Built and staged. All 10,267 declarations in the staged C header resolve in the shared library. |
| Upstream extern and ESM gates | HL, C++ and JS extern surfaces type-check. All 3,089 checked SDK imports resolve in the installed ESM archive. Host seams pass their upstream smoke tests. |
| Legacy interp | **102/102** at `d08b491` |
| Original HL / C++ | **9/9** each |
| ESM default / expanded | **4/4** and **7/8**. Expanded still fails `fixture.nullKey.exists`. |
| Matrix3D and Utils3D | **2/2** on HL, C++ and ESM |
| Exact fractional Matrix3D and Utils3D probe | Both native targets return exactly `0.1`. |
| ByteArray on HL and C++ | Compile stops at the removed `flight.NativeByteBuffer` import. The matching compression carrier is now `ByteResult`. |
| ByteArray on ESM | Types and bundles. Node aborts during initialization when the generated abstract assigns to the read-only function `length`. |

Native node factories now return owning `FlightNode` handles. Direct
appearance writes require explicit invalidation. `FlightNode.free()`
releases each owning wrapper. `Bitmap.shareBitmap` transfers an owned
bitmap into a shared Ref, and regions now see each other's pixel writes.
Focused HL and C++ probes verified these ownership paths and the new
`ByteResult` copy and release flow with typed input pointers.
The [binding asks](flight-gaps.md#2026-11-20-api-map-refresh) track the
remaining metadata, scene-root, renderer and host requirements.

Adapter porting remains paused.

## 2026-11-18 legacy API map

The [legacy API map](flight-api-map.tsv) covers 849 distinct Flight symbols
used in `src/openfl` and called directly by `test/harness`. It compares
`d08b491294ac3717e908db471686c5155999aefb` with Flight-hx
`55136cf90663363b5b6bc9047c65b65e633a2f43` (0.6.0, patch 0012), locked
to Flight TS/Rust `5e1121e4cfdfde289b5373693dd285a2035dd285`.

| SAME | MOVED | RENAMED | RESHAPED | SPLIT/MERGED | PARTIAL | MISSING | ADAPTER-LOCAL |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 0 | 0 | 294 | 9 | 101 | 424 | 20 |

The 20 adapter-local rows identify replacements for legacy Flight-internal
plumbing. Upstream binding totals and asks cover the other 829 rows.

The index records 45,475 declarations across the generated surface and
support library. All 4,419 generated Haxe files match the installed ZIP
byte for byte, including 2,668 root module/function pairs. Usage counts
deduplicate references by symbol, file and source line. The scanner
combines named, aliased and wildcard imports and lexical uses with Haxe
typed references from legacy eval, C++, Lime and selected JS scenarios.
The evidence bundle carries both export indexes, the typed and lexical
observations, the reviewed resolutions and the full-index searches for
each partial or missing row. The [inventory scanner](flight-api-inventory.py)
and [map generator](flight-api-map.py) reproduce the table from those inputs.

Patch 0012 exposes inherited `name`, `alpha`, `visible` and `blendMode`
on concrete nodes. Sprite, DisplayObject and Shape pass property
round-trips on HL, C++ and ESM. Clip assignment uses
`Scene2D.setNode2dClip` with registered Ref ownership. A typed
Node2DFields projection and the scene-to-display-root accessor remain
unavailable. Bitmap width, height and version remain missing. Alpha
conversion and region snapshots cover part of the metadata and pixel
access contract. See the [ask-by-ask reconciliation](flight-gaps.md#2026-11-18-api-map-reconciliation).

| Verification at `55136cf` | Result |
| --- | --- |
| Linux64 native build and installed-archive `gate:web` | Pass |
| Original HL and C++ comparison suites | 9/9 each |
| Matrix3D and Utils3D fixtures | 2/2 on HL, C++ and ESM |
| ESM default / expanded suites | 4/4 and 7/8. Expanded still fails `fixture.nullKey.exists` |
| Exact Matrix3D and Utils3D fractional checks | HL and C++ still return `0.100000001490116` for `0.1` |
| Separate legacy `d08b491` interp suite | 102/102 |

Step 3 remains paused.

## 2026-11-18 Step 3 first adapter boundary

Flight-hx `86c9c6f` passes standalone reparent, reorder and detach operations
with registered Ref releases on HL and C++. DisplayObject's constructor
still needs a typed appearance surface on the Sprite it creates. Neither
the Sprite fields nor a typed projection to `Node2DFields` are usable, and
Stage still lacks the scene-to-display-root accessor. BitmapData's imported
bitmap dimensions and metadata remain unavailable. The adapter work stopped
at DisplayObject. See the [binding diagnostics and acceptance checks](flight-gaps.md#2026-11-18-step-3-displayobject-boundary).

Step 2 follow-ups recorded during review:

- Keep attempting remaining releases if one `Matrix3DScope.close()` release
  throws. The current loop stops at that exception.
- Measure allocation cost from the per-operation scope, closures and native
  values before optimizing Matrix3D.
- Float64 geometry was accepted upstream. Ask 3 remains pending until a
  pinned build passes the exact probes.

## 2026-11-18 Step 2 Matrix3D and Utils3D checkpoint

At Flight-hx `86c9c6f2e975844bb30e798fd86aa4f1b6c19f2a`, Matrix3D marshals its
Haxe-owned `Vector<Float>` through the repaired
`Geometry.createMatrix4FromValues` binding. It gives Flight separate source
and destination values where its native function takes both borrows,
copies results into the existing output objects, and releases matrices,
vectors and quaternions on success or exceptions. The ESM path passes
`undefined` for the optional rotation pivot, as the locked TypeScript
producer expects. Native FFI uses a null handle for that argument.

Utils3D's existing single and bulk projection methods already route through
`Matrix3D.transformVectorToOutput`, so they take the same 16-argument path
without another adapter implementation.

| Unchanged comparison | HL | C++ | ESM |
| --- | --- | --- | --- |
| Original combined scope | 9/9 | 9/9 | Default 4/4, expanded 7/8 with Dictionary null-key failure |
| `geom/matrix3d` and `geom/utils3d` | 2/2 | 2/2 | 2/2 |
| `utils/byte-array` | Known `zeroMemory.allZero` failure | Same failure | Generator's abstract `length` initialization abort |

Legacy interp at `d08b491` remains **102/102**. ByteArray's five compression
subresults match on both native targets. The wider native Float64 ask
remains open even with the selected geometry fixtures green. An exact
fractional probe observed `0.100000001490116` for expected `0.1` in both
`Matrix3D.appendTranslation(...).rawData[12]` and
`Utils3D.projectVector(...).x` on HL and C++. See the
[precision ask](flight-gaps.md#2026-11-18-matrix3d-and-utils3d-precision-recheck).

## 2026-11-18 Flight export ownership pin update

Flight-hx **`86c9c6f2e975844bb30e798fd86aa4f1b6c19f2a`** still reports
**0.6.0** and locks Flight TS/Rust at **`5e1121e4cfdfde289b5373693dd285a2035dd285`**.
Patch 0011 changes Haxe export ownership. The source build rebuilt the Linux64
Rust library and HashLink bridge and passed ABI and layout validation. It
used the dev profile with debug information and incremental compilation disabled
to fit beside the previous artifacts.

The ZIP's 4,408 generated module/type rows exactly match the preceding
inventory. The 2,668 module/function pairs retain the same function names,
with seven reassigned owners. Each moved import type-checks on HL, C++, and
ESM.

| Function | At `ce535552` | At `86c9c6f` |
| --- | --- | --- |
| `freeCollisionShape2D` | `flight.Physics2d` | `flight.Collision` |
| `freeFrameScript` | `flight.MovieClip` | `flight.Timeline` |
| `freeRectangle` | `flight.Bitmap` | `flight.Geometry` |
| `freeTextLayoutParams` | `flight.Text` | `flight.Textlayout` |
| `freeTextLineMetrics` | `flight.Text` | `flight.Textlayout` |
| `freeTimelineLabel` | `flight.MovieClip` | `flight.Timeline` |
| `freeTimelineSourceRef` | `flight.MovieClip` | `flight.Timeline` |

The audit scanned 389 Flight imports across 64 adapter files and searched all
adapter sources for the moved names. No adapter refers directly to any of the
seven. Rectangle retains its typed `Rectangle.free()`. Upstream explicitly
redirected that method to `Geometry.freeRectangle` on all three generated
targets, preserving the same class-level API across both pins.
The text/layout re-probe confirms the two frees under `Textlayout`. This
completes deallocation imports for those types. Native callback acquisition
and text editing operations remain open, and the other gap ratings still apply.

| Gate after rebasing ByteArray on the new pin | Result |
| --- | --- |
| Original HL / C++ nine | **9/9** each |
| Original ESM default and expanded | **4/4** and **7/8**. Expanded fails `fixture.nullKey.exists: expected true, got false` |
| Legacy interp `d08b491`, separate Flight 0.4.0 registry | **102/102** |
| ByteArray native fixture | Both fail `fixture.zeroMemory.allZero: expected false, got true`, the known reference-target divergence |
| ByteArray compression fields | All five compression subresults match exactly on HL and C++, including raw/zlib round-trips, malformed input and positions |
| ByteArray ESM leaf | Types and bundles. Node aborts during module initialization with `TypeError: Cannot assign to read only property 'length' of function`, before the scenario |

The ByteArray guard uses the real Flight raw/zlib operations on HL, C++ and
ESM. Native code copies the owned result and disposes it on success or a
copy exception. The legacy path and the fixture's LZMA behavior remain in place.
See the [ESM runtime follow-up](flight-gaps.md#2026-11-18-esm-runtime-follow-up)
for the two separate JS failures.

## 2026-11-18 Rectangle release and combined comparisons

At the same Flight-hx pin `ce535552a4488e6955acc44b5b3cdf7302d8031c`,
the Rectangle adapter now calls the typed `flight.Rectangle.free()` method.
The generated HL, C++ and JS methods all forward to the relocated
`Bitmap.freeRectangle` binding. This keeps the adapter free of a direct
Bitmap dependency and retains the destructor paired with
`Geometry.createRectangle`. `Geometry.releaseRectangle` exists and consumes
a rectangle into Flight's scratch pool. It belongs with
`Geometry.acquireRectangle`, which has a different lifetime from the adapter's
created rectangles.

| Original comparison selection | Result |
| --- | --- |
| `compare-hl.hxml`, selected nine | **9/9**, exit 0 |
| `compare-cpp.hxml`, selected nine | **9/9**, exit 0 |
| Installed-ZIP ESM default four | **4/4**, exit 0 |
| Installed-ZIP ESM expanded eight | **7/8**, exit 1 |
| Legacy interp at `d08b491294ac3717e908db471686c5155999aefb` | **102/102**, exit 0 with the separate Flight 0.4.0 registry |

The expanded ESM run reports
`FAIL utils/dictionary: fixture.nullKey.exists: expected true, got false`.
The unchanged Dictionary fixture passes on both HL and C++. The ESM comparison
continues to use the original fixture and strict comparison.

See the [generated module inventory audit](flight-gaps.md#2026-11-18-generated-module-inventory-audit)
for the namespace search and revised gap classification.

## 2026-11-18 Flight 0.6 pin recheck

Flight-hx `main` resolved to **`ce535552a4488e6955acc44b5b3cdf7302d8031c`**.
`haxelib.json` reports **0.6.0** and `dependencies.lock.json` pins Flight
`develop` at **`5e1121e4cfdfde289b5373693dd285a2035dd285`**, the TypeScript
source used by the ESM bundler and the input to the patched Rust build. The
adapter runner now requires that exact clean Flight-hx checkout.

Linux x86-64, Haxe 4.3.7, hxcpp 4.3.2, HashLink 1.14.0 from Lime 8.3.2,
Neko 2.4.1, Node 22.23.4, GCC/G++ 14.2.0, and Rust/Cargo 1.96.0. The
documented `npm ci`, `npm run setup:native-tests`, `npm run rehydrate`,
locked Cargo fetch, and `npm run native:build -- --profile dev --allow-network`
succeeded with a temporary toolchain and the existing Lime SDK. The build
printed `Staged Linux64 dev: 3 files, including flight.hdll. Binaries are ignored by Git.`
The manifest records `hashLink: true` and extern provenance SHA-256
`06df504783ca26b1dd7d1774b71b807fcfdeaa4444bc60e2c2067de542c47ad2`.
Both native consumers linked or loaded the resulting stage.

| Gate | Result at this pin |
| --- | --- |
| `compare-hl.hxml`, selected nine | **Compile exit 1**, zero executed |
| `compare-cpp.hxml`, selected nine | **Compile exit 1**, zero executed |
| Supplemental native eight, excluding Rectangle from the nine | **HL 8/8, C++ 8/8** |
| Installed-ZIP ESM default four | **Compile exit 1**, zero executed. Point, Matrix and Vector3D each pass when selected individually |
| Installed-ZIP ESM supplemental permission | **1/1** |
| Installed-ZIP ESM expanded eight | **Compile exit 1**, zero executed. Isolated non-geometry subset gives three passes and one failure |
| Haxe-only ESM generator probes | **2/2**. ObjectMap distinct keys and subclass/base inheritance both pass |
| Flight's native `examples/ffi-smoke/Smoke.hx` | **HL and C++ pass** with `FLIGHT_FFI_SMOKE_OK` |
| Flight-only `Step4Bindings` | **Four runtime groups pass on each native backend** |
| Flight-only `Step4MissingFields` | **4 of 10 now compile**. Six still produce their expected typing errors |
| Flight-only `Matrix4ArgumentProbe` | **HL and C++ pass**, with all 16 arguments intact |
| Flight-only `Step3Bindings` (supplemental) | **Compile exit 1** on both. `createScene2dRuntime`, `freeScene2Druntime`, `createSpriteData` and `freeSpriteData` are absent from the former import surface |
| Legacy `d08b491294ac3717e908db471686c5155999aefb` interp | **102/102**. `haxelib path flight` from the actual compile directory selected the separately registered legacy checkout with `-D flight=0.4.0`. Native runs resolved the new checkout with `-D flight=0.6.0` |
| Harness registration and conformance reporting | **9/9 each** |

All four blocked combined selections report the same first diagnostic:

```text
src/openfl/geom/Rectangle.hx:16: characters 1-61 : Module flight.Geometry does not define field freeRectangle (Suggestions: setRectangle, mergeRectangle, createRectangle, offsetRectangle, copyRectangle, cloneRectangle)
```

`import flight.Bitmap.freeRectangle;` type-checks on both native targets.
The remaining Rectangle alias errors follow the failed import. The supplemental
native eight are the three surviving geometry cases, both errors cases,
ObjectPool, Dictionary and permission-status. Reproduce the selected nine with
`-D harness_package=all` and
`-D harness_scenario=geom/point,geom/rectangle,geom/matrix,geom/vector3d,errors/error,errors/subclasses,utils/object-pool,utils/dictionary,permissions/permission-status`.
Omit `geom/rectangle` to reproduce the native supplemental eight.

The isolated ESM selection
`--scenario errors/error,errors/subclasses,utils/object-pool,utils/dictionary`
passes ObjectPool and both error cases. It exits 1 with
`FAIL utils/dictionary: fixture.nullKey.exists: expected true, got false`.
A bare `haxe.ds.ObjectMap<{}, String>` storing a null key prints
`TypeError: Cannot read properties of null (reading '__id__')` under both the
standard JS generator and Flight ESM. Flight's fixes restore distinct object
keys and the subclass prototype chain. The null-key mismatch is a separate JS
compatibility issue.

Both native targets now compile `probe_font_family` and `probe_color_scale_bias`.
The other three selectors fail on each target:

| Step 4 selector | Haxe diagnostic |
| --- | --- |
| `probe_bitmap_metadata` | `flight.Bitmap has no field width`, with the same diagnostic for `height`, `data`, `version`, and `alphaType` |
| `probe_texture_options` | `{ source : Null<Unknown<0>> } should be flight.CreateTextureOptions` |
| `probe_texture_projection` | `flight.Texture2D should be flight.Texture` |

The [binding gap recheck](flight-gaps.md#2026-11-18-flight-06-binding-gap-recheck)
covers all prioritized asks and details the new evidence. Proposed port order:

1. Restore Rectangle's moved import and rerun the original target selections.
   Triage the JS Dictionary null-key case independently as adapter behavior.
2. Port ByteArray compression against `NativeByteBuffer`, including release
   paths, invalid input and unknown decoded length. Port Matrix3D and Utils3D
   in parallel once each exact numeric fixture passes. The HL argument defect
   is closed and the wider Float64 contract remains open.
3. Exercise native scene/node lifecycle and bitmap CPU primitives in targeted
   slices. Full display integration still needs the scene root, host/render
   bootstrap, generic event ingress and configurable textures. Font family
   can be retained on the native resource while registration remains open.
4. Keep filesystem, HTTP, host/render integration, texture upload and full text
   input dependent on the upstream gaps recorded below.

## State at parking (2026-11-16)

Legacy pin: `d08b491294ac3717e908db471686c5155999aefb` (0.4.0).
Port dependency: `e2771783be94ae973295d77cd3c178b5df74ca2d` (0.6.0),
locked TS `49c510e875461a9235b24ee846015ec1b47acd2a`.
All results below are independently verified unless identified as historical.

| Stack / gate | Current result | Scope / limit |
| --- | --- | --- |
| Legacy full interp | GREEN: 102/102 | All registered scenarios |
| Legacy full C++ | 97 pass / 5 fail; NOT GREEN | All 102 complete, no abort, exit 1; clean checked-pointer build |
| Static-default policy | 371 checks per interp/C++/HL | 45 reviewed exact paths; no general Boolean normalization |
| Reference capture compile | PASS | Actual OpenFL 9.5.2/Lime 8.3.2; bytecode never executed |
| Legacy HTML5 conformance | Historical 24 pass / 0 fail / 3 xfail / 5 skip | Build baseline before later source fixes, not browser parity |
| Legacy Neko | BLOCKED | Generated particle-parser VM stack limit; zero scenarios start |
| 0.6 native HL / C++ | 9/9 each | Four geom, two errors, ObjectPool, Dictionary, permission-status |
| 0.6 JS default / supplemental permission | 4/4 and 1/1 | Installed extern ZIP, real locked TypeScript, strict comparisons |
| 0.6 JS expanded eight | 4 pass / 4 fail; BLOCKED-ON-GAP | ObjectMap global/UID and subclass prototype generator defects |
| 0.6 Step 4 Flight-only probes | Four runtime groups per HL/C++, 10 expected compile failures | Safe primitives only; full Step 4 remains gap-blocked |

The native seven-geometry goal, scene/ref lifecycle, signal bridges, full bitmap/
texture/font and host integration remain blocked by the filed upstream contracts.
No fixture is changed or failure hidden. The dated sections below retain the
recovery history; this table and the latest independent checkpoints supersede
older attributed or pending rows. Work is parked pending new direction/upstream
capabilities.

## Auditor note: class reflection and capture provenance (2026-11-16)

The original `display/advanced` fixture's
`container.cycleSafetyDeviation.errorID = 2024` was **hardcoded in capture mode**,
not observed from an exception. Review authorized replacing that hardcode with
an actual OpenFL self-addition error and the same typed Error read used by
compare mode. OpenFL 9.5.2 DisplayObjectContainer.hx:204-216 rejects self-addition
with ArgumentError 2024; it has no ancestor-cycle guard. Capture therefore uses
self-addition without constructing a dangerous cycle; compare continues to test
the adapter's explicit ancestor-cycle safety behavior. This provenance distinction
must remain visible. No fixture was recaptured or edited.

The old compare read used `Reflect.hasField(error, "errorID")`. Haxe guarantees
that API only for anonymous structures, not class instances. A reduced native
Error test returned `hasField=false`, `Reflect.field=2024`, and typed
`errorID=2024`. Thus defaulting to zero in the harness concealed a correct adapter
error. The corrected read checks `Std.isOfType(error, openfl.errors.Error)` and
accesses its public errorID directly, preserving null for an unexpected error type.

Review also authorized a narrow `events/public-surface` retention-test correction
(`review-391f3627`). The shared capture/compare scenario now creates its file list
as `Array<File>` and passes it directly to FileListEvent. Previously it created
`Array<Dynamic>` and cast at the constructor boundary; hxcpp converts that
VirtualArray to a typed array, changing identity before the constructor receives
it. Both reference and adapter constructors directly retain the supplied typed
array. The dependency-free `PinnedCppSemantics` probe confirms that a correctly
typed array retains identity on interp and C++. The fixture is byte-identical;
no adapter behavior or true/false comparison rule changed.

The noise/Perlin checks also used a mixed `Dynamic != Int` comparison against
zero. On hxcpp 4.3.2 this coerces a returned BitmapData object to numeric zero,
even though direct buffers differ and `compare()` correctly returns a bitmap.
The noise/Perlin difference checks now test for BitmapData; their equality checks
require an actual Int zero. This shared capture/compare correction is class (d)
under review's `review-5b443b77` direction. `PinnedBitmapNoiseProbe` verifies
generation, buffer isolation, Flight comparison, and the adapter return type;
`PinnedCppSemantics` reproduces coercion without either library. Casting the zero
literal to Dynamic is optimized back to the same mixed comparison and is not a
fix. Fixtures and BitmapData adapter source remain unchanged.

Audit of the remaining harness `Reflect.hasField` calls:

| Location | Classification / follow-up |
| --- | --- |
| `MouseScenario.hx:84` | Class-object static member absence checks; use `Type.getClassFields` in a future targeted correction. |
| `EventPublicSurfaceScenario.hx:361` | Duck-types a ByteArray class instance; replace with a typed ByteArray check when this scenario is next revised. |
| `EventSubclassesScenario.hx:122` | FocusEvent optional-member class check; use class member metadata for an availability query. |
| `SystemScenario.hx:60-62,139-141` | ApplicationDomain/LoaderContext instance and static member absence checks; use Type instance/class field metadata. |
| `FileScenario.hx:82` | File class member absence checks; Type instance field metadata avoids native false positives. |
| `InteractiveObjectScenario.hx:36` | Class property availability check; use typed/member-metadata access. |
| `URLTypesScenario.hx:76`, `SharedObjectScenario.hx:105` | Supported anonymous-object/dynamic storage checks; retain. |

These remaining class checks are listed for review rather than silently widening
the authorized scenario edit or normalizing their results.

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

## Flight 0.6 HEAD matrix (migration baseline)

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

## Pinned legacy stack: GREEN interp compare

User decision: restore a green pre-0.6 stack first, then plan the 0.6 port with
HashLink as the primary harness host and C++/JS ESM secondary. No adapter port or
harness retargeting changes are part of this recovery.

Independent recovery checks before the approved TextField/File fixes:

| Flight revision | Interp compare result |
| --- | --- |
| `784896110310f426bddb2066c8a649d4e50c0f64` (parent of Rust replacement) | Compile fails: flight.Bitmap/Sdk missing; transpiled UInt8ClampedArray requires JS runtime |
| `6de435ab867777a9945c7400458686ff046df9b9` (historical baseline) | Compile fails: Sound AudioPlayOptions and BitmapData ImageFormat argument mismatch |
| `d08b491294ac3717e908db471686c5155999aefb` (last legacy implementation) | 81 scenario passes, 2 filesystem scenario failures, then uncaught index-out-of-bounds after text/style-sheet; incomplete suite |

The separate timeline-navigation harness **passes** at `d08b4912`; the full
compare results after the adapter fixes are recorded below.

Pinned Flight: **`d08b491294ac3717e908db471686c5155999aefb`**.
The independent full interp compare is **GREEN: 102 pass / 0 fail**, all 102
registered scenarios complete. The approved adapter fixes resolve the rectangle
cast abort, obsolete filesystem callback signatures/results, null optional text
format fields, and lazy GameInput manager initialization. No fixture or scenario
body was changed. This green label applies to interp, not every target.

Verification gap: device connection before the first `GameInput` instance is
not covered. The full-suite GameInput scenario establishes the tested lazy-manager
path; it does not establish that earlier connection ordering.

Before these fixes there were **102 registered scenarios** and the interp run completed **83**
(81 pass, 2 filesystem failures). Scenario **84**, `text/text-field-behavior`,
started but aborted with uncaught `Invalid_argument("index out of bounds")`, after
the last completed scenario `text/style-sheet`. Thus **18 scenarios never started**,
and **19 scenarios lacked completed results** including the aborting scenario.
That coverage hole is now closed: no scenario is skipped and fixtures remain unchanged.

All six CI jobs also check out this full SHA before registering Flight, so CI
no longer resolves changing upstream HEAD. The manifest uses ordinary haxelib
release dependency versions; no supported
Git-SHA manifest convention exists here. Use this exact reproducible installation
instead (the checkout name is arbitrary):

```sh
git clone https://github.com/flighthq/flight-hx.git flight-hx-pinned
git -C flight-hx-pinned checkout --detach d08b491294ac3717e908db471686c5155999aefb
haxelib dev flight "$PWD/flight-hx-pinned"
git -C flight-hx-pinned rev-parse HEAD
haxe test/harness/compare.hxml
```

Run the clone/registration commands from the adapter repository root, then run
all harness commands there. This session uses `/home/agent/flight-pre-migration`
at the same full SHA. The separate `/home/agent/flight-hx` checkout remains at
0.6 HEAD; changing the active haxelib checkout changes which matrix is applicable.

### Pinned target matrix

| Target | Compiles? | Results | First failure / limit |
| --- | --- | --- | --- |
| Interp compare | Yes | GREEN: 102 pass / 0 fail | all 102 complete |
| Neko | Yes | 0 scenarios execute | VM module.c(560): Stack check failed for function scope |
| JS compile-only | No | — | TextUnmappedScenario.hx:198: AutoCapitalize missing; other sys-only types |
| C++ compile-only | Yes (before latest adapter fixes) | — | --no-output; no native build/runtime claim |
| C++ startup/runtime | Yes (independent clean build) | 97 pass / 5 fail; all 102 complete | exact five reference-target differences confirmed; no abort; NOT GREEN |
| Lime compile-only | Yes | — | --no-output interp harness; no runtime claim |
| Lime+Cairo compile-only | Yes | — | --no-output interp harness; no runtime claim |
| Timeline navigation | Yes | 1 pass | targeted harness only |
| HTML5 conformance | Yes | 24 pass / 0 fail / 3 xfail / 5 skip | corrected reporter; baseline before TextField/File fixes |

### Reviewed static-target comparison policy

The static-default policy and null-filter guard are integrated. Independent
verification on the pin: full interp **102/102 pass**, policy unit checks
**371/371 pass on interp** (override disabled), **371/371 on C++**, and
**371/371 on HL** (override enabled). The C++ policy test builds and executes;
it is not the full C++ harness. Integration independently confirms the checked-pointer full pinned
C++ baseline as **97 pass / 5 fail, all 102 completed with no abort**, runtime exit 1. See [complete pinned C++ triage](pinned-cpp-triage.md).

`static-defaults.json` currently enumerates forty-five exact scenario/path entries,
including the separately approved LoaderInfo.sameDomain and Program3D invalid
attribute parse-return paths and the reviewed Dictionary<String, Int> missing
value path. Only `harness_compare` on cpp/hl can accept fixture
null against the declared primitive's typed false/zero. Wildcards, type-wide
rules, other paths, nondefault values, and object-shape changes are disallowed.
Every new entry needs an OpenFL 9.5.2 blob-line or line-range citation proving
both the primitive declaration and null source, plus review approval. A nullable
expression crossing a non-nullable return is eligible only at its reviewed exact
path; this grants no type-wide equivalence.
Fixtures remain untouched; see [runtime policy](flight-runtime.md).

The null-filter guard throws TypeError before native clone dispatch, preserving
the fixture's throw behavior and leaving stored filters unassigned on failure.
The Sprite null-timeline guard also preserves allocation-before-throw ordering.
After all four review-approved follow-up commits, integration independently
verified **102/102 interp** and **64/64 policy checks on each of interp/C++**.
DisplayAdvancedScenario's typed error access and capture observation are the
explicitly approved scenario edit described in the auditor note above; fixtures
are byte-identical. No capture-mode run was used to rewrite them.

### Port integration gate

The approved port keeps both dependency versions working on the same branch.
Legacy Flight's manifest reports `0.4.0`; the 0.6 checkout reports `0.6.0`.
Use `#if (flight >= "0.6.0")` around port-specific paths, preserving legacy
paths until the user retires the pin. Every port land must pass the pinned full
compare with no regressions. Scenario bodies and fixtures stay unchanged; the
legacy full suite must retain all 102 registrations. Port files lacking a real
binding are `BLOCKED-ON-GAP`, never replaced with defaults to compile.

HashLink is the planned 0.6 primary host, C++ and JS ESM secondary. The additive
`compare-hl.hxml` and [runtime bring-up notes](flight-runtime.md) are integrated;
the notes contain builder3's smoke evidence, not an independent integration run.
Per-package registration is integrated: `harness_package=geom` runs seven
independent geometry scenarios, while the unfiltered pinned default still runs
and passes all 102. Nine compiler tests verify excluded modules stay untyped,
invalid selectors fail, and all default fixture names/order are retained.
Scenario bodies and fixture trees are byte-identical across this plumbing land.

The pinned Neko VM failure is now documented by builder as an upstream generated
particle-parser stack-budget overflow (124-slot validation boundary), with a
Flight-only repro and precise ask in [flight-gaps.md](flight-gaps.md). Integration
observed the module-load failure; it did not independently repeat the bytecode
analysis. Builder's same-toolchain Flight-only particle repro passes at `6de435ab` and
fails at `d08b4912`, establishing an upstream Neko regression for that facade;
it does not establish historical full-harness Neko parity. Review requests no
additional triage; Flight 0.6 removes this backend.

## Flight 0.6 Step 3 readiness

Dependency: `e2771783be94ae973295d77cd3c178b5df74ca2d`. The ownership policy,
native-reference ABI gap and standalone `Step3Bindings` probe are integrated.
Integration independently reran the pinned legacy full compare: **102/102 pass**.
No adapters, fixtures or registered scenario bodies changed in this batch.

| Step 3 area | Readiness / evidence |
| --- | --- |
| Owned signal scope/timer-state lifecycle | Builder3 reports probe group PASS on HL and C++ |
| Owned viewport/order-list and scalar layout helpers | Builder3 reports probe group PASS on HL and C++ |
| Owned Scene2D runtime/SpriteData lifecycle | Builder3 reports probe group PASS on HL and C++ |
| Published scene/node handles, hierarchy and transforms | BLOCKED-ON-GAP: concrete reference factories and Node carrier ABI disagree; matching ownership/projection/destruction missing |
| Appearance and full color adjustment | BLOCKED-ON-GAP: safe projections and full authored configuration missing |
| Listener registration, emit and cancellation | BLOCKED-ON-GAP: generic signal operations have no usable Haxe bindings |
| Application/Interaction host bootstrap | BLOCKED-ON-GAP: replacement binding absent |

The three native probe groups are builder3's HL/C++ execution evidence, not an
independent integration runtime check. They do not establish display-list,
listener or full Step 3 parity. Transform algorithms exist; their present blocker
is handle representation/lifetime. `getScene2dRoot(node)` returns membership in
a scene, not a scene's display root. No reinterpret casts were added.

Public OpenFL values stay Haxe-owned. Real Flight operations use transient native
allocations with exact-once cleanup on success and error, distinct input/output
handles unless the emitted shim proves aliasing safe, and verified ownership for
each getter. Pool release cannot substitute for allocation free or be combined
with it. See [authoritative ownership policy and runtime evidence](flight-runtime.md)
and [native handle ABI ask](flight-gaps.md#native-reference-handles-and-destruction).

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

## Flight 0.6 Step 2 values (builder2, 2026-11-16)

Native dependency `e2771783be94ae973295d77cd3c178b5df74ca2d`, Haxe 4.3.7,
HL 1.14.0 and hxcpp 4.3.2, using builder3's checked Linux64 native stage.
Legacy dependency `d08b491294ac3717e908db471686c5155999aefb` is isolated in a
separate HAXELIB_PATH. Both manifests/actual compiler branches were verified:
0.6.0 selects the new path; 0.4.0 keeps the original path.

Four value classes have version-guarded ports. Public Float fields stay Haxe-owned;
private native scopes marshal inputs, allocate distinct outputs, copy results back,
and free each owned native value on success or exception. Native pointers are not
passed through Dynamic operation callbacks. These follow the published ownership
policy and preserve public fresh-object/output alias semantics. No scenario body
or fixture changed. Exact selection preserves the default registry's 102 entries.

| Existing scenario | HL result | C++ result | JS ESM result | Remaining limitation |
| --- | --- | --- | --- | --- |
| geom/point | PASS | PASS | PASS | Wider Float64 parity is BLOCKED-ON-GAP on native Single precision |
| geom/rectangle | PASS | PASS | PASS | Same precision limitation |
| geom/matrix | PASS | PASS | PASS | Same precision limitation; explicit source/output copies retain concat ordering |
| geom/vector3d | PASS | PASS | PASS | Same precision limitation; existing fixture rounding is unchanged, w preservation tested |
| geom/color-transform | BLOCKED-ON-GAP (compile) | Not ported | Not verified | Materials facade and configurable/accessor ColorScaleBias binding absent |
| geom/matrix3d | BLOCKED-ON-GAP (runtime prerequisite) | Not ported | Not verified | HL corrupts createMatrix4FromValues arguments; direct 16-value Flight-only probe fails on HL, passes on C++ |
| geom/utils3d | BLOCKED-ON-GAP (dependency) | Not ported | Not verified | Depends on the blocked Matrix3D port |

Thus `compare-hl.hxml` with its default seven-geom selection still does **not**
compile, first at ColorTransform's missing Materials/ColorScaleBias imports.
The four-scenario selection actually executes and passes 4/4 on both HL and C++.
A Matrix3D port prototype was tested but not landed: its first unchanged fixture
failure was append[10], expected 4 versus 0, reduced to the upstream constructor
probe. There is no compensating initializer, guessed native layout or local math
fallback. See the Step 2 asks in flight-gaps.md.

Validation commands, run from the repository root with the respective isolated
haxelib environments:

```sh
haxe test/harness/compare-hl.hxml \
  -D harness_scenario=geom/point,geom/rectangle,geom/matrix,geom/vector3d
# Execute build/test/harness-hl.hl with the matched staged HL runtime.
haxe test/harness/compare-cpp.hxml \
  -D harness_scenario=geom/point,geom/rectangle,geom/matrix,geom/vector3d
./build/test/harness-cpp/Main
# Switch HAXELIB_PATH to the d08b491 pin:
haxe test/harness/compare.hxml
```

The pinned full interp gate passes **102/102** after the guarded class ports and
ownership refinements. This is the dual-stack acceptance result; native 4/4 is
not a claim that all geometry behavior or all seven scenarios have passed.

Additional unmodified value checks on native HL: `harness_package=errors` passes
2/2 and `harness_package=utils` with `harness_scenario=utils/object-pool` passes
1/1. ByteArray is **BLOCKED-ON-GAP** on the native byte-result length/ownership
contract; the utils/surface scenario also depends on host/display/asset types.
Dictionary now passes on HL and C++ after the specifically reviewed generic-Int
default entry below; no public signature change was applied.

### Independent integration gate for the Step 2 batch

All ten builder2 commits are integrated. Integration independently verifies the
pinned Flight `d08b491294ac3717e908db471686c5155999aefb` full interp compare:
**102/102 PASS**. Fixture and scenario-body trees are unchanged across the batch.
The four ports are version-guarded and retain the legacy implementation.

Native dependency remains `e2771783be94ae973295d77cd3c178b5df74ca2d`.
Integration now independently verifies **HL 4/4** and **C++ 4/4** after building
the runtime from source. The earlier missing-runtime-package blocker is resolved;
no transferred tar was used. The cold build completed in 352 seconds with the
unchanged documented sequence and ABI/layout validation, staging a matching
Linux64 manifest, shared library and HashLink adapter. The dependency tree is
clean. See [independent reproduction and registry correction](flight-runtime.md#independent-integration-reproduction-2026-11-16).

The full seven-geometry target remains BLOCKED-ON-GAP; native 4/4 is not full
geometry or native full-harness parity. The pinned legacy full suite separately
remains **102/102 PASS** after the approved upstream-asks/Step 4 doc/probe batch.
All 25 relative file/anchor links in the asks document resolve. All 18 coverage
rows have existing adapter files, valid registered scenario selectors and exact
matching candidate counts; counts remain conservative and overlapping.



### Step 2 errors and portable utils continuation

Same native SHA/toolchain and legacy pin as the geometry table above. No errors
or ObjectPool implementation change was needed. Dictionary's private
`DictionaryObjectKey` typedef selects `{}` on Flight >=0.6.0 and retains the old
OpenFL Object constraint on the pin, removing an unrelated display-stack compile
dependency without changing a public Dictionary signature.

| Selection | Actual HL result | Actual C++ result | Status |
| --- | --- | --- | --- |
| errors/error, errors/subclasses | PASS 2/2 | PASS 2/2 | Existing value implementation works |
| utils/object-pool | PASS 1/1 | PASS 1/1 | Existing value implementation works |
| utils/dictionary | PASS 1/1 | PASS 1/1 | Guarded key isolation plus one approved static-default path |
| utils/byte-array | Compile blocked | Not ported | BLOCKED-ON-GAP: native compression byte-result length/ownership contract |
| utils/assets, utils/surface | Compile blocked by existing imports | Not ported | BLOCKED-ON-GAP: asset/host/display prerequisites; no partial scenario or body edits |
| utils/timer | Not ported | Not ported | BLOCKED-ON-GAP: EventDispatcher's display/scene dependencies |

Review approved exactly `utils/dictionary` / `fixture.basicUsage.getMissing` /
`Int` after checking the tagged OpenFL get(key):V declaration and a reduced
source-faithful primitive/nullability probe. The new rule is in
`test/harness/static-defaults.json`, outside fixtures; it does not accept missing
fields, reference-null changes, other paths, nonzero values or Bool substitutes.
The comparison policy passes 75 checks on interp (disabled) and HL (enabled).
The DictionaryNullProbe retains `Null<Int>`/String nulls on both hosts, while the
non-nullable Int instantiation boxes zero on HL and null on interp.

Required backing-map verification was executed, not inferred. On pinned interp
and native HL, the classes are identical: Dictionary<String,_> uses
haxe.ds.StringMap; Dictionary<Int,_> uses haxe.ds.IntMap; object keys use
haxe.ds.ObjectMap; enum keys use haxe.ds.EnumValueMap. The standalone
DictionaryBackingProbe prints all four and its two JSON outputs were compared.
Pinned full interp remains **102/102** after the Dictionary source change and
approved comparison entry. Fixture/scenario bodies remain unchanged.

An additional unchanged value selection, permissions/permission-status, passes
1/1 on HL. Globalization selection was attempted but loads Capabilities and the
unported application/host stack, so no globalization runtime pass is claimed.

### Independent Dictionary continuation gate

Integration verifies the four-commit continuation on native Flight
`e2771783be94ae973295d77cd3c178b5df74ca2d`: **HL 8/8** and **C++ 8/8**, selecting
four geometry fixtures, both errors fixtures, ObjectPool and Dictionary together.
The pinned `d08b491294ac3717e908db471686c5155999aefb` full interp compare remains
**102/102 PASS**. Policy checks independently pass **75/75 on interp** (disabled)
and **75/75 on HL** (enabled).

The backing probes' parsed JSON is identical on pin and HL for all four key
categories: StringMap, IntMap, ObjectMap and EnumValueMap. The null probe observes
missing Int=null on interp and 0 on HL, with Null<Int> and String remaining null
on both. No general collection default equivalence or public nullable signature
change was added. Fixtures and registered scenario bodies are unchanged.
The matrix documentation append was reconciled with the newer independent
runtime-build results, preserving both sections.

## Step 4 integration readiness

The approved BitmapRegion ownership gap, asks clarification, runtime scope and
unregistered probes are integrated. Both runtime documentation sections remain
intact. Integration independently repeated the probes against its source-built
Flight `e2771783be94ae973295d77cd3c178b5df74ca2d` runtime:

| Subset | HL | C++ | Limit |
| --- | --- | --- | --- |
| Direct Bitmap scalar pixels and clone/free | PASS | PASS | No region or bulk consumption |
| Standalone sampler clone/configuration | PASS | PASS | Not attached to texture |
| Empty texture UV/clone and Texture2D allocation | PASS | PASS | No authored source/options or carrier casts |
| Default unloaded FontResource allocation | PASS | PASS | No family, face or registration |
| Five missing-field/carrier compile probes | 5 expected failures | 5 expected failures | Bitmap metadata, texture options/projection, font family, ColorScaleBias fields |

These are **4/4 Flight-only runtime groups per target**, not four OpenFL fixture
passes. Full Step 4 is **BLOCKED-ON-GAP** beyond the supported direct
pixel/sampler/empty-texture primitives: region transfer/lifetimes, metadata and
host readback, full color configuration, authored texture sources/options,
attachment/video/cube faces, and font family/embedded registration. No consuming
BitmapRegion or unsafe representation path was executed.

The pinned `d08b491294ac3717e908db471686c5155999aefb` full compare remains
**102/102 PASS** after this docs/probe land. All 31 relative links in the asks and
runtime documents resolve, including the new region ownership anchor. No adapter,
fixture or registered scenario body changed in the Step 4 batch.

## Pinned C++ complete-run baseline (2026-11-16)

Review-approved builder evidence at legacy Flight
`d08b491294ac3717e908db471686c5155999aefb`: with `HXCPP_CHECK_POINTER` and
`HXCPP_STACK_TRACE`, the full native harness completes **102/102 scenarios**,
**84 pass / 18 fail**, runtime exit 1 and no process abort. This is an attributed
baseline, not an independently repeated full C++ run or a green target.
The detailed [triage](pinned-cpp-triage.md) distinguishes twelve proposed default
paths, one null-argument difference, four non-default differences, and one typed
array-identity harness assumption. Those twelve proposed entries are not approved
or added by this integration.

The approved null-dispatch String guards, seven additional exact defaults,
checked-pointer flags, native clean-build guidance and standalone semantics probe
are integrated. The separately approved Dictionary entry is preserved, for
**15 unique policy entries**. Integration independently verifies full pinned
interp **102/102**, policy **131 checks each on interp/C++/HL**, and the reduced
PinnedCppSemantics probe on interp/C++. The latter confirms dynamic-to-typed array
conversion changes identity only on C++, correctly typed arrays retain identity
on both, and null String.split throws on interp but returns [""] on C++ despite
pointer checks. No fixture/scenario body changed in this batch.

## JS ESM third-target integration gate (2026-11-16)

The approved harness-only Host, `compare-js-esm.hxml`, installed-ZIP runner and
build-scope docs are integrated. Integration independently ran:

```sh
node test/harness/run-js-esm.mjs --flight-root /home/agent/flight-hx
```

At Flight-hx `e2771783be94ae973295d77cd3c178b5df74ca2d`, real locked Flight TS
`49c510e875461a9235b24ee846015ec1b47acd2a`, Haxe 4.3.7 and Node 22.23.4:
**JS ESM 4/4 PASS**, exit 0, strict comparison with no cpp/hl default exceptions.
The official extern-only installed ZIP SHA-256 matches builder3's report:
`6dbe193d1dbca7aade0791ee273b58c86d62e3b502b8899101e397dc155e884d`.
The runner's own `result.json` records revisions, installed classpaths, exact
compiler arguments, bundle/metafile and executed scenario names under ignored
`build/test/harness-esm/`. HL/C++ four-geometry gates remain separately verified;
these results do not establish the other geometry cases or full native/JS suites.

Independent regression gates: pinned legacy interp **102/102**, registration
compiler tests **9/9**, and capture-mode **compilation** against actual OpenFL
9.5.2/Lime 8.3.2. Capture was compiled to `/tmp/flight-matrix/capture-host-check.n`
from a neutral registry with explicit capture flags and equivalent source paths;
the bytecode was **never executed**. No fixtures were recaptured or changed.
The local dev OpenFL registration shadows even `openfl:9.5.2`; the reference
compile explicitly verified `/home/agent/haxelib/openfl/9,5,2/src/` and
`openfl=9.5.2`, leaving the adapter pin registry untouched.

No adapter, registered scenario body, old compile-only `compare-js.hxml`, or
comparison-policy changes are in this batch. Node fixture I/O is harness-only.
HTML5 on 0.6 remains **build integration scope only**: no pipeline/template change,
browser startup observation or rendering parity is claimed.

### Step 2 tri-target audit and remaining work (builder3, 2026-11-16)

Builder2 confirmed no active source-file claims or unmerged work before this
audit. Its supported geom/errors/utils batches are landed; **no further unblocked
Step 2 source port remains** at Flight-hx
`e2771783be94ae973295d77cd3c178b5df74ca2d`. No adapter, fixture, registered
scenario body or comparison-policy change was made for this audit.

Haxe 4.3.7, HL 1.14.0, hxcpp 4.3.2, Node 22.23.4; native uses the checked runtime,
and JS uses the installed extern ZIP plus real locked Flight TypeScript source
`49c510e875461a9235b24ee846015ec1b47acd2a`:

| Unchanged selection | HL | C++ | Actual JS/ESM |
| --- | --- | --- | --- |
| `geom/point,geom/rectangle,geom/matrix,geom/vector3d` | PASS 4/4 | PASS 4/4 | PASS 4/4 |
| `errors/error,errors/subclasses` | PASS 2/2 | PASS 2/2 | FAIL 2/2: subclass base check |
| `utils/object-pool` | PASS 1/1 | PASS 1/1 | FAIL: undefined `$global` |
| `utils/dictionary` | PASS 1/1 | PASS 1/1 | FAIL: undefined `$global` |
| Supplemental `permissions/permission-status` | PASS 1/1 | PASS 1/1 | PASS 1/1 |

The original Step 2 selection independently executes **HL 8/8**, **C++ 8/8**,
and **JS 4/8** (exit 1). Adding the supplemental permission case gives native
**9/9** on both targets; its separate JS execution passes **1/1**. PermissionStatus
already worked and needed no port. These are per-target results, not a claim of
an all-green tri-target Step 2 gate. The legacy d08b491 full interp remains
**102/102**.

The four JS failures reduce to two upstream generator defects, confirmed with
Haxe-only probes that pass using the standard JS generator. See the
[exact ESM runtime ask and reproduction](flight-gaps.md#2026-11-16--esm-generator-value-runtime-defects).
The runner now verifies the pinned sources for every Flight package actually
imported; pure value selections with no Flight imports are allowed instead of
requiring an unrelated geometry import. The four-geometry default gate and
strict JS comparison are retained.

Repeat the Step 2 JS audit with:

```sh
node test/harness/run-js-esm.mjs --flight-root /absolute/path/to/flight-hx \
  --scenario geom/point,geom/rectangle,geom/matrix,geom/vector3d,errors/error,errors/subclasses,utils/object-pool,utils/dictionary \
  --out-dir build/test/step2-js-audit
```

For native, use that same `harness_scenario` value with `compare-hl.hxml`
(also `-D harness_package=all`) or `compare-cpp.hxml`, then execute as documented
in the [runtime setup](flight-runtime.md). Preserve registry isolation. The JS
result JSON records four passes, four failures, exit 1 and exact provenance.

**Priority recommendation:** first repair the bounded ESM runtime scaffolding
and inheritance defects: they are the immediate gate for four scenarios already
passing on both native targets. This is the smallest verified cross-target
repair identified here; it does not require a new adapter API or native runtime.
For the next *new* Step 2 source port, request the
[native compression byte-result length/copy/free contract](flight-gaps.md#compression-native-byte-results-lack-a-usable-length-and-ownership-binding).
It directly blocks ByteArray and has 18 conservative direct candidate fixtures
in the existing asks inventory; that count is potential reach, not 18 promised
passes. Its narrow acceptance is round-trip zlib/raw deflate with unknown decoded
length and exactly one release of each owned result.

Other remaining work stays blocked: ColorTransform needs configurable native
ColorScaleBias access; Matrix3D/Utils3D need the HL 16-Single constructor fix
and retain the wider Float64 parity concern; assets/surface/timer require the
unported host/display/scene contracts. The Matrix4 repair is a small independent
upstream repro with five direct candidates, but does not remove those shared
prerequisites. No failed Matrix3D prototype or local codec/math replacement was
adopted.

### Independent tri-target blocked-work audit

Integration repeated the approved runner/audit batch at Flight-hx
`e2771783be94ae973295d77cd3c178b5df74ca2d`, locked TS
`49c510e875461a9235b24ee846015ec1b47acd2a`, Haxe 4.3.7 and Node 22.23.4:

| Selection | HL | C++ | JS ESM |
| --- | --- | --- | --- |
| Supported eight: four geom, two errors, ObjectPool, Dictionary | Previously independently 8/8 | Previously independently 8/8 | 4 pass / 4 fail, exit 1: BLOCKED-ON-GAP |
| Above eight plus permission-status | Independently 9/9 | Independently 9/9 | Not claimed as a combined run |
| Permission-status alone | Included in native nine | Included in native nine | Independently 1/1 |
| Default four geometry scenarios | Included in native nine | Included in native nine | Independently 4/4, exit 0 |

The expanded JS report independently contains all eight names and per-case
statuses: ObjectPool/Dictionary fail with undefined `$global`; both errors
scenarios fail subclass `isError` assertions. The four geometry cases pass.
The audit is not a green JS gate. Actual reports live under ignored
`build/test/js-{default,eight,permissions}-latest/`.

Both Haxe-only reductions independently pass with the standard JS generator and
fail with Flight's scoped generator: ObjectMap lacks global/UID scaffolding;
subclass instances fail their base check. Expected failure reasons were checked,
not inferred from exit codes alone. No Flight/OpenFL import, injected global,
prototype patch, adapter fork or comparison exception was used in those probes.
The pinned `d08b491294ac3717e908db471686c5155999aefb` full compare independently
remains **102/102 PASS**; adapters, fixtures, registered scenario bodies and policy
are unchanged in this batch. All 28 asks-document relative links resolve.

The bounded upstream ESM fixes are the immediate gate for the four native-green
cases. Remaining new value ports retain the filed compression/metadata/Matrix4/
precision/host prerequisites; candidate counts describe overlapping potential
reach, not promised new passes. No additional source port or workaround is
introduced by this assessment.

## Final reviewed pinned C++ checkpoint (2026-11-16)

Review-approved builder evidence at Flight
`d08b491294ac3717e908db471686c5155999aefb`: **97 pass / 5 fail**, all 102
scenarios complete, runtime exit 1 with no abort. **C++ is NOT GREEN.**
Integration independently confirmed this complete native result with a clean
checked-pointer build and the exact same five scenario names. Earlier 84/18 and 15-entry
checkpoints above are historical.

Review classifies the five remaining failures as **KNOWN REFERENCE-TARGET
DIFFERENCES**, with no override or fixture change:

- `events/event-basics`: derived `nonCancelableStaysFalse` observes null versus false.
- `net/datagram-socket`: native UDP capability changes the result shape.
- `system/capabilities`: `totalMemoryNumberIsFloat` observes the native return type.
- `ui/keyboard`: capsLock/numLock `*IsBool` observes typed defaults versus interp null.
- `utils/byte-array`: native zeroMemory behavior differs from the reference eval limitation.

The approved batch contains **45 unique exact default paths**, with source
citations and no blanket derived-Boolean equivalence. Integration independently
verifies **371 policy checks on each of interp/C++/HL** and full pinned interp
**102/102 PASS**. URLVariables clears fields before rejecting null input; File
checks existence before wrapping stat metadata. The specifically approved typed
FileList and bitmap comparison observations are documented in the auditor note.
Their fixture bytes are unchanged; no fixture was recaptured.

Reference OpenFL 9.5.2/Lime 8.3.2 capture-mode compilation also passes after these
shared scenario edits. Only bytecode was generated; it was never executed.
See [final native triage and exact difference paths](pinned-cpp-triage.md) for
source evidence, original reductions and the known-target classifications.

## Independent full pinned C++ confirmation before parking

Flight `d08b491294ac3717e908db471686c5155999aefb`, Haxe 4.3.7, hxcpp 4.3.2,
GCC/G++ 15.2.0, Linux x86_64. No previous harness Build.xml or native objects
existed, so this was a cold clean build. The generated Options.txt confirms both
HXCPP_CHECK_POINTER=1 and HXCPP_STACK_TRACE=1. Build command:

```sh
HXCPP_COMPILE_THREADS=8 haxe test/harness/compare-cpp.hxml
./build/test/harness-cpp/Main
```

The build exits 0. The full run independently confirms **97 pass / 5 fail**,
**102 completed**, **no abort**, exit **1**. Exact failures match the reviewed
reference-target difference set:

| Scenario | First reported mismatch |
| --- | --- |
| events/event-basics | preventDefault.nonCancelableStaysFalse: false → true |
| net/datagram-socket | expected constructionError/isSupported; native adds bound/closed/defaults/errors |
| system/capabilities | system.totalMemoryNumberIsFloat: false → true |
| ui/keyboard | locks.capsLockIsBool: false → true |
| utils/byte-array | zeroMemory.allZero: false → true |

The normal comparator stops at the first differing leaf in each scenario; the
keyboard numLock difference in the exhaustive builder report is not separately
observed by this normal run. Counts and scenario names are confirmed, not
normalized away. **C++ is not green.** Build/run logs and parsed results are
`/tmp/flight-matrix/full-pin-cpp-{build,run}.log` and
`/tmp/flight-matrix/full-pin-cpp-result.json`. Source and fixtures are unchanged.

## Integration sandbox toolchain (2026-11-18)

The independent setup check on adapter baseline `160a018` used Debian GCC/G++
**14.2.0** and Neko **2.4.0**. The earlier runtime bring-up used GCC/G++
15.2.0 and Neko 2.4.1. Integration used Haxe 4.3.7, hxcpp 4.3.2,
Lime 8.3.2's HashLink 1.14.0, Node 22.23.4, npm 10.9.9, and Rust 1.96.0.

The isolated legacy registry resolved Flight-hx `d08b491` and passed all 102
interp scenarios. The separate 0.6 registry resolved Flight-hx `55136cf`; the
source-built native runtime used producer `5e1121e4cfdfde289b5373693dd285a2035dd285`
with the recorded patch stack through 0012. The original nine scenarios passed
on both HashLink and C++.
