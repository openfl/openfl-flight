# Upstream Flight patch review (2026-12-15)

Flight upstream reviewed our 43 patches against Flight eead66e5, two commits past our pin, by reading source only. The user relayed the review. Every API it names already exists at our pin edba4918, so every item can be acted on now. The rule from upstream: confirm each removal with our fixtures, and report any fixture that disagrees.

The Status column is ours. Each item still follows the re-pin rules in `flight-repin-edba.md`: a patch is removed only when the checks covering it pass without it, and no expectation is edited.

## Delete (Flight already does this)

| Patch | Upstream note | Owner | Status |
|---|---|---|---|
| `flight-cache-clip-web`, `desktop-filters/cache-clip` | `resolve_render_proxy_clip_transform` is used by `pushClip`, `push_gl_clip` and `push_wgpu_clip`. Keeping the patch is harmful, because the correction is applied twice. Evidence 4. | builder || Deleted. PublicStageAppearanceWebSmoke (Chromium) and PublicDesktopStageProbe (SDL and Winit, HL and hxcpp) pass without them (evidence 4). |
| `gl-cache-color` | `draw_gl_render_cache` uses the colour fold; call `register_gl_color_adjustment_material_feature`. Evidence 5. | builder || Deleted. desktop-tiles already calls register_gl_color_adjustment_material_feature. Cached color transforms composite correctly on SDL GL and Winit wgpu (PublicDesktopStageProbe appearance pixels), and the cached ColorMatrixFilter row passes on both (evidence 5). |
| `flight-atlas-quad-raster-web` | `computeRasterOrigin` snaps every raster shape. It rounds where we floor, so check for a 1px difference. | builder || Deleted, along with our pixelAlignedRaster flag. Native StageScale9ShaderQuadProbe passes on SDL and Winit. The Chromium --scale9-shader-quads check fails at (40,83) with 2A2D31 at both edba4918 and d1878d01, so there is no 1px change in this environment; that pixel is ANGLE-specific. |
| `packed-region-rows` | extract, write and fill already copy spans | builder || Deleted. The NativeBitmapOperationsSmoke region copies and fills pass; its later BevelFilter failure is the same at d1878d01. |
| `wgpu-compressed-copy-extent` | the upload copies whole blocks | builder || Deleted. NativeStage3DWgpuResourcesProbe passes on Winit, and its bytes equal SDL GL (c6be105c). |
| `wgpu-mipmap-layers` | `generate_wgpu_mipmaps` loops over layers | builder || Deleted. Same probe: cube mips match SDL GL. |
| `flight-text-canvas-spacing-web`, `flight-text-wgpu-spacing-web`, `flight-text-sampling-web` | Flight sets letterSpacing and fontKerning itself; the sampling patch has no sampling content left | builder || Deleted. The gate web section passes, including --public-text and the text render-event smokes. |
| `video-subsystem-lease` | use `get_sdl_service_power_keep_awake_capability` (windowless) and remove our direct SDL screen-saver calls | review | |
| `lime-touch-metadata` | device_id and pointer_id are stable; derive the legacy numbering in the adapter | review | |
| `winit-x11-notices` | use subscribe_expose, subscribe_state and subscribe_visibility, which we disable on X11 today; enable them and report any notice that does not arrive | review | |

## Reduce

