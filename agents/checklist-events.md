# Events and display dispatch behavioral checklist

Audited against the OpenFL 9.5.2 sources in `openfl/events`,
`DisplayObject.hx`, `DisplayObjectContainer.hx`, `InteractiveObject.hx`, and
`Stage.hx`. Status describes the current openfl-flight implementation, not the
public documentation alone.

- `[x]` handled by the current adapter
- `[ ]` An open adapter task with an assigned owner.

The main distinction is between programmatic `DisplayObject.dispatchEvent()`
and native input routed by `Stage`. OpenFL uses related but observably different
routers for those paths. The current core programmatic router is close to the
9.5.2 source. Public Stage now receives native host input, with the edge cases below still open.

## 1. EventDispatcher core

### Listener registration and removal

- [x] Listener identity is `(type, callback, useCapture)`. Adding the same
  identity twice is a no-op, even when the second call supplies a different
  priority or weak-reference flag.
- [x] Capture and non-capture registrations are distinct. The same callback may
  be registered once for each, and removal must use the matching
  `useCapture` value.
- [x] Priority is descending signed `Int`; equal-priority listeners retain
  insertion order. Changing priority requires remove then add.
- [x] Capture listeners run only in `CAPTURING_PHASE`; they do not run on the
  target. Non-capture listeners run at the target and during bubbling. A plain
  `EventDispatcher` dispatch starts at `AT_TARGET`, so its capture listeners do
  not run.
- [x] Adding or removing a null listener is a no-op.
- [x] `removeEventListener` ignores priority and removes at most the one
  registration matching callback plus capture flag. Removing the final listener
  also removes the type bucket.
- [x] `hasEventListener` is local and true for either capture or non-capture
  registrations.
- [x] Weak callbacks are weak only on JS/HTML5 when JavaScript `WeakRef` exists.
  Other non-Flash targets retain a strong callback. A collected callback is
  removed lazily while dispatching; before that cleanup the type bucket can
  still make `hasEventListener` true.
- [x] `willTrigger(type)` checks the dispatcher's local listeners. The guarded
  `events/dispatcher-capture` fixture verifies DisplayObject ancestry,
  aggregate targets, and local listeners against OpenFL 9.5.2.

### Mutation and reentrancy

- [x] Adding a listener while an iterator for that type is active snapshots the
  active frame first. The new listener is excluded from that phase, but it is
  available to a later phase or a nested dispatch that starts afterward.
- [x] Removing a not-yet-visited listener during dispatch suppresses it in the
  active frame. Removing an already-visited listener adjusts the live iterator
  so the following listener is not skipped. This source behavior disagrees with
  the prose comment that a removed listener still receives the current action.
- [x] A nested dispatch of the same type gets a separate iterator. It observes
  the then-current live registry without corrupting the outer iterator. The
  existing mutation fixture records the sequence `a(abc)c`.
- [x] Duplicate detection still applies during dispatch. Remove then re-add
  creates a new registration at its priority position and does not restore it to
  the active snapshot.
- [x] The dispatcher fixtures check active listener removal, reorder, and
  nested dispatch against OpenFL 9.5.2.

### Targeting, phases, cancellation, and return values

- [x] A generic dispatcher uses its optional aggregate object as `event.target`;
  `event.currentTarget` remains the dispatcher actually invoking the listener.
  Without an aggregate, both are the dispatcher at target phase.
- [x] Programmatic display dispatch snapshots the ancestor chain before capture,
  visits root to immediate parent, visits only non-capture listeners at the
  target, then (when `bubbles`) recurses immediate parent to root.
- [x] Reparenting during capture does not change that capture stack. Bubbling is
  less static: each node caches its immediate parent before invoking its own
  listeners, then calls that cached parent, whose next parent is resolved when
  that node is entered. The adapter follows the same incremental recursion;
  phase-by-phase graph mutation still deserves a fixture.
- [x] Capture occurs even when `bubbles == false`; that flag suppresses only the
  upward bubbling phase.
- [x] `target` is stable for the normal route. `currentTarget` changes only when
  a dispatcher invokes listeners, and `eventPhase` is capture, target, or bubble
  for that invocation. These values are not reset after dispatch.
- [x] `stopPropagation()` lets all listeners on the current node finish and
  prevents the later bubble route. In the programmatic DisplayObject capture
  loop, however, the per-node cancellation result is ignored: later capture
  ancestors and the target still run, after which bubbling is suppressed. This
  is an OpenFL 9.5.2 source quirk captured by the harness.
