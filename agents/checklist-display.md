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
- [x] Logical, render, and filter bounds use distinct traversals. The
  [advanced display fixture](../test/fixtures/display/advanced.json) covers
  transformed scroll rectangles, excluded mask and single-axis-zero render
  bounds, unioned filter extensions, and filter bounds on empty content.
- [x] Point hits check visibility, mask ownership, the precise mask hit,
  and the scroll rectangle before shape or bitmap geometry. The
  [container fixture](../test/fixtures/display/container.json) records
  masked descendants and a clipped Bitmap.
- [x] Mask assignment tracks a single owner and updates both objects. Public
  Stage pixels verify vector clipping, scrollRect intersection, movement, and
  restoration after removing a mask in Chromium, SDL GLX/EGL, and Winit.
- [x] A display mask backed by a Bitmap uses its transformed bounds. OpenFL
  9.5.2's Context3D mask renderer uses an opaque texture. The guarded
  reference window and the Chromium, SDL GLX/EGL, and Winit Stage probes
  verify the same clip over opaque, partial-alpha, and transparent bitmap
  pixels for both cached and uncached objects.
- [x] A staged object's `root` is `Lib.current`. The advanced display fixture
  covers a child outside the document branch.

### Dirty and derived render state

- [x] Render dirtiness propagates through the render ancestry. The advanced
  display fixture checks that a property mutation and explicit
  `DisplayObject.invalidate()` leave the Stage RENDER request clear.
- [x] Transform dirtiness propagates to render ancestors and world-transform
  dirtiness propagates to descendants. The advanced display fixture checks
  a child before and after rebuilding its world transform.
- [x] Stage computes renderability and world alpha, color,
  blend mode, shader, and scale9 state. The public Stage probes check scale9
  rectangles, paths, circles, and a center band that collapses when shrinking.
  Canvas, WebGL, SDL, and Winit probes check bitmap-filled center bands with
  repeating and nonrepeating textures and a translated fill matrix.
  Chromium WebGL, SDL GLX/EGL, and Winit check inherited and explicit
  Bitmap shaders, clearing the parent, and a parent shader uniform change.
  The same probes exercise a custom vertex shader and a second sampler.
- [x] Padded linear scale9 gradients map their endpoints across the owner's
  grid. Guarded OpenFL 9.5.2, Chromium Canvas and WebGL, SDL GLX/EGL, and
  Winit captures cover two gradient directions in one drawing with solid
  border bands. SDL's cache composite interpolates pixels at the band seams.
- [x] Padded radial scale9 gradients map their center, focal point, and radius
  endpoint. The guarded OpenFL 9.5.2 browser and desktop captures verify a
  rotated gradient with an offset focus and uneven scale. The same fixture
  passes the Chromium WebGL and SDL GLX/EGL and Winit Stage probes.
- [x] Scale9 `REPEAT` and `REFLECT` linear gradients preserve the browser
  pattern's original phase and follow the native Cairo renderer's padded
  endpoints. Guarded OpenFL 9.5.2 captures and Stage probes cover Chromium
  Canvas and WebGL, SDL GLX/EGL, and Winit. SDL's cache still interpolates
  neighboring pixels at the band seams.
- [x] Scale9 gradient strokes map padded linear endpoints and rotated radial
  gradients with an offset focus. The browser keeps the original phase of
  linear `REPEAT` and `REFLECT` strokes. Desktop follows Cairo's padded
  endpoints and closes the rectangle stroke at its first join. The guarded
  [stroke fixture](../test/fixtures/display/scale9-gradient-strokes.json)
  checks stroke and background pixels in Chromium Canvas and WebGL, SDL
  GLX/EGL, and Winit. Desktop antialiasing still differs at bevel edges.
- [x] Scale9 bitmap strokes scale the texture matrix across the stroke's
  endpoints. The guarded [bitmap stroke fixture](../test/fixtures/display/scale9-bitmap-strokes.json)
  covers translated repeating and nonrepeating textures, one style spanning
  two contours away from the drawing origin, and bitmap paint changes at
  unit scale. Ordinary bitmap strokes also follow the drawing's local
  origin when copied graphics grow after rendering. Chromium Canvas and
  WebGL clip nonrepeating textures. SDL GLX/EGL and Winit follow Cairo's edge
  padding and match each other in full captures. Some stroke-edge pixels
  still differ from Cairo.
- [x] Scale9 shader fills use the first bitmap input as software paint for
  rectangles and triangles. The guarded
  [shader fill fixture](../test/fixtures/display/scale9-shader-fills.json)
  checks repeat and clamp behavior, a copied shader triangle with UVs above
  one, and a shader without inputs on Chromium Canvas and WebGL, SDL GLX/EGL,
  and Winit. The native probe also checks both sides of exact repeating
  texel boundaries on overlapping faces.
- [x] Scale9 shader quads use the bitmap atlas crop and authored affine
  transform. The drawing position follows the grid, while each quad keeps
  its size. The guarded [shader quad fixture](../test/fixtures/display/scale9-shader-quads.json)
  covers skipped indices, copied graphics, a moved pen, clipping while the
  grid shrinks, and fractional vector coverage over solid and atlas colors
  on Chromium Canvas and WebGL, SDL GLX/EGL, and Winit. SDL’s quad
  shaders preserve texel-center precision with linear filtering.
