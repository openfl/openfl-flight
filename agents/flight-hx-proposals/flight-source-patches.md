# Flight source patches proposed upstream

Two neutral Flight patches that lime-flight applies to the pinned Flight source
(`5b2a561c`). Neither carries an OpenFL or Lime name. When upstream Flight takes
one, the next pin deletes it from `lime/tools/flight/flight-pin.mjs` and from
`lime/native/flight/`. `scripts/check-flight-source-patches.mjs <flight-hx>`
checks that each still applies.

## Clear WebGL's premultiply unpack flag on data uploads

Patch: `lime/native/flight/gl-data-upload/unpack-premultiply-reset.patch`
(web only, `packages/render-gl/src/glTextureUpload.ts`).

**Bug.** `UNPACK_PREMULTIPLY_ALPHA_WEBGL` is context state, and WebGL applies
it to `ArrayBufferView` uploads as well as to element uploads.
`uploadGlImageResource` sets it to `premultiply && alphaType !== 'premultiplied'`,
so a straight canvas, such as every rich-text raster, leaves it **on**.
`uploadGlTextureData` never sets it. The next `Bitmap` uploaded through
`uploadGlBitmap` has already been converted to the requested encoding on the
CPU, and is multiplied again on the GPU. A half-alpha red texel, `(128, 0, 0, 128)`
premultiplied, reaches the shader as `(64, 0, 0, 128)`.

Whether a texture is hit depends only on upload order. In HaxeFlixel's FlxAtlas
demo the atlas is uploaded after the demo's text, and its border drew at half
brightness (`400000` where stock OpenFL draws `800000`).

**Fix.** `uploadGlTextureData` clears the flag before `texImage2D`, since its
`data` is always in the caller's final encoding. This covers both callers,
`uploadGlBitmap` and `glEnvironmentCube`. `glSkinPaletteTexture` already clears
the flag itself.

**Test in this repo.** `test/flight-app/PremultipliedUploadOrderProbe.hx`,
`check-browser.mjs --premultiplied-upload-order`, with its fixture sampled from
stock OpenFL 9.5.3 html5. It shows `400000` without the patch and `800000` with
it. A Flight unit test would draw a straight canvas through
`bindGlImageResourceTexture(..., premultiply = true)`, then upload a premultiplied
`Bitmap`, and read the texel back.

Suggested commit message:

```
fix(render-gl): clear UNPACK_PREMULTIPLY_ALPHA_WEBGL before data uploads
```

## Align a line left of its right margin

Patch: `lime/native/flight/text-alignment/alignment-right-margin.patch`
(applies after the whole-pixel alignment patch below; TypeScript and Rust).

**Why.** Layout wraps a line short of the format's `rightMargin`, but
`applyAlignment` / `apply_alignment` centered or right-aligned it across the
whole container width, so a right-aligned line ran into its margin. Flash and
OpenFL 9.6.0 align the line in the width left of the margin.

**Change.** The center and right shifts subtract the group format's
`rightMargin` / `right_margin` (0 when unset). Nothing else moves.

**Tests.** `places a 20px right aligned text left of a 20px right margin at
offset x 58`, in `textLayout.test.ts` and `text_layout_test.rs`. The Rust test
passes with the crate's other 160 tests; the TypeScript test was not run here.

Suggested commit message:

```
fix(textlayout): align lines within the right margin
```

## Opt-in whole-pixel alignment shift

Patch: `lime/native/flight/text-alignment/alignment-pixel-snap.patch`
(TypeScript packages and the matching Rust crates, both hosts).

**Why.** `applyAlignment` (TS) and `apply_alignment` (Rust) shift a centered
line by `(width - lineWidth - 4) / 2`, and a right-aligned line by
`width - lineWidth - 4`, and keep the fraction. Flash, and OpenFL's TextEngine,
round that shift so an aligned line starts on a whole pixel. A centered caption
therefore drew up to half a pixel away from Flash and stock OpenFL, and every
glyph was resampled across a pixel edge. This was the residue in HaxeFlixel's
FlxSound and FlxPexParser html5 comparisons.

**Change.** Off by default, so existing output does not move:

- `TextLayoutParams.alignmentPixelSnap?: boolean` /
  `alignment_pixel_snap: Option<bool>`, which rounds the center and right shift
  (`Math.round`; Rust `(shift + 0.5).floor()`, the same halves-up rule);
- `TextLabelData.alignmentPixelSnap` / `alignment_pixel_snap` (default `false`),
  passed into layout by `buildRichTextLayoutParams`,
  `buildTextLabelLayoutParams` and every canvas, DOM, GL and WGPU rich-text
  and text-label renderer, as `wrappedTrailingWhitespace` is;
- `setRichTextAlignmentPixelSnap` / `set_rich_text_alignment_pixel_snap`.

**Tests.** The patch adds `rounds centered and right aligned shifts when
alignmentPixelSnap is on` to `textLayout.test.ts` and to the Rust
`text_layout_test.rs`. The Rust test passes, along with the crate's other 160
tests (`cargo test -p flight-textlayout`). The TypeScript test was not run here, because
this checkout has no Flight `node_modules` and the npm registry is not approved for this project. The
Chromium harness and the alignment scenario cover the TypeScript behaviour.

**openfl's use.** openfl-flight sets it on every TextField's RichText. On the web
it sets `data.alignmentPixelSnap` and invalidates the field. On desktop it sets it
through the `openfl_desktop_text_options` overlay. openfl's own `__createTextLayout`,
which it uses for metrics and the caret, passes the same flag.

Suggested commit message:

```
feat(textlayout): opt-in whole-pixel alignment shift (alignmentPixelSnap)
```
