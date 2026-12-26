# Sorting host/ into lime and openfl (2026-12-26)

User decision (12-26): openfl depends on lime, as stock does, and flighthost stops being a library. Every file in
`host/` goes to lime or openfl now; the ones a Haxe user of Flight without OpenFL or Lime would want are also written
up as flight-hx proposals (`agents/flight-hx-proposals/`), and leave lime when the user takes them into flight-hx.

Rules applied, from the decision:

- **flight-hx** (proposal column): a thin, framework-neutral wrapper over Flight's C functions, with no Lime- or
  Flash-exact behaviour and no third-party native code.
- **lime**: Lime's shapes and Lime-exact behaviour, anything that wraps third-party native code, the native sidecar
  build and its cache, the tools; and, for now, every flight-hx candidate, since lime is the lower layer both use.
- **openfl**: used only by OpenFL, or Flash-exact.

Where things land:

- Haxe: lime's take the real `lime.*` name where Lime has the type (`lime.app.Event`, `lime.app.Future`,
  `lime.app.Promise`, `lime.ui.KeyCode`, `lime.ui.ScanCode`, `lime.ui.KeyModifier`, `lime.graphics.RenderContext`,
  `RenderContextAttributes`, `RenderContextType`); the rest go to `lime._internal.flight` (lime/src/lime/_internal/flight).
  openfl's go to `openfl._internal.flight` (openfl/src/openfl/_internal/flight).
