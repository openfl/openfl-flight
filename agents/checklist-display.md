# `openfl.display` internal behavior audit

Reference: OpenFL 9.5.2 under
`../haxelib/openfl/9,5,2/src/openfl/display/`, including the non-renderer
helpers in `_internal/`. Adapter: `src/openfl/display/`. This is a behavioral
checklist, not an API inventory. It concentrates on state transitions, implicit
side effects, event and command ordering, and package boundaries that a
signature comparison does not expose.

Legend:

- [x] The adapter preserves the behavior at the Flight boundary.
- [ ] An open adapter task with an assigned owner.

## `DisplayObject`

### Transforms, bounds, and hit testing

- [x] Position, scale, rotation, alpha, visibility, name, and the local matrix
  are synchronized immediately to the object's Flight `Node2D`; transform
  getters and `localToGlobal`/`globalToLocal` read through the same graph.
- [x] `scrollRect` is defensively copied, negative dimensions are clamped to
  zero, its origin translates render coordinates, and its rectangle becomes a
  Flight clip used by hit collection. Public logical bounds remain independent
  of the clip.
- [ ] **Owner builder2.** The reference has distinct `__getBounds`, `__getFilterBounds`, and
  `__getRenderBounds` walks. In particular, a `scrollRect` substitutes its transformed rectangle for
  render bounds, filters expand render bounds, and render bounds omit masks and either-axis-zero
  children. The adapter has only the logical `__getBounds` walk.
- [ ] **Owner builder2.** Reference `__hitTest` first rejects an invisible hit owner and any object
  marked `__isMask`, applies the owner's mask with precise `__hitTestMask`, and only then tests
  graphics. The adapter's boolean helper tests `scrollRect`, graphics, and fallback local bounds,
  but does not enforce visibility, `__isMask`, or shape-mask clipping itself.
- [ ] **Owner builder2.** A mask is single-owner in both implementations, but the adapter only
  updates `__mask`/`__maskTarget`. It never toggles the reference's `__isMask` state, invalidates
  the mask transform/render state, suppresses the mask from normal rendering, or attaches equivalent
  shape-mask clipping to Flight.
- [ ] **Owner builder2.** `root` is `Lib.current` for any staged reference object. The adapter
  instead returns the topmost child below its `Stage`, which can differ when a stage has more than
  one root-level child.

### Dirty and derived render state

- [ ] **Owner builder2.** Reference `__setRenderDirty` marks the object, propagates to
  `__renderParent` or `parent`, and optionally queues an update. The adapter turns every render
  dirtiness request directly into `stage.__invalidated`, so ordinary visual mutation can cause a
  `RENDER` broadcast that OpenFL reserves for `Stage.invalidate()`.
- [ ] **Owner builder2.** Reference `__setTransformDirty` recursively invalidates descendant world
  transforms, dirties the render ancestry, and lazily rebuilds dirty ancestors in root-to-leaf order
  when a world transform is requested. Flight computes world matrices, but the adapter has no
  equivalent logical dirty propagation or update ordering.
- [ ] **Owner builder2.** Reference `__update` derives renderability from visibility, both nonzero
  scales, mask status, and render-parent mask status; it also composes world alpha/color transform
  and inherits normal/null blend mode, shader, and scale9 state. The adapter synchronizes local
  Flight fields only, with no compatibility state for those derived/inherited values.
- [ ] **Owner builder2.** Reference alpha assignment maps `NaN` to zero before clamping to `[0, 1]`.
  The adapter range-clamps ordinary numbers but leaves `NaN` unchanged.
- [ ] **Owner builder2.** Reference `null` and `NORMAL` blend modes inherit the render parent's world
  blend mode during update. The adapter normalizes `null` to `NORMAL` and assigns it directly to
  each Flight node, losing that inheritance rule.

### Cache, filters, and exposed object ownership

- [x] `filters` assignment clones each non-null filter, its getter returns a
  fresh array,
  and a nonempty filter list forces the `cacheAsBitmap` getter to `true`.
  `ColorMatrixFilter` is attached as a Flight color adjustment.
- [ ] **Owner builder2.** A null member in a nonempty `filters` array fails when the reference calls
  `clone()`; the adapter silently retains that null slot and skips it when synchronizing Flight
  effects.
