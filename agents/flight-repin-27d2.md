# Flight 27d25647 re-pin

The [text, audio and compression disposition](flight-repin-27d2-text-audio.md)
records the upstream changes, remaining patches and probes for that slice.

## Builder2 · Window, input, display, host and process

The clean-source apply check used the Flight 27d25647 tree. The combined
producer applies Flight-hx's path-release patch before the OpenFL patches.
The evidence column names the fixture or probe for the behavior in each row.

| Patch | Disposition | Flight API and OpenFL behavior | Evidence |
| --- | --- | --- | --- |
| `flight-service-event-pump` | Reduced | `b53183189` lets `SdlServiceHost` sample gamepads without claiming the SDL queue. Keep an opt-in event watch for ordered native IDs, raw and mapped controls, hats, remaps and exact motor magnitudes. The existing bridge continues to use one SDL service owner. | `NativeDesktopGamepadBridgeSmoke`, `SharedLimeGamepadDesktopProbe`, GamepadTest |
| `fullscreen-state` | Superseded | `2447289ee`, `f260aa3fe` and `0bb7813b7` establish the native fullscreen transition and state subscriptions. The Rust overlay uses the live SDL fullscreen flag and Winit window fullscreen state for the immediate getter. | `PublicStageFullscreenDesktopProbe`, `check-fullscreen-x11.sh` |
| `text-input-rect` | Superseded | `55b950b64`, `f260aa3fe` and `0bb7813b7` provide the text input candidate-area capability. The overlay uses it for Winit logical coordinates and shares the existing SDL area setter, which can pass a null rectangle for Lime's reset operation. | `NativeDesktopKeyboardSmoke` and the SDL native candidate-area set and reset probe |
| `host-pointer-leave` | Reduced | `e597f2e54` and `0bb7813b7` deliver `InputIngressSink.pointer_leave`. Keep the native enter subscription to distinguish crossing from motion and preserve message order. | `NativeDesktopPointerSmoke`, `PublicDesktopStageProbe` |
| `sdl-touch-pointer` | Reduced | `705fd3f1c` recognizes SDL touch-generated mouse events. OpenFL still consumes flagged synthetic mouse events for Flash mouse compatibility. Keep their flag and suppress SDL mouse-generated finger events. | `PublicDesktopStageContactProbe`, `SharedLimeTouchSmoke` |
| `lime-touch-metadata` | Reduced | `e597f2e54` and `1e138f5c1` provide normalized device IDs and contact geometry. Keep original SDL IDs and Winit contact IDs for Lime's legacy narrowing. Winit's first generated device ID remains 1 in Lime. | `SharedLimeTouchSmoke` and the SDL event-queue probe |
| `sdl-close-requests` | Retained | `c117f265e` guards accepted terminal events. A veto keeps the host live, so the SDL automatic-quit hint is still needed before window creation. Explicit quit still reaches the close listener. | `NativeWindowCloseRequestProbe` with veto, continued rendering and second close |
| `winit-reuse-event-loop` | Retained | Flight still creates an owned event loop per host. Cache the loop on its creator thread and preserve the native teardown pump and power-capability cleanup. | `NativeSecondaryWindowsProbe`, `NativeApplicationLifecycleProbe` |
| `multiple-native-windows` | Retained | Flight's native host notes leave the shared pump out of scope. Keep per-window SDL and Winit queues, per-window destruction and decorations, and release the shared loop borrow before running callbacks. Apply after the close and Winit reuse patches. | `NativeSecondaryWindowsProbe` on both hosts |
| `window-controls` | Reduced | `0bb7813b7` and `f260aa3fe` provide window icon pixels and candidate areas. The overlay uses the Winit appearance capability while retaining SDL's boolean result. Keep creator-thread native window access and Winit pointer warp. | `LimeWindowPlacementProbe`, `LimeMouseLockProbe`, `NativeSecondaryWindowsProbe` |
| `ime-ranges` | Superseded | `83f4065dc`, `55b950b64` and `d816a668b` deliver composing text and selection through `InputIngressSink.text_edit`. Convert Flight's UTF-16 endpoints into character start and length for Lime and keep unreported selections at `-1/-1`. | `NativeDesktopKeyboardSmoke` and the native IME range probe |
| `drop-files` | Superseded | `0e6fb3ec3`, `c0822f938` and `d816a668b` expose `HostInputDropFileCapability.subscribe`. Subscribe with the owning host's input target and preserve the existing UTF-8 event queue. | SDL native drop probe with two windows, a Unicode filename and a short-buffer retry |
| `window-notifications` | Reduced | `eee152ac3`, `f260aa3fe`, `d816a668b` and `0bb7813b7` supply visibility, focus and placement subscriptions. Use those for SDL and the relevant Winit events. Keep SDL exposure and application foreground/background, and the Winit application lifecycle distinction. | `NativeApplicationLifecycleProbe`, `LimeX11WindowNotificationsProbe` |
| `window-modes` | Superseded | `2447289ee` and `0bb7813b7` expose screen mode enumeration and exclusive fullscreen. The OpenFL-side state retains the exact selected record and the nearest-mode policy, separate from the integer refresh value returned to Lime. | `LimeFullscreenProbe`, `PublicStageFullscreenDesktopProbe` |
| `video-subsystem-lease` | Retained | `013eee645` provides a keep-awake lease on a live host. Lime display and screen timeout calls also work outside a window lifetime, so they still need to retain SDL's Rust video context independently. | `LimeScreenTimeoutProbe` before and after window lifetime |
| `winit-relative-mouse` | Reduced | `d816a668b` adds pointer lock, cursor visibility and relative ingress. Keep focus-reacquisition, a separate XInput 2.1 raw stream during X11 confinement, and clamped coordinates alongside full deltas. | `LimeMouseLockProbe`, `check-native-lime-mouse-lock.sh` |
| `winit-x11-notices` | Reduced | `0bb7813b7` and `d816a668b` add portable placement and visibility. Retain X11 exposure, map/unmap and EWMH state handling, with reparent filtering. The overlay chooses that stream for X11 placement and visibility. | `LimeX11WindowNotificationsProbe` with `-D borrow_openfl_window`, driven by `check-native-lime-x11-notifications.sh` |
| `winit-presented-readback` | Reduced | `2bbf02bc5` and `d76e41fdc` provide opt-in presentation capture and packed RGBA readback. Keep a size query that does not map the buffer. The overlay checks the requested rectangle, waits up to one second and copies rows. The retained render hook keeps the capture in the frame submission. | `LimeWgpuReadbackProbe` and frame submission instrumentation |
| `sdl-context-loss` | Reduced | `c469b1bab` provides reset detection and `HostGlCapability.subscribe`. Keep the EGL robustness attribute and same-window context replacement, and subscribe the existing OpenFL context-loss signal to the native provider. Flight's SDL C entry point also passes the context creation options when borrowing its surface, as the upstream provider now validates those options. | `NativeSecondaryWindowsProbe` and the standalone `NativeStage3DLossSmoke` on SDL GLX and EGL |
| `flight-shell-process` | Retained | The stock shell spawn still represents an OS launch refusal as an exited process. The checked spawn is required to distinguish OpenFL error 3219 from a successfully launched child that exits 127. | `NativeProcessSmoke` on HashLink and hxcpp |