- [x] `stopImmediatePropagation()` sets both cancellation flags and stops the
  remaining listeners on the current node. The flags persist for the Event
  instance; reusing a stopped Event does not reset them.
- [x] `preventDefault()` changes state only when `cancelable` is true and does
  not stop propagation. A target/capture prevention makes the outer dispatch
  result false.
- [x] A bubble ancestor's `preventDefault()` updates the Event, but the
  DisplayObject bubble recursion ignores the ancestor's return value. The
  original target dispatch can therefore return true even though the Event is
  default-prevented afterward. The dispatcher capture fixture exercises this case.
- [x] Public redispatch does not clone an already-targeted Event despite the API
  documentation. Both generic and DisplayObject dispatch overwrite `target` and
  reuse the same instance; cancellation/default state also carries into the new
  dispatch. `events/redispatch` records this decision.
- [x] Programmatically dispatching a MouseEvent or TouchEvent from a
  DisplayObject recomputes `stageX`/`stageY` from that object's local coordinates
  before routing.
- [x] Dispatching null fails on EventDispatcher and DisplayObject. The
  advanced event fixture exercises both public entry points.
- [x] With Stage uncaught-error handling enabled, listener failures reach the
  document's `LoaderInfo.uncaughtErrorEvents`. A canceled error lets the
  original dispatch continue and a failure from an uncaught-error listener
  does not start another error event. `PublicStageWebSmoke` verifies both
  paths and propagates the original error when error handling is disabled.

### Native Stage router difference

- [x] Public host pointer and keyboard input uses the root-to-target Stage stack.
  `PublicStageTouchProbe` checks target identity, touch capture/target/bubble,
  stopping a raw mouse event during capture, and keyboard capture and bubbling
  on Chromium, SDL, and Winit.

## 2. Mouse event dispatch

### Hit testing and target selection

- [x] OpenFL walks child arrays from highest index to zero, so visually frontmost
  children are considered first. The adapter's `getObjectsUnderPoint` collection
  also descends from highest index and returns front-to-back results.
- [x] Basic `mouseEnabled`/`mouseChildren` targeting is represented: a disabled
  leaf can fall back to an enabled ancestor, and `mouseChildren == false` makes
  the enabled container the target. If both container flags disable interaction,
  the hit falls through. The cross-package display/events fixture covers the
  expected flag combinations, although it does not invoke the native Stage
  handler itself.
- [x] Stage resolves the target in a single front-to-back walk. It honors masks,
  scroll rectangles, disabled branches, and invisible Sprite hit areas.
  [PublicStageTouchProbe](../test/flight-app/PublicStageTouchProbe.hx) exercises
  their overlap with real pointer input on Chromium, SDL, and Winit.
- [x] If no interactive display object is hit, Stage is the fallback target and
  the stack is `[stage]`.
- [x] Stage transforms window coordinates through its inverse display matrix
  before hit testing. `PublicStageWebSmoke` checks hit selection and target-local
  coordinates with `SHOW_ALL` and `BOTTOM_RIGHT` alignment.

### Raw mouse fields and route

- [x] For a raw Stage mouse event, `localX`/`localY` are computed once in the
  selected target's coordinate space. They remain target-local while ancestors
  receive the event; `currentTarget` does not cause coordinate recomputation.
- [x] Flight browser events deliver Stage and local coordinates, primary
  `buttonDown`, and the originating modifier keys. `PublicStageWebSmoke`
  checks a pending Shift movement flushed by an Alt mouse-down.
- [x] Relative movement does not publish a separate Stage event, matching
  OpenFL 9.5.2's no-op Stage relative-motion handler. The native host hook
  consumes the relative action without dispatching it, and
  `PublicStageTouchProbe` covers the absolute move on SDL and Winit.
- [x] Stage wheel listeners can cancel the originating host action with
  `preventDefault()`. Lime cancels its signal and the Flight web adapter
  cancels the DOM wheel event. `PublicStageWebSmoke` verifies canceled and
  uncanceled DOM wheel events, coordinates, and signed deltas.

### Click and double-click synthesis

- [x] Stage tracks each button's down target. It synthesizes the corresponding
  click on release over that target and sends `RELEASE_OUTSIDE` to the original
  left-button target on release elsewhere. `PublicStageWebSmoke` interleaves the
  three buttons across two targets.