- Native: lime/native (C bindings, vendored third-party code, HashLink, Flight's overlays and their build); openfl/native
  for openfl's own C binding.
- Scripts: lime/tools/flight (the build of Flight's package, the sidecars and HashLink, which `lime rebuild` runs).
- `host/haxelib.json`, `host/run` and `host/run.n` (`haxelib run flighthost`) go; `lime rebuild linux|hl|tools` already
  does what `flighthost rebuild` did.

"Used by" counts files that import the class (openfl/src, lime/src, other host files). Native: **C-only** builds
against C headers alone (third-party code, the OS, HashLink); **Flight C API** calls libflight_ffi's public C
functions; **Flight-typed** is compiled into Flight's Rust build and uses its internals (`flight_sdk`).

## Haxe (host/src/flighthost, 95 files; with them the bundled `public_suffix_list.dat` and its `MPL-2.0.txt` go to lime with PublicSuffixList)

| File | Goes to | flight-hx proposal | Reason | Depends on / used by |
|---|---|---|---|---|
| AssetManifestCodec | lime | no | Lime's asset manifest format (Lime-exact), read by both | none; lime 2, openfl 1 |
| AudioCaptures | lime | no | wraps OpenAL Soft capture (third-party), for lime.media.AudioInput and ALC | native/audio-capture; lime 1 |
| AudioClip | lime | no (Lime-shaped; see flight-hx-proposals) | decoded audio shared by voices, over Flight's audio | Flight audio, WavePCM; lime 1 |
| AudioDevice | lime | yes | shared output over Flight's audio device | Flight audio, overlay desktop-audio, HostSignal; lime 4, openfl 2 |
| AudioVoice | lime | yes | voice over Flight's audio mixer | Flight audio; lime 4, openfl 2 |
| BrowserAccelerometer | lime | yes | browser accelerometer over Flight's web input | Flight web; lime 1, openfl 1 |
| BrowserGamepadInput | lime | yes | browser gamepad polling with raw and standard events | browser API; lime 2, openfl 1 |
| CairoImageContext | lime | no | wraps Cairo (third-party) for lime.graphics.cairo and openfl's Cairo path | native/cairo; lime 12, openfl 7 |
| CameraCaptures | lime | no | Lime 8.4's camera capture over GStreamer (third-party, Lime code) | native/camera; lime 1 |
| ChildProcess | openfl | yes | process and pipes for AIR's NativeProcess (only OpenFL uses it); the C side calls Flight's process API | native/process; openfl 1 |
| ClipboardText | lime | yes | plain-text clipboard over Flight's host | Flight host, overlay desktop-text; lime 3, openfl 2 |
| CompressionBuffers | lime | yes | byte ranges in and out of Flight's compression | overlay compression; lime 1, openfl 1 |
| CurlNative | lime | no | wraps libcurl (third-party), Lime's certificate rules | native/curl; lime 3 |
| DecodedImagePixels | lime | yes | owned RGBA from Flight's decoders | none; lime 1, openfl 1 |
| DesktopDefines | lime | no | defines the desktop capabilities of the extracted Flight package for both libraries; part of the native build | Flight package headers; openfl macro, build-flight-app |
| DesktopDisplayOrientation | lime | yes | display orientation over Flight's SDL services | overlay desktop-display; lime 2 |
| DesktopDragDrop | lime | no | X11 drag and drop carried from native-desktop (third-party, for lime.ui.DragData) | native/dragdrop; lime 1 |
| DesktopFileDialog | lime | yes | file dialogs over Flight's host dialog | overlay desktop-dialog; lime 1, openfl 2 |
| DesktopGamepadInput | lime | yes | gamepads over Flight's host gamepad API | overlay desktop-gamepad, GamepadHost; lime 2 |
| DesktopInput | lime | yes | record queues of one Flight desktop window | Flight host; lime 2, openfl 1 |
| DesktopPreferences | openfl | yes | string preferences over Flight's services, for SharedObject (only OpenFL uses it) | Flight services; openfl 1 |
| DesktopScreenTimeout | lime | no | Lime's screen-timeout setting and its SDL default (Lime-exact) | overlay desktop-display; lime 3 |
| DesktopServices | lime | yes | process-wide SDL services over Flight's host | Flight host; lime 3, openfl 2 |
| DesktopVideoSurface | openfl | no | texture state of openfl.media.Video on desktop (only OpenFL) | overlay desktop-video; openfl 2 |
| DesktopWindow | lime | yes | one physical window and its input queues over Flight's host | Flight host, overlay desktop-window; lime 3, openfl 3 |
| DesktopWindowCreationError | lime | yes | window creation failure value | none; lime 1 |
| DisplayInfo | lime | yes | display info over Flight's host | none; lime 2, openfl 1 |
| EmbeddedFonts | lime | yes | registers fonts with Flight's host | Flight text; lime 1, openfl 1 |
| Event | lime → `lime.app.Event` | no | Lime's Event (Lime-exact, from Lime) | EventMacro; lime 1, openfl 2 |
| EventMacro | lime → `lime._internal.macros.EventMacro` | no | Lime's Event macro | none; Event |
| FileWatchers | lime | no | Lime 8.4's file watchers over efsw (third-party) | native/file-watcher; lime 1 |
| FlightC | lime | yes | untyped Flight C functions by symbol (the typed-call workaround) | Flight C API; openfl 1 |
| FlightDesktopAudioAuxiliarySlot | lime | no | OpenAL auxiliary slots (lime.media.openal) over the sample overlay | overlay desktop-audio-samples; lime 2 |
| FlightDesktopAudioSamples | lime | no | the desktop sample stream OpenAL-style playback uses | overlay desktop-audio-samples; lime 1, openfl 2 |
| FlightDesktopKeyboardInput | lime | yes | text input and IME over Flight's keyboard | overlay desktop-keyboard; openfl 4 (lime's window uses it through DesktopWindow) |
| FlightDesktopPointerInput | lime | yes | pointer input over Flight's host | overlay desktop-input; openfl 1 |
| FlightDesktopWindowGeometry | lime | yes | window geometry and operations over Flight's host | overlay desktop-window, desktop-display; lime 3, openfl 5 |
| FlightEsmGenerator | lime | yes | Haxe-to-ESM generator for every Flight browser build; lime's tools configure it, so stock OpenFL and Lime-only apps need it in lime (moved from openfl, 2026-12-26) | Haxe compiler API; lime tools, openfl 1 |
| FontCmap | lime | no | SFNT cmap for lime.text.Font (Lime-exact) | none; lime 1 |
| FontFamily | lime | no | SFNT family naming for lime.text.Font and openfl.text.Font | none; lime 2, openfl 1 |
| Future | lime → `lime.app.Future` | no | Lime's Future (Lime-exact) | Promise; lime 1, openfl 1 |
| GamepadHost | lime | yes | gamepad and motion sensor records | HostSignal; lime 2, openfl 2 |
| Gzip | lime | no | RFC 1952 wrapper for lime.utils.Bytes (Lime-exact) | none; lime 1 |
| HashLinkFormat | lime | no | HashLink's fmt library (third-party) beside a HashLink app | native/fmt, NativeToolkit; lime 1, openfl 1 |
| HostSignal | lime | yes | main-thread signal with per-subscription release | none; lime 1, 10 host files |
| ImageEncoding | lime | yes | Flight's PNG and JPEG encoders over RGBA bytes | Flight bitmap; lime 1 |
| JoystickHost | lime | yes | raw controller inventory and events | HostSignal; lime 1 |
| KeyCode | lime → `lime.ui.KeyCode` | no | Lime's KeyCode | none; lime 1, openfl 1 |
| KeyModifier | lime → `lime.ui.KeyModifier` | no | Lime's KeyModifier | none; lime 1, openfl 1 |
| LimeConfig | lime | no | reads Lime's config as Lime's tools do (Lime-exact) | none; NativeToolkit |
| LocalConnectionTransport | openfl | no | transport for Flash's LocalConnection (Flash-exact) | native/local-connection; openfl 1 |
| LocalSockets | lime | no | Lime 8.4's local sockets over native-ipc (third-party) | native/local-socket; lime 2 |
| LzmaCompress | lime | no | LZMA SDK (third-party) for lime.utils.Bytes | native/lzma; lime 1 |
| NativeAudioCodecs | lime | no | decoding with OpenFL's PCM rounding over Flight's codecs; lime's AudioClip uses it | native/audio (Flight C API); openfl 1 |
| NativeAudioPCM | lime | no | Flash's PCM storage rules; lime's AudioClip and WavePCM use it | Flight audio; openfl 1 |
| NativeBindingBuild | lime | no | the native sidecar build (`@:buildXml`/HashLink libraries) | NativeToolkit; openfl macro, lime FlightDefines, 23 host files |
| NativeCookieJar | lime | no | process-wide cookies; lime's NativeURLRequest uses it | PublicSuffixList; openfl 1 |
| NativeDesktopLocale | lime | yes | locale over Flight's SDL services | Flight services; lime 1, openfl 2 |
| NativeGLCommands | lime | no | raw GL on Flight's SDL context for lime.graphics.opengl (Lime-exact GL surface; openfl's Stage3D uses it through lime) | SDL GL (dlopen); lime 5, openfl 1 |
| NativeGLObject | lime | no | GL name bookkeeping for lime.graphics.opengl | none; lime 2 |
| NativeGLSync | lime | no | GLsync for lime.graphics.opengl | none; lime 1 |
| NativeImageCodec | lime | no | libpng and libjpeg-turbo (third-party) with Lime's settings | native/imagecodec; lime 1 |
| NativeImageCodecs | lime | yes | Flight's native PNG/JPEG decoder to owned RGBA | native/bitmap (Flight C API), overlay desktop-bitmap; lime 1, openfl 2 |
| NativeToolkit | lime | no | builds the vendored third-party libraries for HashLink | LimeConfig, native/thirdparty; host only |
| NativeURLRequest | lime | no | native request worker (curl) for lime.net.HTTPRequest and openfl.net | CurlNative; lime 1, openfl 1 |
| NativeVorbisAbi | lime | no | libvorbis (third-party) ABI for lime.media.codecs.vorbis | native/vorbis; lime 2 |
| NativeVorbisStream | openfl | no | file-backed Vorbis for openfl.media.Sound streaming (only OpenFL) | NativeVorbisAbi; openfl 1 |
| NativeWorkerLoop | lime | yes | schedules native worker callbacks on the calling thread | none; lime 1, openfl 3 |
| NetworkInterfaces | lime | no | Lime 8.4's network interface listing (Lime code) | native/network; lime 1 |
| PixelAlpha | lime | no | Lime's fixed-point alpha multiplier (Lime-exact) | none; lime 1, openfl 1 |
| Promise | lime → `lime.app.Promise` | no | Lime's Promise | Future; lime 1, openfl 1 |
| PublicSuffixList | lime | no | public suffix check for NativeCookieJar | none; NativeCookieJar |
| RenderContext | lime → `lime.graphics.RenderContext` | no | Lime's RenderContext | none; lime 5, openfl 4 |
| RenderContextAttributes | lime → `lime.graphics.RenderContextAttributes` | no | Lime's | none; lime 2, openfl 4 |
| RenderContextType | lime → `lime.graphics.RenderContextType` | no | Lime's | none; lime 2, openfl 5 |
| ScanCode | lime → `lime.ui.ScanCode` | no | Lime's ScanCode | none; lime 1 |
| SecureStore | lime | no | Lime 8.4's secure storage over libsecret (third-party, dlopen) | native/secure-storage; lime 1 |
| SystemFiles | lime | no | Lime 8.4's file, trash and memory queries (Lime code) | native/system; lime 4 |
| SystemIdentity | lime | yes | platform identity from the OS | none; lime 1 |
| SystemPaths | lime | yes | standard paths | none; lime 5, openfl 2 |
| TextInputRectangle | lime | yes | text input bounds | none; openfl 2, 4 host files |
| VideoDecoders | lime | no | Lime 8.4's video decoder over GStreamer (third-party) | native/video; lime 1 |
| VulkanNatives | lime | no | links Lime 8.4's Vulkan bindings (Lime code) | native/vulkan; lime 2, tools 1 |
| WavePCM | lime | no | integer PCM WAVE reading for AudioClip | none; AudioClip |
| WebFileDownload | lime | yes | browser file download | browser API; lime 1, openfl 1 |
| WebGlCanvasCommit | openfl | no | Chromium canvas-upload workaround in openfl's web renderer (only OpenFL) | browser API; openfl 1 |
| WebImageCodecs | lime | yes | Flight's web PNG/JPEG codecs | Flight bitmap; lime 1, openfl 1 |
| WebInput | lime | no (Lime-shaped; see flight-hx-proposals) | attaches Flight's web input once per canvas | Flight web; lime 1, openfl 1 |
| WebViewEngine | lime | no | ships StageWebView's engine beside the app (third-party, Lime 8.4's include.xml) | tools 1 |
| WebViews | lime | no | Lime 8.4's web views over StageWebView (third-party) | native/webview; lime 2 |
| WebWindowHost | lime | no (Lime-shaped; see flight-hx-proposals) | browser window, frame loop and input over Flight's web host | Flight web; lime 1, openfl 1 |
| WindowCursor | lime | yes | system cursor choices | none; lime 1, openfl 1 |
| WindowEvents | lime | yes | focus and close transitions | HostSignal; openfl 1, 3 host files |
| WindowHost | lime | no | the window host (Lime-shaped, per the decision) | HostSignal, RenderContext; lime 7, openfl 2 |
| ZlibDeflate | lime | no | zlib-ng (third-party) deflate for lime.utils.Bytes | native/zlib; lime 1 |