- [x] Scale9 `Graphics.drawTriangles` remaps positions with the owner's grid.
  Guarded OpenFL 9.5.2 samples cover solid faces and a bitmap fill with UVs
  inside the unit square. The Stage fixture also checks face culling and
  local bounds on an unindexed triangle.
- [x] Native Cairo `BitmapData.draw` and software Stage rendering use the
  mapped scale9 Graphics. The native Cairo probes compare pixels and callback
  transforms with OpenFL 9.5.2 and cover changing the scale on a live Stage.
- [x] Scale9 triangles composite overlapping solid and textured faces in draw
  order. When any U or V exceeds one, the texture uses the original graphics
  bounds. The [triangle paint fixture](../test/fixtures/display/scale9-triangle-paint.json)
  covers negative coordinates, UVT, repeat, and transparent Canvas edges or
  padded Cairo edges. The Stage probe checks Chromium Canvas and WebGL,
  SDL GLX and EGL, and Winit at texel interiors.
- [x] Explicitly textured native triangles follow Cairo's nearest-neighbor
  choice at exact texel boundaries and cover shared edges once at the pixel
  center. The [triangle paint fixture](../test/fixtures/display/scale9-triangle-paint.json)
  samples both UV axes, translucent faces, and exact boundaries in a
  2,048-pixel texture on SDL GLX and EGL and Winit. SDL's cache composite
  can still interpolate adjacent colors.
- [x] Alpha assignment maps NaN to zero and clamps the result to `[0, 1]`.
  The advanced display fixture captures the NaN case.
- [x] Browser display objects inherit the render parent's blend mode for
  `null` and `NORMAL`. Chromium checks pixels from a Shape and Bitmap inside
  a multiply group, a child's explicit add mode, and resetting the parent.
- [x] `PublicDesktopStageProbe` verifies inherited multiply, a child's
  explicit add, and clearing the parent's blend mode on SDL GLX/EGL and Winit.

### Cache, filters, and exposed object ownership

- [x] `filters` assignment clones each non-null filter, its getter returns a
  fresh array,
  and a nonempty filter list forces the `cacheAsBitmap` getter to `true`.
  `ColorMatrixFilter` is attached as a Flight color adjustment.
- [x] A null entry in a nonempty filter array fails during assignment. The
  advanced display fixture checks the error.
- [x] Browser display nodes can render Flight's Blur, Bevel, Convolution,
  DropShadow, and inner and outer Glow descriptors through a retained cache.
  Public Stage pixels cover a GlowFilter running in order with a color matrix,
  including a filtered child of a cached parent and removal of the filter list.
- [x] Browser ShaderFilter executes legacy GLSL through Flight's custom effect
  runner. The public smoke checks source texture size, float uniforms,
  reassignment, and an additional bitmap sampler with distinct rows. It
  verifies that editing the additional bitmap refreshes the cached output.
- [x] Browser displacement uses map placement, selected channels and all four
  edge modes. Public Stage pixels also verify that changing the map refreshes
  the filtered node.
- [x] Native display nodes render Blur, DropShadow, Glow, Bevel, Convolution,
  and ColorMatrix through Flight. The SDL and Winit Stage probe checks order,
  a filtered child of a cached parent, and removal of filters.
- [x] Cairo caches apply blur, outer glow and outer drop shadows.
  `NativeCairoFilterProbe` compares callback order and pixels with OpenFL
  9.5.2 on software Stage and BitmapData captures.
- [x] `NativeCairoConvolutionProbe` covers the 3×3 kernel, edge behavior,
  divisor, bias, alpha handling and live kernel changes under a cached
  parent on the software Stage and in `BitmapData.draw`.
- [x] The filter probe's `--tint` variant checks RGB and alpha transforms
  on the retained original artwork, including tint changes and cache reuse
  after translation.
- [x] `NativeCairoGlowShadowProbe` covers inner and knockout glows and shadows,
  hidden-source shadows, and cache invalidation after live flag and color
  changes. The offscreen probe checks the clipping of a blurred inner glow.
- [x] `NativeCairoBevelProbe` checks inner, outer, full and knockout bevels,
  live angle and type changes, and the bounds for a blurred outer bevel.
  Cairo, SDL GLX, SDL EGL and Winit agree on light direction, half-pixel
  snapping and both outer edges in the zero-radius fixture.
- [x] Native displacement uses the same documented edge modes and map
  placement as the browser. `PublicDesktopStageProbe` checks both axes,
  filter order, and live map changes in a cached parent on SDL GLX, SDL EGL,
  and Winit with HashLink and hxcpp.
- [x] `NativeCairoDisplacementProbe` checks all four edge modes, map position,
  selected channels, scaled display owners, and nested Cairo cache updates
  after edits to a map, its point, or its bitmap reference. It also covers
  filtered content drawn into a `BitmapData`.
- [x] The OpenFL 9.5.2 Haxe release and its npm package omit
  `GradientBevelFilter` and `GradientGlowFilter` from their browser APIs.
- [x] SDL display `ShaderFilter` runs GLSL through Flight fullscreen passes.
  The public Stage probe covers float, boolean and integer uniforms, texture
  size, named bitmap inputs, live bitmap edits, and constant fragments.