- [x] Browser display nodes can render Flight's Blur, Bevel, Convolution,
  DropShadow, and inner and outer Glow descriptors through a retained cache.
  Public Stage pixels cover a GlowFilter running in order with a color matrix,
  including a filtered child of a cached parent and removal of the filter list.
- [x] Browser ShaderFilter executes a single-input legacy GLSL fragment shader
  through Flight's custom effect runner. The public smoke checks texture
  orientation and size, float uniforms, and reassignment.
- [x] Browser displacement uses map placement, selected channels and all four
  edge modes. Public Stage pixels also verify that changing the map refreshes
  the filtered node.
- [ ] **Owner builder2.** Browser blur, shadow, glow, bevel, convolution, displacement and selected
  shader effects are rendered. Complete native node effects and verify browser gradient and
  multi-input filter parity separately.
- [x] Browser `cacheAsBitmap` and `cacheAsBitmapMatrix` create Flight render
  targets. The public Stage smoke checks matrix-controlled resolution,
  reuse across translation, invalidation, and release on disable.
- [x] `cacheAsBitmapMatrix` clones on assignment and returns the stored
  matrix directly from the getter, covered by the public Stage smoke.
- [x] Browser non-color-matrix filters implicitly create a cache. The same
  offscreen browser pass also captures filters in `BitmapData.draw`.
- [ ] **Owner builder2.** Add native display caching and implicit filter caches.
- [ ] **Owner builder2.** Reference mask/cache/filter/shader/scale9 setters all dirty the
  renderer-dependent state. Several adapter setters retain values without an appearance
  invalidation, so later Flight rendering need not observe the mutation at the same boundary.

## `DisplayObjectContainer`

### Child mutation and event ordering

- [x] Child storage is bottom-to-top. Flight child indices include a stable
  offset for the container's own graphics node, so `addChildAt`, swaps, and
  ordinary reorders preserve OpenFL display order.
- [x] Adding a child that already has this parent performs an in-place reorder
  without `REMOVED`/`ADDED` events. Reparenting through another container calls
  the old parent's removal path before inserting into the new parent.
- [x] On staged addition, the child's recursive `stage` reference is populated
  before bubbling `ADDED`; `ADDED_TO_STAGE` follows for the child tree.
- [x] On removal, bubbling `REMOVED` occurs while `parent` and `stage` still
  identify the old tree; `REMOVED_FROM_STAGE` is sent before recursive stage
  references are cleared and before `parent` becomes null.
- [ ] **Owner builder2.** Reference descendant broadcast reuses one event object, rewrites its
  target for each child, and stops traversal when dispatch is canceled. Adapter `__dispatchChildren`
  allocates a new base `Event` per direct child and ignores the dispatch result, changing event
  identity, subclass payload, and cancellation behavior for `ADDED_TO_STAGE` and
  `REMOVED_FROM_STAGE`.
- [ ] **Owner builder2.** Removing the exact object held by `stage.focus` clears focus before the
  removal events. The adapter leaves a detached object focused.
- [x] `removeChildren(begin, end)` validates the range and repeatedly removes
  at `begin`, so removal events occur in original ascending child order.
- [x] `setChildIndex(child, numChildren)` moves the child to the top as in OpenFL
  9.5.2. The display advanced and lifecycle mutation fixtures cover the
  endpoint, including during a removal callback.
- [x] Null/self/stage/invalid-index addition cases are rejected,
  `contains(this)` is true, and name lookup returns the first bottommost match.
- [ ] **Owner builder2.** The adapter adds a recursive-containment `#2024` guard, while the actual
  OpenFL 9.5.2 `addChildAt` source only guards self and Stage. This is safer but not
  source-equivalent behavior for an ancestor-cycle attempt.

### Bounds and interactive selection

- [ ] **Owner builder2.** Logical container bounds include masks and skip a child only when both
  scales are zero; render/filter bounds skip masks and a child when either scale is zero. The
  adapter has no logical/render distinction and does not reproduce these scale/mask exclusions.
