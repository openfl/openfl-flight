# Stage3D on WGPU through stock Flight (Haxe-only lane)

First Haxe-only experiment for the product-shape decision (user direction via
review-7de30cf5, 2026-12-17). It measures whether Stage3D can run as Haxe over
Flight's C functions instead of the `lime/native/flight/desktop-stage3d-wgpu` Rust overlay.
Flight pin: 97fe0b0f (flight-hx 1c06696f).

## Lane

- **Dev define:** `-D openfl_flight_stage3d_wgpu_stock`, HashLink only, beside
  `-D openfl_flight_stage3d_wgpu_preview`. Without the define nothing changes:
  the overlay lane builds and passes as before.
- **SDK:** from flight-hx 0.8.0 (9c79f1b), Flight's default `full` desktop profile
  includes `glsl-to-wgsl`, so every lime-flight desktop package has it and the
  `OPENFL_FLIGHT_STAGE3D_STOCK` build switch is gone. When this lane was measured
  it added two things:
  - Flight's stock `glsl-to-wgsl` cargo feature. flight-hx then generates
    `flight.GlslToWgsl` itself, so translation needs no glue.
  - `lime/native/flight/desktop-stage3d-stock`: 89 lines of Rust and 22 lines of HL glue.
    It holds the three C capabilities stock Flight lacks (see the asks below).
- **Haxe:** `src/openfl/display3D/_internal/Stage3DWgpuStock.hx`, about 1,150 lines.
  It implements the same handle API the overlay exports. `Stage3DWgpuLayer`,
  `Buffer`, `Texture`, `Draw` and `Program` swap their externs for it under the
  define.
- **Shader path:**
  1. AGAL is converted to GLSL by the carried `AGALConverter`, with bindings
     made explicit by `FlightWgpuShaderSource`.
  2. Each stage becomes WGSL through `flight_translate_glsl_to_wgsl`.
  3. Both stages are joined into one WGSL module, because Flight's pipeline
     descriptor takes one module. Every module-scope name gets a `_vs` or `_fs`
     suffix; struct field names and member accesses are left alone.
  4. The std140 uniform layout is read from the GLSL block.
- **Drawing:**
  1. A Stage3D back buffer is a Flight texture render target.
  2. Clears and draws are recorded in Haxe.
  3. At `present()`, before an upload, or on readback, the lane uploads all
     pending uniforms as one buffer and makes one bind group per program and
     texture set. Each draw binds that group with dynamic offsets.
  4. It then opens one Flight pass on the target, with one custom draw holding
     every draw, and closes it.
  5. Everything outside a pass goes first because Flight's C functions refuse
     resource creation and writes while a pass borrows the render state.
- **Compositing:** the front buffer is drawn into Flight's frame pass by one
  custom draw. The layer rectangle travels packed in the draw's `firstVertex`
  and `firstInstance`, and the fragment shader clips with `@builtin(position)`.
  This is needed because no uniform can be written inside the pass, and C
  exposes neither the target's size nor the pass viewport.

Flight C functions used: 60 through flight-hx's generated raw externs
(`flight._hl.raw.*`), 2 through the generated `GlslToWgsl`, plus
`flight_free_string`. Hand-declared: only the 4 functions of
`lime/native/flight/desktop-stage3d-stock`.

## Results (HashLink, xvfb, lavapipe)

**GPU caveat:** the only GPU in this environment is lavapipe, Mesa's software Vulkan driver. GPU-side numbers here, especially the per-draw bind-group rebind cost, are lavapipe's and are not representative of hardware drivers.

- **The four Stage3D WGPU probes** (composition, context, resources, indexed):
  PASS on SDL and Winit in every run: 3 runs of the first cut and 2 of the committed arena build.
- **Pixels:** the indexed probe's solid and textured hashes and the resources
  probe's image hash are identical to the overlay lane's on both backends.
