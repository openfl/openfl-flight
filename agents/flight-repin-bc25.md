# Flight bc25c07a re-pin: builder results

Re-pin to flight-hx e6e8aedb and Flight bc25c07a (user priority, 2026-12-16, through review). The pins were checked against the archive hashes review recorded (`flight-bc25c07a.tar.gz` 9544d5d1…acf6, `flight-hx-e6e8aedb.tar.gz` 70909820…19b0). The host half is in [the native inventory](flight-native-inventory-bc25.md) and in review's section of [flight-upstream.md](flight-upstream.md).

## Builder slice

- **Audio effect `update`.** Flight 5e53e78e2 adds `SoftwareAudioEffectProcessor::update`, called when a chain is set again with the same effects in the same order. The echo and send processors now take the new parameters and keep their delay line, cursor and shelf history. OpenAL Soft does the same when a slot gets an effect of the same type. This was the only compile break in the overlays at bc25c07a.
- **Echo reconfigure.** `LimeOpenALEchoProbe --reconfigure` sets the same echo on the first slot again 15 ms after the wet source stops, while its tail is still playing. The capture must still match the guarded Lime recording. There was no workaround to remove: before bc25 the reconfigure simply rebuilt the processor.
- **flight-canvas** stays, reduced as at afc19e5d. See the comparison below.

## flight-canvas comparison

The variant was a scratch SDK only; none of it is committed.

- The GL and WGPU render states take `flight_host_canvas::create_native_canvas_host`, fed the text host's glyph capabilities. Image hosts come from `create_gl_canvas_image_host` and `create_wgpu_canvas_image_host`.
- That needs the `host-canvas`, `host-canvas-gl` and `host-canvas-wgpu` features. Their header sections (`FLIGHT_HOST_CANVAS`, `_GL`, `_WGPU`, and `FLIGHT_HOST_IMAGE_WGPU`) join the desktop profile's define list.
- OpenFL's shape rasterizer can't reach Flight's canvas pixels. It paints into a scratch tiny-skia pixmap at the context's transform, then draws that onto the canvas at identity with `create_native_canvas_image_source` and `draw_image`.
- The BitmapData.draw text raster (`openfl_desktop_text_canvas_rasterize`) was left on our canvas: Flight has no public entry that lays out and draws a RichText into a caller's context.

Results, HashLink, SDL and Winit:

| Check | Baseline (our canvas) | Flight native canvas | Flight native canvas, `fractional_positioning = false` |
|---|---|---|---|
| PublicDesktopTextProbe | PASS | PASS | not run |
| PublicDesktopStageProbe | PASS | PASS | PASS |
| Stage frame (200x120) vs baseline | 0 px (two baseline runs agree) | 262 px differ | 105 px differ |
| Where | — | only the TextField at 35x13+13+84 | same box |
| Largest channel difference | — | 119/255 | 119/255 |

Both probes pass on the variant, but neither checks glyph pixels closely. The stage probe looks for any ink above 0.35 in the text crop, and the text probe tests focus, selection and links. An exact frame diff shows the glyphs are not the same:

- **Pen positions.** Flight's canvas shapes each run again in `fill_text` with unrounded advances and places glyphs at fractional device pens. Ours re-shapes through `round_desktop_text_advances`, which gives OpenFL's hinted whole-pixel advances with tracking added afterwards. Setting the node's `fractional_positioning` to false, which needs no patch, rounds each pen and removes most of the gap (262 to 105 px), but pens still come from unrounded cumulative advances, so g and t sit one pixel off.
- **Glyph coverage.** Flight's canvas composites hinted glyph bitmaps from the text host's rasterizer. Ours fills the glyph outlines (`get_glyph_outline_with_text_host`) with tiny-skia, so F, g and t differ in edge coverage by up to 119/255.
- **Shapes.** Nothing outside the TextField changed. The scratch-pixmap route for the shape rasterizer was pixel-identical on this frame.

Why each part of flight-canvas is still needed:

