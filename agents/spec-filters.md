# `openfl.filters` behavioral specification (OpenFL 9.5.2)

This is a source-level behavioral reference for OpenFL 9.5.2, not a gap list or a transcription of Flash documentation. The pinned sources are under `/tmp/tmp.OcIrt2boMR/openfl/src/openfl/filters/`; executable source wins where its API comments disagree. `[x]` means the adapter preserves the contract, `[ ]` means it is absent or different. Open items carry an owner.

Filters have three separately observable layers: their value objects, `BitmapData.applyFilter`, and filtered display rendering. A status on one does not imply the other two. In OpenFL, assigning `DisplayObject.filters` clones the array and every non-null filter, and reading it returns a new array containing those stored filter objects. Public `getBounds()` does not expand for filters; private render/cache bounds do.

## `BitmapFilter`

- [x] Although the comments say it cannot be instantiated or extended, the non-Flash class has a public zero-argument constructor and is not final. It initializes zero edge extensions and shader passes, smooth sampling true, normal shader blend mode, requires a second bitmap, and does not preserve the original object.
- [x] Base `clone()` returns a fresh base `BitmapFilter`; it has no public properties to copy. Its internal bitmap application returns the source unchanged and its shader initializer returns null.
- [x] A DisplayObject stores a clone of each filter on assignment, treats a null or empty array as no filters, returns `[]` when none are stored, and makes `cacheAsBitmap` read true whenever filters are present. Its getter shallow-copies the array but not the stored filter objects, so a filter fetched from one returned array can be mutated before the array is reassigned.
- [x] A null element in a nonempty filter array rejects the assignment and retains the previous
  filters and implicit cache state. Evidence — `integration/filters-display` reference capture
  and comparison.
- [x] The bitmap caches allocate from each supported filter's four extensions and include cached
  child halos. The public Stage probes verify pixels outside the child and cached parent bounds
  while public geometric bounds remain unchanged.

- [x] Blur, color matrices, bevel, convolution, glow, and drop shadow reach live desktop display
  nodes. The public desktop Stage probe verifies ordered passes, implicit caching, and cache
  removal on SDL GL and Winit. Shader and displacement filter attachment remain tracked below.
- [x] An explicitly cached parent retains the composited child when a stored child filter
  changes without dirtying the parent. Assigning the child's filter array invalidates the
  parent. `FilterPixelCapture` changes an attached glow color and then removes its filter.
  Displacement maps and ShaderFilter bitmap inputs retain their live refresh behavior.
- [x] All 72 guarded `FilterPixelCapture` crops match within one RGB level on
  Chromium and on SDL GLX, SDL EGL and Winit with HashLink and hxcpp. Both
  captures sample the first presentation and the same subsequent frames. The
  first composite of the plain cache uses the additive masked draw's equation.
  Removing an odd-pass filter while retaining an explicit cache keeps the
  previously presented texture at the new origin, where the mask clips it.

### Common `BitmapData.applyFilter` pipeline

- [x] BitmapData.applyFilter validates the supplied source and samples the receiver, matching the
  captured 9.5.2 behavior. Null and bounds parity remain tracked separately. Evidence —
  `filters/properties` comparison fixture.
- [x] A filter that needs a second bitmap receives a transparent receiver-sized temporary.
  Preserve-object filters snapshot the receiver and composite the snapshot over the result on
  display targets. A returned temporary replaces the receiver's backing bitmap. Successful
  applications invalidate the backing bitmap, including no-ops. Failures release both temporaries.
- [x] After the source and receiver readability guards, a null filter throws. A BlurFilter
  likewise throws for a null source rectangle or destination point. The guarded
  `filters/properties` recapture and adapter comparison agree on all three cases.

## `BevelFilter`

