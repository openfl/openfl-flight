# Flash-exact render pieces: adapter triage

Records only (review-7de30cf5 step 3, Flight 97fe0b0f / flight-hx 1c06696f).

The owner ruled that Flight is not Flash-exact; Flash numerics belong in the
OpenFL layer. Each piece below is triaged under the user's rule:
- **ADAPT in Haxe** anything the public API returns: properties,
  `getPixel`/`getPixels`, `BitmapData.draw`, `applyFilter`, text metrics,
  `hitTest`, events.
- **ACCEPT** a difference that only shows on screen, recording its measured
  size, unless it visibly changes Flash content. Then **ADAPT** it, preferably
  as shaders written from Haxe through Flight custom effects or materials, not
  per-pixel Haxe loops.
- **ASK** Flight only for general capabilities.

The eight pieces are the "Missing in Flight" items of
[flight-native-inventory-bc25.md](flight-native-inventory-bc25.md) (rows
filters, graphics, shape rasterizer, bitmap, text, text canvas). Nothing here
changes code. Where a cell says "not measured", the next step is that
measurement, not a change.

The Flight C functions named below are in the 97fe0b0f header. Those for the
filter pieces:
- `flight_create_{blur,drop_shadow,outer_glow,inner_glow,inner_shadow,bevel}_effect`,
  with `flight_set_*_effect_{quality,source_mode,strength,...}`. Source modes
  are Draw, Hide and Knockout, and inner effects take Draw or Hide.
  `BlurEffect` is a Gaussian with only `blur_x` and `blur_y`; it has no
  quality.
- Custom shader effects:
  - `flight_create_custom_shader_effect`,
    `flight_set_custom_shader_effect_{shader_key,bitmap_input,uniform_number,uniform_numbers}`;
  - `flight_register_gl_custom_shader_source`,
    `flight_register_wgpu_custom_shader_source`,
    `flight_register_wgpu_custom_shader_glsl_source`;
  - `flight_register_{gl,wgpu}_custom_shader_effect`.

