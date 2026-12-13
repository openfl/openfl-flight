# Flight 27d25647 re-pin

## Builder2 · Window, input, display, host and process

The clean-source apply check used the Flight 27d25647 tree. The combined
producer applies Flight-hx's path-release patch before the OpenFL patches.
The evidence column names the fixture or probe for the behavior in each row.

| Patch | Disposition | Flight API and OpenFL behavior | Evidence |
| --- | --- | --- | --- |
| `flight-service-event-pump` | Reduced | `b53183189` lets `SdlServiceHost` sample gamepads without claiming the SDL queue. Keep an opt-in event watch for ordered native IDs, raw and mapped controls, hats, remaps and exact motor magnitudes. The existing bridge continues to use one SDL service owner. | `NativeDesktopGamepadBridgeSmoke`, `SharedLimeGamepadDesktopProbe`, GamepadTest |
| `fullscreen-state` | Superseded | `2447289ee`, `f260aa3fe` and `0bb7813b7` establish the native fullscreen transition and state subscriptions. The Rust overlay uses the live SDL fullscreen flag and Winit window fullscreen state for the immediate getter. | `PublicStageFullscreenDesktopProbe`, `check-fullscreen-x11.sh` |
| `text-input-rect` | Superseded | `55b950b64`, `f260aa3fe` and `0bb7813b7` provide the text input candidate-area capability. The overlay uses it for Winit logical coordinates and shares the existing SDL area setter, which can pass a null rectangle for Lime's reset operation. | `NativeDesktopKeyboardSmoke` and the SDL native candidate-area set and reset probe |
| `host-pointer-leave` | Reduced | `e597f2e54` and `0bb7813b7` deliver `InputIngressSink.pointer_leave`. Keep the native enter subscription to distinguish crossing from motion and preserve message order. | `NativeDesktopPointerSmoke`, `PublicDesktopStageProbe` |
| `sdl-touch-pointer` | Reduced | `705fd3f1c` recognizes SDL touch-generated mouse events. OpenFL still consumes flagged synthetic mouse events for Flash mouse compatibility. Keep their flag and suppress SDL mouse-generated finger events. | `PublicDesktopStageContactProbe`, `SharedLimeTouchSmoke` |
| `lime-touch-metadata` | Reduced | `e597f2e54` and `1e138f5c1` provide normalized device IDs and contact geometry. Keep original SDL IDs and Winit contact IDs for Lime's legacy narrowing. Winit's first generated device ID remains 1 in Lime. | `SharedLimeTouchSmoke` and the SDL event-queue probe |
| `sdl-close-requests` | Retained | `c117f265e` guards accepted terminal events. A veto keeps the host live, so the SDL automatic-quit hint is still needed before window creation. Explicit quit still reaches the close listener. | `NativeWindowCloseRequestProbe` with veto, continued rendering and second close |
| `winit-reuse-event-loop` | Retained | Flight still creates an owned event loop per host. Cache the loop on its creator thread and preserve the native teardown pump and power-capability cleanup. | `NativeSecondaryWindowsProbe`, `NativeApplicationLifecycleProbe` |
| `multiple-native-windows` | Retained | Flight's native host notes leave the shared pump out of scope. Keep per-window SDL and Winit queues, per-window destruction and decorations, and release the shared loop borrow before running callbacks. Apply after the close and Winit reuse patches. | `NativeSecondaryWindowsProbe` on both hosts |
| `window-controls` | Reduced | `0bb7813b7` and `f260aa3fe` provide window icon pixels and candidate areas. The overlay uses the Winit appearance capability while retaining SDL's boolean result. Keep creator-thread native window access and Winit pointer warp. | `LimeWindowPlacementProbe`, `LimeMouseLockProbe`, `NativeSecondaryWindowsProbe` |
| `ime-ranges` | Superseded | `83f4065dc`, `55b950b64` and `d816a668b` deliver composing text and selection through `InputIngressSink.text_edit`. Convert Flight's UTF-16 endpoints into character start and length for Lime and keep unreported selections at `-1/-1`. | `NativeDesktopKeyboardSmoke` and the native IME range probe |
| `drop-files` | Superseded | `0e6fb3ec3`, `c0822f938` and `d816a668b` expose `HostInputDropFileCapability.subscribe`. Subscribe with the owning host's input target and preserve the existing UTF-8 event queue. | SDL native drop probe with two windows, a Unicode filename and a short-buffer retry |
| `window-notifications` | Reduced | `eee152ac3`, `f260aa3fe`, `d816a668b` and `0bb7813b7` supply visibility, focus and placement subscriptions. Use those for SDL and the relevant Winit events. Keep SDL exposure and application foreground/background, and the Winit application lifecycle distinction. | `NativeApplicationLifecycleProbe`, `LimeX11WindowNotificationsProbe` |
| `window-modes` | Superseded | `2447289ee` and `0bb7813b7` expose screen mode enumeration and exclusive fullscreen. The OpenFL-side state retains the exact selected record and the nearest-mode policy, separate from the integer refresh value returned to Lime. | `LimeFullscreenProbe`, `PublicStageFullscreenDesktopProbe` |
| `video-subsystem-lease` | Retained | `013eee645` provides a keep-awake lease on a live host. Lime display and screen timeout calls also work outside a window lifetime, so they still need to retain SDL's Rust video context independently. | `LimeScreenTimeoutProbe` before and after window lifetime |
| `winit-relative-mouse` | Reduced | `d816a668b` adds pointer lock, cursor visibility and relative ingress. Keep focus-reacquisition, a separate XInput 2.1 raw stream during X11 confinement, and clamped coordinates alongside full deltas. | `LimeMouseLockProbe`, `check-native-lime-mouse-lock.sh` |
| `winit-x11-notices` | Reduced | `0bb7813b7` and `d816a668b` add portable placement and visibility. Retain X11 exposure, map/unmap and EWMH state handling, with reparent filtering. The overlay chooses that stream for X11 placement and visibility. | `LimeX11WindowNotificationsProbe` with `-D borrow_openfl_window`, driven by `check-native-lime-x11-notifications.sh` |
| `winit-presented-readback` | Reduced | `2bbf02bc5` and `d76e41fdc` provide opt-in presentation capture and packed RGBA readback. Keep a size query that does not map the buffer. The overlay checks the requested rectangle, waits up to one second and copies rows. The retained render hook keeps the capture in the frame submission. | `LimeWgpuReadbackProbe` and frame submission instrumentation |
| `sdl-context-loss` | Reduced | `c469b1bab` provides reset detection and `HostGlCapability.subscribe`. Keep the EGL robustness attribute and same-window context replacement, and subscribe the existing OpenFL context-loss signal to the native provider. Flight's SDL C entry point also passes the context creation options when borrowing its surface, as the upstream provider now validates those options. | `NativeSecondaryWindowsProbe` and the standalone `NativeStage3DLossSmoke` on SDL GLX and EGL |
| `flight-shell-process` | Retained | The stock shell spawn still represents an OS launch refusal as an exited process. The checked spawn is required to distinguish OpenFL error 3219 from a successfully launched child that exits 127. | `NativeProcessSmoke` on HashLink and hxcpp |