- [x] Stage synthesizes left double-click for the same enabled target when
  the clicks are less than 500 ms apart, then clears the accumulated click.
  `PublicStageWebSmoke` checks two clicks on one target, target changes, and
  disabled targets.
- [x] Raw down/up events use the window's per-button click count on all Flight
  hosts. Synthesized clicks retain a count of zero. The physical input probe
  checks the counts across a cross-target release and two rapid clicks.
- [x] The public probe checks movement before hover transitions and raw
  releases before any synthesized click on Chromium, SDL, and Winit.

### Over/out and roll transitions

- [x] On a target change, Stage dispatches bubbling `MOUSE_OUT` on the old path,
  non-bubbling `ROLL_OUT` to departed members, non-bubbling `ROLL_OVER` to new
  members, then bubbling `MOUSE_OVER` on the new path. The browser smoke checks
  the order on a movement between branches and verifies direct ancestor targets.
- [x] Generated over/out events leave `relatedObject` null. Roll coordinates
  remain in the old or new leaf's space when the event targets an ancestor.
  The public probe uses separately translated branches to check both cases.
- [x] Stage rechecks its hover target on pending mouse processing. The browser
  smoke hides the hovered Sprite and observes `MOUSE_OUT` at the same pointer
  position with a null `relatedObject`.

## 3. Keyboard and text input dispatch

- [x] OpenFL targets keyboard input at `Stage.focus` when non-null and at Stage
  otherwise. There is no separate `focusManager` field in the 9.5.2 Stage
  source. The adapter uses the same focus-or-Stage choice.
- [x] `KEY_DOWN` and `KEY_UP` are constructed with `bubbles == true` and
  `cancelable == true` in this source, despite an adjacent source comment about
  Flash Player events. Character code, converted key code, and key location are
  derived before routing.
- [x] Stage folds Control and Command into `ctrlKey` on macOS and preserves
  the separate flags. Both desktop hosts convert Flight key codes to
  OpenFL values before routing. The public probe uses real Ctrl shortcuts
  and capture and bubble listeners on Chromium, SDL, and Winit.
- [x] `PublicStageTouchProbe` verifies cancellation reaches DOM key-down and
  key-up. On SDL and Winit it verifies canceled key-down suppresses TextField
  insertion and key-up reaches a cancelable Stage route.
- [x] A focused Sprite with `buttonMode` and `focusRect` synthesizes a click
  before the Space or Enter key-up. The public probe asserts the order for
  Space on Chromium, SDL, and Winit.
- [x] Stage dispatches the matching `COPY`, `CUT`, `PASTE`, or `SELECT_ALL`
  event for unprevented Ctrl/Command shortcuts on focused non-TextField
  objects. The public probe checks bubbling/cancelable COPY and suppression
  of CUT after a capture listener prevents key-down.
- [x] Browser and native Stage send the original committed string through capture and bubbling
  before TextField applies `restrict` and `maxChars`. Canceling `TEXT_INPUT` prevents the edit
  and `CHANGE`. An accepted commit dispatches bubbling `CHANGE` even when the text is unchanged.
  The guarded Stage probe checks selection replacement, listener-driven focus changes, and
  delivery to Stage with no focused object. The public probes also drive browser and desktop input.
  [TextFieldCommitProbe](../test/flight-app/TextFieldCommitProbe.hx),
  [PublicTextWebSmoke](../test/flight-app/PublicTextWebSmoke.hx) and
  [PublicDesktopTextProbe](../test/flight-app/PublicDesktopTextProbe.hx).

## 4. Focus and tab behavior

- [x] Programmatically changing `Stage.focus` dispatches
  `FOCUS_OUT` on the old object before `FOCUS_IN` on the new object. Both bubble,
  neither is cancelable, and both use the full display route in the normal case.
- [x] The old object's `FOCUS_OUT.relatedObject` is the new focus; the new
  object's `FOCUS_IN.relatedObject` is the old focus. Clearing focus supplies
  null to the old object.
- [x] Stage uses its strict input stack for focus events. The
  [advanced event fixture](../test/fixtures/events/advanced.json) captures
  a capture listener stopping the route before the next ancestor and target.
