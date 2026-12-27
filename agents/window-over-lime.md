# openfl Window and Application over lime-flight

User decision, 2026-12-26 (review-06de0cf3, review-44d2e31f): openfl depends on
lime, so `openfl.display.Window` extends `lime.ui.Window` and
`openfl.display.Application` extends `lime.app.Application`, as in stock OpenFL.
openfl's duplicate host loop goes. openfl keeps its per-stage rendering and its
Flash-exact event ordering. Any place where stock OpenFL's Stage-over-Lime
ordering differs from ours is recorded below.

## Before

- openfl's Window builds a `lime._internal.flight.WindowHost`
  (`__makeSharedWindow`) over its own desktop host (`FlightDesktopHost`) or web
  host (`FlightWebWindow`), and publishes it (`__publishSharedWindow`).
- lime's `Application.__init__` observes published hosts and wraps each in a
  second object, a `lime.ui.Window` (`bindHost`). In an openfl-flight app there
  are two Window objects and two Applications over one host.
- openfl's Application runs its own desktop loop (`exec` → `__runDesktop`), with
  its own frame pacing (`__advanceDesktopFrame`). lime's loop (`runDesktop`), with
  Lime 8.4's pacing and its per-turn polling of local sockets, WebSockets, web
  views, file watchers and geolocation, runs only for lime-only apps.
- openfl's Window declares lime's members itself (53 public API allow-list
  entries), most of its `on*` events as `Dynamic` fields that are never set.

## After

Step 1, one object (this handoff's first commit):

- `lime.ui.Window`'s constructor is stock Lime's, `(application, attributes)`.
  It gets its host from a private hook, `__openHost(attributes)`, which opens
  lime's own host (as the stock-OpenFL mode did) and which openfl's Window
  overrides to build its own. A virtual call from the super constructor reaches
  the override with the subclass's field initialisers already run (checked on
  the interpreter, JS and HashLink, 2026-12-26).
- openfl's Window builds its host as before and passes it to `super`. lime's
  Window subscribes to it and dispatches lime's events; openfl subscribes for
  the Stage. Nothing is published, and lime makes no second Window.
- openfl's public declarations of lime's members are removed: lime's getters
  and setters already go through `WindowHost.operations`, which call openfl's
  private implementations. `onKeyDown`/`onKeyUp` are lime's events;
  `__publishWindowKey` still reads their `canceled`.
- openfl's Application extends lime's. `createWindow` returns an openfl Window,
  registered in lime's window list as the stock-OpenFL mode registers stock
  OpenFL's windows.

Step 2, one loop:

- lime's `runDesktop` drives every desktop window through a small interface
  (`host`, `seen`, `pump(primary)`, `render()`, `close()`, the event wait), which
  `LimeDesktopWindow` and openfl's desktop window implement. openfl's
  `__runDesktop` and `__advanceDesktopFrame` pacing go; the Stage frame runs in
  `render()`.
- Done: the interface is `lime._internal.flight.DesktopLoopWindow`; openfl's
  adapter is `openfl.display._internal.FlightDesktopLoopWindow`, which each
  desktop Window adds to the loop as it opens (`__addDesktopLoopWindow`).
  openfl's exit rules reach the loop through two lime hooks it overrides:
  `__desktopLoopExitCode` (NativeApplication.exit's code ends the loop and is
  what `exec` returns) and `__desktopLoopContinues` (after a window has opened,
  the loop keeps running the main thread's events with no window open, as AIR
  does when an exit is refused or autoExit is off).
- `createWindow` takes `lime.ui.WindowAttributes`, as stock OpenFL's does, so
  test code that passes openfl-flight's own `flightBackend` attribute casts the
  literal.

## Ordering differences from stock OpenFL

(Recorded as they are found.)

## Changes from openfl-flight's own loop (step 2)

These move openfl-flight towards stock OpenFL on Lime 8.4:

- The application's update runs once a frame, through the primary window,
  then every window draws. openfl's loop dispatched each window's own update,
  so with several windows `onUpdate` (and each Stage's update) ran once per
  window per frame.
- One frame rate paces every window: Lime 8.4's pacing, from the windows'
  `frameRate` and the first window's frame attributes. openfl's loop paced each
  window by its own `frameRate`. A window's frame time (the Stage's
  `ENTER_FRAME` delta) is still measured per window.
- The loop waits for window events where the host can (SDL), as Lime's does,
  instead of sleeping until the next frame, and it polls lime's services each
  turn: local sockets, WebSockets, web views, file watchers and geolocation.
- A press and its release that arrive in one turn still get a frame between
  them, but that frame is the whole application's frame (one update, then every
  window draws), not only the pressed window's.

