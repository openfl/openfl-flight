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
- [ ] **Owner builder2.** OpenFL 9.5.2 source implements `willTrigger(type)` as local
  `hasEventListener(type)`, despite documentation promising an ancestor search. The adapter
  deliberately searches DisplayObject ancestors (and an aggregate DisplayObject target), as recorded
  by `events/dispatcher-capture`. This is a documented project decision, not strict source parity,
  and should not be described as the upstream implementation.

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
- [ ] **Owner builder2.** Preserve listener mutation and reentrancy semantics when changing the
  dispatch iterator. The adapter owns the per-emission iteration state.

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
  default-prevented afterward. This source trap still needs a dedicated fixture.
- [x] Public redispatch does not clone an already-targeted Event despite the API
  documentation. Both generic and DisplayObject dispatch overwrite `target` and
  reuse the same instance; cancellation/default state also carries into the new
  dispatch. `events/redispatch` records this decision.
- [x] Programmatically dispatching a MouseEvent or TouchEvent from a
  DisplayObject recomputes `stageX`/`stageY` from that object's local coordinates
  before routing.
- [ ] **Owner builder2.** `DisplayObject.dispatchEvent(null)` returns false in the adapter, while
  the 9.5.2 source dereferences null and fails. Generic `EventDispatcher` still fails before its
  private null guard. Null-event behavior needs an explicit compatibility capture if it matters.
- [x] With Stage uncaught-error handling enabled, listener failures reach the
  document's `LoaderInfo.uncaughtErrorEvents`. A canceled error lets the
  original dispatch continue and a failure from an uncaught-error listener
  does not start another error event. `PublicStageWebSmoke` verifies both
  paths and propagates the original error when error handling is disabled.

### Native Stage router difference

- [ ] **Owner builder2.** OpenFL's `Stage.__dispatchStack` uses a stack ordered root through target,
  assigns `target` from the last element, and checks propagation cancellation between every capture
  and bubble node. The adapter has no equivalent Stage router.
- [ ] **Owner builder2.** Current native mouse and keyboard handlers call
  `target.dispatchEvent(event)` instead. That selects the programmatic router, including its
  capture-cancellation quirk, rather than the stricter `Stage.__dispatchStack` behavior.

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
- [ ] **Owner builder2.** OpenFL performs those checks during one recursive hit walk, including
  masks, scroll rectangles, Sprite `hitArea`, visibility, and non-interactive descendants. The
  adapter first calls `getObjectsUnderPoint` and resolves flags afterward; its collection bypasses
  parts of the OpenFL interactive hit path. Nested masks/hit areas and overlapping disabled branches
  need captures.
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
- [ ] **Owner builder2.** Relative motion still needs public Stage wiring. Wheel, move coalescing,
  cursor resolution, context-menu cancellation and release outside have browser smoke coverage.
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
- [ ] **Owner builder2.** On Lime 8.1+, raw down/up events may receive `window.clickCount`;
  synthesized click/double-click events in this source are created with `clickCount == 0`. The
  adapter has no corresponding raw count.
- [ ] **Owner builder2.** OpenFL dispatch order is the original down/up/move event first, then any
  synthesized click, then hover-transition events. This sequencing is absent.

### Over/out and roll transitions

- [x] On a target change, Stage dispatches bubbling `MOUSE_OUT` on the old path,
  non-bubbling `ROLL_OUT` to departed members, non-bubbling `ROLL_OVER` to new
  members, then bubbling `MOUSE_OVER` on the new path. The browser smoke checks
  the order on a movement between branches and verifies direct ancestor targets.
- [ ] **Owner builder2.** Generated over/out events leave `relatedObject` null in the 9.5.2 source.
  Roll-event `localX`/`localY` are computed in the old/new leaf target's space even when the roll
  event targets an ancestor. These surprising details need fixtures before a future bridge is
  implemented.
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
- [ ] **Owner builder2.** The adapter does not reproduce OpenFL's macOS control/command folding and
  routes through public DisplayObject dispatch rather than the Stage stack.
- [ ] **Owner builder2.** Verify host-level key-down and key-up default cancellation, including
  browser events and native SDL/Winit. Text insertion cancellation has separate coverage.