The offline composed SDK used Flight `27d25647e94eeb696bbd14bf6965cd081b20d097`
and Flight-hx `04588d99d902c241f51a401245c10f3e30120940`. All 47 strict
source-patch checks passed. The package verified 27,835 FFI symbols on each
backend and all three native artifact hashes. Nineteen SDL and Winit Rust
tests passed. The legacy interpreter control passed all 125 scenarios.

The packaged SDK passed 50 Linux X11 probe runs on HashLink and 50 on hxcpp.
Each runtime passed 16 with SDL GLX, 16 with SDL EGL and 18 with Winit. The matrix included
close veto and multiple windows, application lifecycle, keyboard, pointer
and touch input, virtual gamepads, mapped and raw joystick events,
fullscreen and placement, and checked shell spawn. The SDL routes also
passed screen timeout and GL context recreation. Winit passed cropped
readback, mouse lock, X11 map/unmap and reparenting, and device-loss
retirement. The Stage3D loss smoke used its documented OpenFL-only build.
The X11 notification probe borrowed a Winit window.

The SDL C input probe passed on GLX and EGL. It checked candidate-area set
and reset, delivery of a Unicode file drop to the correct window, and IME
selection around a supplementary character and with no reported range.
The strict C gamepad bridge and Winit presented-pixel probe also passed.

