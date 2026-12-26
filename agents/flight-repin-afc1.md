# Flight re-pin: afc19e5d (flight-hx da77c07e)

Started by review on 2026-12-16 at the user's direction, after Flight replied to our edba4918 patch review. The reply lists which patches Flight now covers. The rule is unchanged: a patch goes only when its checks pass without it, and any check that fails is reported with the observed values.

- flight-hx `da77c07e6565b17f327c451716366c66999bc5ba`, "pin Flight develop to afc19e5".
- Flight `afc19e5d9be897251a0e9109de7099e564c1a611`, develop, 88 commits after edba4918.
- The flight-hx manifest still carries only `0022-preserve-path-release.patch`.
- Archives (`git archive --format=tar.gz`, no prefix):
  - `flight-afc19e5d.tar.gz`, sha256 f4624c9b…7819;
  - `flight-hx-da77c07e.tar.gz`, sha256 1e4f11f6…ba10.

## Triage

Same method as edba4918. Each web patch is applied alone to clean source; native patches are applied in build order after the flight-hx manifest.

| Patch | Apply | Flight's reply | Upstream commits | Owner |
|---|---|---|---|---|
| `scripts/flight-wgpu-convolution-web.patch` | conflict | delete | 24ae9ad22, 5da16330b | builder |
| `scripts/flight-gl-convolution-size-web.patch` | conflict | delete | 287dd8481 | builder |
| `native/desktop-filters/wgpu-convolution-alpha.patch` | conflict | delete | 24ae9ad22 | builder |
| `native/desktop-filters/wgpu-convolution-kernel-texture.patch` | OK | delete; call `register_wgpu_convolution_effect_large_kernel` | 5da16330b, 01b1f4f87 | builder |
| `native/desktop-filters/gl-convolution-size.patch` | conflict | delete | 287dd8481 | builder |
| `scripts/flight-zlib-stream-web.patch`, `native/compression/flight-zlib-stream.patch` | conflict | delete | 9a21823c2 | builder |
| `native/desktop-audio-samples/flight-sample-streams.patch` | conflict | delete | 5fc26b86c, 2108125fa, 25adeac8e, c533535fc | builder |
| `native/desktop-graphics/scale9-shape-raster.patch` | conflict | delete; `RasterScaleMode::Screen` | 40df0e52b, 20ec5692f | builder |
| `native/desktop-filters/wgpu-backdrop-pass.patch` | conflict | delete; `enable_winit_host_presented_frame_capture` | 7110907c9 | builder |
| `scripts/flight-wrap-web.patch`, `native/desktop-text/flight-wrap.patch` | OK / conflict | delete; per-node wrapped trailing whitespace | 1e6830878, 9a4f168b5 | builder |
| `scripts/flight-text-group-spacing-web.patch` | conflict | delete | 3c73a2ca2 | builder |
| `native/desktop-text-canvas/flight-canvas.patch` | 3-way | delete; public canvas path | 76c941e6d | builder |
| `native/desktop-text/short-text-runs.patch` | OK | delete unless a budget fails | (edba per-layout memo) | builder |
| `native/desktop-bitmap/wgpu-bitmap-upload.patch` | OK | not planned; stop invalidating unchanged bitmaps | — | builder |
| `native/desktop-stage3d-wgpu/wgpu-frame-prefix.patch` | OK | not planned; separate-submit fallback | — | builder |
| `native/desktop-scene/bindgen-native-host-types.patch` | conflict | delete | 78bc1f08e | review |
| `native/desktop-window/sdl-context-loss.patch` | OK | delete | 352fb1863 | review |
| `openfl/native/process/flight-shell-process.patch` | conflict | delete | d659023a7, 7e55cd523 | review |
| `native/desktop-gamepad/flight-service-event-pump.patch` | 3-way | delete | e0be276d8 | review |
| `native/desktop-input/sdl-touch-pointer.patch` | conflict | delete | 79144d016 | review |
| `native/desktop-window/winit-relative-mouse.patch` | conflict | delete | 39e0eb7b3, 42b2542cf | review |
| `native/desktop-window/window-controls.patch` | OK | delete; window state queries, lent raw handles | a3a0961dd, 7e55cd523 | review |
| `native/desktop-window/winit-presented-readback.patch` | OK | declined; drop | — | review |
| `native/desktop-display/sdl-allow-screensaver.patch` | OK | keep (reported) | — | review |
| `native/desktop-window/winit-x11-notices.patch` | conflict | keep (reported); rebase | — | review |

