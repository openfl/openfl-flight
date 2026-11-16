# Flight upstream requests

Requirements on flight-hx discovered during openfl-flight implementation. Each entry
describes what openfl-flight needs, why, and what the current workaround is (if any).

Status key: **open** — needed, not yet filed or addressed; **workaround** — openfl-flight
has adapter code that could be removed if Flight provides this; **filed** — communicated
upstream; **resolved** — available in flight-hx.

---

## Signals: mutation-safe iteration during emit

**Status:** open

Flight's `emitSignal` iterates the live slots array. Adding or removing a slot during
emission modifies the array being iterated, producing index-dependent behavior that
differs from OpenFL's `DispatchIterator` semantics. OpenFL guarantees: a listener added
during dispatch does not fire in the current emission; a listener removed during dispatch
is skipped even if it has not yet been visited; nested emission gets its own iteration
frame.

**What's needed:** a snapshot-dispatch mode or connection-record model that isolates each
emission frame from concurrent mutation. This is not OpenFL-specific — any consumer
using signals for event dispatch needs predictable mutation behavior.

**Current workaround:** openfl-flight will implement its own dispatch iteration over
Flight signal storage. If Flight provides this, the adapter code can be removed.

**Source:** agents/packages/events.md — "Signal mutation requirement"

---

## Geometry: inverse matrix determinant threshold

**Status:** workaround

Flight's `inverseMatrix4` rejects determinants below 1e-6. OpenFL uses 1e-11, accepting
near-singular matrices that Flight refuses. The openfl-flight Matrix3D preserves the
OpenFL precheck, but the underlying Flight call may still reject matrices that OpenFL
would invert successfully.

**What's needed:** either a configurable threshold parameter on `inverseMatrix4`, or a
lower default threshold matching the 1e-11 convention.

**Current workaround:** Matrix3D does its own determinant check before calling Flight.

**Source:** agents/packages/geom.md — "Inverse matrix determinant threshold"

---

## Geometry: perspective projection builder

**Status:** open

Flight has no equivalent to OpenFL's perspective projection from `fieldOfView` /
`focalLength`. OpenFL's `PerspectiveProjection` constructs a projection matrix from
these parameters directly; Flight requires manual `rawData` manipulation.

**What's needed:** a `createPerspectiveProjection(fieldOfView, focalLength, ...)` or
similar in the Geometry module.

**Current workaround:** PerspectiveProjection retains direct rawData manipulation from
the OpenFL 9.5.2 source.

**Source:** agents/packages/geom.md — "Focal projection builder"

---

## Geometry: negative-scale decomposition axis convention

**Status:** workaround

Flight assigns reflections (negative scale from matrix decomposition) to the X axis.
OpenFL assigns them to the Z axis. This affects `Matrix3D.decompose()` results.

**What's needed:** either a convention parameter on the decompose function, or alignment
with the Flash/OpenFL Z-axis convention.

**Current workaround:** Matrix3D adapter remaps the decomposition output.

**Source:** agents/packages/geom.md — "Negative-scale decomposition axis"

---

## Interaction: pre-dispatch ingress hook

**Status:** open

OpenFL needs to intercept resolved interaction events (hit target, pointer state)
*before* Flight's own per-node signal bubble loop runs, in order to construct OpenFL
event objects and run the three-phase OpenFL router instead of Flight's bubble-only
traversal.

**What's needed:** an observer/hook point in InteractionManager that fires exactly once
after target resolution and before per-node signal fan-out. Alternatively, a way to
disable Flight's own bubble traversal for specific interaction types so the OpenFL
router can own the full dispatch.

**Current workaround:** TBD — likely a root-level interaction slot, which sees events
only after Flight's own traversal (wrong ordering). Builder's events.md recommends
against this as a permanent solution.

**Source:** agents/packages/events.md — "Native interaction ingress"

---

## Input: dynamic preventDefault support

**Status:** open

Flight's DOM input attachment helpers call `preventDefault()` by attachment policy
(before dispatch), not dynamically based on listener behavior. OpenFL listeners
expect to call `event.preventDefault()` during dispatch and have it reflected back
to the browser's native event.

**What's needed:** a way to defer the native `preventDefault()` decision until after
OpenFL listeners have run, or a callback-based policy that the openfl-flight bridge
can control.

**Current workaround:** none yet — this affects browser-target behavior only.

**Source:** agents/packages/events.md — "Defaults and interaction state"

---

## Template for new entries

