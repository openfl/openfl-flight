# Draft Chromium bug report: texImage2D from a 2D canvas can miss the canvas's latest draws under load

Draft for the user to file at https://issues.chromium.org (component Blink>WebGL or Blink>Canvas). Do not
file it from an agent. Status: **reproduced with a real application under load, not yet with a minimal page.**
[chromium-canvas-upload-race.html](chromium-canvas-upload-race.html) mirrors the call sequence, but has produced
no stale uploads so far. A reduced repro would make the report much stronger; see "Open questions".

## Summary

A page draws text into a 2D canvas, copies it into a second 2D canvas, redraws the text with a change and copies it
again. It then uploads the second canvas as a WebGL texture with `texImage2D(target, level, internalformat, format,
type, canvas)`. Under heavy CPU load, the texture sometimes holds the content from before the second draw, and keeps it.
Calling `getImageData(0, 0, 1, 1)` on the uploaded canvas just before `texImage2D` prevents it every time. Drawing one
pixel of the canvas into a scratch canvas does not, and neither does creating the canvases with
`willReadFrequently: true`.

## Environment

- Chrome for Testing 159.0.8154.6 and the distribution Chromium used here, both Linux x86-64.
- Xvfb display, default GPU flags (no `--disable-gpu`). The WebGL2 context is created with
  `{alpha: true, antialias: false, depth: true, stencil: true, preserveDrawingBuffer: false}`.
- Load: 14 busy processes on a 16-core host. A long batch of pages in one browser also triggers it.

## Steps to reproduce (application)

1. Build HaxeFlixel's `flixel-demos` 3.3.1 `Editors/FlxPexParser` for HTML5 with OpenFL 9.5.2 and Lime 8.3.2.
2. Serve the output and open it in Chromium while the host is under heavy CPU load.
3. After the splash, look at the caption "Drag to move the fire / press to increase scale" at the top centre.

Expected: line 1 is centred. Actual, in about one run in two under load: line 1 is left-aligned (x = 264 instead of
268 in a 640×480 stage), and stays so. Without load, it is always centred.

The same happens to `Features/SplitScreen`: the "Arrow keys" label is drawn white instead of red. It happens to
`UserInterface/FlxInputText` too: glyphs or whole fields' text missing.

## What the page does (traced)

Timestamps are in ms from page start. Canvas #29 is the text field's canvas (118×25). #30 is the bitmap the text is
copied into (117×24). #31 is a copy of #30.

```
4133 fillText "Drag to move the fire"  x=2 on #29
4139 drawImage #29 -> #30                       (#30 now holds the left-aligned text)
4140 clearRect #31; drawImage #30 -> #31        (a copy of #30 is taken)
4143 fillText "Drag to move the fire"  x=6 on #29   (alignment = CENTER applied)
4145 drawImage #29 -> #30                       (#30 now holds the centred text)
4168 texImage2D(TEXTURE_2D, 0, RGBA, RGBA, UNSIGNED_BYTE, #30)
```

The call order is identical in the failing and passing runs. When it fails, the texture holds #30's content as of
4139, not 4145. Reading a pixel of #30 at upload time (any `getImageData` on it) makes the failure disappear. That
both perturbs timing and commits #30's pending work, so it cannot tell which one matters.

## Workaround

Call `canvas.getContext('2d').getImageData(0, 0, 1, 1)` on a canvas source before `texImage2D`/`texSubImage2D`. Its
cost is a synchronous readback, roughly 0.25–0.5 ms per upload idle, more under load.

## Open questions before filing

- **A minimal repro.** The standalone page above draws, copies, redraws and uploads 40 canvases per frame and reads
  every texture back. It has shown 0 stale uploads in 9,600 checks per run, idle and busy, with reused or fresh
  canvases. Possible missing ingredients:
  - the texture being sampled only by a later draw, not read back;
  - the page's rendering loop and compositing load;
  - the canvas size and font.
- `OffscreenCanvas` is not required. One build of the application creates a 0×0 `OffscreenCanvas` 2D context, but
  the build without one (real Lime) fails the same way.