| # | Piece | Public API? | Verdict | Measured difference | ADAPT through |
|---|---|---|---|---|---|
| 1 | Blur kernel and quality passes | Yes: `applyFilter`, `draw` of filtered objects. Stage: no. | API: ADAPT (kept). Stage: ADAPT, already as Haxe shaders. | API kernel = Lime 8.3.2 StackBlur, matches all 21 guarded 9.5.2 captures. Against Flash's documented box: odd sizes match; one pixel keeps 251/250 of 255 at quality 2/3; even sizes use a box 1 px wider. Stage passes within 1 level of 9.5.2. **Measured:** Flight's Gaussian `blur` pass instead of the carried Stage passes changes 776–1,620 of 2,184 px per cell (max 22–32/255) and inks a wider area (740–1,250 against 624–940 px) for 2×2 q1 to 8×2 q2, identically on SDL and Winit. That is a visible change, so the Stage stays ADAPT. | Haxe kernel, unchanged. Stage: custom shader effects with per-pass uniforms in place of the desktop-filters pass runner. |
| 2 | Knockout and hideObject | Yes: `applyFilter`, `draw`. Stage: no. | API: ADAPT (kept). Stage: ADAPT (measured, was an ACCEPT candidate). | API: six seeded Flash cases differ from 9.5.2, which collapses the modes. **Measured,** Flight's mode effects against the carried passes per 52×42 cell: glow outer and knockout 1,121–1,223 px, max 104/255, inking 1,116–1,544 against 468–852 px. Glow inner and inner knockout: 384 px, max 96–97. Shadow inner: 351–362 px, max 126–170. Shadow outer, knockout and hideObject: 384–766 px, max 28–49; knockout inks 345–384 against 173 px. Every mode visibly changes. | The carried Haxe passes, moved onto Flight custom shader effects; the stock source-mode effects do not match. |
| 3 | Colour rounding | Yes: `draw`, `applyFilter`, `getPixel32`. | API: ADAPT (kept). Stage: ACCEPT the 1-level rounding. alphaOffset order on the Cairo Stage: ADAPT. | One level on translucent pixels between WebGL Stage and draw paths: 21, 21 and 24 px. alphaOffset: Flash order 173, 9.5.2 order 153 (20 levels) on the native Cairo Stage only. | Haxe tables (unchanged). Stage colour transforms: `flight_create_color_matrix_adjustment` or a custom shader effect, if the 1 level is ever adapted. |
| 4 | Scale9 paint mapping | Stage: no. Cairo `draw(scale9)`: yes. | ADAPT: the mapping places gradients and bitmaps, which is visible content. ACCEPT the residual edge deltas. | Cairo draw matches all 480 px. Stage against guarded 9.5.2, max channel delta (browser/desktop): gradient strokes 1/2, bitmap strokes 0/6, shader fills 0/5, shader quads 1/6, triangle paint –/8. Edge antialiasing at bevels differs. | Browser: already Haxe via `registerScale9ShapeCommand`. Desktop: move the matrix remap from the Rust overlay to Haxe, which maps paints and hands the commands to Flight. |
| 5 | Cairo-matching coverage (desktop shape rasterizer) | No; native `draw` uses Cairo. | ADAPT, plus an ASK (measured, was an ACCEPT candidate). | **Measured:** Flight has no stock shape rasterizer. Without ours, a fill the mesh path cannot express is a registry miss and draws nothing. Removing ours fails `PublicDesktopStageProbe` on SDL and Winit (it called ours at least 9 times): its mixed-paint samples read the background `111111`, and its scale9Grid triangle and blur extent checks fail. The six scale9/atlas probes never call it (0 calls, 0 px change). `NativeGraphicsConsumptionProbe` calls it at least 3 times and still passes. Against Cairo/9.5.2: the desktop scale9 deltas above (max 8). | Ours, carried; port to Haxe quad batches if content allows. ASK the general capability: a stock rasterizer for fills the mesh path cannot express (see Portable CPU vector rasterization in flight-upstream). |
| 6 | BitmapData rounding | Yes: `getPixel32`, `getPixels`, `setPixel32`, `fillRect`, `copyPixels`, `draw`. | ADAPT in Haxe. | `fillRect(0x8060A0E0)` then `getPixel32` reads `0x80609FE1` (Lime reference rounding). **Measured** over all 65,536 alpha/channel pairs, Flight's `premultiply_bitmap_pixels` then `unpremultiply_bitmap_pixels` (rounding, f32) against native `BitmapData` `setPixel32` then `getPixel32`: 31,832 of 65,024 translucent pairs differ. Deltas: 1 level for 10,496 pairs, 2 for 8,641, 3 for 3,617, 4–15 for 7,069, 16 or more for 2,009. Above alpha 15 the maximum is 16 levels; below it up to 255 (alpha 1, channel ≥ 128: Flight 255, ours 0). Flight's round trip is the identity for 32,896 pairs, ours for 17,598. The recorded `fillRect` case agrees. Transformed Bitmap resampling: up to 1 level against Cairo. | `flight_copy_bitmap_pixels`, `flight_merge_bitmap` and the bitmap byte functions. |
| 7 | Hinted whole-pixel advances | Yes: `textWidth`, `getCharBoundaries`, `getLineMetrics`, autosize. | ADAPT in Haxe. | **Measured** (NotoSans, 6 sizes × 4 letter spacings × 5 strings, SDL and Winit alike): Flight's unrounded shaper changes all 120 `textWidth` values, by 2.08 px on average and 6.63 px at most (37 pt pangram 784 against 777.37). It changes 2,140 of 2,280 `getCharBoundaries` x edges, by up to 6.77 px. Pixel effect: 262 px in the text box with Flight's unrounded pens, 105 px with `fractional_positioning=false`. Metric probes assert tracked widths within 0.01. | `flight_create_text_measure_function` and `flight_set_text_layout_measure_provider`, with a Haxe callback over `flight_shape_text_run*` and `flight_get_shaped_run_*`. |
| 8 | flight-canvas text raster | Stage text: no. `draw(TextField)`: yes. | `draw`: ADAPT (kept). Stage: ASK. | Flight native canvas against ours, 200x120 frame: 262 px (105 px with `fractional_positioning=false`), all in the 35x13 text box, max 119/255. Causes: hinted bitmaps against outline fill; pens 1 px off for g and t. Monochrome draw raster: 10,880 of 10,880 px of the Lime FlxInvaders crop. | Stage: `flight_set_rich_text_fractional_positioning`. |

## Notes per piece

