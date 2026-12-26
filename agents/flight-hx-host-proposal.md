# Host layer pieces for flight-hx

> Superseded (2026-12-26): openfl now depends on lime, and `host/` was sorted
> into lime and openfl ([host-sort.md](host-sort.md)). The flight-hx candidates
> are patches in [flight-hx-proposals/](flight-hx-proposals/). This record keeps
> the 2026-12-18 inventory.

User direction, 2026-12-18: the `host/` library (`flighthost`) has three parts.
Parts A and B are general Flight-for-Haxe work and are offered to flight-hx.
They stay in `host/` until flight-hx adopts them, then are refactored out of
this repository. Part C is the platform model that openfl-flight and lime-flight
share, kept so openfl-flight needs none of Lime's API. It stays here.

Line counts are Haxe lines at `b7c06167`. "Users" counts files in
`openfl/src` (O) and `lime/src` (L) that name the type.

## A. Native features Flight lacks (about 7,300 Haxe lines plus all host C)

Today each is Haxe plus C compiled at app build time by
`lime._internal.flight.NativeBindingBuild` into a separate HashLink library or hxcpp
objects. In flight-hx, the C would join flight-hx's own native build. That
also moves toward one Flight binary per process. Each item is also a Flight
gap in [flight-gaps.md](flight-gaps.md), so Flight itself may take some of them later.

| Group | Haxe (lines) | C (`lime/native/`) | Users O/L | What it provides |
| --- | --- | --- | --- | --- |
| Raw GL commands | `NativeGLCommands` (2,976), `NativeGLObject`, `NativeGLSync` | `stage3d/` | 1/4 | GL calls on Flight's current SDL GL context, with context-owned names. Used by Stage3D's GL path and Lime's GL API. |
| Cairo and HarfBuzz | `CairoImageContext` (1,145) | `cairo/` | 7/11 | A Cairo image surface and context, with HarfBuzz shaping, for the Lime Cairo API and OpenFL software paths. |
| HTTP | `NativeURLRequest`, `CurlNative`, `NativeCookieJar`, `PublicSuffixList` (+ data file) | `curl/` | 1/2 | Request worker, curl transfer, an in-memory cookie jar and public suffix checks. |
| Processes and IPC | `ChildProcess`, `LocalConnectionTransport` | `process/`, `local-connection/` | 1/0 | Child processes with pipes, and a local message endpoint for LocalConnection. |
| Compression | `CompressionBuffers`, `Gzip` | none; calls Flight | 1/1 | Byte-range plumbing over Flight's compression, plus a gzip wrapper. |
| Image codecs | `NativeImageCodecs`, `WebImageCodecs`, `ImageEncoding`, `DecodedImagePixels` | `bitmap/` | 2/1 | PNG/JPEG decode to straight RGBA, and encode, on desktop and web. |
| Audio codecs | `NativeAudioCodecs`, `NativeAudioPCM`, `NativeVorbisAbi`, `NativeVorbisStream`, `WavePCM` | `audio/`, `vorbis/` | 1/1 | Compressed audio decode, Vorbis streaming for the desktop mixer, WAVE PCM reads. |
| Fonts | `FontCmap`, `FontFamily` | none | 1/2 | SFNT cmap and family-name reads. |
| Desktop services | `ClipboardText`, `DesktopFileDialog`, `WebFileDownload`, `DesktopPreferences`, `SystemPaths`, `NativeDesktopLocale`, `SystemIdentity`, `DesktopVideoSurface` | none; calls Flight | various | Plain-text clipboard, file dialogs, browser download, preferences, user paths, locale, OS identity, video surface texture state. |

## B. Generic Haxe binding plumbing (about 1,500 Haxe lines plus build scripts)

| Piece | Where | What it provides |
| --- | --- | --- |
| `FlightC` | `lime/src/lime/_internal/flight/FlightC.hx` + `scripts/generate-flight-c-externs.py` | Untyped Flight C functions bound by symbol, so call sites survive flight-hx's raw class regrouping. flight-hx could generate this directly. |
| `NativeBindingBuild` | `lime/src/lime/_internal/flight/NativeBindingBuild.hx` | Compiles a directory of C into a HashLink library or hxcpp objects at app build time. Unneeded for anything that moves into flight-hx's native build. |
| `FlightEsmGenerator`, ESM bundling | `openfl/src/openfl/_internal/flight/FlightEsmGenerator.hx`, `lime/tools/flight/{bundle-flight-html5,flight-web-bundle,flight-esm-runtime}.mjs` | Emits Haxe JS as an ES module against Flight's ESM sources and bundles them with esbuild. |
| App build driver | `lime/tools/flight/build-flight-app.mjs`, `stage-flight-runtime-file.mjs` | Builds a Haxe app for web, HashLink or hxcpp against a Flight package, and stages the native runtime. The `openfl`/`lime` frontend switch would stay here. |
| `NativeWorkerLoop`, `HostSignal` | `host/src/flighthost/` | Runs worker results back on the caller's loop; a small signal type. |
| `Promise`, `Future` | `host/src/flighthost/` | Async values used across both facades. |

## C. Shared platform model (stays here, about 5,900 Haxe lines)

- **Windows:** `WindowHost`, `DesktopWindow`, `WebWindowHost`, `FlightDesktopWindowGeometry`, `WindowEvents`, `WindowCursor`, `DisplayInfo`, `DesktopDisplayOrientation`, `DesktopWindowCreationError`, `DesktopServices`.
- **Input:** `DesktopInput`, `WebInput`, `FlightDesktopKeyboardInput`, `FlightDesktopPointerInput`, `GamepadHost`, `JoystickHost`, `DesktopGamepadInput`, `BrowserGamepadInput`, `BrowserAccelerometer`, `TextInputRectangle`, `KeyCode`, `ScanCode`, `KeyModifier`.
- **Events:** `Event`, `EventMacro`.
- **Rendering:** `RenderContext`, `RenderContextAttributes`, `RenderContextType`.
- **Audio:** `AudioDevice`, `AudioVoice`, `AudioClip`, `FlightDesktopAudioSamples`, `FlightDesktopAudioAuxiliarySlot`.
- **Lime-format pieces both facades read:** `AssetManifestCodec` (Lime's manifest format), `PixelAlpha` (Lime's alpha arithmetic), `DesktopScreenTimeout` (Lime's screen-timeout setting), `EmbeddedFonts`.

These are Lime's platform types without Lime's package names. They let the two
facades share one window, input and audio state without either importing the
other. It stays a small library both depend on.

## Until flight-hx adopts A and B

- New generic code still goes in `host/`, and is added to the matching table
  above, so the later move is mechanical.
- Nothing OpenFL- or Lime-specific goes into parts A or B.
- When flight-hx ships a piece, delete it here in one change, switch callers to
  the flight-hx API, and record the removal in [flight-gaps.md](flight-gaps.md).