`host/run/FlightHostRun.hx` (`haxelib run flighthost`): removed; `lime rebuild` covers it.

## Native (host/native)

| Folder | Goes to | Kind | Reason |
|---|---|---|---|
| thirdparty | lime/native/thirdparty | C-only | vendored third-party libraries and their build lists |
| hashlink | lime/native/hashlink | C-only | the HashLink runtime lime builds and ships |
| fmt | lime/native/fmt | C-only | HashLink's fmt (third-party) |
| vorbis | lime/native/vorbis | C-only | libogg and libvorbis (third-party) |
| vulkan | lime/native/vulkan | C-only | Lime 8.4's Vulkan bindings |
| audio-capture | lime/native/audio-capture | C-only | OpenAL capture |
| cairo | lime/native/cairo | C-only | Cairo, HarfBuzz, FreeType |
| camera | lime/native/camera | C-only | Lime's camera over GStreamer |
| curl | lime/native/curl | C-only | libcurl |
| dragdrop | lime/native/dragdrop | C-only | native-desktop's X11 drag and drop |
| file-watcher | lime/native/file-watcher | C-only | efsw |
| imagecodec | lime/native/imagecodec | C-only | libpng, libjpeg-turbo |
| local-socket | lime/native/local-socket | C-only | native-ipc |
| lzma | lime/native/lzma | C-only | LZMA SDK |
| network | lime/native/network | C-only | Lime's interface listing |
| secure-storage | lime/native/secure-storage | C-only | libsecret (dlopen) |
| system | lime/native/system | C-only | Lime's files, trash and memory |
| video | lime/native/video | C-only | Lime's video over GStreamer |
| webview | lime/native/webview | C-only | StageWebView client |
| zlib | lime/native/zlib | C-only | zlib-ng |
| audio | lime/native/audio | Flight C API | audio decoding for NativeAudioCodecs (lime) |
| bitmap | lime/native/bitmap | Flight C API | Flight's image decoders, used by both; flight-hx proposal |
| process | openfl/native/process | Flight C API | NativeProcess (only OpenFL); flight-hx proposal for the C side |
| local-connection | openfl/native/local-connection | C-only | Flash's LocalConnection |
| stage3d | lime/native/stage3d | C-only (GL by dlopen) | raw GL commands; lime's NativeGLCommands (lime.graphics.opengl) binds it, openfl's Stage3D uses it through lime |
| flight (21 overlays) | lime/native/flight | Flight-typed | compiled into the one Flight package lime builds; see below |