- **Backend coverage:** under the SDL label, the indexed and resources probes,
  and the bench, run Stage3D through SDL GL. That path is the same code on both
  lanes. The composition and context probes create Winit windows themselves.
  So the Winit rows are the WGPU comparison.

`NativeStage3DWgpuBenchProbe` draws N indexed quads per frame with per-draw
vertex and fragment constants for 120 frames after 10 warm-up frames. Means are
shown as Stage3D CPU ms (clear, draws, present) / frame interval ms.

| Winit, WGPU | 1 draw | 100 draws | 1000 draws |
|---|---|---|---|
| overlay, 2 runs | 0.02 / 17.2 | 16.6–17.0 / 20.1–20.7 | 187–188 / 191–192 |
| stock, first cut (per-draw uniform buffer and bind group) | 0.90–0.95 / 17.1–17.2 | 17.1–17.5 / 21.1–21.4 | 196–212 / 246–263 |
| stock, uniform arena with dynamic offsets (committed) | 0.82–0.88 / 17.2 | 2.9–3.1 / 17.2 | 17.0–17.4 / 44.6–47.9 |

- **Draws per frame (stock):** 1 Flight pass, 2 Flight custom draws (the
  Stage3D pass plus the composite), and N Stage3D draws recorded in one token.
  3 pipelines are made once, then none.
- **The 1-draw row:** the overlay defers its batch into the frame pass, so its
  Stage3D time excludes the GPU submit, which the stock lane pays at
  `present()`. Frame intervals are equal.
- **Reading:** when constants change every draw, the arena lane is about
  5× faster than today's overlay at 100 draws and 4× faster at 1000 on Winit.
  That comes from the overlay's per-draw resources and validation waits, not
  from Haxe (see the fairness check below). SDL GL
  reference for the same bench: 1.9–3.3 ms at 100 draws, 14–15 ms at 1000, on
  both lanes.
- **Fairness check: is the overlay's cost inherent?** No. When a draw's
  constants differ from the last one, `submit_stage_draw` misses its cache. It
  then makes two uniform buffers and a bind group, encodes and finishes a
  render bundle, and waits synchronously (`block_on`) on a validation scope,
  all per draw. That is the same per-draw resource cost the stock first cut
  had, plus the wait. The bench's default mode changes constants every draw,
  so it measures that path. Its `static` mode (fourth argument) keeps the
  constants equal, so the overlay reuses its cached bundle:

  | Winit, `static` | 1 draw | 100 draws | 1000 draws |
  |---|---|---|---|
  | overlay, 2 runs | 0.02 / 17.1–17.2 | 1.0–1.4 / 17.1–17.2 | 7.8–7.9 / 17.0 |
  | stock arena, 2 runs | 0.73–0.91 / 17.1–17.2 | 2.6–3.1 / 17.1–17.2 | 16.4–17.5 / 44.1–45.4 |

  With its per-draw resources reused, the overlay is about 2× cheaper on the
  CPU and keeps a 17 ms frame at 1000 draws, where the stock lane takes
  44–45 ms. An overlay that packed varying uniforms into one buffer with
  dynamic offsets, as the stock lane does, would likely beat the stock lane
  at both sizes. So the varying-constant table above shows a design gap in
  today's overlay, not a cost of Haxe. Why the stock lane's 1000-draw frame
  takes 44–45 ms is not yet measured. Candidates are Flight's per-command
  checks when ending the custom draw, and the per-draw scissor and bind-group
  commands.
- **Fairness check: what the bench scene uses.** It uses the defaults: blend
  (ONE, ZERO), the replace preset matched exactly; no stencil test or ops; no
  colour mask; no scissor; no culling; depth test and write, which the stock
  lane implements. The only ignored state is the stencil bit of
  `Context3D.clear`'s default mask; nothing reads stencil. The stock lane's
  preset and stencil gaps therefore do not lighten its side of the bench.
