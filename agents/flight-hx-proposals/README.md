# flight.host for flight-hx

`flight.host` is a small package of Haxe helpers over Flight's host APIs:
windows, displays, input, fonts, images, preferences, paths and the main-thread
loop. Each file is a thin wrapper that turns Flight's free functions and handles
into something a framework can call directly. Browser files are guarded by
`js && flight_esm`, desktop files by `hl` or `cpp`.

The files are in three sets, laid out as they would sit in flight-hx:

- `ready/lib/flight/host/`: 14 files that copy into a fresh flight-hx checkout
  and type-check on JavaScript, HashLink and hxcpp with every define on;
- `needs-features/lib/flight/host/`: 4 files that need only Flight, but use
  Flight types the checked-in externs don't carry;
- `blocked/lib/flight/host/`: 19 files that call native functions Flight does
  not export yet.

`compile-time.md` proposes two flight-hx changes that would shorten every Haxe
compile against it: not hashing the artifacts again on every compile, and
splitting `flight.nativeapi` into smaller modules. Both are measured there.

## Taking the ready set

From this directory, into a flight-hx checkout at `211d540c`:

```sh
cp -r ready/lib/. <flight-hx>/lib/
```

This adds 14 files under `lib/flight/host/` and changes nothing else. `lib/` is
already packaged whole, and `flight.host` collides with no generated package.

Suggested commit message:

```
feat(host): add flight.host helpers over Flight's host APIs
```

| File | Wraps | For |
| --- | --- | --- |
| `BrowserAccelerometer.hx` | Flight's web sensors | accelerometer readings as a subscription with a release function |
| `DecodedImagePixels.hx` | (typedef) | owned, straight RGBA pixels returned by an image decoder |
| `DesktopWindowCreationError.hx` | (exception) | the error raised when a desktop window can't be created |
| `DisplayInfo.hx` | (typedefs) | display bounds, modes and scale |
| `EmbeddedFonts.hx` | Flight's host font registration | registers embedded font bytes under a generated family name |
| `FlightEsmGenerator.hx` | `tools/esm/EsmGenerator` | keeps Haxe runtime type and property lookup working in ESM output (build macro) |
| `HostSignal.hx` | (Haxe) | a main-thread signal where each subscription has its own release function |
| `NativeWorkerLoop.hx` | Haxe's event loop | runs native worker callbacks on the thread that started the work |
| `SystemIdentity.hx` | the OS | platform name, version and label |
| `TextInputRectangle.hx` | (typedef) | text input bounds in window pixels |
| `WebFileDownload.hx` | the browser's Blob and anchor download | saves bytes as a file from the browser |
| `WebImageCodecs.hx` | Flight's web PNG/JPEG codecs | decode to `DecodedImagePixels`, and encode a bitmap |
| `WindowCursor.hx` | SDL system cursor IDs | system cursor choices, also accepted by the Winit host |
| `WindowEvents.hx` | `HostSignal` | focus and close transitions for one window |

Notes:

- `EmbeddedFonts.generatedName` names a font `"OpenFL <sha256>"`, the family
  name OpenFL gives embedded fonts. Keep it for compatibility with code that
  looks fonts up by that name, or change the prefix.

### Defines

The ready files read no define of their own. They test only target flags:
`js`, `html5`, `flight_esm`, `hl`, `cpp`, `sys`, `target.threaded`, `macro`,
and the `flight` library version.

### Checking

In the flight-hx checkout, after the copy:

```sh
classes=$(ls lib/flight/host/*.hx | xargs -n1 basename | sed 's/\.hx$//' \
  | grep -v FlightEsmGenerator | sed 's/^/flight.host./')

# JavaScript
haxe -cp lib --macro "flight_hx.Package.configure()" -D html5 -D flight_esm \
  --no-output -js out.js $classes

# The ESM build macro
haxe -cp lib --macro "flight_hx.Package.configure()" -D html5 -D flight_esm \
  --no-output -js out.js flight.host.FlightEsmGenerator

# HashLink and hxcpp, against the checked-in externs. Package.configure() needs
# staged native binaries for these targets, so the externs go on the class path
# directly.
haxe -cp lib -cp generated/externs --no-output -hl out.hl $classes
haxe -cp lib -cp generated/externs --no-output -cpp out-cpp $classes
```