## Render and WGPU

Flight `27d25647e94eeb696bbd14bf6965cd081b20d097` and Flight-hx
`04588d99d902c241f51a401245c10f3e30120940` are the source pair. The render
slice retains the existing fixtures. The patch links below name the files
used by the build. Gates in the last column are the product checks to run
on the composed SDK.

| Patch | Disposition and adapter change | Behavior gate |
| --- | --- | --- |
| [Native cache clip](../native/desktop-filters/cache-clip.patch) | Retained. `53e869527` adds GL stencil diagnostics and a zero-scissor fallback. `6c7615472`, `3468e1383` and `f4221f7ed` exercise cache transforms. The GL and WGPU clip hooks still read `data.transform_2d` after `apply_render_cache` appends bitmap placement. Undo the cache placement for the rectangle and contour. Keep the upstream no-stencil fallback. | `PublicDesktopStageProbe` and `GraphicsBackdropProbe` cached, transformed and clipped draws on SDL GLX, SDL EGL and Winit. |
| [GL cache color](../native/desktop-filters/gl-cache-color.patch) | Retained. `6c7615472` adds tint tests. The producer's `draw_gl_render_cache` still calls the immediate texture-target quad, and `gl_cache.rs` matches the old upstream pin byte for byte. Keep the standard batch write with effective scale/bias, bottom-origin UVs and authored ordering. | `PublicDesktopStageProbe` cached alpha, color offsets and draw order. |
| [GL vector clip](../native/desktop-graphics/gl-vector-clip.patch) | Reduced. `53e869527`, `5d41899cc`, `1a92c1d05` and `5d773099d` diagnose and suppress vector clips without stencil. The contour draw still changes `ARRAY_BUFFER` and restores only the VAO. Keep the binding restore. OpenFL now requests stencil in the SDL options through its window overlay. | `PublicDesktopStageProbe` cached vector masks and `NativeCachedRenderEventProbe` on SDL GLX/EGL. The latter covers custom GL draws after a clip. |
| [WGPU backdrop pass](../native/desktop-filters/wgpu-backdrop-pass.patch) | Reduced. `d342ca76e`, `f3f20685d` and `dfd3ec0ea` provide `register_wgpu_blend_mode` and the realization constructors. The OpenFL filter overlay registers its replacement state. `2bbf02bc5` and `d76e41fdc` provide opt-in presented-frame capture and preserve supported surface usages when configuring. Keep COPY_SRC on the initial swap chain and on skipped-frame scratch storage, plus stencil store/load and scissor/reference restore around the nested effect. The new host already forwards the screen target's COPY_SRC on reconfigure. | `GraphicsBackdropProbe` and `GraphicsContourBlendProbe` across offset rectangles, contours, filter swaps and transparent results. `PublicDesktopStageProbe` after resize. |
| WGPU Subtract coverage | Removed. Upstream's `d342ca76e` registry, C reachability in `f3f20685d` and constructor in `dfd3ec0ea` allow independent alpha. The upstream default `Subtract` still reverses both components. The OpenFL WGPU tile installer overrides that key with reverse-subtract RGB and preserved destination alpha. SDL keeps its existing separate GL alpha factors. | `NativeTileRenderingSmoke` and `PublicDesktopStageProbe`, including a translucent backdrop and tile overlap. |
| [WGPU GLSL](../native/desktop-filters/wgpu-glsl.patch) | Retained. `063a6e067` changes the manifest context to 0.8.0. The Flight FFI dependency still omits `glsl` and `naga-ir`. Keep them and the locked `pp-rs` and `unicode-xid` records. The existing OpenFL lowering still owns GLSL preparation and public reflection. | `NativeStage3DGLSLProbe`, `StageShaderTriangleProbe` and Winit ShaderFilter fixtures. |
| [WGPU frame prefix](../native/desktop-stage3d-wgpu/wgpu-frame-prefix.patch) | Retained. `2bbf02bc5` changes the producer's capture hook near final submission. The new `with_borrowed_wgpu_frame` still lends a live encoder. It has no queue for already encoded command buffers. Preserve prefix ownership through borrower unwind and submit prefix buffers before the completed frame and its capture. | `NativeStarlingStage3DStartupProbe`, `NativeStage3DPerformanceProbe` draw, submit and readback counters, and `NativeStage3DWgpuCompositionProbe`. |
| Indexed draw | Removed from Flight. `603315238` exercises Flight's retained indexed batches. The OpenFL Stage3D indexed probe already owns an explicit WGPU render pass. Its private binding and draw sequence now lives beside the caller in the Stage3D overlay. | `NativeStage3DWgpuIndexedProbe` solid and textured fingerprints on all six native routes. |
| Pass borrow | Removed from Flight. The existing `begin_wgpu_custom_draw` and `get_wgpu_custom_draw_pass` remain the Rust draw APIs. The Stage3D overlay now owns the private C-token translation, retaining the Flight claim, exact-top check, stale settlement and unwind containment. No upstream ABI or handle-layout changes are needed for this relocation. | `NativeStage3DWgpuCompositionProbe`, `NativeStage3DWgpuContextProbe` and `NativeStage3DWgpuLossProbe`. |
| [WGPU mipmap layers](../native/desktop-stage3d-wgpu/wgpu-mipmap-layers.patch) | Retained. `generate_wgpu_mipmaps` still builds views for a single array layer. Keep the per-layer dispatch and initialization across every face and mip. | `NativeStage3DWgpuResourcesProbe` independent cube faces and mip colors. |
| [WGPU compressed copy extent](../native/desktop-stage3d-wgpu/wgpu-compressed-copy-extent.patch) | Retained. `upload_wgpu_compressed_texture_container` still uses logical mip extents for the WGPU upload. Keep rounded block copy extents with logical texture dimensions. | `NativeStage3DWgpuResourcesProbe` BC1 ATF including sub-block lower mips. |
| [Packed region rows](../native/desktop-bitmap/packed-region-rows.patch) | Retained. The three producer files remain byte-identical to the previous upstream pin. Preserve contiguous clipped reads, writes and fills, with clipping, row stride, and invalidation unchanged. | `NativeBitmapOperationsSmoke`, the native bitmap catalog and the guarded 65,536-pixel fill sweep. |
| [WGPU bitmap upload](../native/desktop-bitmap/wgpu-bitmap-upload.patch) | Retained. The upstream registry changes the surrounding state and frame code. `bind_wgpu_bitmap_texture` still replaces changed versions without comparing bytes. Keep the existing width, height and alpha encoding keys and bounded upload history. | GamepadTest repeatable camera frames, upload counters and exact controller pixels. Run both runtimes in Winit. |
| [Shape command numbers](../native/desktop-graphics/shape-command-numbers.patch) | Retained. `ShapeCommandToken::Numbers` still has a non-exported constructor payload. The overlay needs the existing `ShapeCommandNumbers` representation for exact fractional positions, UVs and stops. | `PublicDesktopStageProbe`, `StageScale9TriangleOverlapProbe` and `StageScale9BitmapStrokeProbe`. |
| [Scale9 shape raster](../native/desktop-graphics/scale9-shape-raster.patch) | Retained. `7a3859c9e` corrects mirrored atlas fills on Canvas. The native GL/WGPU raster and shape payloads remain byte-identical to the old upstream pin. Keep the device-aligned origin, backing extent, local quad and redraw key for mapped native atlas copies. Later: deleted at afc19e5d (`5ef13ebb`); the tiles overlay uses Flight's `RasterScaleMode::Screen` and `Display` ([afc1 notes](flight-repin-afc1.md)). | `StageScale9ShaderQuadProbe` at fractional transforms, `StageScale9TriangleOverlapProbe`, SDL GLX/EGL and Winit. |
| [Bitmap dev profile](../native/desktop-bitmap/flight-bitmap-dev-profile.patch) | Retained as it applies cleanly. Upstream's dev profile does not set the `flight-bitmap` or `serde_json` optimization levels or `flight-ffi` level 2. Keep the measured packaging profile for bitmap affine draw and bridge JSON decoding. | FlxEffectSprite paired per-phase exact captures and all original performance threshold checks in a packaged dev SDK. |
| [Web cache clip](../scripts/flight-cache-clip-web.patch) | Retained. `53e869527` adds `explainGlVectorClip` and a rectangular empty-clip fallback. `pushClip` still uses the cache-placed proxy transform. Undo only the cache placement and preserve the diagnostic fallback and unwind. | Chromium `GraphicsBackdropProbe` and `PublicStageAppearanceWebSmoke` for transformed clipped caches. |
| [Web render proxy kind](../scripts/flight-render-proxy-kind-web.patch) | Retained. `applyRenderProxyAdapter` and its cached renderer-kind branch still match the prior upstream file. Preserve reselecting the source renderer as the adapter detaches and the cache is rebuilt. | Chromium `NestedBitmapCacheWebSmoke` with cache toggle and rebuild, and `PublicStageAppearanceWebSmoke`. |
| [Web render pass cleanup](../scripts/flight-render-pass-cleanup-web.patch) | Retained. `renderGlScene2D` still has the previous unguarded visitor bracket. Keep exception-safe clip unwind, matrix release and proxy transform restoration on a thrown render callback. | Chromium `NativeCachedRenderEventProbe` covers ordinary callback order and redraw. A throwing callback and subsequent redraw exercise the cleanup branch. |
| [Web atlas quad raster](../scripts/flight-atlas-quad-raster-web.patch) | Retained. `7a3859c9e` fixes Canvas mirrored fills. WebGL raster placement and the shape metadata are unchanged upstream. Keep the opt-in pixel-aligned raster origin and fractional geometry for the mapped quad. | Chromium `StageScale9ShaderQuadProbe`, `StageScale9TriangleOverlapProbe` and `StageScale9GradientStrokeProbe`. |