- [x] Construction defaults to `(distance=4, angle=45, highlightColor=0xFFFFFF, highlightAlpha=1, shadowColor=0, shadowAlpha=1, blurX=4, blurY=4, strength=1, quality=1, type="inner", knockout=false)`. `clone()` returns a new BevelFilter containing the effective stored values.
- [x] `blurX` and `blurY` clamp to `[0,255]`; both alpha properties clamp to `[0,1]`; `quality` is integer-clamped to `[1,15]`; and `strength` clamps to `[1,255]`. Highlight and shadow colors are unsigned and capped at `0xFFFFFF`. Distance and degree-valued angle are unrestricted.
- [x] `type` retains only exact `"inner"` or `"outer"`; every other value, including null on permissive targets, becomes `"full"`. `knockout` is stored directly.
- [x] The public desktop Stage probe verifies a highlight on a beveled edge on SDL and Winit.
- [x] The hardware cache retains the original source while applying the ordered blur and bevel
  passes. The `FilterPixelCapture` inner, full, and outer-before-color-matrix scenes match
  guarded 9.5.2 within one RGB level on Chromium, SDL GLX/EGL, and Winit. A live change from
  full to inner removes the exterior highlight.
- [x] Internal render extensions are `ceil(blur + directional contribution)` on
  each side, with the directional contribution suppressed for `inner`. Construction and
  blur/distance/angle changes recompute them. The existing cache extensions persist when
  the `type` changes, as in 9.5.2.
- [x] `BitmapData.applyFilter` uses the reference stack blur for a bevel. Browser and native
  renderers draw the original over the result. The interpreter fixture captures the blur
  alone, and the Chromium and native pixel checks cover the preserved original.

## `BlurFilter`

- [x] The constructor defaults to `(blurX=4, blurY=4,quality=1)`, retains all three values verbatim without clamping or integer-range normalization, and `clone()` copies them to an independent filter. Every setter also stores its input verbatim.
- [x] OpenFL calculates horizontal passes as zero for `blurX<=0`, otherwise
  `round(blurX*quality/4)+1`, likewise vertically, and sums them. A quality change recalculates
  the pass counts. Flight runs the seven-tap shader in the same axis order and halves the
  radius after each pair of passes. `FilterPixelCapture` checks low and high quality, then
  changes the stored filter's quality on the live Stage. Guarded Chromium and SDL crops agree
  with Flight Chromium, SDL GLX/EGL and Winit within one channel level.
- [x] `BitmapData.applyFilter` uses the stack-blur kernel from the Lime bitmap path, with
  rounded half-radii and one to three iterations. It replaces the destination image with the
  blurred result. Interpreter and Chromium fixtures verify the full pixel pattern.
  The native bitmap operations smoke verifies edge and center pixels.
- [x] The hardware cache uses the four extensions calculated by the blur setters and applies
  them once per filter. As in 9.5.2, changing quality alone updates the passes and leaves those
  extensions at their previous values. The `filters/properties` fixture records the stale padding.
- [x] The public desktop Stage probe verifies blur on SDL and Winit and distinguishes blur
  before a color matrix from a color matrix before blur inside a cached parent.

## `ColorMatrixFilter`

- [x] Passing null constructs the row-major 4×5 identity. Any non-null Array, of any length, is retained by reference with no validation. The getter returns a copy, so editing a fetched Array does not mutate the filter; assigning an Array and later editing that original does.
- [x] `clone()` passes the internal Array to the new instance, so clones share the same backing Array even though each public getter returns a copy. Reassigning either filter's `matrix` breaks that sharing.
- [x] Pixel evaluation computes output R/G/B/A from rows beginning at indices `0,5,10,15`, adds offsets at `4,9,14,19`, clamps each result to `[0,255]`, and truncates with `Std.int`. A source pixel with alpha zero is forced to fully transparent black instead of evaluating the matrix.
- [x] Color-matrix bitmap application uses the reference loop endpoints, swapped destination
  translations, and linear pixel offsets. Interpreter and Chromium captures verify a nonzero
  rectangle, the effect of an offset crossing a row boundary, and a supplied source that differs
  from the receiver.