1. **`tiny-skia` in `flight-ffi`.** Our shape rasterizer is tiny-skia code and still needs the crate, whichever canvas it draws into. The text canvas uses it too. Only Flight can remove this, by exposing the crate it already links (flight-host-canvas depends on tiny-skia 0.11.4) or by giving canvas hosts a seam that borrows a surface's pixmap.
2. **`pub layout_rich_text` and `pub draw_rich_text_to_canvas`.** The BitmapData.draw text raster lays out a RichText and draws it into a context we own, including the monochrome Cairo-style placement. Flight has no public function for that. A neutral one would be "lay out and draw this RichText into this Canvas2DContext at this pixel ratio".
3. **Our text canvas instead of Flight's native canvas.** The pixels above differ. Flight's native canvas would match if `fill_text` could take the run's advances from the layout context's shaper (here the rounded one) instead of re-shaping, and could fill outlines rather than composite hinted bitmaps (or OpenFL accepted hinted bitmaps, which differ from the current output).

## Checks at bc25c07a

All results come from this tree's own SDK. Pass unless noted.

- **check.sh:** the patched tree compiles with every overlay.
- **Sound capture,** HL and hxcpp on SDL and Winit: 1764 mixed, 14112 looped, 3528 pending, 12288 streamed frames.
- **Lime OpenAL captures:**
  - echo, and echo with `--reconfigure`;
  - filter (32768 continuous frames);
  - filtered send;
  - gain clamp;
  - queue (8192/6144/4096 ordered frames; loop 10240 on SDL and 9216 on Winit, timing-dependent);
  - source routing;
  - suspend (16384/8192).
- **Echo negative control** (scratch build only): clearing the slot and then setting the echo again forces a rebuild, and the capture fails with "Echo at frame 2205 was 0, 0, expected 0.09985377, 0.24985375". So the reconfigure check catches a restarted delay line.
- **Convolution:** ConvolutionFlashProbe (1015 px) and ConvolutionPreserveAlphaProbe.
- **Stage3D WGPU:** the four NativeStage3DWgpu probes, on SDL and Winit.
- **Scale9/atlas:** six probes, SDL and Winit (the atlas probe on SDL). The web shader-quad pixel check fails as at afc19e5d and edba4918: pixel (40, 83) was 2A2D31, expected 182030. This Chromium has no WebGL2.
- **Public desktop probes:** PublicDesktopTextProbe and PublicDesktopStageProbe, including the backdrop-blend pixels with review's Winit screen copy.
- **PublicTextWebSmoke** on the stock bc25 web package (no web patches): 8 of 8 runs pass under xvfb-run in 1–3 s. Without an X display Chromium fails in 11 s ("Could not open the default X display"); it never times out.
- **Gate native section:** 133 steps pass, SDL and Winit, from the SDK built with review's kept `sdl-allow-screensaver` and `winit-x11-notices`. They cover tiles, graphics consumption, Stage3D on SDL GL (GLX and EGL), Lime native GL, the public desktop probes and consumer wrap native. The 16 failures are the same steps as at afc19e5d:
  - NativeImageCodecSmoke does not compile.
  - NativeBitmapOperationsSmoke reports "Incorrect native bitmap filter pixels for openfl.filters.BevelFilter".
  - The browser PortableDrawProbe times out without WebGL2, so the two portable-draw comparisons have no browser output to read.
  - The Stage3D DOM check reports "Failed to get WebGL2 context".
  - The npm, Royale and AS3 steps need `ROYALE_HOME` and the npm reference.
- **Gate web section:** 61 steps pass. The three Stage3D DOM/zoom checks fail without WebGL2, as at afc19e5d. Consumer wrap web and web package fail in the scratch script but pass when run from the repository under xvfb-run. Without an X display, the web wrap check fails with "Timed out waiting for haxelib TextField wrapping after 10067 ms", and the package check needs a git checkout.
- **Not run:** the GamepadTest paired series (skipped as asked).
