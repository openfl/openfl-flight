# `openfl.desktop` and native-window behavior specification

Reference: OpenFL 9.5.2 under
`../haxelib/openfl/9,5,2/src/openfl/desktop/`, plus the native-window types
under `openfl/display/`. Adapter: `src/openfl/desktop/` and the corresponding
`src/openfl/display/` files. This describes the source that actually compiles on
non-Flash targets; it does not fill omissions with the larger Adobe AIR API.

Legend:

- [x] The adapter preserves the observable OpenFL 9.5.2 behavior.
- [ ] An open adapter task with an assigned owner.

## Actual package boundary

- [x] The non-Flash `openfl.desktop` package contains exactly `Clipboard`,
  `ClipboardFormats`, `ClipboardTransferMode`, `DockIcon`, `Icon`,
  `InteractiveIcon`, `InvokeEventReason`, `NativeApplication`, `NativeProcess`,
  `NativeProcessStartupInfo`, `NotificationType`, `SystemIdleMode`,
  `SystemTrayIcon`, and `Updater`. The native-window classes are in
  `openfl.display`, not `openfl.desktop`.
- [x] `NativeMenu`, `NativeMenuItem`, `NativeDragManager`, `DragManager`, and
  `NativeDragOptions` do not exist anywhere in the OpenFL 9.5.2 source tree.
  The adapter does not invent them. The same is true of AIR's `StorageVolume`
  and `StorageVolumeInfo` names.
- [x] Desktop-only AIR compatibility types are compile-gated by `sys` and the
  AIR documentation condition. On Flash/AIR they become typedefs to the Flash
  classes; on unsupported non-Flash configurations they are absent rather than
  runtime stubs.

## `NativeApplication`

### Singleton, capabilities, and window lists

- [x] `nativeApplication` lazily constructs one private instance and returns
  that same identity thereafter.
- [x] `supportsDefaultApplication`, `supportsDockIcon`, `supportsMenu`,
  `supportsStartAtLogin`, and `supportsSystemTrayIcon` are always `false` in the
  9.5.2 non-Flash source and in the adapter.
- [x] `activeWindow` returns the private active-window slot. A `NativeWindow`
  focus-in sets the slot before application/window `ACTIVATE` dispatch; focus-out
  clears it before application `DEACTIVATE`, but only if that window still owns
  the slot.
- [x] `openedWindows` returns a fresh array copy. Window construction appends
  the window; final close removes it. Mutating the returned array cannot alter
  application state.
- [x] `autoExit` is a mutable field initialized to `true`. The application reads
  it after the last window finishes dispatching `CLOSE`.
- [x] `icon` is read-only and `null`; `isCompiledAOT` is always `false`.
- [x] `applicationID` reads the current application metadata map. The
  reference fixture records assigning, changing, and removing
  `packageName`.
- [x] `startAtLogin` is a mutable Boolean initialized to false. The native
  application fixture checks writes while `supportsStartAtLogin` is false.

### Internal AIR compatibility helpers

- [x] The verified 9.5.2 surface omits `applicationDescriptor`, `publisherID`,
  `runtimeVersion`, `runtimePatchLevel`, `idleThreshold`, `menu`, and `systemIdleMode`.
  Flight keeps their compatibility behavior private and verifies it through the
  native application harness.

### Commands and lifecycle events

- [x] `isSetAsDefaultApplication(extension)` always returns `false`;
  `setAsDefaultApplication` and `removeAsDefaultApplication` are no-ops.
- [x] `getDefaultApplication`, `activate`, `clear`, `copy`, `cut`, `paste`, and
  `selectAll` are private in the adapter, matching the verified 9.5.2 public surface.
- [x] Native window focus changes dispatch application `ACTIVATE` and `DEACTIVATE` once per
  transition. `NativeApplicationLifecycleProbe` checks window and application event order
  against guarded OpenFL 9.5.2 and Lime 8.3.2 on SDL GLX, SDL EGL, and Winit.