- [ ] **Owner builder2.** `getObjectsUnderPoint` is produced by the reference's reverse visual hit
  walk and returned in display order, including recursive hits while respecting masks, clips,
  visibility, and precise-vs-bounds behavior. The adapter does a separate recursive collection and
  misses the mask contracts, so ordering and membership are not yet fully equivalent.
- [ ] **Owner builder2.** Reference interactive hit testing builds a root-to-target stack in reverse
  visual order, respects `mouseEnabled` and `mouseChildren` during the walk, and collapses a child
  hit to its container when `mouseChildren` is false. The adapter first collects geometric hits and
  reconstructs a target in `Stage`, which does not preserve all stack-selection rules.
- [x] Stage-reference propagation and per-frame `__enterFrame` traversal visit
  descendants in ascending child order.

## `Stage`

### Frame, invalidation, and broadcast lifecycle

- [x] The adapter broadcasts `ENTER_FRAME`, `FRAME_CONSTRUCTED`, and
  `EXIT_FRAME` in that order, then advances descendants, matching the reference
  frame phase order.
- [ ] **Owner builder2.** Reference `invalidate()` sets both invalidation and render dirtiness; a
  render pass clears invalidation before broadcasting `RENDER`, and a listener may invalidate the
  next pass. The broadcast is gated by an actual `shouldRender` decision. Adapter `invalidate()`
  sets only its flag and broadcasts on the next `__advanceFrame` regardless of renderability, while
  unrelated display dirtiness also sets the flag, conflating two lifecycles.
- [ ] **Owner builder2.** Reference broadcast dispatch reuses the supplied event and walks the live
  broadcast-listener registry. The adapter copies the dispatcher array and creates a new base event
  per receiver, changing identity, subclass fields, and listener-mutation behavior.
- [x] Stage provides the document's `UncaughtErrorEvents` to listener dispatch.
  `PublicStageWebSmoke` verifies error identity, cancellation, continued
  dispatch, and protection against recursive uncaught-error events.
- [x] Flight browser GL invokes renderer-backed `RenderEvent` listeners in
  display-list order. `PublicRenderEventWebSmoke` draws through the active GL
  context and verifies the result and subsequent listener removal.

### Focus and keyboard

- [x] Direct focus changes store the new focus before bubbling `FOCUS_OUT` from
  the old object and then `FOCUS_IN` from the new object, with reciprocal
  `relatedObject` values.
- [ ] **Owner builder2.** The reference retains a cached focus for host activate/deactivate and
  dispatches focus events through an explicitly built interactive stack. The adapter has no
  cache/activation restoration and relies on general event bubbling.
- [ ] **Owner builder2.** Mouse-driven focus first sends cancellable `MOUSE_FOCUS_CHANGE` and obeys
  `allowMouseFocus`; Tab navigation sends cancellable `KEY_FOCUS_CHANGE`. The adapter never performs
  either focus transition.
- [ ] **Owner builder2.** Reference key handling flushes pending mouse motion, publishes modifier
  state, targets focus-or-stage through a capture stack, honors host cancellation, synthesizes
  focused button clicks for Space/Enter, performs explicit/tab-index traversal with Shift wrapping,
  and maps editing shortcuts. Adapter handling only constructs and dispatches `KEY_DOWN`/`KEY_UP`.

### Pointer, drag, resize, and window state

- [x] A primary mouse drag in `Multitouch.inputMode == TOUCH_POINT` routes a
  touch contact through the public Stage hit stack. `PublicStageTouchProbe`
  checks capture and bubbling, target-local coordinates, roll transitions,
  a same-target tap, a release across targets, and suppression in `NONE`.
  The required gate runs real input on Chromium and both native hosts.

- [ ] **Owner builder2.** Reference pointer dispatch derives one hit stack, preserves related
  targets, and orders `MOUSE_OUT`, ancestor `ROLL_OUT`, ancestor `ROLL_OVER`, then `MOUSE_OVER`. It
  tracks each mouse button's down target, synthesizes click/right/middle/double-click or
  `RELEASE_OUTSIDE`, and honors wheel/default cancellation. Adapter handling emits only the incoming
  down/move/up event at a reconstructed target.
- [ ] **Owner builder2.** `MouseEvent.updateAfterEvent()` triggers `__renderAfterEvent`, and cursor
  selection walks the active hit stack/down target. Both adapter hooks are absent; wheel and
  leave-window input are also not registered.
