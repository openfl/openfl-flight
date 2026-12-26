# Flight re-pin candidate: d1878d0 (flight-hx 032405e8)

Measured by review on 2026-12-14. This is not adopted yet; the current pin stays Flight 27d25647 via flight-hx 04588d99.

- flight-hx `032405e826e00fed4d0e541b9c6bdd4d354d4b4b`, "pin Flight develop to d1878d0".
- Flight `d1878d01d0026862e5e41efcb1c0e3c0ae865533`, 138 commits after 27d25647 (a descendant).
- The flight-hx manifest still carries only `0022-preserve-path-release.patch`.
- The build hooks in `scripts/build-flight-desktop.mjs` still match: the host-profile feature and define strings, and the `if (hlInclude) {` entry.

## Strict cumulative triage of our 47 patches

30 apply, 17 conflict, and none are fully absorbed (no patch reverse-applies). At 27d25647 all 47 apply.

### Upstreamed: verify, then drop or shrink

| Patch | Upstream commit | Notes |
|---|---|---|
| `native/desktop-graphics/gl-vector-clip.patch` | a9fd063b6, restore clip contour buffer binding | Same fix. Drop. |
| `scripts/flight-render-proxy-kind-web.patch` | b79d70137, restore source kind after adapter disengages | Fixed in Rust and TS. Drop if the render-proxy cases stay green. |
| `scripts/flight-render-pass-cleanup-web.patch` | d3e9920fe, clean up after failed node draws | Drop if the failed-draw cases stay green. |
| `native/compression/flight-zlib-stream.patch` and `scripts/flight-zlib-stream-web.patch` | 38430f584, accept suffix bytes after the zlib trailer | Partial. Rebase what is left: the dynamic Huffman tree checks and the stream member status. |

### Upstream changed the semantics: rebase against fixtures

- `native/desktop-text/flight-wrap.patch` and `scripts/flight-wrap-web.patch`.
  - Upstream cdb2dca77 now hangs every space before a wrap.
  - Our opt-in `retainWrappedTrailingSpace` must be re-checked against the TextField fixtures. It may shrink or be dropped.
- `scripts/flight-text-dom-spacing-web.patch` and `scripts/flight-text-sampling-web.patch`.
  - Upstream cfa541908 adds per-run kerning, and 4c02fd8f8 adds text raster controls.

### Context drift only: mechanical rebase

| Patch | What changed upstream |
|---|---|
| `native/desktop-gamepad/flight-service-event-pump.patch` | 03062f1a3 added documentation lines only. |
| `native/desktop-audio-samples/flight-sample-streams.patch` | Crate renamed from flight-host-audio-mixer to flight-media-mixer (1bd4c46df). Voice effect chains and buses were added. |
| `native/desktop-text/system-font-style.patch` and `native/desktop-text-canvas/flight-canvas.patch` | `opentype_backend.rs` was rewritten for hinting and raster options (7457f78ec, 42b98d92f). |
| `native/desktop-filters/wgpu-glsl.patch` | `flight-ffi/Cargo.toml` and `Cargo.lock` only. |

### Structural: the FFI host refactor

`host_seam.rs` gained 1028 lines and lost 269. It now has native loop owners, SDL GL and WGPU owners, and window position on open. These patches need rebasing:

- `native/desktop-window/winit-reuse-event-loop.patch`. Check first whether the explicit native loop owners (4108248e1) replace it.
- `native/desktop-window/multiple-native-windows.patch`.
- `native/desktop-window/sdl-context-loss.patch`.

## builder: text and compression

Rebased on d1878d01 by builder on 2026-12-14. The project checker (`node scripts/check-flight-source-patches.mjs`) passes all 40 patches, combined with review's commits. "Crate tests" means the patched Flight tree's own Rust or Vitest suites for the touched packages. Probe and fixture results are in the verification table below.