```markdown
## Component: short description

**Status:** open | workaround | filed | resolved

Description of what openfl-flight needs and why.

**What's needed:** specific Flight API change or addition.

**Current workaround:** what openfl-flight does instead (or "none").

**Source:** path to the architecture record or package doc where this was identified.
```

---

## 2026-11-16 — Flight 0.6.0 render migration (builder2)

### Provenance and actual target results

Compared Flight `6de435ab867777a9945c7400458686ff046df9b9` with full-history
checkout HEAD `e2771783be94ae973295d77cd3c178b5df74ca2d` (well past
`81d74a4f0bd8b92891929059e70cbc106502ee50`). The latter is Flight 0.6.0:
`108af59f1` retires the transpiled implementation; `78ccc15c6` replaces the
legacy backends with Rust-generated externs; `e2771783b` fixes module-name
collisions. HEAD's extern provenance names Flight source
`49c510e875461a9235b24ee846015ec1b47acd2a` plus three producer patches.
This is an intentional API/ABI replacement, not evidence of fixture drift.

Haxe 4.3.7, Neko 2.4.1, hxcpp 4.3.2, Lime 8.3.2; samples revision
`56422354da339e13dea1be35de42113deda7bb05`. Flight registered with
`haxelib dev flight /tmp/flight-hx`; PATH and HAXE_STD_PATH persisted in
`/etc/sandbox-persistent.sh`. No fixture was changed or captured.

| Check at Flight e2771783be94ae973295d77cd3c178b5df74ca2d | Build result | Runtime result |
| --- | --- | --- |
| `haxe test/harness/compare-js.hxml` | FAIL: JS requires `flight_esm` | BLOCKED; this hxml also uses `--no-output` |
| Same, adding `-D flight_esm -lib lime:8.3.2` | FAIL: removed SDK/type imports | BLOCKED |
| `haxe test/harness/compare-cpp.hxml` | FAIL: removed `flight.Sdk`, `flight.types.*`, typed-array imports | BLOCKED |
| `bash test/conformance.sh 'html5 cpp'` — HTML5 | 0 pass / 24 fail / 3 xfail / 5 skip | BLOCKED; samples are built, not launched |
| Same — C++ | 0 pass / 24 fail / 3 xfail / 5 skip | BLOCKED; samples are built, not launched |

HTML5's first failure is the ESM gate; C++ samples first fail because
`native/bin/Linux64/libflight_ffi.so` is absent from the Git checkout. These are
build failures, not 24 individual behavioral regressions. The historical HTML5
24/0/3/5 result is therefore lost at the build stage. Corrected conformance
reporting preserves nonzero exits and diagnostic failures, so these counts
are real failures rather than the previous false PASS reports. Native runtime
packaging/HashLink bring-up belongs to builder3; no local substitute was added.

### Facade replacement map

[Exact consumer inventory](flight-render-call-sites.json) records 150 referenced
function symbols and 378 source locations, including aliased imports, both
`Sdk.*` importers, and generated private rendering helpers. It records old
signatures and distinct new JS/native signatures where the same module/name
survives. Empty new declarations mean the old module/name is absent, not that
no renamed equivalent exists. Field/constant and lifecycle changes are mapped
below. The inventory's adapter commit fixes the meaning of its line numbers.