- [ ] **Owner builder2.** On `KEY_UP`, Space or Enter synthesizes a mouse `CLICK` for a focused
  Sprite when `buttonMode` is true and `focusRect == true`. The adapter omits this keyboard
  activation path.
- [ ] **Owner builder2.** After an unprevented `KEY_DOWN`, OpenFL generates bubbling/cancelable
  `COPY`, `CUT`, `PASTE`, or `SELECT_ALL` events for the matching Ctrl/Command shortcut on a focused
  non-TextField. The adapter omits these events.
- [x] Separate host text input reaches focused TextField on browser and native Stage. Bubbling
  listeners can cancel insertion. Evidence —
  [PublicTextWebSmoke](../test/flight-app/PublicTextWebSmoke.hx) and
  [PublicDesktopTextProbe](../test/flight-app/PublicDesktopTextProbe.hx).

## 4. Focus and tab behavior

- [x] Programmatically changing `Stage.focus` dispatches
  `FOCUS_OUT` on the old object before `FOCUS_IN` on the new object. Both bubble,
  neither is cancelable, and both use the full display route in the normal case.
- [x] The old object's `FOCUS_OUT.relatedObject` is the new focus; the new
  object's `FOCUS_IN.relatedObject` is the old focus. Clearing focus supplies
  null to the old object.
- [ ] **Owner builder2.** OpenFL routes those focus events through `Stage.__dispatchStack`; the
  adapter calls public `dispatchEvent`. Listener order is the same without cancellation, but
  capture-phase stop behavior differs as described above.
- [ ] **Owner builder2.** Mouse-down focus changes first send a bubbling/cancelable
  `MOUSE_FOCUS_CHANGE` to the old focus with the proposed target as `relatedObject`. Only if it is
  not prevented does OpenFL apply the target's `mouseEnabled && tabEnabled` focus eligibility.
  Current mouse dispatch never changes focus and omits this veto event.
- [ ] **Owner builder2.** Tab focus changes first send bubbling/cancelable `KEY_FOCUS_CHANGE` on the
  old focus with the proposed next object and Shift state. Preventing it retains focus and cancels
  the platform Tab. This path is absent.
- [ ] **Owner builder2.** OpenFL gathers tab candidates depth-first in child-index order. A
  container contributes itself when `tabEnabled`, then descends only when `tabChildren` is true.
  `MovieClip.enabled == false` suppresses that subtree's candidate logic. Current
  `DisplayObjectContainer` has no recursive `__tabTest`, so Stage's candidate list is effectively
  empty.
- [ ] **Owner builder2.** Candidates are sorted by ascending `tabIndex`. If any nonnegative index
  exists, all `-1` candidates are discarded. Forward/Shift-Tab traversal wraps, tries siblings when
  the current focus is outside the candidate list, and avoids selecting the current object again.
  None of this traversal is present.
- [x] `tabIndex` state and validation exist: `-1` means unspecified and values
  below `-1` throw. `tabEnabled` defaults false for a plain InteractiveObject;
  class overrides may opt in.
- [ ] **Owner builder2.** `ACTIVATE`/`DEACTIVATE` are independent broadcast events, not substitutes
  for object `FOCUS_IN`/`FOCUS_OUT`. OpenFL broadcasts them on window focus in and focus out (and
  deactivates on close/module exit). The adapter registers broadcast listeners but does not wire
  Stage to Window focus/close signals, so automatic activation events do not fire.
- [ ] **Owner builder2.** OpenFL caches focus around mobile/window focus loss and may restore it on
  focus-in. The adapter has no cached-focus state.

## 5. Frame and render broadcasts

- [x] `ACTIVATE`, `DEACTIVATE`, `ENTER_FRAME`, `FRAME_CONSTRUCTED`, `EXIT_FRAME`,
  and `RENDER` listeners place their DisplayObject into a static type registry;
  removing the final listener removes that object from the registry.
- [x] Broadcast order is registry insertion order (the order objects first gain
  a listener), not display-list walk order. Reordering or reparenting the display
  list does not reorder the registry. Detached objects with `stage == null` are
  eligible too.
- [ ] **Owner builder2.** OpenFL iterates the live registry and invokes the private local dispatcher
  with one shared Event. The adapter iterates `dispatchers.copy()`, creates a new Event per object,
  and calls public `dispatchEvent()`. Removal/addition during a broadcast, Event identity/target
  retention, and mutation leakage therefore differ.