| Patch | Disposition | Upstream commit | Crate evidence | Probes (results below) |
|---|---|---|---|---|
| `native/compression/flight-zlib-stream.patch` | Reduced. `decompress_deflate` now follows upstream and ignores bytes after the first member's trailer. The patch keeps the checked raw decode, `decompress_zlib_member` and the member status. Our adapters only call the member decoders (`openfl_flight_desktop_compression`), so their behavior is unchanged. | 38430f584, 275956f6a | `flight-compression` 106/106, including upstream's suffix tests | `ZlibFailureProbe`, ByteArray rollback and Lime Bytes zlib on HashLink and hxcpp |
| `scripts/flight-zlib-stream-web.patch` | Reduced, the same way: `decompressDeflate` follows upstream; checked raw decode, the member decoders and inspection remain. The web route always uses the member decoders (`flight_esm`). | 38430f584 | `@flighthq/compression` 96/96 | `ZlibFailureProbe` on Chromium, npm ByteArray consumer |
| `native/desktop-text/flight-wrap.patch` | Rebased. Upstream hangs every space before a wrap and removes all-space groups. `retain_wrapped_trailing_space` is still needed: OpenFL keeps the wrapped space in justified text. It now stops the new multi-group trim at the first retaining group. The line-end tracking fix is unchanged. | cdb2dca77 | Text crates: textlayout, textformat, text, text-markup and textinput all pass | `PublicDesktopTextProbe`, `ConsumerWrapSmoke`, TextField fixtures. Watch non-justified lines ending in several spaces, which upstream now trims fully. |
| `scripts/flight-wrap-web.patch` | Rebased, the same way as native. | cdb2dca77 | textlayout 147/147, textformat 39/39 | `PublicTextWebSmoke`, `ConsumerWrapSmoke` on Chromium |
| `scripts/flight-text-dom-spacing-web.patch` | Dropped. Upstream sets `font-kerning` per run with the same mapping (`kerning === false` gives `none`, otherwise `normal`), and measures with it too. | cfa541908 | Same mapping in `computeTextFormatFontKerningString` | DOM rich text with kerning on and off |
| `scripts/flight-text-sampling-web.patch` | Reduced to group-positioned drawing. Text nodes now carry `smoothing` (default true), and GL binds the field's image with it. `TextField` sets `data.smoothing = true`, replacing the runtime `rasterSmoothingOverride`. The new raster controls are a no-op on web (the web host has no `setTextRaster`). | 82e4a6805, 4c02fd8f8, cfa541908 | scene2d-gl 304/304 with the group-spacing patch | `PublicTextWebSmoke`, `StaticTextDisplayProbe` |
| `native/desktop-text/system-font-style.patch` | Dropped. Upstream matches full names in system discovery and prefers family files over a full-name match. | 320ea8799 | Upstream discovery code reviewed | `PublicDesktopTextProbe` styled system faces |
| `native/desktop-text-canvas/flight-canvas.patch` | Rebased. The `create_outline_source` visibility hunk is gone, since upstream made it `pub(crate)`. `host-winit` keeps upstream's new `native-loop` with our `tiny-skia`. Upstream's by-format outline queries (420f19c62, 5e74dd32e) choose the face from the format, but the canvas must draw with the face shaping chose, so the accessor stays. | 7457f78ec, 42b98d92f, 4108248e1 | `cargo check --locked -p flight-ffi --features host-winit,host-text` | `PublicDesktopTextProbe` on SDL and Winit |

### Verification (builder half of the split)

Measured by builder on 2026-12-15 with the desktop SDK built at d2184ff6 and the externs-only web package from flight-hx 032405e8. All 41 patches pass the checker. Chromium 159 runs through `toolchain/bin/chromium`, ANGLE over Mesa GL under Xvfb; the container's SwiftShader Vulkan does not initialize. The controls use the pre-re-pin tree 03e9a683 with flight-hx 04588d99 (Flight 27d25647), in the same environment.