- [x] Winit display `ShaderFilter` compiles legacy GLSL with Naga and binds
  the rendered object and named bitmap inputs. The Stage probes check typed
  uniforms, both inputs, and live bitmap edits on Chromium, SDL GLX, SDL EGL,
  and Winit. They sample pixels outside the original bounds and verify the
  filter's multiply blend on a transparent pass.
- [x] Browser `cacheAsBitmap` and `cacheAsBitmapMatrix` create Flight render
  targets. The public Stage smoke checks matrix-controlled resolution,
  reuse across translation, invalidation, and release on disable.
- [x] `cacheAsBitmapMatrix` clones on assignment and returns the stored
  matrix directly from the getter, covered by the public Stage smoke.
- [x] Browser non-color-matrix filters implicitly create a cache. The same
  offscreen browser pass also captures filters in `BitmapData.draw`.
- [x] Native display caching and implicit filter caches are exercised by
  `PublicDesktopStageProbe` on SDL GLX/EGL and Winit.
- [x] Native Cairo paints `opaqueBackground` before the object's artwork or
  fills its cache before filters run. `NativeCairoOpaqueBackgroundProbe`
  checks masks, alpha, filters, and the redraw after setting, replacing or
  clearing the public field on a software window.
- [x] `NativeCairoColorTransformProbe` checks colored vector subtrees,
  nested Bitmap color transforms, a TextField background, and a filtered
  Bitmap. The live Cairo window passes the callback counts and public
  transform checks after translating and recoloring a cached subtree.
- [x] The offscreen Cairo color probe checks all five frames against hashes
  for guarded OpenFL 9.5.2 and the Flash-order affine color math used by
  Flight. A scratch reference run changed only color composition and
  inversion. Its five captures matched Flight byte for byte. The stock
  captures retain their original hashes.
- [x] Mask, cache, filter, shader, and scale9 setters dirty the object and its
  render ancestry when OpenFL does. The
  [render invalidation fixture](../test/fixtures/display/render-invalidation.json)
  also records the repeated and empty assignments that are no-ops.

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
- [x] Descendant stage-event broadcasts reuse the event and retarget it
  during traversal. The lifecycle mutation fixture measures cancellation
  and remaining listeners against OpenFL 9.5.2.
- [x] Removing the object held by `stage.focus` clears focus before
  `REMOVED_FROM_STAGE`. The lifecycle mutation fixture also records the
  distinct behavior when an ancestor of the focused object is removed.
- [x] `removeChildren(begin, end)` validates the range and repeatedly removes
  at `begin`, so removal events occur in original ascending child order.
- [x] `setChildIndex(child, numChildren)` moves the child to the top as in OpenFL
  9.5.2. The display advanced and lifecycle mutation fixtures cover the
  endpoint, including during a removal callback.
- [x] Null/self/stage/invalid-index addition cases are rejected,
  `contains(this)` is true, and name lookup returns the first bottommost match.
- [x] `addChildAt` rejects an ancestor cycle with `ArgumentError` #2024. It checks again
  after `REMOVED` listeners have run, since they can move the destination under the child.
  Chromium, SDL GLX/EGL, and Winit verify that the completed removal leaves a reusable
  subtree. The guarded OpenFL 9.5.2 run checks index validation and the legal removal
  and reattachment sequence. [DisplayListContainmentProbe](../test/flight-app/DisplayListContainmentProbe.hx).

### Bounds and interactive selection

- [x] Logical bounds include mask children and single-axis-zero children.
  Render and filter bounds omit them. The advanced display fixture compares
  both walks with OpenFL 9.5.2.
- [x] `getObjectsUnderPoint` collects descendants in display order and
  preserves mask, clip, visibility, and Sprite hit-area behavior. The
  container fixture records nested hits and ancestor graphics fallback.
- [x] Interactive Stage hit testing walks front to back and honors
  `mouseEnabled` and `mouseChildren` while selecting the hit. The public
  input probe checks overlapping disabled branches, plus capture and
  bubbling through the selected hit stack.
- [x] Stage-reference propagation and per-frame `__enterFrame` traversal visit
  descendants in ascending child order.

## `Stage`

### Frame, invalidation, and broadcast lifecycle

- [x] The adapter broadcasts `ENTER_FRAME`, `FRAME_CONSTRUCTED`, and
  `EXIT_FRAME` in that order, then advances descendants, matching the reference
  frame phase order.
- [x] `Stage.invalidate()` requests one `RENDER` broadcast before the
  renderer update. The advanced display fixture checks listener mutations
  and reinvalidation. The browser eligibility probe verifies that context
  loss preserves the pending invalidation.
- [x] Stage walks the live broadcast registry with one event and local
  dispatch. The advanced event fixture records event identity, registration
  and removal during broadcast, and detached listeners.
- [x] Stage provides the document's `UncaughtErrorEvents` to listener dispatch.
  `PublicStageWebSmoke` verifies error identity, cancellation, continued
  dispatch, and protection against recursive uncaught-error events.
- [x] Flight browser GL invokes renderer-backed `RenderEvent` listeners in
  display-list order. `PublicRenderEventWebSmoke` draws through the active GL
  context and verifies the result and subsequent listener removal.
- [x] Native software windows invoke `RENDER_CAIRO` while drawing supported
  Bitmap and Graphics display lists. `NativeCairoStageProbe` checks both
  window contexts and complete frames on SDL and Winit against OpenFL 9.5.2.
