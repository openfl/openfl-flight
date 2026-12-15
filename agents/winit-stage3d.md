# Public Stage3D on Winit

Use the existing AGAL decoder and WGPU GLSL frontend for the public Stage3D API. The current GLSL output uses GLSL 100/120 attributes and varyings, plain register uniforms, and combined 2D, cube, and companion-alpha samplers. WGPU requires explicit IO locations and resource bindings. The native display shader path already lowers GLSL 450, validates both stages with Naga, and creates a WGPU pipeline. These pieces make the approach practical. Prove an AGAL indexed, textured triangle before committing to full coverage.

Keep Stage3D event order, Context3D validation, public resource classes, AGAL decoding, upload rules, and Flash state in OpenFL. Add an internal backend for device resources, indexed draws, targets, readback, and presentation. Today resource factories and uploads are guarded by individual GL handles, so the first refactor must give resources explicit backend and device ownership. Keep SDL and browser GL using their existing backend during the Winit rollout.

## Programs and buffers

Adapt the lowering in `FlightWgpuShaderSource` for AGAL. Use metadata from the converter for vertex attributes, shared varyings, register ranges and shapes, sampler slot, texture dimension, and sampler flags. Assign stable locations derived from the register indices and separate vertex and fragment uniform blocks. Preserve zero-filled unset registers, array indexing, matrix ordering, and indirect addressing. The current split texture/sampler lowering supports 2D. Extend it to cube and companion-alpha inputs. Apply GL-to-WGPU clip-depth adjustment once and verify winding and RTT orientation. Bring authored GLSL through the same frontend where its interface is supported, with reflection and upload errors preserved. Validate both modules before replacing a linked program. Cache pipelines by program revision, vertex layout, target format, sample count, and immutable raster state.

Use device-owned vertex and UInt16 index buffers. Reuse the Haxe upload and validation rules for ByteArray, vector, and typed views, including preserved tails, offsets, interleaved attributes, `bytes4` normalization, and first-index/count behavior. Reject foreign or stale handles. Snapshot register data per draw and order uploads with their consumers. Repeated queue writes to shared storage can otherwise make earlier encoded draws observe the last values.

## Textures, targets, and state

Use device textures with explicit usage flags and typed views. Cubes own six layers, a cube sampling view, and independent face/mip attachment views. Preserve pixel conversion, upload bounds, sampler independence, mip generation, and alpha companions. Check packed and half-float formats against device capabilities before selecting physical formats.

Keep ATF parsing, format and fallback policy, logical ranges and async `TEXTURE_READY` in OpenFL. Pass faces, mips, format, and bytes to Flight's direct WGPU container uploader. The existing resolver accepts a single BC1 face. Direct upload already samples all six, matching SDL Stage3D values. Use its owned result directly for Stage3D with a cube view instead of routing through the single-image resolver. Verify color space, block alignment, alpha textures, and unsupported-device behavior independently. Compressed resources remain sample-only.

Allocate back and spare targets transactionally and keep the current presented image until resolve completes. Associate depth/stencil and multisampling with the target. End and resume passes with preserved attachments when switching targets. Keep cube faces single-sampled. Use a pipeline key for cull mode, depth compare/write, front/back stencil operations and masks, both blend components, and color write mask. Set viewport, copied and clipped scissor, and shared stencil reference at draw time. Implement each clear mask through the selected attachment load operations across the full target. Preserve deferred validation and clear-to-transparent behavior on presentation when no color clear occurred. For `drawToBitmapData`, read the resolved back buffer with padded staging rows and the existing source/destination clipping. Convert row orientation and color once and poll only the synchronous readback call.

## Presentation and loss

Compose visible front textures in slot order after the outer Winit pass clears the background and before it draws the Flight 2D scene. Reuse replacement blend and half-pixel coverage rules, mapped to top-left WGPU coordinates. Keep display placement, scale, and resolve dimensions independent. Use a GPU texture view in the existing pass bracket, with one outer submission and no pixel readback. Check overlap, transparency, clipping and resize while 2D input continues.

Invalidate the whole device generation of resources on loss. The existing Winit notification supports retirement. Recovery depends on replacing the device and configuring the window surface, and must deliver Context3D creation before the restored event.

## Neutral Flight interfaces