- [x] The hardware filter pass transforms straight RGBA and premultiplies by the
  resulting alpha. It writes zero for fully transparent input. A binding to Flight's
  color adjustment is available for direct rendering. Null resets the matrix to identity.
  `FilterPixelCapture` checks the matrix before and after both a blur and a user
  shader with asymmetric, partially transparent artwork.
- [x] Invalid lengths remain valid public state. Both Flight display paths skip the malformed
  effect. OpenFL 9.5.2 still reads the missing coefficients during shader setup; see the defect
  recorded in `flight-gaps.md`. The native Stage regression places a short matrix before convolution.
- [x] Color matrices have zero internal bound extension and do not change public bounds.

## `ConvolutionFilter`

- [x] Constructor defaults are `matrixX=0`, `matrixY=0`, `matrix=null`, `divisor=1`, `bias=0`, `preserveAlpha=true`, `clamp=true`, `color=0`, and `alpha=0`. It writes the constructor matrix directly, so null and arbitrary lengths are accepted there; all scalar fields are freely writable and unvalidated.
- [x] Assigning `matrix=null` substitutes `[0,0,0,0,1,0,0,0,0]`. Any non-null assigned Array whose length is not exactly nine throws the string `"Only a 3x3 matrix is supported"`. Getter and setter retain/return the actual backing Array, allowing element mutation without reassignment.
- [x] `clone()` copies scalar values but passes the same matrix reference, so element edits are shared between the original and clone.
- [x] OpenFL's display shader is always a fixed 3×3 sample kernel regardless of `matrixX`/`matrixY`. It sums nine samples, divides only when `divisor>0`, adds bias, optionally replaces result alpha with the center pixel, and clamps output channels. The public `clamp`, `color`, and `alpha` fields are not consumed by that shader.
- [x] OpenFL 9.5.2 used a fixed 3×3 display kernel and normalized bias. openfl-flight follows Flash
  (any `matrixX` by `matrixY`, bias in channel units); the public desktop Stage probe now states its
  3×3 kernel and +32 bias in Flash units. [Convolution](flight-gaps.md#flash-convolution-kernel-and-bias)
- [x] A shared display descriptor handles bias and positive divisors. The hardware filter
  cache reserves the trailing row and column used by OpenFL's clamped sampling.
  `FilterPixelCapture` verifies the last source pixel with both `clamp` settings and an
  opaque fill color. Public desktop Stage probes cover bias and a divisor change.
  `ConvolutionPreserveAlphaProbe` compares the result over a colored background. Guarded OpenFL,
  Flight Chromium, SDL and Winit keep the convolved color channels when restoring the center alpha.
  The probe allows one level of per-channel rounding.
- [x] OpenFL 9.5.2 inherits the base bitmap-filter operation for convolution, so
  `BitmapData.applyFilter` leaves the receiver's pixels unchanged. openfl-flight convolves the
  source as Flash does; the guarded `filters/properties` paths are recorded divergences.
- [x] Convolution has zero internal edge extension in 9.5.2 and public bounds are unchanged.

## `DisplacementMapFilter`

- [x] Defaults are `mapBitmap=null`, a newly allocated `(0,0)` `mapPoint`, `componentX=0`, `componentY=0`, `scaleX=0`, `scaleY=0`, `mode=WRAP`, `color=0`, and `alpha=0`. All nine properties retain values without validation or clamping. `mapBitmap` and `mapPoint` getters expose the retained references directly.
- [x] `clone()` shares `mapBitmap`, clones `mapPoint`, and copies all other values. Because the mapPoint setter accepts null, cloning after assigning null dereferences null and fails.
- [x] RED/GREEN/BLUE component values select channel columns 0/1/2; every other value selects alpha. Displacement scales are normalized by `mapBitmap.width` and height, with mapPoint likewise converted to texture-coordinate offsets. Null mapBitmap fails when filtering rather than being treated as a no-op.
- [x] In executable 9.5.2, `mode`, `color`, and `alpha` are retained and dirty rendering but never affect either the Lime displacement call or display shader. The actual edge behavior is therefore not selected by `WRAP`, `CLAMP`, `IGNORE`, or `COLOR` as comments claim.
- [x] Bitmap displacement uses normalized map offsets, the receiver's linear stride
  for smooth map sampling, and the reference's separately rounded bilinear steps.
  `FilterPixelCapture` passes a different source, a subrectangle and destination
  point, and checks the resulting receiver pixels with all four mode values.
  Reads outside the bitmap allocation return transparent black.
- [x] The filter has zero internal edge extensions and one shader pass; public bounds are unchanged.
- [x] Hardware display nodes sample the premultiplied map in the reference's
  normalized coordinates and use clamped texture addressing for every mode.
  Guarded Chromium and SDL captures cover mode-independent edges, map offsets,
  both axes and a partially transparent map edit. Flight also tracks live map
  bitmap revisions through the shared shader input path.

## `DropShadowFilter`

- [x] Construction defaults to `(distance=4, angle=45, color=0, alpha=1, blurX=4, blurY=4, strength=1, quality=1, inner=false, knockout=false, hideObject=false)`. Every property is stored verbatim: source comments advertise ranges, but setters do not clamp or normalize. `clone()` copies all effective primitive values.
- [x] Direction uses degrees and truncates each component:
  `offsetX=Std.int(distance*cos(angle*π/180))` and similarly for y. Blur pass counts use zero when
  an axis is nonpositive, otherwise `round(blur*quality/4)+1`; total passes add two for inner or one
  for outer. The hardware passes consume these stored offsets and pass counts.
- [x] The public desktop Stage probe verifies a directional drop shadow on SDL and Winit.
- [x] The hardware cache combines the offset alpha blur with the original. The three
  `FilterPixelCapture` shadow scenes match guarded 9.5.2 within one RGB level on Chromium,
  SDL GLX/EGL, and Winit.
- [x] Angle, distance, blurX, and blurY changes recalculate offsets, extensions, and pass counts.
  Quality and inner setters retain the previous pass counts. The gallery checks a quality
  change on the stored filter. Knockout, hideObject, color, alpha, and strength dirty rendering.
- [x] Internal extensions are `ceil(blur + max(±truncatedOffset,0))` per side. The hardware
  cache consumes those extensions, including negative values.
- [x] Bitmap application (`applyFilter`) follows Flash, not 9.5.2's collapsed modes: it reads
  `sourceBitmapData` and blurs at the destination point plus the directional offset. Inner,
  knockout and `hideObject` each compose differently through `FlightCairoGlowShadow`, as
  [Flash BitmapData filter sampling and modes](flight-gaps.md#flash-bitmapdata-filter-sampling-and-modes)
  records. Guarded 9.5.2 gives the plain shadow for inner, knockout and `hideObject`; those
  cases are recorded Flash divergences. `CpuFilterEdgeProbe` checks the documented composition.

## `GlowFilter`

- [x] Construction defaults to `(color=0xFF0000, alpha=1, blurX=6, blurY=6, strength=2, quality=1, inner=false, knockout=false)`. Every property remains completely unrestricted despite documented ranges. `clone()` copies the primitive values to a new filter.
- [x] The public desktop Stage probe verifies an outer glow beyond the geometric edge on SDL
  and Winit.
- [x] The hardware cache retains the source while building and combining the glow.
  The three `FilterPixelCapture` glow scenes match guarded 9.5.2 within one RGB level on
  Chromium, SDL GLX/EGL, and Winit.
- [x] Positive-axis internal extension is `ceil(blur*1.5)` symmetrically;
  nonpositive blur yields zero. Pass counts use zero for nonpositive blur, otherwise
  `round(blur*quality/4)+1`, plus two combination passes for inner or one otherwise.
- [x] Blur setters recompute size and passes. Inner, knockout, and quality recalculate passes
  before assigning the requested value. Color, alpha, and strength dirty rendering.
  The gallery checks that the first live quality change retains the previous output.
- [x] Glow bitmap application (`applyFilter`) follows Flash: inner, outer and knockout compose
  differently through `FlightCairoGlowShadow`, as
  [Flash BitmapData filter sampling and modes](flight-gaps.md#flash-bitmapdata-filter-sampling-and-modes)
  records. Guarded 9.5.2 gives identical pixels for the three; those cases are recorded Flash
  divergences. `CpuFilterEdgeProbe` checks the documented composition.

## `GradientBevelFilter` and `GradientGlowFilter`

- [x] Neither class exists in the OpenFL 9.5.2 non-Flash source tree, despite both names appearing in `BitmapFilter` documentation. There is consequently no 9.5.2 constructor, property, clone, bitmap, or display-render contract to reproduce on this target, and the adapter correctly has no implementation. Flash-target builds defer to the platform Flash classes rather than OpenFL source behavior.

## `ShaderFilter`

- [x] `new ShaderFilter(shader)` retains the supplied Shader reference, including null. `blendMode` is a directly writable field initialized to `BlendMode.NORMAL`; shader is also directly writable. Neither assignment automatically marks the filter dirty.
- [x] `topExtension`, `rightExtension`, `bottomExtension`, and `leftExtension` default to zero and store arbitrary signed integers without validation. Their setters likewise do not mark rendering dirty.
- [x] `invalidate()` has no return value and only marks render state dirty; callers must invoke it after modifying shader parameters or other fields when they require a refresh.
- [x] `clone()` shares the Shader reference and copies the four extensions and current blend mode into a new ShaderFilter.
- [x] OpenFL uses exactly one shader pass, returns the retained Shader for that pass, and applies `blendMode` as the shader pass's blend mode. Its internal filtered render bounds expand by the four supplied extensions; public bounds do not.
- [x] Flight copies the shader filter's blend mode into the render pass and
  expands its internal cache bounds. Public Stage pixels cover the extension
  and a multiply pass on Chromium, SDL GLX, SDL EGL, and Winit.
- [x] ShaderFilter CPU bitmap application matches 9.5.2 by leaving the result unchanged. Evidence —
  OpenFL 9.5.2 npm runtime `lib/_gen/openfl/filters/ShaderFilter.js` and the inherited BitmapFilter
  path.
- [x] ShaderFilter renders GLSL on Chromium and SDL and compiles the fragment
  for WGPU on Winit. Named auxiliary inputs sample premultiplied RGBA. The browser
  and native Stage probes use a half-alpha input and verify refresh after editing it.
- [x] `FilterPixelCapture` checks a ShaderFilter before and after a color matrix,
  using signed extension padding and an explicit invalidation after a uniform edit.
- [x] In a separate guarded comparison, all 15 blend modes agree once the cache is
  reused. WebGL uses the normal path for darken and lighten. Native hardware applies
  its minimum and maximum equations in the cleared filter target.
- [x] The first presentation of a normal ShaderFilter cache uses the final Add or
  Screen equation on Chromium, and also applies the Darken and Lighten equations
  on SDL and Winit. Darken includes the transparent cache texels in the minimum
  equation. A redraw presents the cache with its authored blend. All 48 sampled
  RGB records on frames 1, 4 and 8 match guarded captures within one RGB level
  on Chromium and on SDL GLX, SDL EGL and Winit with HashLink and hxcpp.

## Supporting constants

- [x] `BitmapFilterQuality.LOW`, `MEDIUM`, and `HIGH` are exactly `1`, `2`, and `3`.
- [x] `BitmapFilterType.INNER`, `FULL`, and `OUTER` are integer abstract values `0`, `1`, `2` on non-JavaScript targets, with exact string conversions `"inner"`, `"full"`, `"outer"`; OpenFL-JS exposes those strings directly. An unknown string converts to null on non-JS.
- [x] `DisplacementMapFilterMode.WRAP`, `CLAMP`, `IGNORE`, and `COLOR` are the literal strings `"wrap"`, `"clamp"`, `"ignore"`, and `"color"`.
