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
| `shared/native/process/flight-shell-process.patch` | conflict | delete | d659023a7, 7e55cd523 | review |
| `native/desktop-gamepad/flight-service-event-pump.patch` | 3-way | delete | e0be276d8 | review |
| `native/desktop-input/sdl-touch-pointer.patch` | conflict | delete | 79144d016 | review |
| `native/desktop-window/winit-relative-mouse.patch` | conflict | delete | 39e0eb7b3, 42b2542cf | review |
| `native/desktop-window/window-controls.patch` | OK | delete; window state queries, lent raw handles | a3a0961dd, 7e55cd523 | review |
| `native/desktop-window/winit-presented-readback.patch` | OK | declined; drop | — | review |
| `native/desktop-display/sdl-allow-screensaver.patch` | OK | keep (reported) | — | review |
| `native/desktop-window/winit-x11-notices.patch` | conflict | keep (reported); rebase | — | review |