- [x] Explicit `NativeApplication.exit(code)` bypasses `EXITING` and `CLOSING`. The same listener
  vetoes `Window.close()` in the guarded probe. The Flight desktop exit releases its window and
  returns the requested code from `Application.exec()`.
- [x] After the last window dispatches `CLOSE`, `Application` checks `autoExit`
  and offers cancelable `EXITING` before automatic shutdown. Disabling `autoExit`
  or canceling `EXITING` leaves the application event loop running without a
  window. `NativeApplicationAutoExitProbe` compares all three paths against
  guarded OpenFL 9.5.2 with Lime 8.3.2 on SDL GLX, SDL EGL, and Winit.
- [x] Listeners for `INVOKE`, `IDLE`, `PRESENT`, `USER_PRESENT`, and
  `NETWORK_CHANGE` can be registered through inherited `EventDispatcher`, but
  `NativeApplication` itself emits none of these events automatically.

## `NativeWindowInitOptions`

- [x] `new()` performs no work beyond field initializers. Defaults are
  `maximizable = true`, `minimizable = true`, `owner = null`,
  `renderMode = null`, `resizable = true`, `systemChrome = STANDARD`,
  `transparent = false`, and `type = NORMAL`.
- [x] All fields are mutable option records. The private `__window` slot lets
  OpenFL wrap its initial application window; no validation or normalization is
  performed by the options object itself.

## `NativeWindow`

### Availability and construction

- [x] `NativeWindow.isSupported` is true for desktop builds. The desktop
  fixture checks the support flags, including menu and transparency.
- [x] The constructor rejects null options. The desktop fixture calls
  `new NativeWindow(null)`.
- [x] A secondary window starts hidden at 400 by 228 pixels, applies the
  resizable and borderless settings, and records ownership. SDL GLX, SDL EGL,
  and Winit pump and render concurrent windows. The guarded
  `NativeSecondaryWindowsProbe` verifies distinct Stage pixels and local
  clicks, closing an owned child with its owner, and keeping the unrelated
  window running until it closes and the application exits.
- [x] Secondary windows request a software context. `NativeCairoStageProbe`
  checks that the host exposes Cairo and matches OpenFL 9.5.2 pixels and
  callback matrices for supported display lists on SDL and Winit. The host
  presents the Cairo image through its selected Flight backend.
- [x] A window's `type` remains `NORMAL` even when a different option is
  supplied. The desktop fixture uses `UTILITY` to exercise this case.
- [x] Construction installs the stage's `nativeWindow`, appends to
  `NativeApplication.openedWindows`, records the child in its owner's private
  list, snapshots initial bounds/state, and connects host activation, focus,
  move, resize, minimize, maximize, restore, and close notifications.

### Properties and closed-window rule

- [x] `closed` is the only property that remains freely queryable after close.
  Every other property getter/setter and every public operation checks the
  closed flag and throws `openfl.errors.Error` with error ID 3200 and message
  `Cannot perform operation on closed window.`
- [x] `stage` and immutable `type`, `systemChrome`, `maximizable`,
  `minimizable`, `owner`, `renderMode`, and `resizable` expose the captured
  window/options values. `listOwnedWindows()` returns a defensive vector copy.
- [x] `x`, `y`, `width`, and `height` read host state. Writes truncate with
  `Std.int`, request the corresponding host move/resize, and return the host's
  resulting value.
- [x] `bounds` returns a new `Rectangle`. Assignment performs position before
  size, truncates all four components, and returns a new rectangle of the
  resulting host state.
- [x] `title` reads/writes the host title. `visible` reads host visibility and
  shows or hides through Flight; the current reference delegates to Lime.
- [x] `displayState` chooses `MINIMIZED` first, then `MAXIMIZED`, otherwise
  `NORMAL`. It is read-only; state changes use the methods below.
- [x] Host focus callbacks maintain `active`. The wrapped application window is
  initially `NativeApplication.activeWindow`, and its `active` flag starts false
  until the host reports focus.