- [x] Native Cairo vector caches composite at the owner's draw position and
  deliver render callbacks when the cache rebuilds. The Cairo cache probe
  compares Stage and BitmapData pixels for a custom cache matrix and a
  color-matrix filter.
- [x] Native Cairo caches track BitmapData source versions through nested
  caches. The bitmap cache probe checks an in-place pixel edit, a nested
  color-matrix filter, and cache reuse after translation against OpenFL 9.5.2.
- [x] Software Stage frames reuse their Cairo image while idle. The redraw
  probe checks OpenFL 9.5.2 callback counts and pixels across invalidation,
  background and bitmap edits, visibility, and rotation.
- [x] `NativeCairoTileCacheProbe` verifies idle reuse with a nested Tilemap,
  plus redraws after atlas edits and replacement, live rectangle edits,
  atlas growth, reordering and `Tile.invalidate()`.

### Focus and keyboard

- [x] Direct focus changes store the new focus before bubbling `FOCUS_OUT` from
  the old object and then `FOCUS_IN` from the new object, with reciprocal
  `relatedObject` values.
- [x] Stage dispatches focus through its input stack and caches focus
  across activation changes. The public input probe observes browser focus
  restoration and desktop focus staying clear after reactivation.
- [x] Mouse and Tab focus transitions send cancellable focus-change events.
  The public input probe checks veto and acceptance on Chromium, SDL, and
  Winit.
- [x] Keyboard input flushes pending motion and routes through the focus
  stack with host modifiers. The public input probe covers cancellation,
  button-click synthesis, and editing shortcuts. The advanced event fixture
  checks Shift-Tab wrapping and sibling fallback.

### Pointer, drag, resize, and window state

- [x] A primary mouse drag in `Multitouch.inputMode == TOUCH_POINT` routes a
  touch contact through the public Stage hit stack. `PublicStageTouchProbe`
  checks capture and bubbling, target-local coordinates, roll transitions,
  a same-target tap, a release across targets, and suppression in `NONE`.
  The required gate runs real input on Chromium and both native hosts.
- [x] Direct desktop touch contacts reach Stage on SDL and Winit.
  `PublicDesktopStageContactProbe` matches guarded OpenFL 9.5.2 for contact
  IDs, capture order, primary selection, pressure, Stage rounding, target
  changes, taps, and continued delivery in `MultitouchInputMode.NONE`. It
  also checks cancellation, focus loss, and SDL mouse emulation.

- [x] Stage routes pointer events on its hit stack and orders MOUSE_OUT,
  ancestor ROLL_OUT, ancestor ROLL_OVER, then MOUSE_OVER. The public input
  probe verifies those transitions, host click counts, and release outside
  on Chromium, SDL, and Winit. The public browser Stage probe also checks
  right/middle/double-click synthesis and cancellation of the DOM wheel.
- [x] `MouseEvent.updateAfterEvent()` draws through the regular Flight render
  path after propagation. `PublicStageTouchProbe` checks that a requested
  `RENDER` follows bubbling and precedes the synthesized click without an
  intervening frame event. Chromium also checks the changed framebuffer pixel.
- [x] Stage applies the cursor selected from the mouse-down target, hit stack,
  and explicit `Mouse.cursor`. Chromium checks CSS cursor styles. The native
  Stage probe reads the displayed X11 cursor on SDL GLX, SDL EGL, and Winit.
  It covers press retention, selectable text, links, a stationary SimpleButton,
  and `Mouse.hide()` and `Mouse.show()`.
- [x] Stage dispatches `Event.MOUSE_LEAVE` after the pending pointer move when
  the cursor leaves the browser canvas, SDL window, or Winit window. The
  public Stage probe moves the physical pointer across the boundary and
  checks event order, target, and flags against the guarded OpenFL 9.5.2 behavior.
- [x] Public browser interaction metadata follows OpenFL 9.5.2. Stage uses
  the hit object's `doubleClickEnabled`, retains soft-keyboard fields on the
  focused object, and cancels the DOM context menu when
  `Stage.showDefaultContextMenu` is disabled. The pinned OpenFL
  `InteractiveObject` has no public `contextMenu` field, and its
  `requestSoftKeyboard()` returns false. Covered by `PublicStageWebSmoke`
  and the `display/interactive-object` reference fixture.
- [x] Stage drag normalizes negative bounds, calculates its offset in parent
  space, clamps position, and excludes the dragged sprite from drop targeting.
  The public input probe drags through a scaled parent on Chromium, SDL, and
  Winit and verifies that calling `stopDrag()` on another Sprite ends the drag.
- [x] Stage sizes the display matrix from window scale, scale mode, alignment,
  and the fullscreen source rectangle. It sends physical viewport dimensions to
  Stage3D and dispatches RESIZE for logical size changes.
  [The Stage layout fixture](../test/fixtures/display/stage-layout.json) records
  OpenFL 9.5.2 matrices and events at 1.5× scale. `PublicStageTouchProbe`
  verifies real pointer coordinates with a bottom-right-aligned viewport on
  Chromium, SDL, and Winit.
- [x] `PublicStageFullscreenWebSmoke` verifies one Stage
  event per browser-confirmed transition, source rectangle changes during
  fullscreen, and browser-originated exit. `PublicStageFullscreenDesktopProbe`
  verifies the same Stage transitions against SDL GLX, SDL EGL, and Winit host
  state on HashLink and hxcpp, including host-originated exit.