- [x] Mouse-down offers a bubbling/cancelable `MOUSE_FOCUS_CHANGE` to the old focus
  before applying target focus eligibility. `PublicStageTouchProbe` checks both
  a vetoed and an accepted transition on Chromium, SDL, and Winit.
- [x] Tab offers a bubbling/cancelable `KEY_FOCUS_CHANGE` to the old focus
  with the proposed target and Shift state. The public probe vetoes the first
  transition and accepts the second on Chromium, SDL, and Winit. Chromium's
  underlying Tab events are canceled in both cases.
- [x] Stage collects tab candidates depth-first. The advanced event fixture
  records container order and excludes disabled MovieClip branches and
  children of containers with `tabChildren == false`.
- [x] Explicit tab indices sort the traversal and exclude unspecified indices.
  The advanced event fixture drives Tab and Shift-Tab through the keyboard
  handler, checking sibling fallback, both wrap directions, and retention of
  focus when the current object is the sole indexed candidate.
- [x] `tabIndex` state and validation exist: `-1` means unspecified and values
  below `-1` throw. `tabEnabled` defaults false for a plain InteractiveObject;
  class overrides may opt in.
- [x] Window focus changes broadcast Stage ACTIVATE and DEACTIVATE. Window close
  also broadcasts DEACTIVATE before detaching the document. The public input
  probe verifies activation, deactivation with the Stage window cleared and
  the document still attached, and safe repeated close from the listener.
- [x] Focus-out follows window deactivation. Stage caches the old focus
  and restores it after activation on non-desktop builds. The advanced
  event fixture calls the actual OpenFL 9.5.2 focus handlers. The public
  input probe moves focus away and back on Chromium, SDL, and Winit.

## 5. Frame and render broadcasts

- [x] `ACTIVATE`, `DEACTIVATE`, `ENTER_FRAME`, `FRAME_CONSTRUCTED`, `EXIT_FRAME`,
  and `RENDER` listeners place their DisplayObject into a static type registry;
  removing the final listener removes that object from the registry.
- [x] Broadcast order is registry insertion order (the order objects first gain
  a listener), not display-list walk order. Reordering or reparenting the display
  list does not reorder the registry. Detached objects with `stage == null` are
  eligible too.
- [x] Stage broadcasts one event through the live registry. The advanced
  event fixture captures listener addition and removal during dispatch,
  shared identity, and final target metadata.
- [x] Broadcast events dispatch locally. The advanced event fixture
  verifies ancestor capture listeners are excluded.
- [x] Per rendered frame, source order is `ENTER_FRAME`, then
  `FRAME_CONSTRUCTED`, then `EXIT_FRAME`, followed by the recursive internal
  `__enterFrame(deltaTime)` timeline advance. The adapter uses the same order.
- [x] `invalidate()` coalesces in a Boolean. One `RENDER` broadcast clears it;
  callers must invalidate again for another event.
- [x] `RENDER` precedes the display update. The browser eligibility probe
  loses the real WebGL context and verifies that subsequent frames retain
  the invalidation without a broadcast.
- [x] The Flight browser GL renderer invokes individual
  `RenderEvent.RENDER_OPENGL` callbacks during the object's draw pass.
  `PublicRenderEventWebSmoke` verifies the renderer, concatenated transforms,
  visibility, removal, and the layering of actual pixels.
- [x] Chromium exercises Canvas2D and DOM `RenderEvent` callbacks in the
  alternate render probes.
- [x] SDL invokes `RenderEvent.RENDER_OPENGL` during the native display-list
  pass. `NativeRenderEventProbe` covers the GL context, event metadata,
  visibility, listener removal, and compositing with children and siblings.
- [x] SDL `OpenGLRenderer` can bind and update shaders inside a render callback.
  `NativeRenderShaderProbe` compares a repeated bitmap with a custom tint,
  inherited color, half alpha, and viewport reset against OpenFL 9.5.2.
- [x] SDL delivers cached and filtered render callbacks inside cache draws and
  delivers the cache owner's callback after compositing. The guarded
  `NativeCachedRenderEventProbe` checks reuse, repaint, translation, callback
  order, offscreen projections, and pixels passed through a filter.
- [x] Browser WebGL dispatches the cached and filtered draw callbacks from
  the active framebuffer in the same order. Chromium runs the same probe
  and checks all 8,192 RGB pixels against the OpenFL 9.5.2 capture.
