# flight-hx proposals

Patches for the user to consider for flight-hx (user decision, 2026-12-26). They
are the 40 files of the former `flighthost` library that the
[host sort](../host-sort.md) marked as thin wrappers over Flight. Nothing here is
sent upstream by us. Whatever the user takes into flight-hx is deleted from
lime-flight at the next pin.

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
- Native symbol names are unchanged. Where a file calls an `openfl_desktop_*`
  or `openfl_*` function, that function comes from one of lime-flight's
  overlays, built into Flight's library from `lime/native/flight`, so the
  proposal only works in flight-hx together with that overlay (or Flight's own
  equivalent). The table names each one.

## Checked

- All 40 apply cleanly at `211d540c`.
- The 28 that need nothing outside Flight and the other proposals (all but the
  11 needing lime pieces, and `FlightEsmGenerator`, a macro) type-check inside
  flight-hx with no lime on the classpath: on JavaScript (`-D html5 -D
  flight_esm`), and on HashLink against lime-flight's desktop package with
  every `flight_host_*` guard defined.

## Proposals

"Needs" lists direct dependencies only. "Used by" counts lime-flight and
openfl-flight source files that name the class.

| Proposal | What it adds | Used by | Needs |
| --- | --- | --- | --- |
| [AudioClip](AudioClip.patch) | decoded audio shared by voices, over Flight's audio | lime (3 files) | lime pieces `lime._internal.flight.NativeAudioCodecs`, `lime._internal.flight.NativeAudioPCM`, `lime._internal.flight.WavePCM`, `lime.app.Future`, `lime.app.Promise` |
| [AudioDevice](AudioDevice.patch) | shared output over Flight's audio device | lime, openfl (8 files) | proposals AudioClip, HostSignal; lime pieces `lime._internal.flight.FlightDesktopAudioAuxiliarySlot`, `lime._internal.flight.FlightDesktopAudioSamples`; overlay `lime/native/flight/desktop-audio` |
| [AudioVoice](AudioVoice.patch) | voice over Flight's audio mixer | lime, openfl (7 files) | proposals AudioClip, AudioDevice, HostSignal; lime pieces `lime._internal.flight.FlightDesktopAudioSamples` |
| [BrowserAccelerometer](BrowserAccelerometer.patch) | browser accelerometer over Flight's web input | lime, openfl (2 files) | proposals HostSignal |
| [BrowserGamepadInput](BrowserGamepadInput.patch) | browser gamepad polling with raw and standard events | lime, openfl (5 files) | proposals GamepadHost, HostSignal, JoystickHost |
| [ChildProcess](ChildProcess.patch) | process and pipes for AIR's NativeProcess (only OpenFL uses it); the C side calls Flight's process API | openfl (1 files) | lime pieces `lime._internal.flight.NativeBindingBuild`; openfl/native/process (C binding) |
| [ClipboardText](ClipboardText.patch) | plain-text clipboard over Flight's host | lime, openfl (6 files) | proposals HostSignal; overlay `lime/native/flight/desktop-text` |
| [CompressionBuffers](CompressionBuffers.patch) | byte ranges in and out of Flight's compression | lime, openfl (2 files) | overlay `lime/native/flight/compression` |
| [DecodedImagePixels](DecodedImagePixels.patch) | owned RGBA from Flight's decoders | lime, openfl (4 files) | Flight only |
| [DesktopDisplayOrientation](DesktopDisplayOrientation.patch) | display orientation over Flight's SDL services | lime (2 files) | overlay `lime/native/flight/desktop-display` |
| [DesktopFileDialog](DesktopFileDialog.patch) | file dialogs over Flight's host dialog | lime, openfl (4 files) | overlay `lime/native/flight/desktop-dialog` |
| [DesktopGamepadInput](DesktopGamepadInput.patch) | gamepads over Flight's host gamepad API | lime (5 files) | proposals GamepadHost, JoystickHost; overlay `lime/native/flight/desktop-gamepad` |
| [DesktopInput](DesktopInput.patch) | record queues of one Flight desktop window | lime, openfl (6 files) | proposals FlightDesktopKeyboardInput, FlightDesktopPointerInput, HostSignal, WindowEvents; lime pieces `lime._internal.flight.WindowHost` |
| [DesktopPreferences](DesktopPreferences.patch) | string preferences over Flight's services, for SharedObject (only OpenFL uses it) | openfl (1 files) | proposals FlightC |
| [DesktopServices](DesktopServices.patch) | process-wide SDL services over Flight's host | lime, openfl (6 files) | proposals AudioDevice, ClipboardText, DesktopFileDialog, DesktopGamepadInput, NativeWorkerLoop |
| [DesktopWindow](DesktopWindow.patch) | one physical window and its input queues over Flight's host | lime, openfl (7 files) | proposals DesktopInput, DesktopWindowCreationError, DisplayInfo, FlightDesktopWindowGeometry, TextInputRectangle; lime pieces `lime._internal.flight.WindowHost`; overlay `lime/native/flight/desktop-window` |
| [DesktopWindowCreationError](DesktopWindowCreationError.patch) | window creation failure value | lime (2 files) | Flight only |
| [DisplayInfo](DisplayInfo.patch) | display info over Flight's host | lime, openfl (6 files) | Flight only |
| [EmbeddedFonts](EmbeddedFonts.patch) | registers fonts with Flight's host | lime, openfl (2 files) | Flight only |
| [FlightC](FlightC.patch) | untyped Flight C functions by symbol (the typed-call workaround) | openfl (2 files) | Flight only |
| [FlightDesktopKeyboardInput](FlightDesktopKeyboardInput.patch) | text input and IME over Flight's keyboard | lime, openfl (5 files) | proposals DesktopInput; overlay `lime/native/flight/desktop-keyboard` |
| [FlightDesktopPointerInput](FlightDesktopPointerInput.patch) | pointer input over Flight's host | lime, openfl (2 files) | proposals DesktopInput; overlay `lime/native/flight/desktop-input` |
| [FlightDesktopWindowGeometry](FlightDesktopWindowGeometry.patch) | window geometry and operations over Flight's host | lime, openfl (9 files) | proposals DesktopWindow, DisplayInfo, TextInputRectangle; lime pieces `lime._internal.flight.WindowHost`; overlay `lime/native/flight/desktop-window`; overlay `lime/native/flight/desktop-display` |
| [FlightEsmGenerator](FlightEsmGenerator.patch) | Haxe-to-ESM generator for openfl's npm/ESM output (only OpenFL) | openfl (3 files) | Flight only |
| [GamepadHost](GamepadHost.patch) | gamepad and motion sensor records | lime, openfl (7 files) | proposals BrowserGamepadInput, DesktopGamepadInput, HostSignal |
| [HostSignal](HostSignal.patch) | main-thread signal with per-subscription release | lime (11 files) | Flight only |
| [ImageEncoding](ImageEncoding.patch) | Flight's PNG and JPEG encoders over RGBA bytes | lime (1 files) | proposals NativeImageCodecs, WebImageCodecs |
| [JoystickHost](JoystickHost.patch) | raw controller inventory and events | lime (3 files) | proposals BrowserGamepadInput, DesktopGamepadInput, GamepadHost, HostSignal |
| [NativeDesktopLocale](NativeDesktopLocale.patch) | locale over Flight's SDL services | lime, openfl (4 files) | Flight only |
| [NativeImageCodecs](NativeImageCodecs.patch) | Flight's native PNG/JPEG decoder to owned RGBA | lime, openfl (4 files) | proposals DecodedImagePixels; lime pieces `lime._internal.flight.NativeBindingBuild`; overlay `lime/native/flight/desktop-bitmap`; lime/native/bitmap (C binding) |
| [NativeWorkerLoop](NativeWorkerLoop.patch) | schedules native worker callbacks on the calling thread | lime, openfl (13 files) | Flight only |
| [SystemIdentity](SystemIdentity.patch) | platform identity from the OS | lime (1 files) | Flight only |
| [SystemPaths](SystemPaths.patch) | standard paths | lime, openfl (7 files) | proposals NativeDesktopLocale |
| [TextInputRectangle](TextInputRectangle.patch) | text input bounds | lime, openfl (6 files) | Flight only |
| [WebFileDownload](WebFileDownload.patch) | browser file download | lime, openfl (2 files) | Flight only |
| [WebImageCodecs](WebImageCodecs.patch) | Flight's web PNG/JPEG codecs | lime, openfl (3 files) | proposals DecodedImagePixels; lime pieces `lime.app.Promise` |
| [WebInput](WebInput.patch) | attaches Flight's web input once per canvas | lime, openfl (5 files) | proposals TextInputRectangle, WindowEvents; lime pieces `lime._internal.flight.WindowHost`, `lime.app.Event` |
| [WebWindowHost](WebWindowHost.patch) | browser window, frame loop and input over Flight's web host | lime, openfl (2 files) | proposals WebInput; lime pieces `lime.app.Promise` |
| [WindowCursor](WindowCursor.patch) | system cursor choices | lime, openfl (3 files) | Flight only |
| [WindowEvents](WindowEvents.patch) | focus and close transitions | lime, openfl (4 files) | proposals HostSignal |

Summary: 22 need only Flight and other proposals; 11 need an overlay; 11 need
lime pieces (`WindowHost`, `NativeBindingBuild`, the audio codecs, or
`lime.app` `Event`, `Future` and `Promise`), which would move with them or be
replaced by flight-hx equivalents; 2 need a C binding that lime-flight compiles
at app build time (`lime/native/bitmap`, `openfl/native/process`).