- [x] `frameRate` delegates to the host window and its scheduler. Chromium,
  SDL GLX/EGL, and Winit verify `Stage.quality` changes Bitmap and Tilemap
  sampling from nearest to linear while preserving their public smoothing.
- [x] The guarded OpenFL 9.5.2 Graphics probe switches smooth bitmap fills
  to nearest sampling at `LOW` on Canvas. WebGL and desktop use the fill's
  smoothing setting at both qualities. The public Stage probes verify
  these sampling rules and stable scaled TextField glyph pixels on
  Chromium Canvas and WebGL, SDL GLX/EGL, and Winit.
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
- [x] HTML5 readback records the origin after construction and `clear()`.
  `drawRoundRectComplex()` emits quadratic corner segments, closes at its
  starting pen position, and skips nonpositive dimensions.
  [Rounded path probe](../test/harness/probes/GraphicsRoundedPathProbe.hx)
- [x] `moveTo()` and `beginFill()` leave Graphics dirtiness unchanged.
  The `display/advanced` fixture checks the transition when geometry arrives.
- [x] Graphics tracks visibility across ordinary fills, drawing commands,
  clearing and copying. The fixture checks zero and nonzero solid-fill alpha.
- [x] Gradient fills supply all-one alphas and evenly spaced ratios when the
  arrays are null. Short fill arrays are rejected. The `display/advanced`
  fixture checks the recorded defaults and rejection.
- [x] A null bitmap fill is recorded and marks Graphics visible. The
  `display/advanced` fixture compares the resulting `GraphicsBitmapFill`.
- [x] Graphics combines Flight geometry bounds with OpenFL stroke padding
  applied at each draw command. The [bounds probe](../test/harness/probes/GraphicsBoundsProbe.hx)
  checks late stroke styles, miter padding, signed rectangle dimensions,
  invalid primitives and endpoints, and quadratic and cubic extrema in
  original and copied Graphics.
- [x] Precise shape hit testing is requested only for HTML5 or Lime-CFFI-like
  configurations; other targets deliberately fall back through Flight's bounds
  mode, matching the reference target split.
- [x] Native Cairo bounds its Graphics raster to the transformed artwork and
  destination viewport, aligns the raster origin to device pixels, and clears
  Graphics dirtiness after painting. The
  [raster capture probe](../test/harness/probes/GraphicsRasterCaptureProbe.hx)
  checks the dirty transition around command changes and samples clipped artwork.
- [x] Chromium acknowledges Graphics commands after a successful frame.
  BitmapData captures consume the software flag and a Stage mesh consumes the
  hardware flag. The raster capture probe and public Stage Appearance verify
  both transitions.
- [x] Native Stage mesh submissions acknowledge Graphics commands after the
  successful frame. The [consumption probe](../test/flight-app/NativeGraphicsConsumptionProbe.hx)
  checks the hardware and software flags for drawn, hidden, detached and
  restored shapes against OpenFL 9.5.2.
- [x] Retained vector rasters match OpenFL's padded cache dimensions, including
  growth from a 21 × 15 backing to 35 × 18, reuse after shrinking, and release
  at subpixel size. After presentation, the renderer acknowledges the software
  and hardware flags for the submitted Graphics revision, including a valid
  empty raster. The [consumption probe](../test/flight-app/NativeGraphicsConsumptionProbe.hx)
  checks visible, subpixel, hidden, detached and restored gradients on SDL GLX,
  SDL EGL and Winit with HashLink and hxcpp.
- [x] `readGraphicsData(true)` returns the owner's Graphics followed by its
  descendants in display-list order. The `display/advanced` fixture compares
  recursion and readback after triangle and blend override commands.
- [x] Bitmap fills clone the call's matrix. `copyFrom()` shares the recorded
  matrix, so changes through readback remain visible to both copies. The
  `display/advanced` fixture checks both identities.
- [x] `drawGraphicsData()` routes shader fills, bitmap strokes, and gradient
  strokes to their drawing methods. A stroke with no paint disables the
  current stroke. [Graphics data paint probe](../test/harness/probes/GraphicsDataPaintProbe.hx)
- [x] Browser `beginShaderFill` paints Flight shape geometry through OpenFL
  GLSL. The public Stage smoke covers subclass metadata, a custom vertex
  stage, two bitmap inputs, matrix sampling, clipping, a succeeding solid
  fill, and changes to either input inside a retained cache.
- [x] The public desktop Stage smoke checks `Graphics.beginShaderFill()` and
  `Graphics.copyFrom()` together. SDL and Winit pixels verify vertex
  displacement and a second bitmap sampler after the source shape is cleared.
  The shader quad atlas probe verifies sparse indices, per-vertex attributes,
  a bool uniform, premultiplied coverage, and a closed solid stroke around a
  shader fill on both desktop renderers.
  The Stage probe also checks public `BitmapData.copyPixels()` with a clipped
  alpha mask.
- [x] Browser `overrideBlendMode` renders successive commands in ordered
  Flight Shape segments. The public Stage smoke checks normal/add/normal
  pixels, active fill reuse, copying, and clearing.