- [x] `transparent` always returns `false` in both implementations, regardless
  of `NativeWindowInitOptions.transparent`.
- [x] `minSize` and `maxSize` return new `Point` values and setters truncate and
  forward both components. Their declarations are public with Lime 8.1 or newer
  and private on the Lime-free path. The native window harness exercises the
  internal size handling.

### Operations and event order

- [x] `activate()` makes the window visible and asks the host to focus it. The
  active state and activation events follow the host focus callback. The guarded
  lifecycle probe observes the request and the later X11 focus event separately.
- [x] `minimize()`, `maximize()`, and `restore()` issue host state changes. The
  adapter explicitly restores the opposite extreme before minimizing or
  maximizing; `restore()` returns to normal.
- [x] A first focus-in sets `active` and application `activeWindow`, then
  dispatches window `ACTIVATE` followed by application `ACTIVATE`. Repeated
  activation while active is ignored. Focus-out clears state, dispatches
  application `DEACTIVATE` when this was the active window, then dispatches the
  window's `DEACTIVATE`; repeated deactivation is ignored.
- [x] Host move/resize events carry `NativeWindowBoundsEvent.MOVE` or `.RESIZE`
  with the saved old rectangle and current new rectangle, then update the saved
  coordinates/dimensions. The adapter also updates its compatibility Window and
  Stage logical size on resize.
- [x] Minimize/maximize/restore callbacks dispatch only
  `NativeWindowDisplayStateEvent.DISPLAY_STATE_CHANGE`, using the previously
  observed state and respectively `MINIMIZED`, `MAXIMIZED`, or `NORMAL`. The
  9.5.2 source does not dispatch the AIR `DISPLAY_STATE_CHANGING` event.
- [x] `NativeWindow.close()` skips `CLOSING`. A window-manager close request
  dispatches non-bubbling, cancelable `CLOSING` after the native pump returns.
  `NativeWindowCloseRequestProbe` vetoes the first X11 request, observes a new
  frame on the same window, then allows the next request to dispatch `CLOSE`
  and `EXITING`. SDL GLX, SDL EGL, and Winit use the same OpenFL event path.
- [x] On accepted close, owned children are popped and closed in reverse
  ownership order, the window becomes closed, it is removed from owner and
  application lists, and `CLOSE` is dispatched last. The adapter additionally
  unregisters/disposes the Flight handle and applies `autoExit` after the last
  window.

### AIR window operations not in 9.5.2

- [x] The actual class has no `alwaysInFront`, `menu`, `orderToFront`,
  `orderToBack`, `orderInFrontOf`, `orderInBackOf`, `startMove`, `startResize`,
  or `globalToScreen` member. Mentions of `startMove`/`startResize` in comments
  do not create methods. The adapter correctly does not claim these APIs.
- [x] There are consequently no automatic `MOVING`, `RESIZING`,
  `DISPLAY_STATE_CHANGING`, or menu/select behaviors to specify for the actual
  9.5.2 non-Flash surface.

## Clipboard

- [x] `generalClipboard` is a lazy singleton flagged as the system clipboard;
  `Clipboard` cannot be directly constructed publicly.
- [x] The three text formats share the host's text slot. The SDL and Winit
  probes read external ownership changes synchronously, and Chromium verifies
  the value is available to Clipboard during an external paste.
- [x] `formats` is a newly allocated array ordered HTML, rich text, text and
  includes each format for which `hasFormat` is true.
- [x] `clear()` clears the host text slot and the local values. Clearing any
  supported format through `generalClipboard.clearData()` clears that same
  slot. The interprocess desktop probe and Chromium both verify this.
- [x] `getData(format, transferMode = null)` treats null transfer mode as
  `ORIGINAL_PREFERRED`, but otherwise ignores transfer mode. Unsupported formats
  return `null`. `setData` ignores `serializable`; supported text-like formats
  return true and unsupported formats return false.