- **hxcpp:** measured later; see [hxcpp](#hxcpp-review-1f3dd7f9).

## Where the 1000-draw frame goes (review-880a79ed)

The stock lane times each stage with `-D openfl_flight_stage3d_wgpu_stock_timing`.
`OPENFL_STAGE3D_STOCK_SYNC=1` reads one pixel back after each flush, so the
GPU finishing the pass is timed too. The bench's `sync` option (fifth argument)
does the same for either lane, through `drawToBitmapData`. Figures are ms per
frame at 1000 draws, Winit, `static` constants. They were taken before the
dedupe below, with the per-draw state set every draw.

| Stage | ms |
|---|---|
| Haxe recording (`submit`: register copy, std140 encode, keys) | 4.2–4.3 |
| Arena write, bind groups, pass and custom-draw open | 0.5 |
| Per-draw raw extern calls (about 6 per draw) into Flight's recorder | 1.6–1.7 |
| `flight_end_wgpu_custom_draw` (Flight encodes the recorded commands) | 0.8 |
| `flight_end_wgpu_render_pass` (encode and submit) | 6.4 |
| GPU finishing the pass (sync) | 24.5 |

- **The HL call itself** costs 4–5 ns (`extern_call_ns`, a NULL free). The
  ~270 ns per recorded command is Flight's per-command checking, not
  HashLink.
- **The same scene with sync on both lanes:** overlay 8.6 ms, stock 40.4 ms.
  The GPU part is about 1 ms on the overlay and 24.5 ms on the stock lane.
- **Experiments:**
  - Skipping repeated pipeline, vertex, index and scissor sets moved CPU
    between Haxe and Flight but left the GPU wait at 25 ms.
  - Reusing an equal uniform slot alone changed nothing.
  - Not re-setting the bind group when group and offsets repeat took the
    synced frame from 42.7 to 11.7 ms.
- **So the cost is the per-draw bind-group rebind with dynamic offsets,**
  about 21 µs per draw on lavapipe, the software Vulkan driver in this
  environment. On a hardware Vulkan driver a dynamic-offset rebind is
  normally cheap. This number is lavapipe's and not measured on real GPUs
  here.

With the dedupe now committed (equal uniform bytes share a slot, and repeated
state is not re-recorded), both modes at 1000 draws, Winit, Stage3D CPU ms /
frame ms:

| | `static` | `static` + sync | varying | varying + sync |
|---|---|---|---|---|
| overlay | 7.8–7.9 / 17.0 | 8.6 / 17.1 | 185–188 / 188–192 | 185.6 / 187.6 |
| stock (dedupe) | 9.4 / 17.0 | 11.1 / 17.1 | 17.8 / 45.4 | 41.5 / 45.1 |

**What closes the remaining gap.**
- **Static content** is at parity within about 1.5 ms of CPU.
- **Varying content** pays one dynamic-offset rebind per draw on lavapipe.
  Three options, none of them native code:
  - **Haxe batching.** Bind each program's uniforms once per flush as a
    storage array and index it by `@builtin(instance_index)`, passing
    `firstInstance` per draw and a flat varying to the fragment stage. This
    removes the per-draw rebind entirely. It needs a WGSL rewrite of the
    translated entry points. Not built yet.
  - **A general Flight ask:** per-draw immediate data (push constants) for
    custom draws. Flight's custom pipelines are created with
    `immediate_size: 0`.
  - **A general Flight bulk-command call,** recording N draws with their
    offsets in one call. It would save the ~270 ns-per-command checking:
    about 1.6–5 ms of CPU at 1000 draws. It does not touch the GPU cost.
- **Native code would not change the GPU number.** An overlay given the same
  arena (not cheap: its per-draw cache, bundles and validation scopes would
  all change) would pay the same per-draw rebind on lavapipe. For varying
  constants both lanes then converge on that cost. Today's overlay varying
  number is its CPU path (185 ms), not its GPU.

## Storage-array prototype (review-8df67ac5)

`-D openfl_flight_stage3d_wgpu_stock_storage`, on top of the stock lane's define.
- **Data layout.** Each program's uniform values for a flush are packed into two read-only
  storage arrays, vertex and fragment, at 256-aligned regions of the layer's arena. Element
  stride is the struct size rounded to its largest member alignment.
- **Binding.** One bind group per program and texture set is bound once. Each draw passes its
  element index as `firstInstance`, so there are no dynamic offsets and no per-draw rebinds.
- **Shader rewrite.** The translated WGSL reads `global_vs_all[instance_index]` in the vertex
  entry point. The index reaches the fragment stage as a flat `u32` varying at location 8, after
  Stage3D's v0 to v7. Location 15 was refused by the Winit host's downlevel limits.
- **Checks:** the four probes PASS on SDL and Winit. The indexed and resources hashes are
  identical to the overlay's.
- **Stays behind the sub-define.** A device without storage buffers in the vertex stage would need
  the dynamic-offset path, so that path stays the lane's default.

Winit, Stage3D CPU ms / frame ms, one run each:

| | static 1000 | static 1000 + sync | varying 1000 | varying 1000 + sync |
|---|---|---|---|---|
| overlay | 7.9 / 17.1 | 7.9 / 17.0 | 182.5 / 186.2 | 184.7 / 186.7 |
| stock, dynamic offsets (default) | 9.5 / 17.0 | 11.0 / 17.1 | 16.4 / 42.7 | 39.8 / 43.5 |
| stock, storage arrays | 9.1 / 17.2 | 10.4 / 17.1 | 8.7 / 17.1 | 11.0 / 17.1 |

At 100 draws all three stock and storage cells are 2.1–3.0 ms with 17.1 ms frames; the overlay
takes 1.0–1.7 static and 16.7–19.2 varying. With storage arrays, varying constants cost the same
as static ones. The Haxe-only lane is within about 1.2–3 ms of CPU of the overlay's best case at
1000 draws and holds a 17 ms frame in every mode measured here. This closes the varying gap without
native code. The Flight asks for immediates and bulk recording remain useful but are no longer
needed to reach parity. (lavapipe only; see the GPU caveat above.)

## Storage arrays by default (review-b8b6c57d)

Storage arrays are now the lane's default.
- **Probe.** Flight exposes no vertex-stage storage capability, so
  `Stage3DWgpuStock.vertexStorage` probes once per device. Outside any pass, it opens a pass on a
  1x1 texture render target and tries a pipeline that reads a read-only storage array in the
  vertex stage and passes the flat instance varying.
- **Fallback.** Programs created after a failed probe use the dynamic-offset uniform path.
  `-D openfl_flight_stage3d_wgpu_stock_dynamic_offsets` forces that fallback, for testing.
- **Checks.** The four probes PASS on SDL and Winit in both modes, with hashes identical to the
  overlay.
- **Bench**, Winit, 1000 varying draws, synced: default 10.5 / 17.1 ms, forced fallback 43.0 /
  46.6 ms. The probe chooses storage here.
- **Still dev-only.** The lane stays behind `-D openfl_flight_stage3d_wgpu_stock` until the
  queued Flight features below exist.

## hxcpp (review-1f3dd7f9)

The stock lane now runs on hxcpp. It calls Flight through `openfl.display._internal.FlightRaw`, a
typed adapter with one signature per function on both HashLink and hxcpp; see the
[flight-hx ask](flight-upstream.md#flight-hx-typed-facades-identical-across-hl-and-cpp-and-hlc-callable-prim-names).
- **On hxcpp, handles are boxed.** A raw `void *` cannot live in hxcpp's `Array`, `Map`, anonymous
  objects or reflective constructors, so `FlightRaw.Handle` holds the address as a boxed integer.
  Equality compares addresses.
- **C calls go through `__cpp__`.** flight-hx's raw cpp externs declare typed C pointers as
  `void *`, which C++ will not convert. So the adapter calls each C function directly, with the
  casts from `flight_ffi.h`.
- **Reflection limit.** Functions with more than 5 parameters are `@:unreflective` on hxcpp.
  hxcpp's reflective wrappers stop at 5 arguments.
- **Register bytes.** The stock `submit` now takes the register `Bytes` directly, on both targets.

Checks: the four probes PASS on SDL and Winit on hxcpp, and still on HashLink.

Bench, Winit, ms per frame, Stage3D CPU / frame interval, 2 runs per target:

| 1000 draws | HL overlay | HL stock | hxcpp overlay | hxcpp stock |
|---|---|---|---|---|
| varying, synced | 188–189 / 190–191 | 10.3 / 17.0 | 186–187 / 187–189 | 9.7–10.0 / 17.0 |
| static, synced | 7.9–8.1 / 17.0 | 10.5–10.6 / 17.0 | 7.7–8.0 / 16.9 | 8.9–9.7 / 17.0 |
| varying, not synced | 184–186 / 188–189 | 8.7–8.8 / 17.0 | 185–186 / 189–190 | 5.9–6.5 / 17.0 |

| 100 draws | HL overlay | HL stock | hxcpp overlay | hxcpp stock |
|---|---|---|---|---|
| varying, synced | 18.8–19.0 / 20.2–20.4 | 3.5 / 17.2 | 18.2–18.5 / 19.4–19.8 | 2.2 / 17.0 |
| static, synced | 1.8 / 17.1 | 3.1–3.2 / 17.1 | 1.8–1.9 / 17.0 | 2.6–2.8 / 17.0 |
| varying, not synced | 16.2–16.6 / 19.6–20.0 | 2.2–2.4 / 17.1 | 16.5–16.7 / 20.0–20.2 | 1.8 / 17.0 |

Reading:
- **Without the GPU wait, hxcpp's stock lane is about 30% cheaper than HashLink's**: 5.9–6.5 ms
  against 8.7–8.8 ms at 1000 varying draws. The Haxe recording and encoding is what gets faster.
- **Synced,** both targets sit near 10 ms at 1000 draws. Most of that is the GPU finishing the
  pass on lavapipe, which is the same on both.
- **Against the overlay,** hxcpp's stock lane is about 19× cheaper when constants vary. With
  constants static, the overlay's cached bundle keeps it ahead: 7.7–8.0 against 8.9–9.7 ms synced.
  Every row holds a 17 ms frame on both lanes, except the overlay's varying rows.

## Stage3D features with no stock path at 97fe0b0f, and at 29972c0c

At 29972c0c (B-10) the lane draws into caller-owned Flight targets and the
`lime/native/flight/desktop-stage3d-stock` overlay is deleted. `NativeStage3DWgpuStateProbe`
checks blend factors, colour mask, stencil and render to texture through the
public Context3D on Winit (this lane) and SDL (GL); both pass.

Bench, Winit, synced, ms Stage3D CPU / frame interval, 2 runs: HashLink varying 3.6 / 17.2 (100 draws)
and 10.6 / 17.2 (1000); static 3.1–3.2 / 17.2 and 10.2–10.8 / 17.0–17.2. hxcpp varying 1.9–2.2 / 17.0 and
8.2–10.5 / 17.0–17.1; static 2.0–2.3 / 17.0 and 9.7–9.9 / 17.0. Within the 97fe0b0f ranges below: the
caller-owned target costs no more than the wrapped texture render target.

| Feature | 97fe0b0f | 29972c0c |
|---|---|---|
| Blend factors | Presets only; other pairs used the nearest preset (`blendFallbacks`) | Every Context3D factor pair, colour and alpha components (`set_wgpu_render_pipeline_blend_components`) |
| Stencil test and ops, stencil clear | Ignored and counted (`ignoredStates`) | Pipeline stencil faces and masks, draw stencil reference; stencil clear through the clear pipeline |
| Colour mask | Fully masked draws skipped; partial masks wrote every channel | `set_wgpu_render_pipeline_color_write_mask` |
| Per-axis wrap | U's mode for both axes, counted | Unchanged |
| Anisotropy | Ignored and counted | Unchanged |
| BC formats | BC1/BC3 decoded on the CPU into RGBA8 | Uploaded as BC textures where the device enables BC (Winit); CPU decode where it does not (SDL requests no compression features). Needs the `wgpu-compressed-edge-blocks` patch for mip levels smaller than a block |
| Back buffer | Overlay wrapped a shared texture render target as a `WgpuRenderTarget` | A colour attachment texture and a Depth24PlusStencil8 attachment in a caller-owned target (`flight_create_wgpu_custom_render_target`) |
| Sampling a render target (composite) | Overlay issued a texture handle | The colour attachment is a caller texture; composited through a view of it |
| Readback | Overlay `openfl_desktop_stage3d_stock_read_texture` | `flight_read_wgpu_texture` |
| Depth clear value | Full-target triangle with blend tricks | Full-target triangle; uncleared aspects kept by colour write mask 0, no depth write, stencil keep |
| Antialiasing | One sample, counted | Unchanged (caller targets take 4 samples with a resolve; not wired) |
| Render to texture | Unsupported (`createTexture` returned null) | 2D textures: the texture's storage is the target's colour attachment. Cube faces stay unsupported: a caller target attaches mip 0, layer 0 |
| Submission order | One pass per layer at present or readback | Switching the recording layer submits the previous one first, so draws sampling a render texture see what was drawn into it |
| Authored GLSL programs | `glsl` feature off | Unchanged |
| Max texture size | Constant 8192 | Unchanged (limits are now readable from the device carrier) |
| Vertex-stage storage choice | Probe pipeline on a 1x1 pass | Device downlevel flags and limits |

## Asks this produces (neutral, for review to file)

1. **Flight C:**
   - a constructor for `WgpuRenderTarget::Texture` from a shared texture render
     target, so `flight_begin_wgpu_render_pass` can draw offscreen;
   - a sampleable texture handle for a WGPU texture render target (the GL twin
     exists);
   - WGPU texture readback;
   - depth and stencil clear values on `RenderTargetClear`;
   - the custom-draw target size, or the pass viewport, readable from a token.
2. **Flight custom pipelines:** blend factors and operations, colour write mask
   and stencil state for WGPU, as the GL caller pipelines already have for
   blend and mask. Also a per-axis sampler address mode and anisotropy, and BC
   caller formats.
3. **flight-hx:**
   - enable `glsl-to-wgsl` in the desktop host profile;
   - typed facades for the caller-resource, render-pass and custom-draw
     functions. They are generated only as raw externs today, and the cpp raw
     types differ from the hl ones, which is what blocks hxcpp.

## Can 4c03803c replace the Stage3D C GL executor?

Not as a whole. `native/stage3d/openfl_stage3d.c` is the raw GL command layer
behind `lime._internal.flight.NativeGLCommands`, about 560 commands. It serves Stage3D on
SDL GL, and also lime-flight's `lime.graphics.opengl.GL` and
`OpenGLRenderContext`, plus OpenFL's GL render events and shaders. That raw GL
contract (`glGet*`, transform feedback, program binaries, queries, framebuffer
objects, `readPixels`) is outside what caller GL draw objects model.

What 4c03803c can carry is Stage3D's draw path on SDL GL, the same way this
lane carries it on WGPU. Its caller GL pipelines already take full blend
factors and a colour write mask. GL also has a texture render target pass and
framebuffer readback (a72aedbc) from C. Stencil is still missing. That GL lane
is not built or measured here.