- [x] Blend overrides within an open contour preserve its geometry.
  The [contour blend probe](../test/harness/probes/GraphicsContourBlendProbe.hx)
  draws the original and copied Graphics into BitmapData and checks the
  filled interior on both native and browser targets.
- [x] Native Cairo, SDL GLX/EGL, Winit, and Chromium WebGL compose destination-reading commands against
  the earlier paint in the same Graphics. The
  [Graphics backdrop probe](../test/harness/probes/GraphicsBackdropProbe.hx)
  checks copied commands, five modes, and opaque and translucent paint.
  The public Stage probes also check the presented pixels, a retained
  bitmap cache, and clearing the commands.

### `DrawCommandBuffer` and `DrawCommandReader`

- [x] OpenFL performs no command deduplication, and the Flight Shape command
  stream likewise retains every supported call in original order.
- [x] Bounds are a `Graphics` responsibility in the reference, not a
  `DrawCommandBuffer`/reader responsibility. The adapter likewise derives
  bounds from its Flight Path rather than mutating bounds while reading the
  Shape command stream.
- [x] Graphics records command types and parallel typed argument streams.
  Each reader advances from the previously consumed or skipped command.
  Flight's readback, mask and cache adapters consume a cached projection of
  the typed records.
- [x] An empty append and `copy()` share the command storage until either
  buffer writes. The detached arrays retain the same bitmap, matrix,
  vector and gradient argument objects. Nonempty append omits the blend
  override as in OpenFL 9.5.2.
- [x] Reader views follow the active cursor. `reset()` retains the
  previous-command advance. The [command buffer probe](../test/harness/probes/GraphicsCommandBufferProbe.hx)
  verifies cursor behavior, skipping, and copy-on-write against guarded stock.
- [x] Shader fills, blend and matrix overrides, quads, triangles and line
  paints have typed representations. The [paint probe](../test/harness/probes/GraphicsDataPaintProbe.hx)
  exercises public Graphics paint dispatch.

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
- [x] [NativeTileRenderingSmoke](../test/display-smoke/src/NativeTileRenderingSmoke.hx) checks the shared tile node operations
  with HashLink and hxcpp on Winit and SDL. It checks ignored positive tile
  alpha, zero-alpha culling, tint and its alpha offset, subtract blending,
  and a resized clip. SDL GLX/EGL and Winit also check custom vertex shading
  and atlas sampling with an additional bitmap input.
- [x] `PublicDesktopStageProbe` checks a public Tilemap alongside a Sprite
  and Bitmap in the Lime-free Stage on SDL and Winit with HashLink and hxcpp.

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
- [x] For an alpha-only difference, `compare` writes the signed alpha
  difference into the eight-bit channel. The `display/advanced` fixture
  covers the negative subtraction direction.

### Region operations and drawing

- [x] [NativeBitmapOperationsSmoke](../test/display-smoke/src/NativeBitmapOperationsSmoke.hx) checks shared-handle pixel and channel
  copies, affine transforms, color adjustments, thresholds, displacement,
  blending, color bounds, histograms, and PNG/JPEG encoding through Flight
  on HashLink and hxcpp.
- [x] `copyPixels` clips negative source origins without shifting the
  destination, preserves the overlapping source pixels, and uses a mask
  offset relative to the source. Partial transparent copies composite into
  an opaque destination, including masked copies. The native whole-image
  copy preserves the stored pixels. [Copy pixels probe](../test/harness/probes/BitmapCopyPixelsProbe.hx)
- [x] Drawing another `BitmapData` applies matrix resampling, optional color
  transform, clipping, and supported blend composition through Flight bitmap
  operations.
- [x] `PublicStageWebSmoke` covers browser mixed-tree capture, detached trees,
  quarter-turn transforms and vector masks. `NativeCairoBitmapDrawProbe`
  compares native mixed trees, vector masks and scale-nine captures with
  guarded OpenFL.
- [x] BitmapData captures follow Flash bitmap mask geometry and cached
  alpha masks; capture mode keeps the OpenFL 9.5.2 software rule.
  The [bitmap mask probe](../test/harness/probes/BitmapMaskCaptureProbe.hx)
  checks cached and uncached Bitmap and Shape targets, direct and nested
  bitmap masks, scale, and opaque, translucent, and transparent mask pixels.
  Chromium still clips a cached Shape target (WebGL alpha mask gap).
- [x] `threshold` compares unsigned RGBA channel order after masking the
  source pixel. `copySource` writes the source on a miss while the return
  value counts matches. [BitmapData threshold probe](../test/harness/probes/BitmapThresholdProbe.hx)
- [x] An invalid `threshold` operation returns zero in both OpenFL/Lime and the
  adapter rather than throwing the error described in the public documentation.
- [x] Self-overlapping `threshold` reads earlier writes in row order. Clipping
  clamps negative source and destination origins independently and bounds the
  region to both images. Fractional origins round up and sizes round down.
  [BitmapData threshold probe](../test/harness/probes/BitmapThresholdProbe.hx)
- [x] `getColorBoundsRect` forces opaque alpha for opaque bitmap comparisons.
  The `display/advanced` fixture checks a transparent bitmap with an
  alpha-only mask and RGB bits outside that mask. The `display/bitmap-data`
  fixture checks matched, inverted, and empty bounds.

### Procedural pixels and texture invalidation

