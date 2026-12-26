# flight-hx proposals

Patches for the user to consider for flight-hx (user decision, 2026-12-26). They
are the files of the former `flighthost` library that the
[host sort](../host-sort.md) marked as thin wrappers over Flight. Nothing here is
sent upstream by us. Whatever the user takes into flight-hx is deleted from
lime-flight at the next pin.

The proposals are in three groups (review, 2026-12-26). Group 1 is the set for
the user; groups 2 and 3 wait on the native question.

## Form

- Each patch applies to flight-hx at the current pin (`211d540c`) with
  `git apply`, and adds one file as `lib/flight/host/<Name>.hx`, package
  `flight.host`. flight-hx packages `lib/` whole, so no packaging change is
  needed. `flight.host` collides with no generated package.
- The code is lime-flight's file as it is today, with three changes: the
  package, references to other proposals pointing at `flight.host`, and
  lime-flight's build defines renamed from `openfl_flight_*` to a neutral
  `flight_host_*` (lime-flight's `DesktopDefines` sets the current names; in
  flight-hx a host profile would set them).
- Native symbol names are unchanged. An `openfl_desktop_*` or `openfl_*`
  function comes from one of lime-flight's overlays, built into Flight's
  library from `lime/native/flight`.
- Grouping is transitive: a proposal that uses a blocked one is blocked too.

## 1. Ready: need only Flight (18)

These need nothing but Flight and each other. All apply at `211d540c`. The 17
that are not macros type-check inside flight-hx with no lime on the classpath: on JavaScript
(`-D html5 -D flight_esm`), and on HashLink against lime-flight's desktop
package with every `flight_host_*` guard defined. `FlightEsmGenerator` is a build macro; openfl-flight's
browser builds exercise it.

| Proposal | What it adds | Used by | Uses |
| --- | --- | --- | --- |
| [BrowserAccelerometer](BrowserAccelerometer.patch) | browser accelerometer over Flight's web input | lime, openfl (2 files) | HostSignal |
| [DecodedImagePixels](DecodedImagePixels.patch) | owned RGBA from Flight's decoders | lime, openfl (4 files) | — |
| [DesktopPreferences](DesktopPreferences.patch) | string preferences over Flight's services, for SharedObject (only OpenFL uses it) | openfl (1 files) | FlightC |
| [DesktopWindowCreationError](DesktopWindowCreationError.patch) | window creation failure value | lime (2 files) | — |
| [DisplayInfo](DisplayInfo.patch) | display info over Flight's host | lime, openfl (6 files) | — |
| [EmbeddedFonts](EmbeddedFonts.patch) | registers fonts with Flight's host | lime, openfl (2 files) | — |
| [FlightC](FlightC.patch) | untyped Flight C functions by symbol (the typed-call workaround) | openfl (2 files) | — |
| [FlightEsmGenerator](FlightEsmGenerator.patch) | Haxe-to-ESM generator for openfl's npm/ESM output (only OpenFL); an OpenFL build macro that configures flight-hx's own `EsmGenerator` | openfl (3 files) | — |
| [HostSignal](HostSignal.patch) | main-thread signal with per-subscription release | lime (11 files) | — |
| [NativeDesktopLocale](NativeDesktopLocale.patch) | locale over Flight's SDL services | lime, openfl (4 files) | — |
| [NativeWorkerLoop](NativeWorkerLoop.patch) | schedules native worker callbacks on the calling thread | lime, openfl (13 files) | — |
| [SystemIdentity](SystemIdentity.patch) | platform identity from the OS | lime (1 files) | — |
| [SystemPaths](SystemPaths.patch) | standard paths | lime, openfl (7 files) | NativeDesktopLocale |
| [TextInputRectangle](TextInputRectangle.patch) | text input bounds | lime, openfl (6 files) | — |
| [WebFileDownload](WebFileDownload.patch) | browser file download | lime, openfl (2 files) | — |
| [WebImageCodecs](WebImageCodecs.patch) | Flight's web PNG/JPEG codecs | lime, openfl (3 files) | DecodedImagePixels |
| [WindowCursor](WindowCursor.patch) | system cursor choices | lime, openfl (3 files) | — |
| [WindowEvents](WindowEvents.patch) | focus and close transitions | lime, openfl (4 files) | HostSignal |

`WebImageCodecs` joined this group when its unused `lime.app.Promise` import was
removed (it uses `js.lib.Promise`).

## 2. Needs our overlays (18)

