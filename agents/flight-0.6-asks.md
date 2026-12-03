# Flight 0.6: prioritized adapter asks

The [November 20 refresh](flight-gaps.md#2026-11-20-api-map-refresh) records the
current binding findings at `23a0f18`, including usable browser seams and
the native capabilities still awaiting host providers. The exact Matrix3D and
Utils3D checks now pass on both native targets. The November 18 checkpoints
below record the earlier pins.

The [November 18 binding recheck](flight-gaps.md#2026-11-18-flight-06-binding-gap-recheck)
records the status of each ask at the newer `ce535552` pin. The coverage
inventory below remains the direct-caller baseline for this list.

**Ask 3 — upstream-accepted / pending (2026-11-18).** Flight will move
geometry to Float64 upstream. Keep the exact probes active until a new pinned
build returns exactly `0.1` on both native targets. The current pin still fails.
See the [Matrix3D and Utils3D precision recheck](flight-gaps.md#2026-11-18-matrix3d-and-utils3d-precision-recheck).

For Flight-hx **`e2771783be94ae973295d77cd3c178b5df74ca2d`**, HL primary,
C++ and JS/ESM secondary targets. The legacy `d08b491` interp pin is green
102/102; this list concerns the separate 0.6 port. No fixture changes requested.

The [legacy API map](flight-api-map.tsv) reconciles these asks at
`55136cf`. The priority and coverage counts below describe the earlier
checkpoint. The current ratings and binding requirements are in the
[per-ask reconciliation](flight-gaps.md#2026-11-18-api-map-reconciliation).
The 20 `ADAPTER-LOCAL` rows cover legacy internal plumbing and are excluded
from the upstream asks.

**Reading the counts:** these are conservative *direct compilation candidates*,
not promised new passes. A scenario counts when its source imports or explicitly
references one of the listed adapter classes, excluding comments/strings. No
transitive dependency expansion is used. Several asks can block the same fixture;
counts overlap and must not be added. Closing one ask still requires its shared
prerequisites and adapter work. Rank is by that auditable coverage, with the
handle contract first. Small, independently testable fixes can proceed in parallel.
Some candidates already have passing native subsets; counts measure potential
port/acceptance coverage, not a census of currently failing scenarios.

[Exact coverage inventory](flight-0.6-coverage.json) records every adapter path
and every `harness_scenario` name for each row ID, plus the source revision.
Paths below are relative to `src/openfl/`; abbreviated caller/scenario examples
do not replace those complete lists. To select an acceptance case, use e.g.
`haxe test/harness/compare-hl.hxml -D harness_package=all -D harness_scenario=display/bitmap-data`.
`harness_package=geom` selects the seven independent value cases; `geom-display`
selects the two Stage/Sprite-dependent geometry fixtures. Other group names match
the scenario prefix.

| Priority / ID | Precise deliverable and classification | Candidate fixtures / adapter callers | Existing gap and reduced evidence |
| --- | --- | --- | --- |
| **1 handles** | **ABI/ownership defect + missing contracts.** Consistent typed opaque entity/ref handles, safe projections, retain/free and stable identity; annotate owned snapshots versus borrowed runtimes and consuming arguments. Supply usable typed options/callback/collection carriers and an export-replacement manifest. No request to recreate `Sdk` or `flight.types`. | **73**; e.g. `geom/point`, `display/sprite`, `utils/byte-array`. `geom/*`, DisplayObject/Container, Stage/Window, BitmapData, and host consumers. | [Ref ABI/destruction](flight-gaps.md#native-reference-handles-and-destruction), [carrier contract](flight-gaps.md#sdk-and-types--async-carriers). `createSprite` boxes `Ref<Sprite>` while Node calls expect `Ref<dyn Node>`; scene fields expect a raw struct instead of its ref box. [Safe Step 3 probe](../test/harness/probes/Step3Bindings.hx) passes without exercising that incompatible path. |
| **2 node** | **Missing bindings.** Safe node appearance/clip/sprite-texture access, full color scale/bias/matrix configuration and attachment, scene background and display-root access. Existing matrix/transform algorithms are present; preserve their ownership contract rather than replacing the math. Depends on **handles**. | **42**; e.g. `display/transform`, `integration/display-geom`, `geom/transform`. DisplayObject, Container, Graphics, Bitmap, Tile*, Stage. | [Node properties/color](flight-gaps.md#scene2d--node-native-property-and-color-adjustment-contract), [root/handle correction](flight-gaps.md#native-reference-handles-and-destruction). `getScene2dRoot(node)` returns the containing scene, not `scene.root`; tint alone is insufficient. |
| **3 precision** | **ABI precision contract gap.** Supported Float64 geometry/value route preserving OpenFL Float inputs/results, including fractional/large coordinates. Do not require rounding, relaxed assertions or adapter math substitutes. | **39**; e.g. `geom/point`, `geom/matrix`, `geom/matrix3d`. Point, Rectangle, Matrix, Vector3D, Matrix3D/Utils3D and geometry callers. | [Precision repro](flight-gaps.md#native-geometry-loses-openfl-float-precision-before-the-adapter-can-copy-results): native `sqrt(2)` is `1.41421353816986`; `createVector2(0.1,0.2).x` is `0.100000001490116`. Passing four current fixtures does not resolve this wider contract. |
| **4 signals** | **Missing bindings.** Typed create/connect/emit/cancel or equivalent event subscriptions, callback/context rooting, disconnect, cancellation and mutation/reentrant ordering. Host/input subscriptions use this seam rather than a second adapter signal backend. | **29**; e.g. `display/stage`, `text/text-field`, `ui/game-input`. Stage/Window, SimpleButton, text, SoundChannel, networking, sensors/input. | [Signals](flight-gaps.md#signals-listener-registration--emission--cancellation). `createSignal()` compile repro fails. Step 3's empty scope/timer-state lifecycle passes; it does not register or emit a listener. |
| **5 render** | **Missing bindings.** Supported surface/state creation, renderer registration, prepare/draw, background/blending, offscreen cache resize/release, resolver and effect-runner lifecycle, clears and state restoration; documented native/Lime and web integration. | **23**; e.g. `display/rendering-composition`, `display/bitmap-data`. Window, BitmapData, cached DisplayObject. | [Render ask + import repro](flight-gaps.md#render-generated-pipelines-and-host-render-integration). `import flight.Render` fails; data records do not supply the renderer. Preserve DPR and padded transparent captures. |
| **6 bitmap** | **Missing bindings + ownership defect.** Dimensions/metadata/version/readback and a usable shared pixel/region contract. Region creation currently moves Bitmap through `ptr::read` without a safe owner transfer/free path. Direct get/set pixels exist; do not restore `.data` merely to retain old code. | **23**; e.g. `display/bitmap-data`, `integration/xpkg`. BitmapData, Bitmap, Window, DisplacementMapFilter. | [Bitmap/carrier ask](flight-gaps.md#bitmap-native-pixels--color-and-texture-carriers), [region ownership](flight-gaps.md#native-bitmapregion-consuming-ownership-contract); missing `.data` compile repro. Step 4 tests the supported direct pixel subset separately from the consuming region/bulk path. |
| **7 host** | **Missing bindings.** Minimal headless application/window/input bootstrap first; then size/DPR/render attachment, lifecycle/frame stepping, pause/resume, window setters and teardown. Construct/access HostInputIngressCapability and manager state; specify input detach/disposer semantics. Callback operations are **signals**, not a duplicate ask. | **21**; e.g. `display/stage`, `system/capabilities`, `ui/multitouch`. Application/Window/NativeWindow, NativeApplication, System/Capabilities, GameInput/Multitouch. | [Application](flight-gaps.md#application--host-window-lifecycle), [Input](flight-gaps.md#input-capability-and-subscriptions). Missing facade/opaque ingress capability are source-proven; no host substitute was executed. |
| **8 bytes** | **ABI/ownership contract gap.** Compression output with actual length, byte-copy/access, errors/nulls and matching release; define unknown decoded-size semantics and borrowed input lifetime. No guessed Rust Vec layout or replacement codec. | **18**; e.g. `utils/byte-array`, `net/url-stream`. ByteArray and direct consumers across file/network/media/input. | [Compression result contract](flight-gaps.md#compression-native-byte-results-lack-a-usable-length-and-ownership-binding). HL returns raw `hl.Bytes`/C `void*`, not the former managed result with length; native decode deliberately not executed. |
| **9 effects** | **Missing bindings.** Configurable effect constructors/setters, kernels/uniforms/source modes/knockout, padding and lifetime. Preserve authored blur/color/angle/strength instead of discarding options. | **12**; e.g. `filters/properties`, `display/rendering-composition`. BitmapFilter/concrete filters, Shader, DisplayObject. | [Effect ask + options repro](flight-gaps.md#effect-parameter-configuration-and-native-lifetime). `createBlurEffect({blurX:4,...})` rejects arguments; the opaque default effect is not a configured filter. Execution also needs **render**. |
| **10 texture** | **Missing bindings.** Construct/configure authored texture/source/options and attach per-user samplers; safe Texture2D/generic Texture conversion, source lifetime, UV/upload, video and cube faces. Empty textures and sampler factories are only partial primitives. | **10**; e.g. `display/tiles`, `media/video`, `display3d/core`. Bitmap, Graphics, Tile/Tilemap/Tileset, Video, display3D textures. | [Texture part of carrier ask](flight-gaps.md#bitmap-native-pixels--color-and-texture-carriers). CreateTextureOptions and Texture2D are opaque; missing source/options access is not fixed by dropping parameters or casting their layouts. |
| **11 interaction** | **Missing bindings.** Hit areas/eligibility, precise point/region/overlap tests, focus/tab/cursor, pointer capture and pre-dispatch ingress with cancellation. Use **signals/host** for transport. | **9**; e.g. `display/interactive-object`, `display/simple-button`, `integration/display-events`. DisplayObject, Graphics, InteractiveObject, SimpleButton. | [Interaction](flight-gaps.md#interaction). Gone facade and operations are inventoried; no duplicate adapter hit-test/backend is proposed. Exact direct candidate names are in the inventory; inherited display users add further prerequisites. |
| **12 font** | **Missing bindings.** Native family/face configuration and embedded registration through a documented host font capability; retain family/style metadata and lifetime. | **8**; e.g. `text/font-and-style`, `text/text-field`, `utils/assets`. Font, TextField, StaticText. | [Font part of text ask](flight-gaps.md#textlayout-textinput-and-font-registration). `createFontResource().family = "Example"` fails; allocating/freeing an unnamed resource does not register a font. |
| **13 layout** | **Missing bindings.** Layout/measurement provider, line/character/paragraph geometry and ranges; TextInput editing/restriction/password/selection/focus/caret/host connection with UTF-16 indices, metric units and cancellable TEXT_INPUT → CHANGE ordering. | **7**; `text/{text-field,stage-text,static-text,text-field-behavior,text-format,surface,unmapped}`. TextField, StageText, StaticText. | [Layout/Input ask](flight-gaps.md#textlayout-textinput-and-font-registration). Missing TextLayout/TextInput facade repro; RichText metric helpers alone do not cover it. **font**, **signals** and **host** are shared prerequisites. |
| **14 matrix4** | **HL ABI defect.** Repair large-arity Single argument marshalling and test distinctive values across the register/stack boundary. Do not compensate arguments or use an alternate constructor to hide it. | **5**; `integration/xpkg`, `geom/{matrix3d,perspective-projection,utils3d,transform}`. Matrix3D/Utils3D and dependent geometry. | [Gap](flight-gaps.md#hashlink-large-arity-single-arguments-corrupt-matrix4-construction), [committed probe](../test/harness/probes/Matrix4ArgumentProbe.hx). HL loses/repeats elements beginning at index 6; C++ passes all 16. This is corruption, not transpose or a proven legacy regression. |
| **15 audio** | **Missing bindings.** Sample/embedded/byte/URL resource construction and decode/load, playback/seek/loops/stop/completion, position and volume/pan/rate; byte/channel ownership and callback scheduling. Report unavailable devices honestly in headless hosts. | **5**; `utils/assets`, `media/{sound,sound-state,sound-lifecycle,surface}`. Sound, SoundChannel, SoundMixer. | [Audio/Media](flight-gaps.md#audio--media-playback). Metadata helpers survive; Media/decode/load operations are absent. No dummy playback or local decoder acceptance. |
| **16 filesystem** | **Missing bindings.** Host paths/stat/list and file/directory I/O, dialog handles, `(offset,length)` range access, errors/cancel/async settlement and explicit synchronous capability where supported. | **4**; `filesystem/{file,file-stream}`, `net/file-reference`, `desktop/native-process`. File/FileStream, FileReference/List. | [FileSystem](flight-gaps.md#filesystem). Gone facade/types; acceptance is real temporary-file I/O through Flight, not a replacement sys.FileSystem adapter. |
| **17 http** | **Missing bindings.** HTTP method/headers/body, text/binary/status/progress/errors/cancel with ordered typed callbacks and response-buffer ownership. | **3**; `net/{url-loader-request,url-stream,surface}`. URLLoader/URLStream. | [Net](flight-gaps.md#net). Missing sendNetRequest/facade; acceptance preserves OPEN/status/progress/COMPLETE and stale-callback suppression through a Flight test transport. |
| **18 loader** | **Missing bindings.** Byte/URL image load/decode into an owned image with dimensions, completion/error/cancel and unload. Document a resource-queue successor only if it is a supported service. | **2**; `display/{loader,loader-info}`. Loader/LoaderInfo. | [Loader/image content](flight-gaps.md#loader--image-content). The old Flight resource queue has **zero direct adapter callers**; restoring its name alone does not produce Bitmap content. |

This covers every ask under the dated 0.6 render, non-render, and Step 2 sections,
with their overlaps split only where the capability is independently actionable.
No request here restores the old aggregate namespaces, adds a local renderer,
reimplements codecs/math, changes OpenFL signatures, or recaptures fixtures.
The [dated Neko stack overflow](flight-gaps.md#2026-11-16-pinned-legacy-neko-module-stack-overflow)
is a **proven legacy regression**, tracked separately against 0.4; it is not a
request to reinstate interp/Neko on 0.6. Missing 0.6 bindings and ABI defects above
must not be described as measured fixture regressions when no scenario executed.

## Immediate JS acceptance gate added after the inventory

The wider Step 2 run now executes on JS: four geometry cases pass, while
`utils/object-pool`, `utils/dictionary`, `errors/error` and `errors/subclasses`
fail on two reduced **ESM generator defects** (missing global/UID scaffolding
and missing superclass prototype chains). The same eight cases pass HL/C++.
This is a bounded producer fix with four concrete failing acceptance cases;
prioritize it before another adapter workaround. The
[Haxe-only probes and precise ask](flight-gaps.md#2026-11-16--esm-generator-value-runtime-defects)
isolate it from Flight SDK bindings. These measured failures are separate from
the earlier 18-row direct-candidate inventory and do not change its counts.

Builder2 and builder3 found no further unblocked geom/errors/utils source port.
For the next new Step 2 port, the bounded **bytes** result contract above is the
largest direct candidate set among the remaining utility-specific contracts
(18 potential fixtures, not promised new passes). See the
[tri-target audit](flight-stack.md#step-2-tri-target-audit-and-remaining-work-builder3-2026-11-16)
for all per-target results and the remaining geometry prerequisites.

### Native desktop locale provider

`LocaleID.DEFAULT` resolves through `Capabilities.language` on non-Lime
builds. Flight-hx `b3a8d979` exposes `getAppLocale` and
`getAppSystemLocale` but the Winit and SDL service bindings do not supply
their `HostAppLocaleCapability` argument. Expose that provider and the
locale string contract on HL and hxcpp. Until then, `Capabilities.language`
uses the existing OpenFL fallback. Screen resolution and DPI likewise keep
their non-Lime fallback values while native Haxe lacks Winit's screen query
and display metric capabilities.

### Native SDL and Winit gamepad ingress

On Flight-hx `b3a8d979`, expose SDL's `HostInputIngressCapability` and
`InputIngressSource` to HashLink and hxcpp, and provide a working gamepad
attachment for Winit. Both hosts should feed the same Flight Input manager
used by the web backend. Expose typed subscriptions for connection,
disconnection, axis movement, and button transitions, with stable device IDs
and a detach operation. Provide enumeration or initial connection events for
controllers already connected when the adapter starts.

Acceptance on each native backend is to start with a connected controller,
enumerate it once, receive axis and button updates, disconnect and reconnect
it, and confirm no further updates arrive after detach. Once the shared
OpenFL GameInput adapter can subscribe to the native host, restore
`GameInput.isSupported` to `true` on that backend, including when no
controller is connected. Until then, the native flag remains `false`.
[Recorded GameInput compatibility gap](flight-gaps.md#input-capability-and-subscriptions).