- [x] `noise` uses the OpenFL one-warm-up LCG and channel sample order.
  The `display/advanced` fixture compares seeded RGB and alpha pixels.
  `display/bitmap-data` also checks grayscale and selected channels.
- [x] `perlinNoise` uses the pinned OpenFL algorithm. The `display/advanced`
  fixture checks exact seeded pixels with stitching, three octaves, and
  the ignored offsets. `display/bitmap-data` checks grayscale, channel
  selection, and the ignored `fractalNoise` flag.
- [x] `getTexture` uploads changed bitmap pixels into the existing Stage3D
  texture. A lookup with the same bitmap revision keeps the GPU contents.
  A `BitmapData` created from a texture retains that texture when queried and
  releases its reference on disposal. [BitmapData texture probe](../test/harness/probes/BitmapStage3DTextureProbe.hx)
- [x] With `openfl_power_of_two`, BitmapData uploads premultiplied pixels
  into transparent power-of-two storage while preserving the texture's
  logical dimensions. The texture probe clears the padded texels on the GPU
  and checks that a new BitmapData revision restores the padding.
- [x] The public native `fromBytes`, `fromBase64` and `fromFile` factories
  round-trip opaque and translucent PNG pixels encoded by `BitmapData`.
  Loading a missing file returns null. The [factory probe](../test/harness/probes/BitmapDataFactoryProbe.hx)
  passes guarded OpenFL HashLink and Flight HashLink and hxcpp.
- [x] Stage3D caches the quad and scale-nine buffers for the context, grid,
  and target dimensions. The public composition smoke verifies quad and
  scale-nine buffer sizes, reuse, and a pixel drawn from the uploaded grid.
- [x] Lime's `CairoImageSurface` can copy premultiplied Flight bitmap pixels
  into native-endian ARGB32. `CairoStorageProbe` checks the format, byte order,
  and surface lifetime.