- [x] Public browser interaction metadata follows OpenFL 9.5.2. Stage uses
  the hit object's `doubleClickEnabled`, retains soft-keyboard fields on the
  focused object, and cancels the DOM context menu when
  `Stage.showDefaultContextMenu` is disabled. The pinned OpenFL
  `InteractiveObject` has no public `contextMenu` field, and its
  `requestSoftKeyboard()` returns false. Covered by `PublicStageWebSmoke`
  and the `display/interactive-object` reference fixture.
- [ ] **Owner builder2.** Reference dragging normalizes negative bounds, computes lock-center or
  parent-space pointer offsets, updates on pointer movement, clamps position, ignores the dragged
  object while computing `dropTarget`, and stops the global drag regardless of the caller. The
  adapter only stores object/bounds and conditionally clears them; it never moves or updates
  `dropTarget`.
- [x] Stage sizes the display matrix from window scale, scale mode, alignment,
  and the fullscreen source rectangle. It sends physical viewport dimensions to
  Stage3D and dispatches RESIZE for logical size changes.
  [The Stage layout fixture](../test/fixtures/display/stage-layout.json) records
  OpenFL 9.5.2 matrices and events at 1.5× scale. `PublicStageTouchProbe`
  verifies real pointer coordinates with a bottom-right-aligned viewport on
  Chromium, SDL, and Winit.
- [ ] **Owner builder2.** `fullScreenSourceRect` changes immediately run resize; host fullscreen
  callbacks synchronize `displayState` and emit `FullScreenEvent`. Adapter clones/stores the
  rectangle and can request window fullscreen, but has no callback/event synchronization.
- [ ] **Owner builder2.** Reference `frameRate` delegates to the host window and `quality` changes
  renderer smoothing. Adapter properties are state-only and do not affect Flight scheduling or
  sampling.
- [x] Stage transform/position/size setters remain immutable or throw the
  expected `IllegalOperationError` for prohibited interactive properties.

## `Graphics`

### Recording, dirtiness, bounds, and readback

- [x] Supported style and geometry calls append to Flight's flat Shape command
  stream in call order with no redundant-command deduplication; style changes
  therefore affect only following geometry.
- [x] The implicit pen starts at `(0, 0)`, geometry updates it, and `clear()`
  resets pen, fill state, paths, retained bitmap paints, and recorded commands.
  `copyFrom()` copies the command/path state and current pen into the receiver.
- [ ] **Owner builder.** OpenFL `moveTo` and non-geometry style/state commands append without
  setting Graphics `__dirty`; later geometry is what dirties the owner. The adapter invalidates its
  owner for these calls, which can also cause an extra `RENDER` event through
  `DisplayObject.__setRenderDirty`.
- [ ] **Owner builder.** Reference Graphics tracks `__visible`: `clear()` resets it, bitmap fills
  and drawn primitives set it, and solid/gradient fills set it only if alpha is nonzero. The adapter
  has no equivalent Graphics visibility state and `copyFrom()` therefore cannot copy it.
- [ ] **Owner builder.** Reference gradient styles synthesize all-one alphas and evenly spaced
  ratios when those arrays are null, and reject arrays shorter than `colors`. The adapter passes
  null or mismatched arrays directly to Flight; defaulting, rejection, and mutation ownership
  therefore need parity work.
- [ ] **Owner builder.** A null bitmap fill/style is still recorded in the reference command stream
  (and a bitmap fill marks Graphics visible). The adapter returns before recording when it cannot
  create a Flight texture.
- [ ] **Owner builder.** Reference bounds are accumulated as commands arrive, including quadratic
  and cubic extrema, signed dimensions, stroke thickness, joins, caps, miter, and transformed
  coordinates. The adapter asks Flight for path bounds and adds coarse stroke/line expansion; exact
  extrema and stroke cases remain unverified and some manual line padding is asymmetric.
- [x] Precise shape hit testing is requested only for HTML5 or Lime-CFFI-like
  configurations; other targets deliberately fall back through Flight's bounds
  mode, matching the reference target split.