### Blend registry and one-draw comparison

Flight `d342ca76e` introduces per-state WGPU blend realizations. The
`f3f20685d` and `dfd3ec0ea` changes expose the descriptors to C.
`f5f03a759` formats the registry and `1ae0cafe4` records both WGPU
registrars in the reachability census. Register after the scene preset
installs its defaults. Keep the current blend key scoped to a single
draw or composite.

| Use | RGB factors and equation | Alpha factors and equation |
| --- | --- | --- |
| Write the result of a backdrop effect | ONE, ZERO, ADD | ONE, ZERO, ADD |
| Subtract | ONE, ONE, REVERSE_SUBTRACT | ZERO, ONE, ADD |
| ERASE into an isolated layer | ZERO, ONE_MINUS_SRC_ALPHA, ADD | ZERO, ONE_MINUS_SRC_ALPHA, ADD |
| ALPHA into an isolated layer | ZERO, SRC_ALPHA, ADD | ZERO, SRC_ALPHA, ADD |

The filter overlay uses the first row for the existing clipped result
write. The Subtract row is registered in the WGPU tile installer and also
applies to ordinary shapes in that state. The two destination operators
can use the fixed-function states after LAYER already owns an isolated
render target. Keep `CompositeEffect` for this re-pin. The general
one-draw change needs fixtures that prove coverage at transparent texels
and outside transformed coverage within the rounded backdrop rectangle.
The standard quad shader discards zero-alpha fragments. The old pipeline
also stages alpha into an 8-bit texture before compositing, so compare
fractional coverage byte for byte before using a different draw path.