1. **Blur kernel and quality passes.**
   - **API side.** `BitmapFilterBlur` (Haxe) serves `applyFilter`,
     `DisplayFilterChain`, `FlightCairoGlowShadow` and `FlightCairoBevel`. The
     browser `FlightWebReferenceFilter` runs the same kernel. It stays.
   - **On screen.** The desktop display list runs OpenFL 9.5.2's 7-tap
     `OpenFLBlurShader` passes, `round(blur*quality/4)+1` per axis, through
     the desktop-filters overlay. These are already Haxe-authored shaders.
   - **What remains is the carrier.** It should become Flight custom shader
     effects, not the overlay's pass runner.
   - **Flight's stock `BlurEffect`.** It is a Gaussian without quality, which
     is a different shape from Flash's documented box passes. Its difference
     needs a measurement before it could be accepted.
   - **Not an ASK.** The records class the kernel as OpenFL's reference, not a
     general blur ([flight-gaps](flight-gaps.md), browser Stage section).
   - **Undecided.** The even-size box and the truncation wait on a Flash
     capture.
2. **Knockout and hideObject.**
   - **API side.** `FlightCairoGlowShadow` (Haxe) stays: `applyFilter` must
     give Flash's composition.
   - **On screen.** The display lists run OpenFL's GL `GlowPasses`. Flight
     0.6 effects already carry Draw, Hide and Knockout on drop shadow and
     outer glow, and Draw and Hide on inner glow and inner shadow.
     `GlowFilter.hx` and `DropShadowFilter.hx` build those effects only on the
     pre-0.6 branch today.
   - **Next.** Measure Flight's mode effects against GlowPasses on the
     `CpuFilterEdgeProbe` scenes. Accept them if they are within a level, and
     record the size.
3. **Colour rounding.**
   - **API side.** Lime's truncating premultiply and `PixelAlpha` stay in
     Haxe (`DisplayFilterChain`, `BitmapData`).
   - **On screen.** The 1-level rounding on translucent pixels is ACCEPT;
     Flash's tie rounding is undocumented.
   - **alphaOffset order.** The native Cairo Stage adds alphaOffset before
     the multiplier (9.5.2), a 20-level difference on screen. That visibly
     changes Flash content, so it is ADAPT. It is recorded as kept only
     because that Stage's checks compare 9.5.2 captures.
4. **Scale9 paint mapping.**
   - **Browser.** Already Haxe over Flight (`FlightWebScale9Paint`,
     `registerScale9ShapeCommand`).
   - **Desktop.** The same mapping lives in `openfl_desktop_graphics.rs`
     (`map_scale9_*`).
   - **Haxe-only shape.** The C surface has the shape-side mapping:
     `flight_create_shape_scale9_mapper` (with Haxe callbacks),
     `flight_map_scale9_shape_commands`, `flight_get_scale9_shape_commands`
     and `flight_set_scale9_shape_commands`. Haxe can remap the paint
     matrices itself and set the mapped commands.
   - **Stale ledger row.** `scripts/flight-scale9-path-web.patch`
     ([flight-gaps](flight-gaps.md) ledger) names a patch no longer in the
     manifest.
5. **Cairo-matching coverage.**
   - **Today.** The tiny-skia rasterizer (`openfl_desktop_shape_rasterizer.rs`)
     gives Cairo's pixel-centre triangle coverage and 16.16 texel rounding.
   - **Missing measurement.** A frame diff against Flight's stock
     `flight_create_{gl,wgpu}_shape_rasterizer` on the scale9, triangle and
     stage scenes, as was done for the text canvas.
   - **If edges only differ:** ACCEPT and drop the overlay.
   - **If OpenFL's triangle texture windows, bitmap fills or bitmap strokes
     render differently:** that is content, so ADAPT them as Haxe-built quad
     batches with materials. Quad batches already carry per-instance
     attributes and materials (`flight_append_quad_batch_instance`,
     `flight_get_quad_batch_material_data`).
   - **The tiny-skia dependency.** It is the reason for the `tiny-skia` hunk
     of `flight-canvas.patch`; only Flight can remove that.
6. **BitmapData rounding.**
   - **Today.** Haxe (`BitmapData`, `PixelAlpha`) and the desktop-bitmap
     overlay (`straight_channel`, `composite_pixel`, `div_ceil(255)`).
   - **Why ADAPT.** Every value is returned by the public API.
   - **Haxe-only shape.** Keep the rounding in Haxe and use Flight's bitmap
     functions for storage and copies. Fold the overlay's arithmetic into
     Haxe where Flight's stock round trip differs. That difference is not
     measured yet: run the bitmap-data fixture and `NativeBitmapOperationsSmoke`
     on the stock functions.