| Patch | Upstream note | Owner | Status |
|---|---|---|---|
| `flight-sample-streams` (first) | It runs a second stream system inside Flight's mixer. Use queue_stream_samples, get_stream_pending_length, get_stream_position, set_source_gain, set_source_pan, suspend_device, and AudioFilterEffect via set_source_effects; derive end-of-input from pending length. Keep only echo with damping and taps, and per-source sends. | builder | Reduced. The overlay now uses the stream capability (queue, pending length, position), set_source_gain/pan, suspend_device/resume_device and LowShelf/HighShelf AudioFilterEffect via set_source_effects. End of input is tracked in the overlay (finished and zero pending). The patch keeps only auxiliary echo slots (two taps, damped feedback, spread) and per-source filtered sends, tapped before the source's effects; the second stream system and mixing-suspend are gone. NativeSoundPlaybackProbe PCM counts are identical (1764/14112/3528/12288) on HL and hxcpp, SDL and Winit. The Lime echo, direct-filter, filtered-send, gain-clamp, queue and suspend captures pass on SDL and Winit. Flight's filter runs in f32 and restarts its state when the chain is replaced; no capture distinguishes either. |
| `flight-zlib-stream` (Rust and web) | Use decompress_deflate_member, decompress_deflate with raw framing, and explain_deflate_decompress, and map our 19 message names from Flight's six reasons in the adapter. Keep only partial output and consumed length on failure. | builder || Reduced to inspect_deflate_member (partial output, consumed length, reason). Messages are mapped in CompressionBuffers: header fields come from the bytes, and other data errors get a generic message. ZlibFailureProbe passes on HL and web; flight-compression tests 118/118. |
| `wgpu-backdrop-pass` | drop the pass-resume hunks; keep the two surface copy-usage lines | builder || Reduced to COPY_SRC at winit surface creation, in configure_surface, and on the skipped-frame texture. PublicDesktopStageProbe backdrop pixels pass on Winit. |
| `scale9-shape-raster` | Drop the pixel-aligned flag hunks and move the mesh-decline logic into our own shape renderer. Keep the layout resolver until a per-axis raster scale mode lands. | builder || Reduced. The flag hunks are gone; mesh-decline moved to the tiles overlay. The remaining hook is draw_*_raster_shape_with_layout plus ShapeRasterLayout/Cache/Resolver and a raster_cache slot. With no resolver it runs upstream's path. All six scale9/atlas native probes pass on SDL and Winit. |
| `flight-wrap` (Rust and web) | Drop the zero-length group hunks. Keep the retain hunk until nodes can reach wrappedTrailingWhitespace; tracking after a trailing space stays ours. | builder || Reduced (rebased; the zero-length group hunks are gone). PublicDesktopTextProbe and the haxelib desktop wrapping check pass on SDL and Winit; --public-text passes in Chromium. |
| `flight-text-group-spacing-web` | drop the fast path; keep the fallback only if we support contexts without letterSpacing | builder | |
| `flight-canvas` | Outlines move to get_glyph_outline_with_text_host, get_glyph_outline_advance_with_text_host and get_glyph_index_for_code_point_with_text_host. The rasteriser moves to the host-canvas feature and create_native_canvas_host, and readback to read_native_canvas_surface_pixels. Keep the two GL rich-text internals. | builder | |
| `sdl-touch-pointer` | drop hunk 1 (synthesise mouse from the primary touch pointer); keep hunk 2. Evidence 3. | review | |
| `window-controls` | drop every use that has a capability (focus, fullscreen, opacity, icon, cursor position, text input, screen modes); keep only what needs the SDL window | review || In progress. The remaining Winit uses are window focus (pointer-lock policy and `openfl_desktop_window_active`), fullscreen state, and the current monitor with its list (Lime `Display` and display modes). At edba4918, `HostInputFocusCapability` only subscribes, `HostWindowFullscreenCapability` only sets, and `HostScreenQueryCapability` lists screens without saying which one holds the window. Plan: track focus and fullscreen in the adapter from the subscriptions and AppWindow state, and map the window to a screen from its bounds. Verify on the Winit display probes once the SDK builds. The SDL window accessor stays, because it needs the SDL window. |
| `winit-relative-mouse` | compute clamped positions from pointer_move_relative; keep the X11 raw-motion part. Evidence 1. | review | |
| `flight-service-event-pump` | Drop the queue flush, which breaks the service rule of never draining SDL's queue. Keep the rest until instance id, counts, extension buttons and remap land. If our tests need the flush, say why. | review || Flush dropped; the patch no longer pumps or flushes SDL. Gamepad probe pending the SDK build. |

## Keep (Flight work queued)

The five convolution patches (wgpu alpha parity and 15x15 kernels), `bindgen-native-host-types` (a generator fix is queued), `sdl-context-loss` (reset notification on EGL), `flight-shell-process` (launch refusal at spawn), and `winit-presented-readback` and `short-text-runs` (performance work, queued).

## Ours to own

| Patch | Upstream note | Owner | Status |
|---|---|---|---|
| `wgpu-glsl` | enable the dependency's features from the crate that builds the binary; no source patch needed. Evidence 2. | review || Done (7c4b1af7). The patch is removed; build-flight-desktop.mjs adds `wgpu/glsl` and `wgpu/naga-ir` to the cargo feature list. `cargo check -p flight-ffi --features host-winit,host-video-wgpu,wgpu/glsl,wgpu/naga-ir` passes on clean edba4918. Probe run pending the SDK build. |
| `wgpu-bitmap-upload` | not planned upstream; stop invalidating unchanged bitmaps instead | builder | |
| `wgpu-frame-prefix` | not planned upstream; our separate-submit fallback has the same ordering | builder | |

## Evidence wanted (fixture name and observed values)

1. Under an X11 confined pointer on winit, is raw relative motion delivered twice? (review)
2. Does translate_glsl_to_wgsl fail validation for a uniform array of two-component vectors? Send the smallest shader that fails. (review)
   **Answer: yes.** The smallest failing shader, run through `translate_glsl_to_wgsl` at edba4918 in a throwaway crate test:
   ```glsl
   #version 450
   layout(set = 0, binding = 0) uniform U { vec2 offsets[2]; };
   layout(location = 0) out vec4 color;
   void main() { color = vec4(offsets[0], offsets[1]); }
   ```
   Translation succeeds: the naga module built from the GLSL passes the translator's validation. The emitted WGSL declares `offsets: array<vec2<f32>, 2>` in `var<uniform>`, and parsing and validating that WGSL fails with `GlobalVariable { name: "global", source: Alignment(Uniform, [1], ArrayStride { stride: 8, alignment: Alignment(16) }) }`. That is the error wgpu raises when it creates the module. The same shader with `vec4 offsets[2]` validates. In our tree this is the Winit `PublicDesktopStageProbe` ShaderFilter case (`flight-repin-d187.md`), which is why our overlays submit naga IR (`ShaderSource::Naga`) rather than the WGSL.
3. Does SDL deliver mouse-synthesised finger events with default hints? (review)
4. With both cached-clip patches removed, do our cached-clip fixtures pass? (builder) Yes: PublicStageAppearanceWebSmoke on Chromium and PublicDesktopStageProbe on SDL and Winit (HL and hxcpp) pass at edba4918.
5. On wgpu, does a cached node with a colour matrix composite correctly? (builder) Yes for our fixtures: a cached ColorMatrixFilter container and a cached node under a colour transform both match their expected pixels on Winit and SDL. No OpenFL fixture puts a colour matrix adjustment directly on a cached proxy.

Answers go back to the user to relay upstream.