- [x] Native `BitmapData.draw` dispatches Cairo callbacks for bitmap-only
  display lists. `NativeCairoBitmapDrawProbe` checks owner and child order,
  event transforms, smoothing, clipping and 360 pixels for OVER and CLEAR.
- [x] The same probe with `--graphics` adds filled Sprite and Shape
  Graphics, and compares the Shape callback and 360 composited pixels.
- [x] The `--scroll` variant adds scroll rectangles on the source Sprite and
  its child Shape. It verifies their callback matrices, nested clips and
  all 360 composited pixels.
- [x] The `--mask` variant adds a detached rounded mask and a curved mask
  within the display list. It checks that each mask clips the artwork and
  Cairo callbacks, preserves scrolled event matrices, and stays out of the
  callback sequence.
- [x] The `--color` variant verifies callbacks on the color-transform
  intermediate, the explicit multiply blend, and transparent clear pixels.
  It also runs with `--scroll` or `--mask` to compare the combined operations.
- [x] Native software windows dispatch `RenderEvent.RENDER_CAIRO` for Bitmap,
  Graphics, SimpleButton and Tilemap display lists. The Cairo Stage probes
  compare callback matrices and pixels with OpenFL 9.5.2.
- [x] `NativeCairoTileColorProbe` checks that inherited tile tint and alpha
  preserve Cairo callbacks on Stage and in BitmapData draws. It covers tile
  sampling, the color flag, and live group color edits.
- [x] Native Cairo draws TextField through Flight's text canvas and dispatches
  callbacks in mixed display lists. `NativeCairoTextFieldProbe` checks field
  bounds, clipping, mixed formatting, selection and callback order.
- [x] `NativeCairoInactiveContentProbe` checks that a frameless Video, plain
  display objects, an empty shader filter, a base BitmapFilter, and a malformed
  color matrix preserve the surrounding Cairo callbacks. The Stage probe also
  checks nested redraws after live matrix edits.
- [x] `NativeCairoShaderProbe` checks software Stage and `BitmapData.draw`
  callbacks and guarded OpenFL 9.5.2 pixels with a display-object shader, a
  ShaderFilter, and shaders on tiles and tile groups. Cairo draws the
  underlying artwork and applies the probe's color matrix.
- [x] `StaticTextDisplayProbe` compares authored glyph outlines in
  `BitmapData.draw` and checks the software Stage callback and pixels against
  guarded OpenFL 9.5.2. The same outlines render and clip as masks on SDL,
  Winit and Chromium. The guarded mask capture supplies the outlines through
  a Shape because the reference HashLink renderer throws on the StaticText cast.
- [x] [NativeCairoClipBlendProbe](../test/display-smoke/src/NativeCairoClipBlendProbe.hx)
  checks multiply blending after a container's scroll rectangle or mask on
  the software Stage and in `BitmapData.draw`. Guarded OpenFL 9.5.2 supplies
  the expected frame with equivalent clips applied to the individual shapes.
- [x] [NativeCairoSharedButtonProbe](../test/display-smoke/src/NativeCairoSharedButtonProbe.hx)
  checks Cairo callback order, render matrices, and pixels when SimpleButtons
  share a state and when that state also appears in a Sprite's display list.
  Software Stage frames and `BitmapData.draw` match guarded OpenFL 9.5.2.
- [x] Native Cairo draws the bitmap, vector, container, button, tile and text
  types covered by the software Stage and `BitmapData.draw` probes above.
  Mixed trees retain Cairo callbacks with built-in effects, custom CPU
  filters and objects without software artwork.
  [NativeCairoCustomFilterProbe](../test/display-smoke/src/NativeCairoCustomFilterProbe.hx)
  checks direct bitmap filtering, callback pixels and redraw after an in-place
  change within nested caches. The guarded reference reassigns the filter
  to refresh its enclosing cache.

## 6. Display-list lifecycle events

- [x] Adding a child sets `parent` and, when connecting a detached subtree to a
  Stage, sets the Stage reference before any event. It then dispatches bubbling
  `ADDED` on the root child, followed by non-bubbling `ADDED_TO_STAGE` on that
  child.
- [x] `ADDED` participates in capture, target, and bubble routing.
  `ADDED_TO_STAGE` has `bubbles == false`, but its explicit display dispatch
  still runs capture before the target.
- [x] `ADDED_TO_STAGE` then visits descendants depth-first in child-index order,
  dispatching a target event on each descendant before recursing into its
  children. A detached subtree receives no `ADDED_TO_STAGE` until connected to
  Stage.