7. **Hinted whole-pixel advances.**
   - **Today.** `round_desktop_text_advances` (desktop-text overlay) rounds
     each advance and adds tracking after. It is installed as the layout's
     measure function.
   - **Why ADAPT.** It drives every metric the public API returns.
   - **Haxe-only shape.** Flight's C surface already lets a caller install
     a measure provider (`flight_create_text_measure_function`,
     `flight_set_text_layout_measure_provider`). The callback can shape
     through `flight_shape_text_run*` and round in Haxe.
   - **Missing number.** The textWidth delta against Flight's unrounded
     shaper on the metric probes' strings.
8. **flight-canvas text raster.**
   - **`draw(TextField)`.** It stays exact: monochrome Cairo-style placement,
     and the Lime crop matches byte for byte.
   - **Stage text: why not ACCEPT.** The 105 px residual left by
     `fractional_positioning=false` is not just coverage. Glyph pens sit 1 px
     away from the positions `getCharBoundaries` reports. That contradicts the
     adapted metrics of piece 7, so accepting it would contradict the API.
   - **The ASK** ([flight-upstream](flight-upstream.md) canvas row): a
     general capability to draw a laid-out run at the layout's own glyph
     positions instead of re-shaping, and to fill outlines rather than
     composite hinted bitmaps.
   - **Hinted-bitmap coverage alone** (up to 119/255 on edges) would be
     ACCEPT once pens agree.

## Scale9 desktop paint remap moved to Haxe (review-b8b6c57d step 2)

`FlightDesktopScale9Paint` (HL) now remaps desktop scale9 paints over Flight's C shape command
tokens. It covers the same cases as the Rust overlay:
- gradient padding and mapped linear and radial matrices with the remapped focus;
- the texture phase and scale of bitmap fills and strokes, with the stroke origin;
- shader-fill fallback bitmaps;
- triangle UV scaling;
- shader quads;
- the nonrepeating edge flag.

Fill bounds and stroke endpoints use Flight's own path functions (`append_shape_geometry_command`,
`get_path_bounds`, `get_path_commands` and `get_path_data`).

Two native helpers remain in `native/desktop-graphics`, each backing a general Flight ask:
- `openfl_desktop_graphics_map_scale9_geometry`: Flight's C scale9 mapper takes its axis
  functions as C callbacks, which HashLink cannot supply. Ask: a scale9 mapper built from values
  (grid, bounds, scale).
- `openfl_desktop_graphics_texture_token_size`: C has no way to read a texture's size. Ask: a
  texture source size getter.

Results:
- **Checks.** The six scale9/atlas probes pass on SDL and Winit (atlas on SDL only), and so does
  `PublicDesktopStageProbe`. Every scale9 frame is pixel-identical to the Rust remap's.
- **CPU per mapping** (HashLink, Winit, a 40-command shape with gradients, a radial stroke, bitmap
  fills and textured triangles): Haxe 273–283 µs, Rust 55–57 µs, about 5×.
- **Where the time goes.** Two token-vector snapshots, a C call per token read, the rebuilt and
  re-cloned command list, and Flight path bounds. Caching each token read moved it only from
  about 280 to about 275 µs.
- **When it costs.** Mapping runs only when the grid, scale or content changes (`__syncScale9`
  caches by grid and scale), so this is a cost per scale change, not per steady frame.
- **Worst case: a tweened scale9 object remaps every frame.** At the measured cost per 40-command
  shape, 100 such objects cost about 28 ms per frame in Haxe against about 5.6 ms in Rust. That
  is why the Rust remap stays (`-D openfl_flight_desktop_scale9_native`) while Haxe is the default.
  The cost is the C token granularity, so the asks below (a flat command buffer and a value-based
  mapper) would close most of it.

The Haxe path is the default. `-D openfl_flight_desktop_scale9_native` selects the Rust remap,
which is kept until the user decides whether the 5× cost per scale change is acceptable.

**Reverted at Flight 29972c0c (B-10c, "keep the fastest").** The Rust remap is the only desktop
path again and the Haxe remap is deleted. Per mapping: Rust 55–57 µs on HashLink and hxcpp, SDL and
Winit; Haxe 257–308 µs (HashLink) and 158–238 µs (hxcpp). Flight's new value-based mapper would
replace only the geometry step, which is already Rust, and its C map call passes no bounds state.