| Old facade | Flight 0.6.0 replacement / missing capability | Adapter impact and classification |
| --- | --- | --- |
| `Scene2D` | Module functions plus `flight.Scene2D`, `Sprite`, runtime/data abstractions. `createScene2D` → `createScene2d`, `setScene2DSize` → `setScene2dSize`, `getScene2DRoot` → `getScene2dRoot`. `createSprite`/`createDisplayObject` take no partial options. | Adapt casing/module calls in Stage, DisplayObject, Tile, TileContainer and Video; move sprite initialization after allocation. `Video.new` currently passes `{data:{texture:...}}`. Native Scene2D exposes dimensions, not the old root/color object fields; root accessor exists, color/property configuration needs an upstream contract. |
| `Render`, `Scene2DCanvas`, `Scene2DGl`, `RenderGl`, `EffectsGl`, Cairo helpers | Facades absent. RenderStateFields, RenderQueue, RenderTargetDescriptor and other data declarations exist but do not replace create/prepare/draw/register/cache/effect-runner functions. | Flight binding gap: Window and BitmapData.draw cannot delegate their existing render lifecycles. No local renderer port. `Sdk` is also absent; explicit supported module imports are adapter work only after capability bindings exist. |
| `Bitmap` | Module functions and native `Bitmap` pointer handle / JS dynamic abstraction. Most CPU operation names survive. `createBitmapFromCanvas` and `getBitmapColorBoundsRectangle` are absent. | BitmapData, Window and DisplacementMapFilter need an explicit pixel buffer/region bridge. Native handles do not expose `data`, `width`, `height`, `version`, `alphaType`; missing accessors are a Flight binding gap. Region x/y/width/height are required Int arguments instead of optional Float defaults. |
| `Bitmap` buffers/color | Native `createBitmap` takes `haxe.Int64` color; JS takes nullable Int. Native extract/write operations require buffer lengths; premultiply/unpremultiply require both source/destination lengths. Color scale/bias takes an opaque `ColorScaleBias` handle instead of a structural object. | Adapter work: typed color conversion, lengths, integer clipping, ownership. Flight gap: usable construction/configuration/access for opaque color and pixel carriers. Preserve OpenFL ARGB ↔ Flight RGBA and premultiplied/straight conversions. |
| `Texture` | `createTexture2D` → zero-argument `createTexture2d`; generic `createTexture` survives; queries/mutations acquire `Texture` suffixes (`getTextureSourceTexture`, `setTextureUvFromPixelRectTexture`). Sampler factories survive; `createSampler` no longer accepts options. | Bitmap, Graphics, Tile, Tileset, Video and four Context3D texture adapters need API/ownership updates. Native CreateTextureOptions is opaque without construction fields; video-texture create/set/destroy and cube-face setters have no same-name binding. Capability/typed-source access is upstream work; names/imports/lifetimes are adapter work. |
| `Effects` | Effect factory names survive as module functions but take zero arguments and return Dynamic. Native typed effect declarations such as BlurEffect have no configuration fields. Defaults/padding names change (`getRenderEffectDefaults` → `getEffectDefaults`, `normalizeRenderEffect` → `normalizeEffect`, `validateRenderEffectList` → `validateEffectList`). | Shader and five concrete filter adapters currently pass options. Removing those arguments would silently discard blur radii, color, angle, strength, convolution kernel and custom uniforms. Require configurable effect bindings; do not default the filters merely to compile. |
| `TextLayout` | Entire facade absent; TextLayoutParams/Result remain as data types. `Text` has RichText text width/height, line metrics/count, char-index and scroll queries, but no same-name computeTextLayout, measurement-provider, format-range construction, or full character/paragraph geometry facade. | TextField needs an API rewrite, partly via Text, gated on missing layout/measure/query bindings. Compare 18 used TextLayout function names in the inventory. Metric units, fallback measurements, line indexes and scroll conventions require fixture validation. |
| `TextInput` | Facade absent. TextInputState/HistoryEntry data declarations do not expose manager, editing, focus or selection operations. | Flight gap for TextField and StageText. Require selection anchor/caret, focus/blur, enable/options, restrictions/password, caret scroll, state retrieval and host input connection. Preserve cancellable TEXT_INPUT before CHANGE. |
| `Node` | Module functions retain hierarchy and invalidation operations. Native node arguments/results frequently become Dynamic. `convertNodeVector2LocalToGlobal`, `convertNodeVector2GlobalToLocal`, `setNodeColorAdjustments` are absent; `setNodeColorAdjustmentsTint` only supports tint. | Ten direct adapter consumers need handle/accessor changes. Dynamic does not establish a usable native node object: DisplayObject.__syncFlightNode writes x/y/alpha/visible and matrices, and Bitmap/Tile write sprite.data.texture. Require full transform and adjustment bindings; tint alone cannot implement ColorTransform or ColorMatrixFilter. |
| `Signals` | Module exposes connection/scope controls and timers; `createSignal`, `connectSignal`, `emitSignal`, `cancelSignal` and generic Signal type are absent. Native timer callbacks use fn/context carriers, JS callbacks remain logical functions. | Thirteen direct consumers, including Stage/Window, text and host services. Require a callback connection/emission/cancellation seam; connection controls alone cannot register a listener. Preserve mutation safety, cancellation and reentrant callback ordering. |
| `Font` | Module factory `createFontResource()` no longer takes a family; native FontResource is opaque, with no family field. `flight.hostLime.LimeFonts` removed. | Font's earlier init-before-super guard remains valid adapter logic, but cannot initialize or register a native font family without a new Flight capability. File a binding/host-font gap, do not remove font metadata. |
| `Scene3D` | Facade absent. Data types with Scene3D names are not a scene create/prepare/render API. | No direct Scene3D facade calls in this adapter; existing Context3D already has raw-draw gaps. Texture classes are impacted separately. This does not prove 3D parity or justify a new adapter renderer. |