The offline composed SDK used Flight `27d25647e94eeb696bbd14bf6965cd081b20d097`
and Flight-hx `04588d99d902c241f51a401245c10f3e30120940`. All 47 strict
source-patch checks passed. The package verified 27,835 FFI symbols on each
backend and all three native artifact hashes. Nineteen SDL and Winit Rust
tests passed. The legacy interpreter control passed all 125 scenarios.

The packaged SDK passed 50 Linux X11 probe runs on HashLink and 50 on hxcpp.
Each runtime passed 16 with SDL GLX, 16 with SDL EGL and 18 with Winit. The matrix included
close veto and multiple windows, application lifecycle, keyboard, pointer
and touch input, virtual gamepads, mapped and raw joystick events,
fullscreen and placement, and checked shell spawn. The SDL routes also
passed screen timeout and GL context recreation. Winit passed cropped
readback, mouse lock, X11 map/unmap and reparenting, and device-loss
retirement. The Stage3D loss smoke used its documented OpenFL-only build.
The X11 notification probe borrowed a Winit window.

The SDL C input probe passed on GLX and EGL. It checked candidate-area set
and reset, delivery of a Unicode file drop to the correct window, and IME
selection around a supplementary character and with no reported range.
The strict C gamepad bridge and Winit presented-pixel probe also passed.