**Re-ported over Flight's flat command buffers at Flight 524eb196 (review-6109d993 step 2).** Both
remaps are kept. The Rust remap (`openfl_desktop_graphics_map_scale9`) stays the default, and
`-D openfl_flight_desktop_scale9_haxe` selects the Haxe remap (`FlightDesktopScale9Remap`):
- **Shape of the Haxe path.** One native call (`openfl_desktop_graphics_scale9_export`) has Flight
  map the geometry into the target, with no bounds state, so the registered drawTriangles rule
  does not run. It then writes the source and mapped lists with `write_shape_command_buffer`, plus
  the width and height of each table texture. Haxe applies the registered drawTriangles rule and
  every `map_scale9_*` paint rule over those buffers. One native call
  (`openfl_desktop_graphics_scale9_import`) reads the result with `read_shape_command_buffer` and
  keeps the pixel-snapped scale9 raster. No per-token C calls remain; only bitmap fills and bitmap
  strokes call Flight's path functions, once per geometry command, for their extent.
- **Why two overlay calls, not flight-hx alone.** `write_shape_command_buffer` needs the caller's
  texture table, and C cannot list the textures in a command list without a call per token. The
  scale9 raster set is overlay state.
- **Parity.** `Scale9MapBench` rasterizes the same 40-command shape through both remaps at
  three scales (1.5×0.75, 0.3×0.4, 2.25×1.8): pixel-identical on HashLink and hxcpp. The five
  scale9 fixture probes (triangle overlap, gradient strokes, bitmap strokes, shader fills, shader
  quads) pass on SDL with the Haxe remap on HashLink and hxcpp, and with the Rust remap on HashLink.
- **CPU per mapping** (`Scale9MapBench`, 400 calls, same 40-command shape):

  | | Rust | Haxe over flat buffers |
  |---|---|---|
  | HashLink, SDL | 61–62 µs | 452–498 µs |
  | HashLink, Winit | 56 µs | 522 µs |
  | hxcpp, SDL | 57 µs | 286 µs |
  | hxcpp, Winit | 103 µs | 287 µs |

- **Where the time goes** (HashLink, SDL, by stopping after each stage): export 144 µs (Flight's
  map and two buffer writes, each a measure and a write); Haxe decode 57 µs; Haxe encode 19 µs;
  import 59 µs; the rules 190 µs. The buffer round trip alone, about 280 µs, is 4–5× the whole Rust
  remap.
- **Against the old per-token Haxe remap** (257–308 µs HashLink, 158–238 µs hxcpp), the flat
  buffers are slower. The expectation recorded above, that a flat buffer would close most of the
  gap, does not hold for this shape: encoding both lists natively and decoding them in Haxe costs
  more than the token calls it replaced.