### Meaning changes and rendering invariants

Native pointers require matching free/release functions. JS synthetic free helpers
are no-ops, while SDK release operations still have semantics. Class aliases and
`cast` cannot convert old structural partial objects or GC-managed buffers into
native-owned entities. The new `Bitmap.free` capability also supersedes the old
claim that Flight has no explicit bitmap disposal; ownership of shared BitmapData
and texture references still needs a deliberate adapter policy.

The highest-risk paths from recent adapter work are:

- **DPI:** Window's constructor records browser DPR before Stage uses window scale;
  GL state also sets renderTransform2D from computeWindowDeviceTransform. Preserve
  logical stage coordinates and exactly one device scaling step. Recheck DPR 1/2,
  allowHighDPI false, and window resize after the new host/render API is exposed.
- **Cache/effects:** Window binds caches, advances stage render transforms, refreshes
  caches children-first, prepares the scene, applies effects, draws, then restores
  original cache targets. Preserve grow-only allocation minima, filter padding,
  per-pass transparent clears, and source/destination non-aliasing. Private helpers
  getGlRenderCacheTarget, ensureTargets__glCache, resizeGlRenderTarget,
  clearGlRenderTarget and getGlRenderEffectRunner are all retired at HEAD.
- **CSS:** DisplayObject clones filters, updates CSS strings, and invalidates appearance;
  Window synchronizes active strings after prepare and explicitly clears previously
  bound filters. An absent Canvas/Cairo facade cannot be replaced by property-only
  synchronization without losing rendering behavior.
- **Bitmap smoothing:** Bitmap rebuilds the texture with linear/pixel-art samplers and
  invalidates appearance when smoothing changes. Recheck texture source versions,
  shared bitmap users and premultiplied alpha; merely preserving the public flag
  does not establish sampler parity.
- **Fonts/text:** Font.__fromLimeFont can run before the subclass calls super; preserve
  lazy initialization and family metadata. TextField's layout result is fresh per
  query and its render/selection nodes are retained. Check shared-versus-fresh
  query results, cancellation before text-change notifications, and UTF-16 indices.

None of these invariants was visually or behaviorally retested on 0.6.0 because
all relevant builds fail first. Preserve the pinned checks and fixtures during
planning; proposed upstream APIs must be exercised before deleting adapter state.

### Per-file port estimate

Planning estimate: **33 core render/text/texture files need substantive adaptation,
plus 8 cross-package signal consumers: approximately 41 files**. This is a file
count, not an effort or completion guarantee. The inventory counts 36 direct
facade consumers; five additional field/type-only consumers are listed explicitly.
Pure inherited display subclasses are not automatically counted as rewrites.
Large means a lifecycle/representation rewrite; medium means handle/configuration
or callback bridging. Small still requires semantic validation, not only imports.