| Check | Routes | Result |
|---|---|---|
| `PublicDesktopTextProbe` | HL and hxcpp, each on SDL and Winit | PASS, 4/4 |
| `PublicDesktopStageProbe` (masks; covers the gl-vector-clip drop) | HL and hxcpp on SDL GLX, SDL EGL and Winit | PASS, 6/6. Winit passed after review restored wgpu-glsl. |
| `ConsumerWrapSmoke` native (`check-haxelib-wrap.sh native`) | hxcpp | PASS |
| `ZlibFailureProbe` | HL, hxcpp, Chromium | PASS |
| Lime 8.4 `utils.CompressionTest` (stock-passing IDs) | HashLink | 44/45, the same as before the re-pin. The remaining LZMA preset case is the known encoder gap. |
| Harness compare, `text` and `utils` | HashLink | 22 pass, 3 fail. The pre-re-pin control fails the same 3 with identical values. |
| Harness compare, `text` and `utils` | hxcpp | 22 pass, 3 fail. Same 3 cases and values as HashLink. |
| Browser fixture catalog (`run-js-esm.mjs --package all`) | Chromium | 104 pass, 2 fail, 20 blocked of 126. The pre-re-pin control fails the same 2 with identical values. |
| `PublicTextWebSmoke`, `StaticTextDisplayProbe`, `BrowserEmbeddedFontSmoke`, `PublicStageWebSmoke` | Chromium | PASS |
| `NativeCachedRenderEventProbe`, `NestedBitmapCacheWebSmoke`, the five `Public*RenderEvent*` probes, `PublicStageSamplingWebSmoke` (cover review's two web drops) | Chromium | PASS |
| `ConsumerWrapSmoke` web (`check-haxelib-wrap.sh web`) | Chromium | Fails to compile, on the pre-re-pin base too. Html5Esm uses `openfl._internal.flight.FlightEsmGenerator` before `includeSharedHost` adds `host/src`, a regression from f3f51854. Not re-pin related. Open. |

The re-pin-neutral failures, identical on both pins:
- Native: `text/text-field` autoSize width 42 (fixture 4), `text/text-field-behavior` formatMetrics height 33 (35), `text/unmapped` textHeight 28 (30).
- Chromium: `text/text-field` autoSize width 43.3 (4) and `text/text-field-behavior` formatMetrics width 142.7 (0).
They track this environment's text measurement, not Flight. Observations for this host have not been recorded. (Corrected 2026-12-22: the native three were not environmental. See flight-gaps, "Native harness baseline".)

The raster-control watch item is resolved: the native OpenFL text canvas sets `set_text_raster: None`, so upstream's light-hinting default never reaches desktop TextField pixels.

### Re-audit of applying patches (item 5)

| Patch | Status |
|---|---|
| `scripts/flight-text-group-spacing-web.patch`, `-canvas-spacing-web`, `-wgpu-spacing-web` | Still needed. Upstream cfa541908 sets `fontKerning` but still calls `fillText` for the whole run, so positioned fallback and tab placement need the group painter. Its kerning line now duplicates upstream. |
| `native/desktop-graphics/shape-command-numbers.patch` | Dropped by review (142d7c9ca6). |
| `native/desktop-text/flight-text-dev-profile.patch`, `native/desktop-bitmap/flight-bitmap-dev-profile.patch` | Replaced after this audit, with the MP3 one, by `native/cargo-dev-profile.toml` (see the review slice). The settings were still needed. Upstream's `Cargo.toml` changes add crates (media-openal, media-mixer rename, audio-effects) but no `profile.dev.package` settings. At 27d2, shaping ran 2,305 ms with the dev profile against 41 ms with ours. |
| `native/desktop-text/short-text-runs.patch` | Still needed. The hinting rewrite (7457f78ec, 42b98d92f) adds no shaping cache. `opentype_backend.rs` still shapes every run. |
| `native/desktop-bitmap/wgpu-bitmap-upload.patch` | Still needed. Upstream's edits to these files (f518856e7, 989286fec) add WGSL post-process state, not unchanged-bitmap reuse. |
| `native/desktop-graphics/scale9-shape-raster.patch` | Still needed at d1878d01. The only upstream touch (34d9f7eb2) adds a text-label `last_raster` field. Later: reduced at edba4918, deleted at afc19e5d (`5ef13ebb`) for Flight's `RasterScaleMode` ([afc1 notes](flight-repin-afc1.md)). |
| `native/desktop-bitmap/packed-region-rows.patch`, `native/desktop-filters/cache-clip.patch`, `scripts/flight-cache-clip-web.patch`, `scripts/flight-atlas-quad-raster-web.patch` | Still needed. None of 27d25647..d1878d01 touches their files. |


## New upstream capability relevant here

- `host-openal`, a default-off feature that reaches the OpenAL Soft engine from C, loaded at run time (4e028a940, 5415fdc16). This bears on lime-flight's OpenAL emulation and on the open native story for stock OpenFL over lime-flight.
- Native FLAC and Ogg Opus decoding through the audio host.
- GL blend modes registered from C, and shape command streams rebuilt token by token (349977154).
- Per-voice effect chains, buses, sends, and a listener with emitters on the software mixer and the web host.

## Re-pin procedure

Same as the 27d2 re-pin: see `agents/flight-repin-27d2.md`.
1. Slice by area: text, window and host, and the rest.
2. Each builder rebases or drops its patches until the strict apply is 0 CONFLICT.
3. Integration runs the same gate set.

## Review slice (2026-12-14)

Strict apply after the review slice leaves only builder's eight text and zlib patches in conflict. The SDL host, Winit host and media mixer crates pass `cargo check` with every applying patch. SDK build and probes are pending builder's native text patches.

| Patch | Result | Upstream | Gate |
|---|---|---|---|
| `gl-vector-clip` | Dropped | a9fd063b6, the same array-buffer restore. Our SDL stencil request stays in the window overlay. Upstream `flight_set_sdl_host_options_stencil` (b60381408) is not in the flight-hx Haxe externs. | Vector-clip display probes on SDL GL |
| `render-proxy-kind-web` | Dropped | b79d70137 restores `sourceKind` when the adapter returns null | Chromium `NestedBitmapCacheWebSmoke` |
| `render-pass-cleanup-web` | Dropped | d3e9920fe wraps the traversal in `finally`. Upstream also flushes the partial quad batch on a throw. | Chromium cached render callback retry |
| `wgpu-glsl` | Reduced to one Cargo line | Upstream's lockfile carries pp-rs and unicode-xid now. A WGSL round trip through 7e2167648 `glsl-to-wgsl` was tried and reverted: GLSL uniform vec2 arrays use an 8-byte stride, which WGSL rejects in uniform space (Winit `PublicDesktopStageProbe` ShaderFilter validation). Our overlays keep `ShaderSource::Naga`. | Winit `PublicDesktopStageProbe`, `NativeStage3DGLSLProbe` |
| `shape-command-numbers` | Dropped | 142d7c9ca6 exports `ShapeCommandNumbers`. Our patch stopped compiling as a duplicate export. | Shape and graphics probes |
| `flight-{mp3,text,bitmap}-dev-profile` | Dropped, settings kept | Not upstream. The same `profile.dev.package` keys now come from `native/cargo-dev-profile.toml`, copied to `.cargo/config.toml` above the build checkout. Cargo merges keys, so Flight's `debug = false` on flight-ffi stays. | `cargo build -v` in the d1878d01 workspace shows opt-level 3 for every profiled crate; desktop SDK build and probes |
| `sdl-close-requests` | Dropped | 2bdce6319 asks close listeners once per pump batch | `NativeWindowCloseRequestProbe` (veto, render, second close) |
| `window-controls` | Reduced | 7ee50ed5a adds a Winit cursor-position capability, which our warp now uses. `platform_window()` stays, because the display and window overlays need it. | `LimeMouseLockProbe` and window warp probes |
| `flight-service-event-pump` | Rebased | 03062f1a3 documents the lost press and release. Our observer fixes it, and the comment now says so. | `SharedLimeGamepadDesktopProbe` |
| `flight-sample-streams` | Rebased | Crate renamed to `flight-media-mixer` (1bd4c46df). Our device-level streams mix after upstream's new bus mix. | Desktop audio sample probes |
| `winit-reuse-event-loop` | Rebased | Upstream's native owners (4108248e1, a3a791eeb) still create one EventLoop per `create_winit_host`, so the reuse stays | Winit window recreate probes |
| `multiple-native-windows` | Rebased | The same; upstream's `close_requested_in_pump` is kept in our shared SDL event distribution | `NativeWindow` multi-window probes |
| `sdl-context-loss` | Rebased | GL context options pass through the composed SDL GL compatibility owner (2c526d6c9) | SDL context-loss probe |
| `winit-relative-mouse` | Kept | Already reduced at 27d2. Since then upstream added only cursor warp. | `LimeMouseLockProbe` |

New registry crates at d1878d01: bitstream-io 4.10.0, flac-codec 1.3.3, md5 0.8.1, no_std_io2 0.9.4, opus-pure 0.2.6, pp-rs 0.2.1 and unicode-xid 0.2.6.

## Builder patch removal (2026-12-15)

Requested by review (review-b7899742). The patch count is unchanged at 43. Every patch applies at d1878d01 (`node scripts/check-flight-source-patches.mjs`).

| Patch | Result | Upstream | Gate |
|---|---|---|---|
| `sdl-touch-pointer` | Kept | d1878d01 marks a primary contact, but drops SDL's touch-generated mouse events. SDL builds that stream from its own cursor state: it drops a move that leaves the shared cursor position unchanged (real mouse moves and warps set that position too), suppresses moves in a relative-mode window, and never passes the tracked finger to another contact. Upstream's primary contact does pass to a remaining finger. The adapter cannot rebuild the stream exactly. The `SDL_MOUSE_TOUCHID` drop also stays, because upstream lacks it. | No change; `PublicDesktopStageContactProbe` and `SharedLimeTouchSmoke` inject at the Haxe layer and are unaffected |
| `lime-touch-metadata` | Kept | Upstream's own SDL test maps raw `(touch, finger)` pairs `(10, 101)`, `(10, 102)`, `(20, 201)` to `(0, 1)`, `(0, 2)`, `(1, 3)`. Lime reports the raw IDs, which cannot be derived from the normalized ones. New upstream ask: native touch identities. | No change |
| `winit-relative-mouse` | Reduced, 320 → 273 lines | The lock request that survives focus loss, and the re-grab on focus, moved to the desktop window adapter. It now runs on upstream's `HostInputPointerLockCapability` and `HostInputFocusCapability`. The X11 window ID moved to `winit-x11-notices`, its other Flight user. Still in Flight: the clamped locked position, which also feeds Flight's button, wheel, leave and cursor-position reports; and the private XInput2 raw-motion connection, which must replace winit's doubled deltas inside the pump before that clamping. | `LimeMouseLockProbe` with `check-native-lime-mouse-lock.sh`, plain and `--focus-change`: PASS before and after on Winit X11 HashLink and hxcpp, and on SDL HashLink, with identical coordinates. With the adapter's focus-in re-lock disabled, `--focus-change` fails (`[[80,30],[120,30],[120,30]]`). |
| `winit-x11-notices` | Rebased | It now carries `WinitHost::x11_window_id`. | The same SDK builds |

## Review native verification (2026-12-14, HashLink 1.14, Xvfb, Mesa llvmpipe/lavapipe)

SDK built from 69f7412f with 41 patches. Native runs need `WAYLAND_DISPLAY` and `WAYLAND_SOCKET` unset, as `gate.sh` does.

| Probe | SDL GL | Winit | Covers |
|---|---|---|---|
| `NativeWindowCloseRequestProbe` | PASS (44253e36) | not run | `sdl-close-requests` drop |
| `NativeSecondaryWindowsProbe` | PASS (44253e36) | PASS (44253e36) | multiple-native-windows, winit-reuse-event-loop |
| `NativeStage3DLossSmoke` (context loss define) | PASS (44253e36) | PASS (44253e36) | sdl-context-loss |
| `NativeStage3DWgpuLossProbe` | n/a | PASS (44253e36) | WGPU device loss |
| `NativeStage3DGLSLProbe` | PASS (44253e36) | PASS (69f7412f) | wgpu-glsl, naga IR |
| `NativeStage3DWgpuResourcesProbe` | n/a | PASS (69f7412f), hash unchanged | WGPU uploads |
| `PublicDesktopStageProbe` (ShaderFilter) | PASS (69f7412f) | PASS (69f7412f) | wgpu-glsl; it failed with the WGSL round trip |
| `NativeSoundPlaybackProbe` with PCM capture | PASS (44253e36) | PASS (44253e36) | flight-sample-streams |
| `SharedLimeGamepadDesktopProbe` (subframe) | PASS (44253e36) | PASS (44253e36) | flight-service-event-pump |
| `LimeMouseLockProbe` | PASS (44253e36) | PASS (44253e36) | winit-relative-mouse, window-controls warp |

Still to run:
- hxcpp builds of the same probes.
- Builder's native text, compression and graphics probes, which were blocked on the GL extern fix until 44253e36.
- The full `gate.sh`, which needs Royale, the AS3 samples and the npm reference.

### Review hxcpp runs (7319acad SDK tree, the same 41 patches)

PASS on SDL GL and on Winit:
- `NativeWindowCloseRequestProbe`: veto, frame after the veto, accepted close, exit. This also adds the Winit case.
- `NativeSecondaryWindowsProbe`.
- `NativeStage3DGLSLProbe`.
- `NativeSoundPlaybackProbe` with PCM capture.
- `SharedLimeGamepadDesktopProbe` (subframe).
- `LimeMouseLockProbe`.

`NativeStage3DWgpuLossProbe` also passes on Winit.

Combined with builder's half, every probe named in the patch rows passes on HashLink and hxcpp. The full `gate.sh` (Royale, AS3 samples, npm reference) has not been run.