- [x] Removal first dispatches bubbling `REMOVED` while `parent` and `stage`
  still point to the old tree. If staged, it then dispatches
  `REMOVED_FROM_STAGE` on the root and descendants while those references are
  still intact; Stage and parent references are cleared only afterward.
- [x] Reparenting through `addChild` first invokes the old parent's full removal
  sequence. Even a move between two containers on the same Stage therefore
  produces `REMOVED`, `REMOVED_FROM_STAGE`, `ADDED`, and `ADDED_TO_STAGE` in
  that order. Reindexing a child already in the same parent produces none of
  these events.
- [x] Recursive stage lifecycle dispatch reuses one Event while assigning
  a new target to each child. The [OpenFL 9.5.2 fixture](../test/fixtures/integration/display-lifecycle-mutation.json)
  compares shared identity, final target/currentTarget, and stop propagation
  on a noncancelable removal event.
- [x] The lifecycle mutation fixture captures insertion, sibling removal, and
  reparenting during ADDED_TO_STAGE, plus sibling reordering during
  REMOVED_FROM_STAGE. The adapter matches the reference visit order.
- [x] The lifecycle mutation fixture confirms direct removal sends FOCUS_OUT
  before REMOVED_FROM_STAGE. Removing a subtree retains focus on its
  descendant after all stage references clear, matching OpenFL 9.5.2.

## 7. Event.clone() contract

### Cross-cutting rules

- [x] The adapter's event subclass clone bodies match the OpenFL 9.5.2 source;
  `RenderEvent` uses an equivalent public-field ColorTransform copy instead of
  the upstream private helper.
- [x] Contrary to the common expectation that dispatch metadata is cleared,
  OpenFL 9.5.2 `Event.clone()` explicitly copies `target`, `currentTarget`, and
  `eventPhase`. Most subclass overrides do the same. Public redispatch then
  overwrites target/currentTarget as listeners are invoked.
- [x] The base Event and subclass fixtures clone events after an actual
  display-list dispatch. The [clone inventory](../test/fixtures/events/clone-inventory.json)
  records target, currentTarget, and phase for preserving and omitting subclasses.
- [x] Cancellation flags, default-prevented state, and `updateAfterEvent` flags
  are not copied; the clone keeps fresh constructor/default internal state.
- [x] In the non-pooled eval capture, an untouched Event's internal
  default-prevented flag can remain null rather than an explicit false; the
  existing propagation fixture records that source edge and the adapter matches.
- [x] Payload copies are generally shallow: arrays, ByteArrays, Rectangles,
  devices, sockets, and dynamic objects are passed by reference. `RenderEvent`
  is the notable deep-copy case for its matrix and color transform.
- [x] Six direct-return overrides omit dispatch metadata:
  `DNSResolverEvent`, `DatagramSocketDataEvent`, `DeviceRotationEvent`,
  `GeolocationEvent`, `ScreenMouseEvent`, and `ServerSocketConnectEvent`.
  Their payload is copied, but the
  new event starts with null target/currentTarget and `AT_TARGET` phase.
- [x] `FileListEvent`, `InvokeEvent`, and `OutputProgressEvent` do not override
  clone at all. Inherited `Event.clone()` returns a base `Event`, so their
  concrete type and subclass payload are lost. The adapter preserves this
  upstream source behavior.
- [x] `RenderEvent.clone()` assumes non-null `objectMatrix` and
  `objectColorTransform`; cloning a default-constructed instance fails while
  dereferencing them. The adapter has the same edge behavior.

### Clone inventory

Every row below is source-matched (`[x]`). “Metadata” means
`target`/`currentTarget`/`eventPhase`; base fields `type`, `bubbles`, and
`cancelable` are copied unless noted.