- [ ] **Owner builder2.** Calling public dispatch also introduces ancestor capture listeners in the
  adapter. OpenFL's private broadcast dispatch is local-only; broadcast events have neither capture
  nor bubble traversal.
- [x] Per rendered frame, source order is `ENTER_FRAME`, then
  `FRAME_CONSTRUCTED`, then `EXIT_FRAME`, followed by the recursive internal
  `__enterFrame(deltaTime)` timeline advance. The adapter uses the same order.
- [x] `invalidate()` coalesces in a Boolean. One `RENDER` broadcast clears it;
  callers must invalidate again for another event.
- [ ] **Owner builder2.** OpenFL sends `RENDER` immediately before renderer update/draw only when
  the Stage is invalidated and that frame is actually eligible to render. The adapter sends it from
  `__advanceFrame` before render-state preparation, even if preparation later cancels the render.
- [x] The Flight browser GL renderer invokes individual
  `RenderEvent.RENDER_OPENGL` callbacks during the object's draw pass.
  `PublicRenderEventWebSmoke` verifies the renderer, concatenated transforms,
  visibility, removal, and the layering of actual pixels.
- [ ] **Owner builder2.** Connect automatic custom render callbacks to the other renderers.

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
- [ ] **Owner builder2.** OpenFL reuses one Event while recursively dispatching to descendants and
  overwrites its target per direct child. The adapter creates a fresh base Event for every child.
  Event identity, final target/currentTarget, default state, and stop-propagation leakage across
  siblings therefore differ.
- [ ] **Owner builder2.** Both implementations traverse live child arrays and retain precomputed
  add/remove decisions across callbacks. A listener that removes, reparents, or inserts children
  during `ADDED_TO_STAGE`/`REMOVED_FROM_STAGE` can change which later descendants are visited or
  cause the outer operation to continue with stale assumptions. Exact mutation cases need reference
  captures before this behavior is frozen.
- [ ] **Owner builder2.** OpenFL clears Stage focus when the directly removed child owns it before
  finishing `REMOVED_FROM_STAGE`. The adapter removal path does not clear focus. Descendant-focus
  behavior is unclear in the 9.5.2 source and should be captured.

## 7. Event.clone() contract

### Cross-cutting rules

- [x] The adapter's event subclass clone bodies match the OpenFL 9.5.2 source;
  `RenderEvent` uses an equivalent public-field ColorTransform copy instead of
  the upstream private helper.
- [x] Contrary to the common expectation that dispatch metadata is cleared,
  OpenFL 9.5.2 `Event.clone()` explicitly copies `target`, `currentTarget`, and
  `eventPhase`. Most subclass overrides do the same. Public redispatch then
  overwrites target/currentTarget as listeners are invoked.
- [ ] **Owner builder2.** The requested “clone should not preserve target/currentTarget” contract
  conflicts with the inspected 9.5.2 source and current captured MouseEvent behavior. Any policy
  change requires a direct post-dispatch clone fixture; it should not be made from documentation
  alone.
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
- [ ] **Owner builder2.** Extend the existing public Stage input fixtures with overlapping/disabled
  branches, masks, hit areas, modifiers, release-outside and double-click, hover ordering, and focus
  vetoes.
- [ ] **Owner builder2.** Add broadcast fixtures for registration order, removal/addition during
  broadcast, ancestor capture exclusion, shared Event identity, and detached objects.
- [ ] **Owner builder2.** Add lifecycle mutation fixtures for child insertion/removal/reparenting
  during recursive added/removed stage events and for focus inside a removed subtree.
- [ ] **Owner builder2.** Add clone fixtures after dispatch for base Event, one metadata-preserving
  subclass, one metadata-omitting subclass, each no-override subclass, and HTTP/Mouse/Touch omitted
  fields.
- [x] `NativeDesktopPointerSmoke` covers real pointer motion, button transitions,
  and wheel events across SDL and Winit on HashLink and hxcpp.
- [x] Public native Stage receives host coordinates, resize and a real X11 click on SDL and Winit.
  The remaining hover and complex targeting cases are listed above. Evidence —
  [PublicDesktopStageProbe](../test/flight-app/PublicDesktopStageProbe.hx) and the [Flight app
  gate](../test/flight-app/gate.sh).