- **Outcome at Flight 211bba2d (2026-12-21).** The Haxe remap, `-D openfl_flight_desktop_scale9_haxe` and the
  export/import round trip are deleted. Flight maps the geometry (with its `drawTriangles` vertex rule) and the
  overlay applies the 9.5.2 paint rules: 56–58 µs per mapping on HashLink and hxcpp, SDL and Winit. Flight's own
  paint mapping measured 1038–1180 µs on the same shape and does not match the fixtures; see the
  [Flight 211bba2d re-pin](flight-upstream.md#flight-211bba2d-re-pin-2026-12-21).

## Whole-pixel advances: blocked on two C gaps (review-b8b6c57d step 3)

Not moved. The Haxe measure provider the step asks for needs a C callback that flight-hx does not
bridge for HashLink, and per-glyph access on a `ShapedRun` that C does not expose. Both are now
asks in [flight-upstream](flight-upstream.md). A Haxe version today would need native glue (an HL
closure trampoline plus a glyph accessor) at least as large as the 13-line Rust rule it would
replace, so the rule stays in `native/desktop-text`. No layout CPU comparison was possible.

## BitmapData per-pixel operations: Haxe against the overlay (review-b8b6c57d step 4)

`test/display-smoke/src/NativeBitmapOpsBench.hx` times each operation on a 1024×1024 transparent
BitmapData on HashLink (Winit, median of 5). It compares the shipped path with the other
implementation of the same rule, written in Haxe over Flight's bulk pixel read and write
(`extract_bitmap_pixels` and `write_bitmap_pixels`). It also counts the pixels where the two
disagree. Two runs:

| Operation | Shipped path | ms | Other path | ms | Differing pixels |
|---|---|---|---|---|---|
| fillRect | Flight fill (no overlay) | 0.6 | Haxe loop + Flight write | 7.0–7.3 | 0 |
| copyPixels | overlay `copy_region` | 2.0–2.2 | Flight read + write, no Haxe pixel loop | 2.7–2.8 | 0 |
| colorTransform | overlay scale-bias | 22–26 | Haxe loop (Lime rounding) | 133–174 | 0 |
| threshold | Haxe per pixel (shipped) | 87–88 | overlay threshold | 8.1–8.3 | 893,616 |
| getPixels | Haxe `getPixel32` loop (shipped) | 118–124 | Flight read + Haxe convert | 87–95 | 0 |
| setPixels | Haxe `setPixel32` loop (shipped) | 79–80 | Haxe convert + Flight write | 52–54 (93 with `readUnsignedInt`) | 0 |

Reading:
- **A HashLink pixel loop costs about 70–170 ns per pixel** here. Every operation done per pixel
  in Haxe is materially slower than the native path: colorTransform about 6×, threshold about
  10×, fillRect about 12×, though fillRect stays under 8 ms.
- **The overlay stays,** per the rule: its colorTransform and copy remain native.
- **copyPixels is the exception.** Flight's own read and write, with no Haxe pixel loop, comes
  within 1.3× of the overlay with identical pixels, so it is a candidate to move.
- **threshold is already Haxe and 10× slower** than the overlay's version. That version disagrees
  with the shipped Flash rule on 893,616 of 1,048,576 pixels (first difference at pixel 7:
  `31000000` against `31010001`), so it cannot simply be switched on. A fast Flash-exact
  threshold needs either a corrected native one or a Flight function.
- **getPixels and setPixels are already Haxe.** A bulk Flight read or write with a Haxe
  conversion loop is 25–35% faster than the per-pixel `getPixel32`/`setPixel32` loops, with
  identical bytes. That is a Haxe-only improvement available now; it is not made here.

This is the user's evidence for "Haxe versus our own binary": operations that must loop over every
pixel are 6–12× slower in HashLink than in native code. Operations that delegate a whole region to
one Flight call are at parity. hxcpp was not measured.

## Per-pixel Haxe on hxcpp and HashLink/C (review-6a552b0d)

The same `NativeBitmapOpsBench` and the scale9 mapping bench, built three ways from the same tree
and SDK (Winit, xvfb):
- **HL JIT:** `hl app.hl`.
- **hxcpp:** `build-flight-app.mjs cpp`, release.
- **HashLink/C:** `HAXE_COMMAND` rewritten to `-hl c/main.c`, then `gcc -O2`, linked against
  `libhl` and the SDK's hdlls. The hdlls export prims as `flight_hl_<name>` while HL/C calls
  `flight_<name>`, so `objcopy --redefine-syms` maps them. The codec hdlls export only `hlp_`
  tables, and their 22 unused symbols are stubbed. Recipe and logs are in
  `evidence/97fe-targets/` beside the repo.

The bench gained a tuned colorTransform: the same rule through 256-entry channel tables and a
64K unpremultiply table, 0 pixels different. ns per pixel on 1024×1024, median of 5:

| Operation | Native | HL JIT | hxcpp | HL/C |
|---|---|---|---|---|
| colorTransform, overlay (native) | 17–27 | | | |
| colorTransform, Haxe tuned | | 46–47 | 9.4–9.5 | 9.6 |
| colorTransform, Haxe naive | | 127–173 | 51–53 | 44 |
| fillRect, Flight fill (native) | 0.6 | | | |
| fillRect, Haxe loop + Flight write | | 6.6–6.9 | 6.5–10 | 2.2 |
| threshold, overlay (not Flash-exact) | 7.7–8.0 | | | |
| threshold, shipped Haxe | | 82–84 | 41–43 | 37 |
| getPixels, Haxe per-pixel loop | | 113–118 | 33 | 66–68 |
| getPixels, bulk Flight read + Haxe | | 83–91 | 28–29 | 27–30 |
| setPixels, Haxe per-pixel loop | | 76–78 | 25–26 | 55–58 |
| setPixels, Haxe + bulk Flight write | | 50–52 | 23 | 52–55 |

Scale9 mapping per call (40-command shape):

| | HL JIT | HL/C |
|---|---|---|
| Haxe | 273–283 µs | 265–305 µs |
| Rust | 55–57 µs | 56 µs |

hxcpp, added under review-1f3dd7f9 through the `FlightRaw` adapter, 2 runs: Haxe 158–161 µs,
Rust 54–55 µs, about 3× (HashLink in the same session: 269–272 against 56–57 µs). Compiled Haxe
nearly halves the remap, but each token is still a separate C call, so the flat-buffer ask still
stands. The six scale9/atlas probes PASS on hxcpp, SDL and Winit, pixel-identical to the fixtures.
hxcpp needed 8-byte-aligned scratch memory (`FlightScratch`) for Flight's `double` and `size_t`
out-parameters. Its GC byte arrays are only 4-byte aligned, and Flight's Rust panics on a misaligned
`f64` read.

Reading:
- **On hxcpp and HL/C, Haxe pixel loops reach native speed.** The tuned colorTransform runs at
  9.4–9.6 ns per pixel, faster than the Rust overlay's 17–27 ns per pixel, with identical pixels.
- **HL JIT** is 4–5× slower than either.
- **The scale9 cost does not move between targets,** so it is the per-token C-call granularity,
  not Haxe code speed. The flat-buffer ask stands.
- **Haxe-only pixel work is viable on hxcpp and HL/C,** provided loops are written for them
  (tables, no per-channel allocation). HL JIT remains the slow target.

Changes made under this parcel:
- `BitmapData.getPixels` and `setPixels` use one Flight read or write plus a Haxe conversion
  pass when the rectangle is integral and inside the bitmap. Other rectangles keep the
  per-pixel loop.
- `copyPixels` region copies go through Flight's read and write. The overlay's
  `openfl_desktop_bitmap_copy_region` is deleted.
- Native gate: 133 pass and 16 fail, the same set with the same reasons as the 97fe baseline.
  `NativeBitmapOperationsSmoke`'s copyPixels checks run before its existing BevelFilter failure.
  The `display/bitmap-data` and `display/shape-bitmap` harness scenarios pass in compare mode on
  HashLink.
- threshold is unchanged: the shipped Haxe one is the Flash-exact one. The overlay's threshold
  disagrees with it on 893,616 of 1,048,576 pixels in the bench scene.
- The overlay threshold has since been deleted (review-57ca93bd), so the bench now times only the shipped
  Haxe threshold. The overlay figures above are kept as history.

## Stage filter passes on Flight custom shader effects (review-beb0f814)

Row 1, Stage side. Behind the dev define `-D openfl_flight_desktop_filter_effects`, the
single-input Stage passes run as Flight `CustomShaderEffect`s on GL and WGPU, driven from Haxe
(`FlightDesktopFilterEffects`). These are `BlurFilter`'s blur (also the bevel's blur passes), the
alpha blur of glow and shadow, and the inner-glow alpha inversion.
- **Haxe side.** It registers each shader once per render state. GL gets the same GLSL the
  runner compiled. WGPU gets hand-written WGSL that mirrors it expression for expression. Haxe
  also keeps a per-frame pool of effects that carry the pass uniforms.