- [ ] **Owner builder.** Reference renderer update derives a scaled raster size, caps it to the
  backend maximum, pixel-snaps world placement, and separately clears software and hardware
  dirtiness after consumption. Flight owns vector rendering, but the adapter has no equivalent
  cache-size or dirty-acknowledgement state.
- [ ] **Owner builder.** `readGraphicsData(true)` recursively flattens the owner's child display
  tree after its own data. Adapter readback ignores `recurse`, and it omits or cannot reconstruct
  line bitmap/gradient styles, triangles, quads, shader fills, matrix overrides, and blend
  overrides.
- [ ] **Owner builder.** Reference command storage retains object/array arguments shallowly (with
  selected caller-side matrix clones), so later input mutation can affect readback. Flight
  conversion copies some color/ratio arrays and matrices, changing aliasing and identity behavior.
- [x] Browser `beginShaderFill` paints Flight shape geometry through OpenFL
  GLSL. The public Stage smoke covers subclass metadata, a custom vertex
  stage, two bitmap inputs, matrix sampling, clipping, a succeeding solid
  fill, and changes to either input inside a retained cache.
- [x] The public desktop Stage smoke checks `Graphics.beginShaderFill()` and
  `Graphics.copyFrom()` together. SDL pixels verify vertex displacement and
  a second bitmap sampler after the source shape is cleared. Winit displays
  the transparent geometry placeholder. The probe also checks a public
  `BitmapData.copyPixels()` with a clipped alpha mask.
- [ ] **Owner builder.** WGPU GLSL and additional uniform types remain open.
- [x] Browser `overrideBlendMode` renders successive commands in ordered
  Flight Shape segments. The public Stage smoke checks normal/add/normal
  pixels, active fill reuse, copying, and clearing.
- [ ] **Owner builder.** Verify a path that crosses an override mid-contour. Native blending and
  browser modes that sample the destination still need a render path.

### `DrawCommandBuffer` and `DrawCommandReader`

- [x] OpenFL performs no command deduplication, and the Flight Shape command
  stream likewise retains every supported call in original order.
- [x] Bounds are a `Graphics` responsibility in the reference, not a
  `DrawCommandBuffer`/reader responsibility. The adapter likewise derives
  bounds from its Flight Path rather than mutating bounds while reading the
  Shape command stream.
- [ ] **Owner builder.** Reference storage consists of a canonical type stream plus parallel
  bool/int/float/object/nested-array streams. A reader advances those streams according to the
  previously consumed or skipped command and exposes lightweight views. The adapter has no
  compatible buffer/reader types; its `[name, argumentCount, arguments...]` Flight stream is only
  consumed by `Graphics.readGraphicsData`.
- [ ] **Owner builder.** Appending into an empty reference buffer aliases all backing arrays and
  marks both buffers copy-on-write; the first later write detaches every array. `copy()` uses this
  path. Nonempty append replays typed commands, but its switch omits `OVERRIDE_BLEND_MODE`, so that
  one record is silently dropped. Flight command copying does not expose or test this ownership/drop
  contract.
- [ ] **Owner builder.** Reference copies are shallow for bitmaps, matrices, vectors, and nested
  gradient arrays stored as command arguments. The adapter clones retained bitmap-fill matrices and
  relies on Flight's command copy semantics for the rest, so mutation-after-copy parity is unclear.
- [ ] **Owner builder.** Reader views are tied to mutable cursor positions rather than copied value
  objects; callers must read or `skip()` exactly once per type. `reset()` zeros positions but leaves
  `prev` unchanged, so a reset after reading has a previous-command advance edge case. No adapter
  equivalent exercises these ordering semantics.
- [ ] **Owner builder.** The Flight stream does not preserve all reference-only records:
  `BEGIN_SHADER_FILL`, command-level `OVERRIDE_BLEND_MODE`, `OVERRIDE_MATRIX`, and the full typed
  representations of quads/triangles and line paints cannot round-trip through the adapter reader.

## `Tile`, `TileContainer`, `Tileset`, and `Tilemap`

- [x] `display/tiles` compares atlas rectangle copying, invalid IDs, clone
  ownership, tile transforms, tile-list order, and Tilemap dimensions with
  the OpenFL 9.5.2 fixture.