## Builder slice

Every builder row is out of the manifest except the reduced `flight-canvas`. Checks below ran on the desktop SDK built from this tree (both slices, with review's bindgen-typed-host-carriers) on 2026-12-16.

- **Convolution (all five).** Web: no patch; the WebGL path takes 15x15 upstream and the web build registers no WGPU convolution. Native filters register `register_wgpu_convolution_effect_large_kernel` in place of the 7x7 runner.
- **zlib (Rust and web).** `CompressionBuffers` and `openfl_compression.rs` call `decodeDeflateMember` / `decode_deflate_member` in place of the patched inspect function.
- **Sample streams.** No Flight patch. Each stream's source plays dry at unity into its own direct bus (shelf filters, gain, pan). Auxiliary sends use `set_source_send` into a per-send bus that holds the EFX send filter and feeds the slot's bus. The slot's bus carries the echo. The echo and the send filter are OpenFL effect kinds (`openfl.echo`, `openfl.auxiliarySend`) registered through `get_sdl_service_software_audio_mixer` and `register_software_audio_effect_processor`, with the previous processors' math. Behavior change: reconfiguring an echo rebuilds its processor, so its delay line restarts.
- **scale9-shape-raster.** The tiles overlay sets `RasterScaleMode::Screen` on non-scale9 raster shapes and `Display` on scale9 targets, then calls `draw_*_raster_shape`. Our retained layout (OpenFL world-times-display axis scale, device-pixel origin snap, 1.25x backing growth) is gone; Flight's Screen mode uses the transform's axis lengths and does not snap the origin.
- **wgpu-backdrop-pass.** `FlightDesktopFilters` enables Winit presented-frame capture the first time a backdrop blend appears, which gives the swap chain `COPY_SRC`. Cost: each later present also copies the frame to the capture buffer.
- **flight-wrap (Rust and web).** TextField sets `setRichTextWrappedTrailingWhitespace` per node: `Preserve` when any run is justified, else `Hang`. The per-format flag is gone, and Flight's tracking after a trailing space is accepted.
- **group spacing (web).** Dropped.
- **short-text-runs.** Dropped; budget numbers pending.
- **wgpu-bitmap-upload.** The tiles overlay keeps a copy of the last two mid-sized sprite bitmap uploads (64 KiB to 8 MiB). When a sprite's bitmap has a new version but the same bytes, size and alpha type, it moves Flight's cached texture entry to the new version instead of uploading.
- **wgpu-frame-prefix.** Stage3D's batch is submitted on its own before the frame that composites it. `frameBatches` in the Stage3D stats now reads 0.
- **flight-canvas.** Reduced to the `tiny-skia` dependency and making `draw_rich_text_to_canvas` and `layout_rich_text` public. Outlines come from `measure_font_with_text_host` and `get_glyph_outline_with_text_host`. The shape rasterizer finds its canvas through an address registry, so `Canvas2DContext` keeps no `Any` bound. Still needed: our tiny-skia canvas provider (OpenFL's monochrome glyph placement and the pixmap shared with the shape rasterizer), and the two GL rich-text internals for `BitmapData.draw` of a TextField into caller pixels. Moving onto Flight's native canvas host (`create_native_canvas_host`, the canvas scene renderer and `read_native_canvas_surface_pixels`) needs a pixel comparison against the PublicDesktopTextProbe captures first.

## Review outcomes (2026-12-16)

All eight review rows are deleted. Every host probe passes on SDL and Winit with the afc19e5d desktop SDK (hxcpp): window close, secondary windows (also HashLink), GLSL, sound (1764 mixed, 14112 looped, 3528 pending, 12288 streamed), gamepad, mouse lock and mouse lock across a focus change, Winit WGPU loss, context loss (SDL create,lost,create,restored; Winit unavailable,lost), X11 notices, Lime screen timeout, `PublicStageTouchProbe`, `LimeWgpuReadbackProbe` (Winit), `NativeProcessSmoke`, `LimeFullscreenProbe`, `LimeWindowPlacementProbe` and `PublicStageFullscreenDesktopProbe`.

| Patch | Replacement |
|---|---|
| `bindgen-native-host-types` | Flight's guard table (78bc1f08e), plus the new `bindgen-typed-host-carriers.patch` for three generator failures under the `FLIGHT_GL` facade (see `flight-upstream.md`) |
| `sdl-context-loss` | Flight's EGL reset handling (352fb1863); no overlay change |
| `flight-shell-process` | `flight_spawn_native_shell_process` with its refusal reason (`out_error`) |
| `flight-service-event-pump` | Gamepad overlay on `get_sdl_service_gamepad_connection` and the rumble capability; it keeps its own SDL event watch (see the upstream ask). Rumble now plays at the next service pump; a gamepad with no SDL name reports Flight's fallback name |
| `sdl-touch-pointer` | Flight ignores mouse-synthesized fingers (79144d016) |
| `winit-relative-mouse` | Flight reports each confined motion once (39e0eb7b3, 42b2542cf) |
| `window-controls` | `get_window_focus_state`, `get_window_fullscreen_state`, `get_window_screen_id`, the Winit screen query and display-mode capabilities, window bounds for the locked-pointer clamp, and the lent raw handle to find the SDL window |
| `winit-presented-readback` | `read_winit_host_presented_frame` for size and pixels; the in-submission capture is dropped as Flight declined it |
| `winit-x11-notices` | Kept and rebased; it now adds `x11-dl` itself, because Flight moved to `x11rb` |
| `sdl-allow-screensaver` | Kept, unchanged |

The process smoke needs a working directory argument; it was run with one.

### Builder checks

- Sound capture, HashLink and hxcpp, SDL and Winit: PASS, identical PCM counts to edba4918 (1764 mixed, 14112 looped, 3528 pending, 12288 streamed frames).
- Lime OpenAL captures, HashLink, SDL and Winit: echo, direct filter (32768 continuous frames), filtered sends, gain clamp, queue (8192/6144/4096 ordered frames; the gapless loop count is timing-dependent and only bounded below), source routing and device suspend (16384 decoded, 8192 queued frames preserved): all PASS.
- ConvolutionFlashProbe on screen (1015 pixels) and ConvolutionPreserveAlphaProbe, SDL and Winit: PASS.
- NativeStage3DWgpu Composition, Context, Resources and Indexed probes, SDL and Winit: PASS (separate-submit Stage3D batch).
- Six scale9/atlas native probes, SDL and Winit (atlas on SDL): PASS with `RasterScaleMode::Screen`.
- Gate native section: PublicDesktopStageProbe (backdrop pixels) and PublicDesktopTextProbe, SDL and Winit; tile rendering; graphics consumption; Stage3D SDL host and commands (GLX and EGL); Lime native GL (both EGL settings); consumer wrap native: PASS. Failures unrelated to these rows: NativeImageCodecSmoke does not compile and NativeBitmapOperationsSmoke reports BevelFilter pixels, both already failing at edba4918; the npm, Royale and AS3 steps need Royale and the npm reference.
- Web: the gate's web section passes except three Stage3D DOM/zoom checks and the scale9 shader-quad pixel check, which fail identically on edba4918 builds in this Chromium setup ("Failed to get WebGL2 context"). Consumer wrap web and web package, PublicTextWebSmoke and the ESM `byte-array-compression` scenario pass.
- New failure outside builder rows: PublicClipboardProbe on Winit (HashLink and hxcpp) throws "Unexpected clipboard format count"; SDL passes. Reported to review.
- Not measured: the GamepadTest first-attachment budget (short-text-runs) and its camera upload count (wgpu-bitmap-upload). Both need the paired GamepadTest protocol with the guarded Cairo build. The budget already failed with the patch at earlier pins.