On llvmpipe Vulkan with two worker threads, an isolated 128 × 128 RGBA8
layer and pooled targets produced identical full images on both paths.
The comparison ran nine alternating pairs of 48 frames per operator and
excluded pixel readback from the timed batches. Each timed frame starts
from the same clear. The staged path snapshots the backdrop, rasterizes
the source, runs Flight's `CompositeEffect`, and replaces the clipped
result. The one-draw control binds the registered state directly.

| Operator | Median through queue drain, staged | Median through queue drain, one draw |
| --- | ---: | ---: |
| ERASE | 1.110 ms | 0.358 ms |
| ALPHA | 1.117 ms | 0.414 ms |

The command observer recorded five render passes and one submission in
the staged path versus one render pass and one submission for the direct
path. The registered Subtract control produced RGBA `[64, 48, 32, 192]`
from destination `[96, 64, 32, 192]` and source `[32, 16, 0, 96]`.
With a fully opaque ERASE source, the staged path preserved
`[96, 64, 32, 192]` and the registered one-draw path produced `[0, 0, 0, 0]`.
The replacement quad discarded the zero-alpha staged result. This observed
difference keeps the one-draw realization out of the re-pin.
These are software offscreen observations. The full product gates cover
the scene traversal, window, masks and presentation behavior.