| File under src/openfl | Size | Required adaptation |
| --- | --- | --- |
| display/Window.hx | Large | Host/render state, DPR, registries, CSS, cache/effect targets, bitmap resolver |
| display/BitmapData.hx | Large | Pixel storage, native carriers/ownership, CPU operations, draw/encode lifecycle |
| display/DisplayObject.hx | Large | Node fields/transforms, color adjustments, render/cache state |
| display/Stage.hx | Large | Scene root/properties, host event wiring and frame lifecycle |
| display/Graphics.hx | Large | Geometry/material/texture-backed shape payloads and ownership |
| text/TextField.hx | Large | RichText handles, layout, selection/input and event cancellation |
| text/StageText.hx | Large | Native text manager/focus/selection and retained scene nodes |
| display/Bitmap.hx | Medium | Native sprite payload and texture/sampler ownership |
| display/DisplayObjectContainer.hx | Medium | Node hierarchy handles and child ordering |
| display/NativeWindow.hx | Medium | Window handle and signal callback bridge |
| display/SimpleButton.hx | Medium | State nodes and pointer/cancel signal bridge |
| display/Tile.hx | Medium | Sprite data, texture/UV fields, transform invalidation |
| display/TileContainer.hx | Medium | Native node child list and transform ownership |
| display/Tilemap.hx | Medium | Native scene children, size and appearance synchronization |
| display/Tileset.hx | Medium | Atlas/texture sources and UV carrier ownership |
| display/Shader.hx | Medium | Custom-effect configuration and uniforms |
| display3D/textures/CubeTexture.hx | Medium | Native cube storage/upload/face configuration |
| display3D/textures/RectangleTexture.hx | Medium | Native texture construction/source upload |
| display3D/textures/Texture.hx | Medium | Native texture construction/source upload |
| display3D/textures/VideoTexture.hx | Medium | Video resource/texture update and release lifecycle |
| filters/DisplacementMapFilter.hx | Medium | Retained bitmap region and pixel carrier conversion |
| filters/BevelFilter.hx | Medium | Typed effect options, colors, angles and source mode |
| filters/BlurFilter.hx | Medium | Native blur descriptor/radius configuration |
| filters/ConvolutionFilter.hx | Medium | Kernel/alpha options and array carrier |
| filters/DropShadowFilter.hx | Medium | Inner/outer effect configuration and source mode |
| filters/GlowFilter.hx | Medium | Inner/outer effect configuration and source mode |
| text/Font.hx | Medium | Font family/resource ownership and host registration |
| media/Video.hx | Medium | Sprite allocation, video texture source/lifetime |
| filters/BitmapFilter.hx | Medium | Additional type-only consumer: effect storage and config lifecycle |
| filters/ColorMatrixFilter.hx | Medium | Additional consumer: opaque adjustment/matrix construction |
| geom/ColorTransform.hx | Medium | Additional consumer: structural scale/bias to native carrier |
| display3D/textures/TextureBase.hx | Medium | Additional type-only consumer: TextureLike replacement and release |
| text/StaticText.hx | Medium | Additional consumer: native TextLabel fields and lifetime |
| desktop/NativeApplication.hx | Medium | Cross-package lifecycle signal callback bridge |
| media/SoundChannel.hx | Medium | Cross-package completion signal callback bridge |
| net/Socket.hx | Medium | Cross-package socket signal callback bridge |
| net/URLLoader.hx | Medium | Cross-package progress/status/completion signal bridge |
| net/URLStream.hx | Medium | Cross-package progress/status/completion signal bridge |
| sensors/Accelerometer.hx | Small | Cross-package sensor signal connection |
| ui/GameInput.hx | Small | Cross-package device signal connection |
| ui/Multitouch.hx | Small | Cross-package touch signal connection |

### Joint proposed HashLink port order (builder + builder2)

The user chose pin first, then migrate, with HashLink as the primary harness host;
C++ and JS/flight_esm are secondary. No adapter port commits are authorized until
review accepts the maps/order. This sequence is agreed with builder:

1. **Native foundation:** builder3 proves a real Flight call on HL with matching
   externs/runtime, including allocation, mutation and release. Define the adapter's
   handle ownership and borrowed-versus-owned results. Keep the pinned stack green.
2. **Values:** geometry/scalars, errors, portable bytes and collections first.
   Isolated geometry checks can run here; validate native numeric/color and array
   carriers. Avoid allocating native handles for public OpenFL value objects unless
   required by Flight calls.
3. **Shared scene/event foundation:** signal connection/emission/cancellation,
   Node and Scene2D fields/accessors and minimal application capability bootstrap.
   These support display and event tests across the most packages. The ordinary
   EventDispatcher already owns its OpenFL listener iteration; Flight host signals
   still need a real callback bridge. Scenarios.all eagerly imports the full suite,
   so a partial port does not by itself compile or pass all 102 scenarios.
4. **Bitmap, texture and text:** CPU bitmap/pixel access and ownership before
   texture-backed Bitmap/Tile and BitmapData.draw; font family registration and
   TextLayout/Input before TextField/StageText. Run unchanged deterministic fixture
   groups, then rerun dependent display/geometry/event scenarios.
5. **Full host services:** Application/Input, FileSystem/Net/Loader and audio
   decode/playback after their capability bindings exist. Preserve async callback
   and event ordering; do not substitute local HTTP/filesystem/signal backends.
6. **Rendered behavior:** Window Canvas/Cairo/GL, cache capture, CSS filters and
   explicit effect composition last. Revalidate DPR/cache/filter invariants above
   and sample builds, then native/browser rendering independently of state fixtures.

Every step is gated by the dated upstream asks in flight-gaps.md. A missing Flight
binding is not permission to recreate its implementation inside openfl-flight.