| Status | Class | Subclass payload copied | Metadata / notable omissions |
| --- | --- | --- | --- |
| [x] | `Event` | none | copied |
| [x] | `AccelerometerEvent` | timestamp, acceleration X/Y/Z | copied |
| [x] | `ActivityEvent` | activating | copied |
| [x] | `AsyncErrorEvent` | text, error | copied |
| [x] | `ContextMenuEvent` | mouseTarget, contextMenuOwner | copied |
| [x] | `DNSResolverEvent` | host, resourceRecords | omitted |
| [x] | `DataEvent` | data | copied |
| [x] | `DatagramSocketDataEvent` | source/destination addresses and ports, data | omitted |
| [x] | `DeviceRotationEvent` | timestamp, roll, pitch, yaw, quaternion | omitted |
| [x] | `ErrorEvent` | text, errorID | copied |
| [x] | `FileListEvent` | none: inherited clone loses `files` and subtype | copied by base clone |
| [x] | `FocusEvent` | relatedObject, shiftKey, keyCode | copied |
| [x] | `FullScreenEvent` | fullScreen, interactive | copied |
| [x] | `GameInputEvent` | device | copied |
| [x] | `GeolocationEvent` | latitude, longitude, altitude, accuracies, speed, heading, timestamp | omitted |
| [x] | `HTTPStatusEvent` | status, redirected | copied; responseURL and responseHeaders are not copied |
| [x] | `IOErrorEvent` | text, errorID | copied |
| [x] | `InvokeEvent` | none: inherited clone loses currentDirectory, arguments, reason, and subtype | copied by base clone |
| [x] | `KeyboardEvent` | charCode, keyCode, keyLocation, ctrl/alt/shift/control/command | copied |
| [x] | `MouseEvent` | local coordinates, relatedObject, modifiers, buttonDown, delta, clickCount | copied; stageX/stageY, inaccessible flag, and update flag are not copied |
| [x] | `NativeProcessExitEvent` | exitCode | copied |
| [x] | `NativeWindowBoundsEvent` | beforeBounds, afterBounds | copied; Rectangle references are shallow |
| [x] | `NativeWindowDisplayStateEvent` | beforeDisplayState, afterDisplayState | copied |
| [x] | `NetStatusEvent` | info | copied; dynamic info is shallow |
| [x] | `OutputProgressEvent` | none: inherited clone loses bytesPending, bytesTotal, and subtype | copied by base clone |
| [x] | `PermissionEvent` | status | copied |
| [x] | `ProgressEvent` | bytesLoaded, bytesTotal | copied |
| [x] | `RenderEvent` | objectMatrix, objectColorTransform, allowSmoothing | copied; matrix/color are deep, renderer and update flag are not copied |
| [x] | `SampleDataEvent` | data, position | copied; ByteArray is shallow |
| [x] | `ScreenMouseEvent` | screen coordinates, modifiers, buttonDown | omitted |
| [x] | `SecurityErrorEvent` | text, errorID | copied |
| [x] | `ServerSocketConnectEvent` | socket | omitted |
| [x] | `StageOrientationEvent` | beforeOrientation, afterOrientation | copied |
| [x] | `TextEvent` | text | copied |
| [x] | `TimerEvent` | no subclass payload | copied |
| [x] | `TouchEvent` | touch ID/primary flag, local coordinates, size, pressure, relatedObject, modifiers | copied; stageX/stageY and update flag are not copied |
| [x] | `UncaughtErrorEvent` | error | copied |
| [x] | `VideoTextureEvent` | status, colorSpace | copied |

## 8. Priority captures and implementation order

- [x] Existing harness coverage is strong for local registration, priorities,
  capture/target/bubble phases, cancellation, mutation/reentrancy, redispatch,
  basic focus changes, lifecycle events, and subclass construction/cloning.
- [x] The public Stage browser and touch probes cover overlapping branches,
  masks, hit areas, modifiers, release-outside and double-click, hover
  ordering, and focus vetoes.
- [x] The advanced event fixture measures registration order, mutations,
  capture exclusion, shared identity, and delivery to detached objects.
- [x] The lifecycle mutation fixture covers insertion, removal, and
  reparenting during recursive stage events, including focus inside a
  removed subtree.
- [x] Post-dispatch clone fixtures cover Event, subclasses with and without
  clone overrides, and fields omitted by HTTPStatusEvent, MouseEvent, and
  TouchEvent.
- [x] `NativeDesktopPointerSmoke` covers real pointer motion, button transitions,
  and wheel events across SDL and Winit on HashLink and hxcpp.
- [x] Public native Stage receives host coordinates, resize and a real X11 click on SDL and Winit.
  The remaining hover and complex targeting cases are listed above. Evidence —
  [PublicDesktopStageProbe](../test/flight-app/PublicDesktopStageProbe.hx) and the [Flight app
  gate](../test/flight-app/gate.sh).