- [x] The browser Stage smoke checks inherited color transforms, disabling
  tile alpha, blend and color transforms, and zero-alpha culling.
- [x] The browser Stage smoke checks atlas-region sampling by a per-tile
  fragment shader, inherited `Tilemap.shader`, and a tile shader overriding
  the map shader. It also checks vertex displacement and an extra bitmap sampler.
- [x] The browser Stage smoke checks reverse-subtract blend pixels and a
  tile crossing the Tilemap's right edge before and after resizing. Its
  `BitmapData.draw` check also covers the clip and alpha flag.
- [x] The Canvas smoke checks that a tile with alpha disabled draws at full
  opacity and is clipped to the Tilemap width.
- [x] `NativeTileRenderingSmoke` checks the shared tile node operations
  with HashLink and hxcpp on Winit and SDL. It checks ignored positive tile
  alpha, zero-alpha culling, tint and its alpha offset, subtract blending,
  and a resized clip. SDL GLX and EGL also check custom vertex shading and
  atlas sampling with an additional bitmap input.
- [x] `PublicDesktopStageProbe` checks a public Tilemap alongside a Sprite
  and Bitmap in the Lime-free Stage on SDL and Winit with HashLink and hxcpp.
- [ ] **Owner builder.** The Winit/WGPU renderer still needs OpenFL GLSL shader realization.

## `BitmapData`

### Storage, pixels, and lifetime

- [x] Construction normalizes dimensions, forces opaque alpha to `0xFF`, and
  discards RGB when a transparent fill has zero alpha. Public pixels remain
  straight ARGB while Flight storage is converted to/from premultiplied RGBA.
- [x] `setPixel` preserves destination alpha; `setPixel32` respects supplied
  alpha unless the bitmap is opaque. Out-of-bounds reads return zero and writes
  are ignored.
- [x] `dispose()` clears readable/valid state, dimensions, rectangle, bitmap,
  image, and cached texture references. Later adapter operations consistently
  guard disposed storage.
- [x] `lock()` and `unlock()` are intentional no-ops: OpenFL 9.5.2 only gives
  them batching behavior on AIR/Flash, not on this target.
- [x] `setPixels` preflights the complete byte length and throws error 2030
  before writing when short. OpenFL passes a pointer at the current position
  without advancing the `ByteArray`; the adapter's read-and-restore path
  preserves that same final position.
- [x] `compare` preserves sentinel ordering (`0`, `-1`, `-2`, `-3`, `-4`) and
  opaque absolute RGB-difference pixels.
- [ ] **Owner builder.** For an alpha-only difference, the reference assigns `sourceAlpha -
  otherAlpha` directly to the eight-bit alpha channel; the adapter uses an absolute difference. The
  current fixture covers only the positive subtraction direction, so swapping the operands exposes a
  mismatch.

### Region operations and drawing

- [x] `NativeBitmapOperationsSmoke` checks shared-handle pixel and channel
  copies, affine transforms, color adjustments, thresholds, displacement,
  blending, color bounds, histograms, and PNG/JPEG encoding through Flight
  on HashLink and hxcpp.
- [x] Masked copyPixels clipping against the source, destination and mask is exercised on public
  native BitmapData. Self-overlap and unverified boundary combinations remain separate work.
  Evidence — [PublicDesktopStageProbe](../test/flight-app/PublicDesktopStageProbe.hx).
- [x] Drawing another `BitmapData` applies matrix resampling, optional color
  transform, clipping, and supported blend composition through Flight bitmap
  operations.
- [ ] **Owner builder.** Browser mixed-tree capture, detached trees, quarter-turn transforms and
  vector masks are covered by PublicStageWebSmoke. Verify cached and alpha masks and implement
  native tree capture.
- [x] `threshold` masks packed ARGB before applying all six comparison
  operators, supports `copySource`, clips the region, and reports the changed
  pixel count.
- [x] An invalid `threshold` operation returns zero in both OpenFL/Lime and the
  adapter rather than throwing the error described in the public documentation.
- [ ] **Owner builder.** Exact self-source overlap and out-of-range `threshold` edge behavior need a
  focused capture; the adapter snapshots source and destination into separate Flight bitmaps before
  applying the operation.