- Borrow the active device and queue with capabilities, generation, and scoped handle validity. Keep recovery and surface configuration in the host.
- Provide typed modules, buffer subrange uploads, texture/view ownership, indexed draw descriptors, pass attachments, and ordered submissions. Keep AGAL, register conventions, validation and Flash behavior in OpenFL.
- Expose an owned texture and subresource views from the existing compressed container uploader, with layer and mip dimensions.
- Expose resolved GPU texture composition within the WGPU pass and cropped aligned target readback. Reuse the existing render targets, pass bracket and readback where their contracts match.
- Export available neutral capabilities through the same HL/hxcpp SDK boundary. Keep temporary overlays scoped to the adapter.

## Implementation slices

| Slice | Exit evidence | Estimate |
| --- | --- | --- |
| Shader and command proof | AGAL indexed solid and textured triangles match SDL. Two draws in one submission keep distinct constants. | 2–3 days |
| Context and composition | Create, clear, swap, cropped readback, scale and alignment. Render and accept input on the 2D layer. A native Haxe probe replays the pinned Starling 2.8 startup Context3D calls and exact MeshEffect and FilterEffect AGAL, with byte-identical frames on SDL GLX, SDL EGL and Winit on HashLink and hxcpp. | 3–4 days |
| Resources and upload | Exact offset and subview uploads, independent samplers, mipmaps, rectangles, six-face BC1, async ATF and resource disposal. | 3–5 days |
| State and render targets | RTT switches, depth/stencil, culling, color masks, blending and MSAA. Existing Winit probes plus SDL and Chromium controls. | 3–5 days |
| Recovery and acceptance | Invalidate and recreate resources when the host provides a replacement. Run the pinned AS3 Starling 2.8 and relevant AS3 samples in the browser through Royale. Measure pipeline reuse, submission count and readback cost. | 2–4 days |

Running an actual Starling application on native remains open. A native fixture
would require a pinned Haxe Starling port or another supported native build of
the framework. The native Haxe Stage3D replay takes its calls and shaders from
the [pinned AS3 source](../test/harness/starling-2.8-source.json).

The public preview is available to native Winit builds that define
`openfl_flight_stage3d_wgpu_preview` and use the packaged Stage3D WGPU SDK.
Its render textures use a single-sample attachment for the selected face.
Back buffers requested with `antiAlias` greater than 1 use the four-sample
mode guaranteed by WebGPU. Readback and composition use the resolved view.
Depth and stencil storage follows the target, and each clear mask preserves
the attachments outside that mask. The pipeline cache includes immutable
raster and attachment state. Scissor bounds and stencil reference are applied
to the draw command.

The [pipeline state probe](../test/harness/probes/Stage3DPipelineStateProbe.hx)
compares Winit, SDL GLX, SDL EGL, and Chromium. It exercises independent color,
depth, and stencil clears, blend factors, winding, scissor, MSAA, and switching
between the back buffer, a rectangle texture, and six cube faces.

Run `sh test/display-smoke/check-native-starling-stage3d.sh <desktop SDK> <output directory>`
to build both runtimes, save each frame and compare all six profiles.

## Criteria for the Winit default

Keep `openfl_flight_stage3d_wgpu_preview` in place while the compatibility
and recovery gates below are open. When the gates pass, select WGPU for
Winit windows with the required SDK symbols and a usable device. Continue
to negotiate the SDL and browser backends through their existing routes.

| Area | Current evidence and remaining gate |
| --- | --- |
| Device loss | The forced-loss probe retires the public Winit context and its resources before the next application frame. SDL can also create another GL context on the same window. Flight must supply a replacement WGPU device and surface before testing restoration order, recreation, and the first restored frame on Winit. |
| Public commands and programs | The native probes cover AGAL, offsets and subviews, clearing, indexed draws, render targets, blend, depth and stencil, sampler state, scissor, readback, and 2D composition. Authored GLSL uses the WGPU compiler and links matching stage inputs. It reflects active attributes and uniforms, preserves explicit vertex locations, and supports matrix uploads and default texture unit zero through the public API. GLSL features beyond the supported Stage3D input and attachment formats still need coverage. |
| Profiles and limits | The Winit WGPU preview selects supported baseline-family profiles and enforces their texture limits. `STANDARD` family requests produce an error while float textures, multiple render targets and extended shader limits remain open. Forced software requests produce an error. `AUTO` uses the window's available renderer. Guarded 9.5.2 reports `standard` on default SDL GL and Chromium for both request methods, and those routes preserve that behavior. Native Winit and SDL report their renderer's back-buffer limits. |
| Texture formats and media | BGRA uploads and BC1 ATF sampling have matched pixels. BC3 (`COMPRESSED_ALPHA` ATF) samples color and alpha exactly as `ff8000ff`, with alpha copied to green for opaque readback. Packed 565 and 4444 two-byte uploads threw on both desktop paths. Half-float uploads returned on both paths and need a test that verifies the actual stored values. An ETC2 ATF on a device without ETC2 falls back to opaque black (`000000ff`) on every desktop route. Unsupported devices still need fallback coverage. The [resource probe](../test/display-smoke/src/NativeStage3DWgpuResourcesProbe.hx) checks both, and on Flight d1878d01 HashLink and hxcpp give byte-identical `resources.rgba` (`c6be105c…`) on SDL GLX, SDL EGL and Winit (2026-12-15). Both desktop paths report `supportsVideoTexture` false and reject `createVideoTexture`. |
| Multisampling and frame output | Exact four-sample coverage, render-to-texture switching, cropped readback, and the pinned Starling startup replay match. The Winit path chooses four samples for requests above one. Validate the advertised sample counts and placement at high DPI before broadening the claim. |
| Performance and acceptance | Compare warm median and p95 for the pinned replay and the 500-quad batch against SDL. Record pipeline cache hits, Stage3D and outer submissions, and synchronous readback cost separately. Run both runtimes and a hardware-backed WGPU route. The native Starling application still needs a source pin and a guarded startup and interaction run. |