- **Runner side.** The runner takes the effects as handles (`openfl_desktop_filters_effect`) and
  runs them through Flight's registered effect runner, like its other `Effect` passes.
- **What stays on the runner.** The bake, the ping-pong targets, the cache and composite, and
  the passes that read the filter's original input. Those are the glow, shadow and bevel
  combines, which carry knockout, inner and hideObject.
- **Asks.** The four missing stock pieces are general
  [Flight asks](flight-upstream.md#multi-pass-filter-chains-on-custom-shader-effects).

Exactness, runner against effect lane:
- **Still scene, whole frame.** 18 variants: blur q1–3, glow outer/inner/knockout, shadow
  inner/hideObject/knockout, bevel inner/outer/full/knockout, and chained filters. 0 differing
  pixels on SDL and Winit, on HashLink and hxcpp. The hxcpp frames equal the HashLink frames.
- **The lane really runs.** Changing one blur weight in the registered sources only changed
  19,189–19,190 pixels on both backends.
- **`PublicDesktopStageProbe`.** PASS on both lanes, SDL and Winit, HashLink and hxcpp. Its
  whole frames are identical between lanes, 0 pixels, in all four combinations. Its own check
  allows 8 levels per channel, so the frame comparison is the exact one.
- **`FilterPixelCapture`.** All 72 `FILTER FRAME` rows, across three phases of live edits
  (quality changes, a glow colour change, filter removal), are identical between lanes on SDL
  and Winit, and its Stage checks pass on both.
  - It currently stops at startup on a CPU `applyFilter` displacement check ("CPU displacement
    wrap at 2,0 produced FFFFFF00"). That failure is the same with this tree's runner lane, and
    with `BitmapData` and `NativeBitmapOperations` from before 8bbb8b65. It is pre-existing and
    unrelated to the Stage.
  - The comparison ran a scratch copy with that one throw turned into a trace.

Frame cost, `StageFilterBench`. N sprites, each with one quality-3 filter in turn (blur, glow,
drop shadow, bevel), every sprite's content rotating each frame. ms per frame, 2 runs, lavapipe
for WGPU and llvmpipe GL:

| 50 sprites | runner | effects |
|---|---|---|
| SDL GL, HashLink | 174–179 | 97 |
| SDL GL, hxcpp | 126–127 | 89–90 |
| Winit WGPU, HashLink | 512–516 | 484–489 |
| Winit WGPU, hxcpp | 435 | 479–482 |

At 10 sprites the ratios are the same: SDL 33–35 → 20 ms on HashLink and 26 → 19–20 ms on
hxcpp; Winit 89–91 → 88–89 ms on HashLink and 79 → 92–94 ms on hxcpp.

Reading:
- **On GL the effect lane is 29–46% cheaper.** Flight's GL custom effect caches its programs and
  uniform locations. The runner's shader pass walks every active uniform on every draw and looks
  each one up. On hxcpp the gap is smaller, so part of the runner's GL cost is HashLink-side.
- **On WGPU the frame is dominated by lavapipe's GPU work.** The lanes are within about 10%:
  about 5% better on HashLink, about 10% worse on hxcpp. One candidate for the hxcpp loss is the
  custom effect's per-draw uniform buffer and bind group; it is not isolated yet.
- **The default is not changed.** Pixels match exactly, but the WGPU hxcpp loss is a reason to
  decide that deliberately. Turning the define on by default is a one-line change in
  `ExtraParamsMacro` and `build-flight-app.mjs`.

The run log is `evidence/97fe-targets/stage-filter-bench.txt` beside the repo.

## Measurements (review-880a79ed)

All five ran at 97fe0b0f in this environment (xvfb, lavapipe). Captures and the scratch scenes are in
`evidence/97fe-triage/` beside the repo. The rows above carry the numbers.
- **Measurement-only builds.** The shape rasterizer and advance measurements used a scratch SDK
  whose overlays read `OPENFL_MEASURE_NO_RASTERIZER` and `OPENFL_MEASURE_UNROUNDED`.
- **The filter measurement** switched `FlightDesktopFilters` to Flight's `blur`,
  `OuterGlowEffect`, `InnerGlowEffect`, `DropShadowEffect` and `InnerShadowEffect` passes with
  `OPENFL_MEASURE_FLIGHT_EFFECTS`.
- **The bitmap round trip** compares Flight's formulas, evaluated in single precision as Flight's
  Rust does, against a native dump of `BitmapData`.
- **None of these switches is committed.**

The two ACCEPT candidates (2 and 5) turned into ADAPT once measured. The original measurement order is kept below.

## Order of measurements this triage asks for

1. Flight canvas shape rasterizer against ours: frame diffs on the scale9,
   triangle and stage probes (piece 5).
2. Flight Draw, Hide and Knockout effects against GlowPasses on the
   `CpuFilterEdgeProbe` scenes (piece 2).
3. Flight Gaussian `BlurEffect` against the Stage's box passes on the
   `FilterPixelCapture` scenes (piece 1).
4. textWidth and charBoundaries deltas between the rounded and unrounded
   shaper (piece 7).
5. Stock bitmap round trips against the bitmap-data fixture (piece 6).

## B-4: per-pixel CPU paths to Haxe (review-5ad940f0, review-fb8cd6b9)

Same bench, 2026-12-18, Flight 29972c0c SDK; full numbers in
[flight-upstream.md](flight-upstream.md#hashlink-jit-and-call-granularity-performance).
- **colorTransform** now runs the table rule in Haxe by default on native targets: hxcpp 9.5-10.2 ms against
  9.5 ms for Flight's scale-bias in the same process, HL JIT 50-63 ms against 19-48 ms, 0 differing pixels.
  `-D openfl_native_color_transform` keeps Flight's path for A/B; it calls `flight.Bitmap.applyBitmapColorScaleBias`
  directly, and the overlay's colorTransform branch is deleted.
- **Group 1 stays on Flight:** transform, composite, merge, channel copy, bounds and histogram are Flight's own
  algorithms. Their native entries already exist in the generated facade; the dispatcher stays only because the
  Haxe facade cannot read a bitmap's size or a histogram's bins (asked upstream).
- **Group 2, measured, stays native:** the overlay's straight and premultiplied transfers. Haxe tables over one bulk
  read and write are pixel-identical but 4.4x (straight) and 2.6x (premultiplied) slower on hxcpp, about 20x on the
  HL JIT, so they are not at parity. The overlay's premultiplied source-over and alpha-scaled sampling do strictly
  more work per pixel over the same read and write, so they cannot reach parity either and were not ported.
- **CPU filters** were already Haxe passes around Flight effects; their cost per frame is recorded upstream.