- [ ] **Owner builder.** Reference `getColorBoundsRect` normalizes alpha in `color` when an opaque
  bitmap or alpha-bearing mask makes zero-alpha RGB unobservable. Adapter sends raw mask/color
  values to Flight and can return different bounds.

### Procedural pixels and texture invalidation

- [ ] **Owner builder.** `noise` uses OpenFL's exact one-warm-up LCG and a specific per-pixel,
  per-selected-channel sample order; grayscale shares one RGB sample and alpha defaults to 255.
  Flight noise is deterministic but uses a different stream, including a separately seeded alpha
  bitmap, so seeded pixels are not parity.
- [ ] **Owner builder.** `perlinNoise` delegates to different implementations. Both ignore
  `fractalNoise`, offsets, and selected alpha in OpenFL 9.5.2-compatible ways, but exact seeded
  pixels, octave persistence, and stitch behavior are not established as equal.
- [x] Reference `getTexture` caches for the current Context3D and reuploads only
  when `image.version` exceeds `__textureVersion`. The adapter binds its cached
  texture to the same mutable Flight Bitmap; every Flight mutation bumps the
  bitmap's version and the Flight GL realization cache reuploads on version
  change, preserving the lazy texture-invalidation handshake.
- [ ] **Owner builder.** Reference texture upload may first flush a Cairo surface and create a
  premultiplied or power-of-two clone. Flight owns format conversion at its texture resolver
  instead; exact dimensions/format behavior for those build flags has not been captured.
- [x] The public native `fromBytes` factory round-trips PNG data produced by
  `BitmapData.encode()` on HashLink and hxcpp.
- [ ] **Owner builder.** Synchronous `fromBase64` and `fromFile` use the native Flight codec bridge
  and still need direct public factory coverage.
- [x] Stage3D caches the quad and scale-nine buffers for the context, grid,
  and target dimensions. The public composition smoke verifies quad and
  scale-nine buffer sizes, reuse, and a pixel drawn from the uploaded grid.
- [x] Lime's `CairoImageSurface` can copy premultiplied Flight bitmap pixels
  into native-endian ARGB32. `CairoStorageProbe` checks the format, byte order,
  and surface lifetime.
- [ ] **Owner builder.** A Cairo surface has independent pixel storage. The reference shares its
  backing image so writes made through Cairo become visible to BitmapData.
- [x] `paletteMap` sums full 32-bit ARGB table entries before writing pixels.
  The `display/bitmap-data` reference fixture checks a carry from blue into red.
- [x] OpenFL 9.5.2 validates the supplied `BitmapData.applyFilter` source and
  samples the destination bitmap. The `filters/properties` fixture checks
  this with a distinct bitmap and a color matrix.
- [ ] **Owner builder.** Full OpenFL filter composition and JPEG XR encoding still need the adapters
  described under **Remaining BitmapData semantic adapters**.

## `SimpleButton`

- [x] Defaults are `enabled = true`, `trackAsMenu = false`, and
  `useHandCursor = true`; absent up/hit states become empty `DisplayObject`
  instances while over/down may remain null. Current state initially points to
  up state.
- [x] Only the current visual state contributes bounds and rendering. State
  objects are render children rather than public display-list children; making
  one current detaches it from any ordinary parent, propagates stage state, and
  replaces the prior Flight visual.
- [x] Replacing a state immediately changes the current state only when the
  current state was the old value. Current and detached hit-state stage and
  transform propagation are handled separately.
- [x] State transitions match the internal listener order: enabled mouse-down
  selects down; mouse-out clears ignore and selects up; mouse-over during a
  pressed button sets ignore; ordinary enabled over selects over; mouse-up
  clears ignore and chooses over only when still over, otherwise up.
- [x] `enabled` suppresses the internal visual/cursor transition logic but does
  not disable event listeners; callers still need `mouseEnabled = false` to
  suppress interaction delivery, as in the reference.
- [x] Stage pointer hit testing falls back to the current SimpleButton visual
  when `hitTestState` is null. Public `hitTestPoint()` returns false for the
  same null state. The browser smoke and `display/advanced` capture both.