The overlays are part of the Flight package's Rust build, so they go with that build into lime, though several are
used only by OpenFL's renderer. Splitting them so a Lime-only app gets a package without OpenFL's overlays would mean
two package builds per Flight pin; not worth it now. Each is a candidate for Flight itself, not flight-hx (they need
Flight's internals).

| Overlay | Used by | Note |
|---|---|---|
| compression | lime | Flight compression; neutral |
| desktop-audio, desktop-audio-samples | lime, openfl | audio device and sample stream; neutral |
| desktop-bitmap | openfl, lime | image codecs; neutral |
| desktop-dialog, desktop-display, desktop-gamepad, desktop-input, desktop-keyboard, desktop-window | lime | host window, display, input, dialogs; neutral |
| desktop-text | openfl, lime | text and clipboard |
| desktop-video | openfl | video surface |
| desktop-filters, desktop-graphics, desktop-scene, desktop-stage3d-wgpu, desktop-text-canvas, desktop-tiles, desktop-shape-rasterizer, desktop-wgpu-display, desktop-wgpu-filter | openfl | OpenFL's renderer (Flash-exact filters, graphics, tiles, Stage3D on WGPU) |

## Scripts (host/scripts) → lime/tools/flight

| Script | Reason |
|---|---|
| flight-native.mjs, flight-toolchain.mjs, hashlink-runtime.mjs, build-flight-desktop.mjs, flight-pin.mjs, stage-flight-runtime-file.mjs | the native sidecar, Flight package and HashLink builds and their cache (lime) |
| flight-typed-calls.mjs | generates the typed-call workaround (with FlightC); flight-hx proposal |
| flight-web-bundle.mjs, flight-esm-runtime.mjs, bundle-flight-html5.mjs | Flight's web package and HTML5 bundling, which lime's tools run |
| build-flight-app.mjs | builds an app without Lime's tools (gate probes, openfl's HTML5 ESM path); kept with the tools, as the harnesses call it |

## Counts

- Haxe: 95 files (+ FlightHostRun, removed). lime 88 (10 renamed: 9 to Lime's own `lime.*` names, EventMacro to
  `lime._internal.macros`), openfl 7. flight-hx proposals: 40 at the sort; 37 after review's grouping (AudioClip, WebInput and WebWindowHost are Lime-shaped and stay in lime). Four files first marked openfl (NativeAudioCodecs,
  NativeAudioPCM, NativeCookieJar, PublicSuffixList) go to lime because lime files use them; lime cannot import openfl.
- Native: 26 folders. lime 23 plus the overlay folder, openfl 2 (local-connection, process). C-only 22, Flight C API 3 (audio, bitmap, process),
  Flight-typed 1 (21 overlays).