- [x] With lime-flight, `BitmapData.getSurface` returns one retained,
  writable Cairo ARGB32 surface with a tight stride. Writes on either side
  are visible to the other after a flush, when Cairo reads the surface, and
  before a texture upload. [CairoSharedSurfaceProbe](../test/harness/probes/CairoSharedSurfaceProbe.hx)
  matches guarded OpenFL 9.5.2 with Lime 8.3.2 HashLink value for value, on
  Flight HashLink and hxcpp. [BitmapData stage geometry notes](flight-gaps.md#original-context3d-public-surface-audit)
- [x] `paletteMap` sums full 32-bit ARGB table entries before writing pixels.
  The `display/bitmap-data` reference fixture checks a carry from blue into red.
- [x] OpenFL 9.5.2 validates the supplied `BitmapData.applyFilter` source and
  samples the destination bitmap. openfl-flight follows Flash and filters the
  source; the changed `filters/properties` paths are recorded Flash
  divergences. [Filter sampling and modes](flight-gaps.md#flash-bitmapdata-filter-sampling-and-modes)
- [x] Guarded OpenFL 9.5.2 pixels cover a clipped and offset CPU blur, inner
  bevel, inner and outer glow, glow knockout, and an offset drop shadow with
  and without source visibility. The reference gives the same pixels for the
  three glow variants and for both shadow variants in this fixture. Native
  `fillRect` uses Lime's rounding for partially transparent colors so the
  filter input and output both match.
- [x] The native CPU blur probe compares full-image and region offsets at
  quality 1, 2, and 3. All 21 guarded OpenFL 9.5.2 captures match, including
  each clipped edge and a one-column source region.
- [x] PNG and JPEG are the portable encoders in OpenFL 9.5.2 and Flight. The
  Flash `JPEGXREncoderOptions` type is mentioned in the reference API docs.
- [x] CPU `applyFilter` composes the Flash bevel types and the inner,
  knockout and hidden-object glow and shadow modes through the display list's
  CPU passes. `CpuFilterEdgeProbe` checks them analytically on HashLink,
  hxcpp and Chromium.
- [x] Convolution follows Flash for `applyFilter` and the native and browser
  display lists: an arbitrary `matrixX` by `matrixY` kernel and bias in channel
  units. `ConvolutionFlashProbe` checks exact bytes on HashLink, hxcpp and
  Chromium. [Convolution](flight-gaps.md#flash-convolution-kernel-and-bias)
- [x] The Winit WGPU and SDL GL display lists run Flight's convolution effect.
  The WGPU `preserveAlpha` pass matches GL through a neutral Flight patch.
  `check-native-convolution.sh` compares the presented pixels of
  `ConvolutionFlashProbe --screen` exactly on SDL and Winit.
- [x] Flash kernels up to 15x15 run on every GPU display list. Neutral Flight
  patches give GL a `vec4[57]` weight array and give WGPU an r32float kernel
  texture for kernels above 49 weights. `ConvolutionFlashProbe` checks 9x9 and
  15x15 exactly on HashLink, hxcpp, Chromium and the SDL and Winit screens.

## `SimpleButton`

- [x] Defaults are `enabled = true`, `trackAsMenu = false`, and
  `useHandCursor = true`; absent up/hit states become empty `DisplayObject`
  instances while over/down may remain null. Current state initially points to
  up state.
- [x] Only the current visual state contributes bounds and rendering. State
  objects are render children rather than public display-list children; making
  one current detaches it from any ordinary parent, propagates stage state, and
  replaces the prior Flight visual.
- [x] Native Cairo draws the current visual under the button's mask before
  dispatching the button's render callback. `NativeCairoSimpleButtonProbe`
  checks callback order and clipping on Stage and in `BitmapData.draw`, plus
  software window redraws after an in-place edit, move or state replacement.
- [x] `NativeCairoCachedButtonProbe` checks SimpleButton's own cache, supported
  filters, clipping, callback order, and cache refresh after its active state
  changes. It covers both native windows and `BitmapData.draw`.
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
- [x] `display/advanced` checks the Stage target for a disabled button, a
  button used as a mask with a null hit state, and both sides of the button's
  own mask. It also checks that a detached explicit hit state targets the button.
- [ ] **Owner builder.** Explicit and null-state edge cases still differ on
  guarded Linux OpenFL 9.5.2. A button used as a mask can receive presses
  with an explicit Sprite hit state in stock. A null hit state with Shape
  artwork can fall through to the next interactive target in stock. The
  adapter rejects the masked button and uses the current Shape for a null
  hit state. Adobe Flash behavior for both cases is unverified.
- [x] `enabled` and `useHandCursor` are plain fields that the Stage reads
  during cursor updates. The browser smoke verifies reflective writes while
  the pointer is stationary, along with `Mouse.hide()` and `Mouse.show()`.
- [x] With `trackAsMenu`, dragging from an enabled button to another enabled
  entry selects its down state and releasing clicks that entry. The browser
  smoke verifies this alongside ordinary release-outside behavior.
- [x] `soundTransform` is defensively copied on set/get, matching the portable
  OpenFL 9.5.2 class. State transition audio belongs to SWF button sounds on
  Flash. The portable compatibility fixture checks both copies.
- [x] The [public Stage touch probe](../test/flight-app/PublicStageTouchProbe.hx)
  checks a single physical hover, down, up, click and out sequence on Chromium,
  SDL and Winit. Each listener sees the button target and the new visual state.

## `LoaderInfo` and SWF sandbox behavior

- [x] Portable image loading matches 9.5.2 by leaving SWF sandbox bridges
  unsupported. The executable OpenFL 9.5.2 npm runtime
  `lib/_gen/openfl/display/LoaderInfo.js` supplies image-load defaults and
  contains no sandbox bridge logic. Browser SWFLite bundle loading is covered
  by NyanCat and UsingSWFAssets in the [Flight app gate](../test/flight-app/gate.sh).

## Renderer-owned side effects noted, not adopted

OpenFL's renderer state changes define when display mutations become visible
to callbacks and when a raster or texture needs to be refreshed.

- [x] GPU submission uses Flight scene nodes for display properties, shapes,
  textures, labels, and child order. Native Cairo walks the OpenFL display
  list to rasterize a software frame and presents it through Flight.
  [Cairo stage frame](../src/openfl/display/_internal/FlightCairoStageFrame.hx)
- [x] Stage separates pending display updates from `Event.RENDER` requests.
  Graphics acknowledges the corresponding software or hardware flag after
  consuming the revision.
- [x] In native Cairo, the moved Shape's parent stays dirty during the
  Shape's `RENDER_CAIRO` callback and clears before the next sibling draws,
  matching guarded OpenFL 9.5.2. A callback edit can schedule another frame.
  [Cairo dirtiness probe](../test/display-smoke/src/NativeCairoRenderDirtyProbe.hx)
- [x] Retained caches reuse the rendered subtree and apply current mask and
  scroll clips. The [browser cache probe](../test/flight-app/NestedBitmapCacheWebSmoke.hx)
  and [bitmap mask capture](../test/harness/probes/BitmapMaskCaptureProbe.hx)
  check cache reuse, invalidation and clipped pixels on Stage and offscreen.
- [x] Bitmap renderers remember an observed image version before refreshing
  pixels. Flight owns the analogous source-version cache: adapter mutations
  increment `Bitmap.version`, and Flight's GL texture cache compares that value
  before upload.
- [x] The browser Canvas and DOM alternate renderers acknowledge Graphics
  software drawing. DOM also acknowledges its applied transform. The public
  alternate renderer probes compare pixels and check a repositioned DOM
  shape's CSS transform and dirty flags.

## Highest-value fixture gaps

- [x] `display/advanced` checks ordinary property and Graphics mutations,
  reinvalidation from a `RENDER` listener, and a single event instance for
  every listener within each broadcast.
- [x] The [lifecycle mutation fixture](../test/fixtures/integration/display-lifecycle-mutation.json)
  records focused-child removal, descendant removal cancellation and
  identity, and `setChildIndex(child, numChildren)`.
- [x] The `display/advanced` fixture covers reversed alpha-only `compare`,
  overlapping `copyPixels`, alpha-mask intersection and color-bounds alpha
  normalization. The copy pixels probe adds displaced source and destination
  regions and masks.
- [x] The `display/advanced` fixture compares seeded `noise` and
  `perlinNoise` pixels and mutation of a retained bitmap-fill matrix after
  `Graphics.copyFrom`.
- [x] The public Stage probes cover roll order, synthesized clicks, focus
  cancellation, bounded dragging, and drop targeting. On Chromium, SDL, and
  Winit, physical input verifies SimpleButton state inside hover, press,
  release, and click listeners and checks each event arrives once. The
  browser Stage probe additionally checks double-click and release-outside.