- [x] SimpleButton evaluates transformed hit states in the button's space.
  `PublicStageWebSmoke` checks an active visual, a detached state, and a
  state retained in a different display list.
- [ ] **Owner builder.** Reference button hit testing also gates visibility, mask status, the
  button's mask, and `mouseEnabled`, then rewrites a hit-state stack entry back to the button.
  Adapter hit testing inherits the generic missing mask/stack behavior.
- [x] Assigning `enabled` or `useHandCursor` refreshes the hovered button's
  cursor immediately. The browser smoke checks both properties while the
  pointer is stationary and verifies `Mouse.hide()` and `Mouse.show()`.
- [x] With `trackAsMenu`, dragging from an enabled button to another enabled
  entry selects its down state and releasing clicks that entry. The browser
  smoke verifies this alongside ordinary release-outside behavior.
- [x] `soundTransform` is defensively copied on set/get, matching the portable
  OpenFL 9.5.2 class. State transition audio belongs to SWF button sounds on
  Flash. The portable compatibility fixture checks both copies.
- [ ] **Owner builder.** SimpleButton installs Flight pointer signals while `Stage` separately
  translates Lime pointer input into OpenFL events. Until a single authoritative route is
  established, transition timing and duplicate delivery need an end-to-end host fixture.

## `LoaderInfo` and SWF sandbox behavior

- [x] Portable image loading matches 9.5.2 by leaving SWF sandbox bridges
  unsupported. The executable OpenFL 9.5.2 npm runtime
  `lib/_gen/openfl/display/LoaderInfo.js` supplies image-load defaults and
  contains no sandbox bridge logic. Browser SWFLite bundle loading is covered
  by NyanCat and UsingSWFAssets in the [Flight app gate](../test/flight-app/gate.sh).

## Renderer-owned side effects noted, not adopted

The OpenFL renderer-specific files were not treated as an implementation path,
because Flight is the sole rendering substrate. Their mutations still define
observable internal boundaries worth preserving:

- [x] The adapter deliberately has no live Canvas/Cairo/DOM/Context3D display
  walk; display properties, shapes, textures, labels, and child order are sent
  directly to Flight nodes.
- [ ] **Owner builder.** OpenFL renderers clear child/container `__renderDirty` after traversal and
  clear Graphics software/hardware dirtiness only after the corresponding cache consumes commands.
  Adapter invalidation has no equivalent acknowledged state, which contributes to its Stage
  invalidation conflation.
- [ ] **Owner builder.** OpenFL cache-bitmap renderers short-circuit normal subtree drawing, keep
  cached bitmap stage state synchronized, and combine mask clipping with cache clipping. The adapter
  retains the properties without those side effects.
- [x] Bitmap renderers remember an observed image version before refreshing
  pixels. Flight owns the analogous source-version cache: adapter mutations
  increment `Bitmap.version`, and Flight's GL texture cache compares that value
  before upload.
- [ ] **Owner builder.** DOM shape rendering temporarily substitutes Graphics render transforms and
  acknowledges transform dirtiness after drawing. Flight computes its own world transforms, but no
  compatibility hook exposes that before/after lifecycle.

## Highest-value fixture gaps

- [ ] **Owner builder.** Capture `Stage.invalidate()` versus ordinary property/Graphics mutation,
  including reinvalidation from a `RENDER` listener and shared broadcast-event identity.
- [ ] **Owner builder2.** Capture removal of the focused child, descendant `REMOVED_FROM_STAGE`
  cancellation/identity, and the accepted `setChildIndex(child, numChildren)` endpoint.
- [ ] **Owner builder.** Capture reversed alpha-only `compare`, overlapping/self `copyPixels`,
  alpha-mask intersection, color-bounds alpha normalization, and texture dimension/format behavior
  under power-of-two build flags.
- [ ] **Owner builder.** Capture seeded `noise` and `perlinNoise` pixel hashes, precise curve/stroke
  bounds, and mutation-after-`Graphics.copyFrom` command ownership.
- [ ] **Owner builder2.** Add an end-to-end host pointer fixture covering roll ordering, synthesized
  click/release-outside/double-click, focus change cancellation, drag bounds, drop target,
  SimpleButton state timing, and duplicate event delivery.