Not proposable until the native question (the Flight 0.8.0 sidecar) is settled:
each calls functions that only lime-flight's overlays add to Flight's library.
"Overlays" lists every overlay the proposal reaches, through itself or the
proposals it uses.

| Proposal | What it adds | Overlays | Also |
| --- | --- | --- | --- |
| [AudioDevice](AudioDevice.patch) | shared output over Flight's audio device | `desktop-audio`, `desktop-audio-samples` | uses `AudioClip`, which stays in lime (group 3) |
| [AudioVoice](AudioVoice.patch) | voice over Flight's audio mixer | `desktop-audio`, `desktop-audio-samples` | uses `AudioClip`, which stays in lime (group 3) |
| [BrowserGamepadInput](BrowserGamepadInput.patch) | browser gamepad polling with raw and standard events | `desktop-gamepad` | — |
| [ClipboardText](ClipboardText.patch) | plain-text clipboard over Flight's host | `desktop-text` | — |
| [CompressionBuffers](CompressionBuffers.patch) | byte ranges in and out of Flight's compression | `compression` | — |
| [DesktopDisplayOrientation](DesktopDisplayOrientation.patch) | display orientation over Flight's SDL services | `desktop-display` | — |
| [DesktopFileDialog](DesktopFileDialog.patch) | file dialogs over Flight's host dialog | `desktop-dialog` | — |
| [DesktopGamepadInput](DesktopGamepadInput.patch) | gamepads over Flight's host gamepad API | `desktop-gamepad` | — |
| [DesktopInput](DesktopInput.patch) | record queues of one Flight desktop window | `desktop-input`, `desktop-keyboard` | Lime-shaped through `WindowHost` (its records carry `lime.ui.KeyCode`); stays in lime even after the native question |
| [DesktopServices](DesktopServices.patch) | process-wide SDL services over Flight's host | `desktop-audio`, `desktop-audio-samples`, `desktop-dialog`, `desktop-gamepad`, `desktop-text` | — |
| [DesktopWindow](DesktopWindow.patch) | one physical window and its input queues over Flight's host | `desktop-display`, `desktop-input`, `desktop-keyboard`, `desktop-window` | Lime-shaped through `WindowHost` (its records carry `lime.ui.KeyCode`); stays in lime even after the native question |
| [FlightDesktopKeyboardInput](FlightDesktopKeyboardInput.patch) | text input and IME over Flight's keyboard | `desktop-input`, `desktop-keyboard` | — |
| [FlightDesktopPointerInput](FlightDesktopPointerInput.patch) | pointer input over Flight's host | `desktop-input`, `desktop-keyboard` | — |
| [FlightDesktopWindowGeometry](FlightDesktopWindowGeometry.patch) | window geometry and operations over Flight's host | `desktop-display`, `desktop-input`, `desktop-keyboard`, `desktop-window` | Lime-shaped through `WindowHost` (its records carry `lime.ui.KeyCode`); stays in lime even after the native question |
| [GamepadHost](GamepadHost.patch) | gamepad and motion sensor records | `desktop-gamepad` | — |
| [ImageEncoding](ImageEncoding.patch) | Flight's PNG and JPEG encoders over RGBA bytes | `desktop-bitmap` | — |
| [JoystickHost](JoystickHost.patch) | raw controller inventory and events | `desktop-gamepad` | — |
| [NativeImageCodecs](NativeImageCodecs.patch) | Flight's native PNG/JPEG decoder to owned RGBA | `desktop-bitmap` | also needs its C binding (`lime/native/bitmap`) and `NativeBindingBuild` |

## 3. Needs lime pieces or a C binding

| File | Needs | Verdict |
| --- | --- | --- |
| [ChildProcess](ChildProcess.patch) | its C binding (`openfl/native/process`), compiled at app build time by `NativeBindingBuild` | Not cuttable in Haxe: it follows the native question, as group 2 does. Only OpenFL uses it (AIR's `NativeProcess`). |
| AudioClip | lime's audio decoders (`NativeAudioCodecs`, `NativeAudioPCM`, `WavePCM`) and `lime.app.Future`/`Promise` | Lime-shaped: decoded audio built on lime's decoder stack and futures. Stays in lime; no patch. |
| WebInput | `WindowHost` (its window, drop, mouse and touch records) | Lime-shaped: the browser half of lime's window host contract. Stays in lime; no patch. Its `lime.app.Event` import was unused and is removed. |
| WebWindowHost | `WebInput` | Lime-shaped with WebInput. Stays in lime; no patch. Its `lime.app.Promise` import was unused and is removed. |