Use the SDL GLX/EGL and Chromium controls when changing the default, and
keep an explicit opt-out available until the first release has equivalent
application coverage. The preview flag stays in place for this proposal.

The rough estimate is 13–21 developer days with the existing test setup. Host device replacement is a separate dependency. The main uncertainties are AGAL shader coverage, compressed formats and exact multisampling behavior.

## Paired preview timing

The [timing probe](../test/display-smoke/src/NativeStage3DPerformanceProbe.hx)
compares SDL GLX with Winit WGPU on the same Xvfb and Mesa software setup.
It runs the 64×48 pinned startup replay and draws 500 textured quads in one
indexed draw at 256×160. Each runtime and scene uses four alternating pairs
and 384 samples per backend and metric after warmup. Both backends finish
native presentation for the full-frame sample. The readback sample starts
after recording the scene and ends when `drawToBitmapData` returns.

The Stage3D pass reuses validated draw bundles when bindings and draw
arguments are unchanged. Stencil-reference and scissor draws record their
state in the pass. Compatible commands share one pass, compositor bindings
are reused until placement changes, and the Winit frame submits the Stage3D
work and outer frame together. Each warm 96-frame run records 192 pipeline
hits for the replay or 96 for the quads, with zero misses and zero standalone
Stage3D submissions. A synchronous readback records the pending draws and
copy in one standalone submission. SDL's GL driver owns submission and
pipeline caching behind the public API.

All values below are median / p95 in milliseconds. Each cell lists SDL GLX
and Winit WGPU in that order.

| Runtime and scene | Stage3D commands | Full frame | Synchronous readback |
| --- | --- | --- | --- |
| HashLink, pinned replay | 0.378 / 0.584 · 0.139 / 0.235 | 0.960 / 1.392 · 2.113 / 3.449 | 0.391 / 0.539 · 1.382 / 2.327 |
| HashLink, 500 quads | 0.426 / 0.618 · 0.113 / 0.170 | 1.352 / 1.811 · 2.682 / 4.697 | 3.922 / 4.599 · 4.702 / 6.736 |
| hxcpp, pinned replay | 0.204 / 0.362 · 0.070 / 0.148 | 0.612 / 0.936 · 1.615 / 2.754 | 0.268 / 0.412 · 0.953 / 1.564 |
| hxcpp, 500 quads | 0.292 / 0.455 · 0.050 / 0.109 | 1.136 / 1.413 · 2.168 / 3.245 | 2.915 / 4.182 · 3.748 / 5.235 |

Warm Winit Stage3D command medians are 0.17–0.37× SDL's. The batching moves
render encoding past the Stage3D command interval. Whole Winit frame medians
fell 18–46% from the eager baseline and still run 1.91–2.64× SDL. A one-pair
HashLink diagnostic with an empty Stage measured 2.06× and 1.99× SDL's
presentation median at the two sizes.

The 500-quad readback meets 1.5× for median and p95 on both runtimes. The
pinned replay remains at 3.53–3.56× median and 3.80–4.32× p95. Its readback
call now includes rendering commands that the eager baseline submitted
earlier. A separate two-pair HashLink run timed a second read after the
first had completed. The replay still measured 0.498 / 0.734 ms on Winit
and 0.254 / 0.444 ms on SDL with the draws already complete. The full-frame
and small synchronous readback ratios keep the performance gate open on
software Vulkan. Repeat on a hardware-backed Vulkan device before changing
the preview default.

