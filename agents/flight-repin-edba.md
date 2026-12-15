# Flight re-pin: edba4918 (flight-hx 1c0a5ae0)

Started by review on 2026-12-15. The goal (user, 2026-12-15) is to follow each new Flight pin in order and remove our Flight patches as upstream takes over their behavior. Each patch that remains stays neutral and is listed in `agents/flight-upstream.md`, so the user can direct Flight to take it next.

- flight-hx `1c0a5ae0fc1c39899fc8d2ed688e2146cf915347`, "pin Flight develop to edba491".
- Flight `edba4918294319709a8d6307ba14663227490ab4`, 43 commits after d1878d01.
- The flight-hx manifest still carries only `0022-preserve-path-release.patch`.
- Archives are made with `git archive --format=tar.gz`, no prefix:
  - `flight-edba4918.tar.gz`, sha256 dcce2346…1625;
  - `flight-hx-1c0a5ae0.tar.gz`, sha256 b3ad05e0…13aa.

## Triage

The method matches the d1878d01 re-pin. Each web patch is applied alone to clean source. The native patches are applied in build order after the flight-hx manifest. Result: 16 apply unchanged and 27 conflict. No patch reverse-applies cleanly. The upstream column lists the Flight commit that looks like it takes over the patch's behavior. That is a candidate only, until the patch's checks pass without it.

| Patch | Upstream candidate | Owner |
|---|---|---|
| `scripts/flight-wrap-web.patch`, `native/desktop-text/flight-wrap.patch` | f4d221619, ce3bcf2d1 (`wrappedTrailingWhitespace` option) | builder |
| `scripts/flight-cache-clip-web.patch`, `native/desktop-filters/cache-clip.patch` | 30965df13, e7ec79c9e, e8f47e434 (cached clip in node space) | builder |
| `native/desktop-filters/gl-cache-color.patch` | 079406d22 (cached colour scale and bias on GL), 66c513af5 (bake without node alpha) | builder |
| `native/desktop-filters/wgpu-backdrop-pass.patch` | 74b78e2a0, a6498916f, b18146dd4 (pass resume scissor and stencil) | builder |
| `scripts/flight-atlas-quad-raster-web.patch`, `native/desktop-graphics/scale9-shape-raster.patch` | 0795c3751 (rasterize at a caller-chosen scale; `RasterScaleMode`) | builder |
| `scripts/flight-zlib-stream-web.patch`, `native/compression/flight-zlib-stream.patch` | 9abb24fb6 (Huffman table checks), d53bafeef (one DEFLATE member with consumed length) | builder |
| `native/desktop-stage3d-wgpu/wgpu-mipmap-layers.patch` | 57da73883 | builder |
| `native/desktop-stage3d-wgpu/wgpu-compressed-copy-extent.patch` | 2a688a90a | builder |
| `native/desktop-bitmap/packed-region-rows.patch` | 23b6c822d | builder |
| `native/desktop-gamepad/flight-service-event-pump.patch` | c3c0b5be4 (ordered gamepad service events, raw hats, identity, rumble) | review |
| `native/desktop-window/winit-reuse-event-loop.patch` | 54b8103c0, 19c260be1, d55e82d9e, 831857a33 (one shared winit loop) | review |
| `native/desktop-window/multiple-native-windows.patch` | 948f18561, 8d7d6945a, 9a99addc5, ff1162abc, 64bea8cd0 | review |
| `native/desktop-window/window-controls.patch` | 34e6944a4, 6959692f2, 4f1ae7a56 (`set_window_frame`) | review |
| `native/desktop-window/window-notifications.patch`, `native/desktop-input/host-pointer-leave.patch` | 1b30f5984 (pointer enter, window expose) | review |
| `native/desktop-window/sdl-context-loss.patch` | 1b30f5984 (same-window SDL GL restore), 232dcc1df | review |
| `native/desktop-display/video-subsystem-lease.patch` | bb0d2fd57, 70920da76 (service keep-awake) | review |
| `native/desktop-window/winit-relative-mouse.patch`, `winit-x11-notices.patch`, `winit-presented-readback.patch` | probably conflicts carried over from the window chain; rebase after the patches above | review |

The 16 that apply unchanged are `flight-text-{group,canvas,wgpu}-spacing-web`, `flight-text-sampling-web`, `flight-wgpu-convolution-web`, `flight-gl-convolution-size-web`, `flight-sample-streams`, `flight-canvas`, `wgpu-glsl`, `bindgen-native-host-types`, `wgpu-bitmap-upload`, `short-text-runs`, `flight-shell-process`, `sdl-touch-pointer`, `lime-touch-metadata`, `wgpu-frame-prefix`, and the three convolution patches. Each owner re-audits its own for removal against the new upstream commits: e5a647348 (mixer effect registry), edba49182 (text layout caching) and 1b30f5984.

## Rules

- Remove a patch only when the checks that cover it pass without it. Fixtures and Flash references are the truth, and no expectation is edited.
- Where upstream now provides the behavior through a different API, adapt our overlay or Haxe to it. Keep only the remainder as a patch.
- Record each outcome in this table, in `agents/flight-gaps.md` and in `agents/flight-upstream.md`.

## Builder outcomes (2026-12-15)

The per-patch outcomes and their checks are in the Status column of
`flight-upstream-review-edba.md`. In short:
- **Deleted, with their checks passing:** both cache-clip patches, `gl-cache-color`, `flight-atlas-quad-raster-web`, `packed-region-rows`, `wgpu-mipmap-layers`, `wgpu-compressed-copy-extent`, and the three web text patches (canvas spacing, WebGPU spacing, sampling).
- **Reduced:** zlib (Rust and web), `scale9-shape-raster`, `flight-wrap` (Rust and web), `wgpu-backdrop-pass`.
- **Still open:** `flight-sample-streams`, `flight-text-group-spacing-web`, `flight-canvas`, `wgpu-bitmap-upload`, `wgpu-frame-prefix`.

Verification at edba4918:
- every remaining patch applies;
- the desktop SDK builds;
- the gate web section and the native display, text, sound, Stage3D-resource and scale9 checks pass on SDL and Winit.

Failures seen at edba4918 that the builder slice does not cause:
- Chromium `--stage3d-dom`, `--stage3d-zoom` and `--stage3d-zoom-hidpi`, and the `--scale9-shader-quads` pixel at (40,83). These fail the same way at d1878d01: ANGLE initialization in this environment.
- `NativeBitmapOperationsSmoke`: the BevelFilter pixels, which fail the same way at d1878d01.
- `NativeImageCodecSmoke`: the probe calls `NativeImageCodecs.decodeBase64` with two arguments, but ours takes one. This predates the re-pin.
- `Stage3DSdlHostProbe`: `readSdlHostGlPixels` now takes a `GlContext`.
- `LimeNativeGLSmoke`: a second SDL window is refused as "another flight-host-sdl instance is already live". This and the previous row are window and host chain issues.