Results at `211d540c` with the 14 ready files, with no other library on the class
path: JavaScript, the ESM build macro, HashLink and hxcpp all pass.

## The needs-features set

These four need only Flight, but they use Flight types that are not in the
externs checked in at `211d540c`. They type-check on HashLink and hxcpp against
externs generated with the features below on. Take them with an externs update
that enables those features.

| File | Adds | Needs |
| --- | --- | --- |
| `FlightC.hx` | untyped calls to Flight's C ABI by symbol name, which don't depend on how the generated raw classes are grouped | on hxcpp, the WGPU custom-draw handle type `FlightWgpuCustomDrawHandle` (the custom-draw API) |
| `NativeDesktopLocale.hx` | the user's locale and localized user folders, before any window exists | `HostSdlServices`, from Flight's `host-sdl-services` feature, when `flight_host_desktop_locale` is defined |
| `DesktopPreferences.hx` | string preferences stored by key, over Flight's desktop services | `FlightC.hx` |
| `SystemPaths.hx` | standard user, cache and application paths | `NativeDesktopLocale.hx` |

Notes:

- `flight_host_desktop_locale` enables `NativeDesktopLocale`'s SDL lookup and is
  meant for desktop builds only (the file chooses between HashLink and hxcpp
  externs). Without it, `NativeDesktopLocale.get()` and `getUserFolder()`
  return `null`.
- `FlightC.hx` says it was generated by a script that is not part of this
  change; treat it as a hand-maintained file.

## The blocked set

These call functions that Flight does not export yet. They are kept here so the
whole package can be read together; they are not ready to take. Each waits on
the native functions named, which today come from native code built into
Flight's library outside flight-hx.

| File | Adds | Waits on native |
| --- | --- | --- |
| `AudioDevice.hx` | shared audio output over Flight's audio device | audio, audio samples; also an audio clip type that is not proposed |
| `AudioVoice.hx` | a voice over Flight's audio mixer | audio, audio samples; also an audio clip type that is not proposed |
| `BrowserGamepadInput.hx` | browser gamepad polling with raw and standard events | gamepad |
| `ChildProcess.hx` | child processes | a process C binding compiled at app build time |
| `ClipboardText.hx` | plain-text clipboard over Flight's host | text |
| `CompressionBuffers.hx` | byte ranges in and out of Flight's compression | compression |
| `DesktopDisplayOrientation.hx` | display orientation over Flight's SDL services | display |
| `DesktopFileDialog.hx` | file dialogs over Flight's host dialog | dialog |
| `DesktopGamepadInput.hx` | gamepads over Flight's host gamepad API | gamepad |
| `DesktopInput.hx` | record queues of one desktop window | input, keyboard; its records also carry a framework key-code type |
| `DesktopServices.hx` | process-wide SDL services over Flight's host | audio, audio samples, dialog, gamepad, text |
| `DesktopWindow.hx` | one window and its input queues over Flight's host | display, input, keyboard, window; its records also carry a framework key-code type |
| `FlightDesktopKeyboardInput.hx` | text input and IME over Flight's keyboard | input, keyboard |
| `FlightDesktopPointerInput.hx` | pointer input over Flight's host | input, keyboard |
| `FlightDesktopWindowGeometry.hx` | window geometry and operations over Flight's host | display, input, keyboard, window; its records also carry a framework key-code type |
| `GamepadHost.hx` | gamepad and motion sensor records | gamepad |
| `ImageEncoding.hx` | Flight's PNG and JPEG encoders over RGBA bytes | bitmap |
| `JoystickHost.hx` | raw controller inventory and events | gamepad |
| `NativeImageCodecs.hx` | Flight's native PNG/JPEG decoder to owned RGBA | bitmap, and a bitmap C binding compiled at app build time |