### Re-measure on Flight d1878d01 (2026-12-15)

The same probe and protocol ran on the d1878d01 desktop SDK, built at d2184ff6: four alternating pairs per runtime and scene, 384 samples per backend and metric, `taskset -c 0-7`, Xvfb 1280x960x24, lavapipe, FIFO and `LP_NUM_THREADS=2`. The host had 16 CPUs, so the absolute values do not compare with the table above. Compare ratios within this run. The frame hashes agreed across all pairs. Warm Winit runs recorded 192 pipeline hits, 0 misses and 0 standalone Stage3D submissions per 96 frames, as before.

| Runtime and scene | Stage3D commands | Full frame | Synchronous readback |
| --- | --- | --- | --- |
| HashLink, pinned replay | 0.196 / 2.581 · 0.038 / 0.091 | 0.503 / 6.560 · 1.077 / 2.473 | 0.169 / 1.195 · 0.636 / 2.140 |
| HashLink, 500 quads | 0.365 / 2.802 · 0.030 / 0.081 | 1.118 / 7.207 · 1.660 / 9.056 | 1.743 / 5.311 · 1.973 / 7.630 |
| hxcpp, pinned replay | 0.191 / 0.294 · 0.021 / 0.055 | 0.545 / 0.734 · 1.361 / 1.627 | 0.151 / 0.216 · 0.744 / 0.959 |
| hxcpp, 500 quads | 0.272 / 0.377 · 0.015 / 0.027 | 1.070 / 1.305 · 2.018 / 2.709 | 1.125 / 1.553 · 2.137 / 2.314 |

- Whole-frame Winit medians are now 1.48–2.50× SDL, against 1.91–2.64× on 27d25647.
- Warm Stage3D command medians are 0.06–0.19× SDL's.
- Readback: the pinned replay is at 3.76× (HashLink) and 4.92× (hxcpp) median. The 500-quad readback holds 1.13× on HashLink but measured 1.90× on hxcpp, outside the 1.5× gate it met on 27d25647.
  - An interleaved control on the same host alternated old (27d25647, base 03e9a683) and new hxcpp binaries in four pairs of the 500-quad scene. Winit readback medians were 2.110 ms (old) and 2.167 ms (new); full frames were 2.017 and 2.030 ms.
  - The ratio moved because SDL readback got faster: 1.378 ms to 1.122 ms. So Winit did not regress; the 1.5× gate is missed because the SDL control improved.
- The HashLink SDL p95 values (2.6–7.2 ms) are far above their medians in every metric, so the HashLink p95 ratios are not meaningful in this run.
- The software-Vulkan presentation gap stays open. The hardware-backed repeat is still required before changing the preview default.

### Work outside Stage3D

A separate HashLink control alternated SDL GLX and Winit with an empty Stage
and a Stage containing 25 fixed rectangles. Both used the same software
Mesa, Xvfb and CPU settings as the Stage3D timing. It sampled scene prep,
pass acquisition, 2D draw encoding and the call that ends the pass, submits
the queue and presents. The SDL draw call includes its scene preparation.

| Frame | Winit prepare and 2D draw medians | Winit begin-pass median | Winit end/submit/present median | SDL scene and swap medians |
| --- | --- | --- | --- | --- |
| Empty, 64×48 | 0.145 / 0.051 ms | 0.458 ms | 5.236 ms | 0.570 / 0.522 ms |
| Empty, 256×160 | 0.156 / 0.055 ms | 0.506 ms | 7.182 ms | 0.965 / 1.112 ms |
| 25 rectangles, 64×48 | 0.435 / 9.813 ms | 0.469 ms | 7.985 ms | 4.231 / 3.687 ms |
| 25 rectangles, 256×160 | 0.451 / 9.063 ms | 0.497 ms | 10.040 ms | 2.179 / 3.778 ms |

The empty Stage spends about 0.2 ms preparing and encoding the display list.
Without those calls, the clear-only Winit control still spent 6.4–6.7 ms
at median in end/submit/present. The frame now skips steady empty display
lists while keeping the Stage3D underlay and the first cleanup pass after
the last child is removed. Four alternating Winit pairs measured empty
whole-frame medians of 6.25 to 4.77 ms and 5.88 to 5.65 ms at the two sizes.
The manual phase control also varied across pairs. The direct 2D cost is
measurable, and these samples do not attribute the full median changes to
the skip. The presentation gap remains open.