- [x] Unsupported Clipboard.setDataHandler matches 9.5.2 by returning false. Evidence — OpenFL 9.5.2
  npm runtime `lib/_gen/openfl/desktop/Clipboard.js`.
- [x] Clipboard's public surface matches OpenFL 9.5.2's file-promise behavior.
  The compatibility fixture checks that `supportsFilePromise` is absent.

## `NativeProcess` and startup records

- [x] `isSupported` is `true`. The adapter launches `sys.io.Process`, exposes
  working standard pipes, and delivers data, progress, IO-error, and exit on
  the initiating thread. Native echo/cat smoke exercises the worker path on
  HashLink and hxcpp with the actual `File` path class.
- [x] Public NativeProcess builds and runs with the real File and Icon on HashLink and hxcpp.
  Evidence — [NativeProcessSmoke](../test/display-smoke/src/NativeProcessSmoke.hx) in the [Flight
  app gate](../test/flight-app/gate.sh).
- [x] A newly constructed adapter process has `running == false` and stable
  `standardInput`, `standardOutput`, and `standardError` wrapper identities.
  `closeInput()` and `exit(force = false)` do nothing when no process is active;
  `force` is ignored even by the reference implementation.
- [x] Reading or writing the wrappers before process start throws `Error`
  ID 3212.
- [x] `NativeProcessStartupInfo.new()` leaves its public `arguments`,
  `executable`, and `workingDirectory` fields at null. Reference `start` copies
  arguments in order, temporarily applies `workingDirectory`, then restores the
  caller's current directory.
- [x] The pipe wrappers use `ByteArray` for AMF0, AMF3, HXSF and JSON.

## Icons and updater

- [x] `Icon` is an `EventDispatcher`; `new()` creates a directly mutable empty
  `bitmaps:Array<BitmapData>`. The implementation does not clone the array or
  synchronize it to a host icon.
- [x] `InteractiveIcon` is publicly constructible despite documentation to the
  contrary. Its read-only `width` and `height` are both permanently zero.
- [x] `DockIcon` is publicly constructible. `bounce(priority = INFORMATIONAL)`
  always throws `IllegalOperationError("Not supported")`; it has no menu member.
- [x] `SystemTrayIcon.MAX_TIP_LENGTH` is 63. Construction succeeds and
  `tooltip` is an unconstrained public string field; no truncation, icon host,
  click behavior, or menu surface is implemented.
- [x] `Updater.isSupported` is false. `new()` succeeds and `update(airFile,
  version)` always throws `IllegalOperationError("Not supported")`.

## Desktop value types

- [x] Non-`openfljs` builds use nullable integer-backed abstracts with string
  conversions; `openfljs` uses the strings directly. Unknown strings convert to
  null. Values are:

  - `ClipboardFormats`: `HTML_FORMAT = "air:html"`,
    `RICH_TEXT_FORMAT = "air:rtf"`, `TEXT_FORMAT = "air:text"`.
  - `ClipboardTransferMode`: `CLONE_ONLY = "cloneOnly"`,
    `CLONE_PREFERRED = "clonePreferred"`, `ORIGINAL_ONLY = "originalOnly"`,
    `ORIGINAL_PREFERRED = "originalPreferred"`.
  - `InvokeEventReason`: `LOGIN = "login"`, `NOTIFICATION = "notification"`,
    `OPEN_URL = "openURL"`, `STANDARD = "standard"`.
  - `NotificationType`: `CRITICAL = "critical"`,
    `INFORMATIONAL = "informational"`.
  - `SystemIdleMode`: `KEEP_AWAKE = "keepAwake"`, `NORMAL = "normal"`.
- [x] Native-window abstracts have these string conversions:
  `NativeWindowDisplayState` is `normal`, `maximized`, `minimized` (integer
  values 0, 1, 2 respectively); `NativeWindowSystemChrome` is `alternate`,
  `none`, `standard` (0, 1, 2); and `NativeWindowType` is `lightweight`,
  `normal`, `utility` (0, 1, 2).
