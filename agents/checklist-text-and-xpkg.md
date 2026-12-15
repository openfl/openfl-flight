# Text and Cross-Package Behavior Audit

Reference behavior is the OpenFL 9.5.2 source under
`/tmp/builder3-haxelib/openfl/9,5,2/src/openfl/`; the implementation under audit
is `src/openfl/`. This checklist records source parity, including observable
OpenFL 9.5.2 quirks rather than substituting Flash documentation where the two
differ.

- `[x]` handled: the current adapter has the required state and behavior, or
  deliberately matches the 9.5.2 source behavior.
- `[ ]` An open adapter task with an assigned owner.

## TextField content, layout state, and invalidation

- [x] A `TextField` owns a Flight `RichText` child and synchronizes text,
  per-character format ranges, default format, dimensions, background, border,
  wrapping, scrolling, selection, password options, and input constraints.
- [x] Plain `text` assignment rejects `null`, resets HTML state and character
  formats to clones of `defaultTextFormat`, resets the selection to zero, and
  does not dispatch `Event.CHANGE`, matching the observable 9.5.2 assignment
  path.
- [x] `appendText`, `replaceText`, and `replaceSelectedText` preserve unaffected
  character formats, insert the default format, update selection/caret state,
  and reject replacement while a StyleSheet is assigned.
- [x] Programmatic `text`, `appendText`, and `replaceText` are not truncated by
  `maxChars` or filtered by `restrict`; OpenFL 9.5.2 applies those constraints to
  user input, not these calls.
- [x] RichText setters advance Flight content/appearance/bounds revisions, so
  text, format, dimension, background, border, and wrapping changes invalidate
  the actual render node without needing the old OpenFL renderer dirty flags.
- [x] TextField mutations mark rendering dirty. OpenFL 9.5.2 broadcasts
  `Event.RENDER` after explicit `Stage.invalidate()`. The public text probes
  check the event sequence across mutation and explicit invalidation.
- [x] The TextField rectangle follows its size for display bounds and hit tests.
  `text/text-field-behavior` verifies translated default and resized field hits
  against OpenFL 9.5.2.
- [x] `autoSize` resolves dimensions on a layout query or frame update. The
  `text/text-field` fixture and public text probes cover scaled fields, wrapped
  widths, subsequent x and width changes, HTML format runs, and empty gutters.
- [x] `multiline`, `wordWrap`, width, and height feed the Flight layout and
  RichText node; scaled width/height setters retain local unscaled dimensions.
- [x] OpenFL 9.5.2 retains explicit line breaks and their layout when
  `multiline` changes. The `text/text-field` fixture checks both toggle
  directions and preserves the original text.

## TextField selection, scrolling, interaction, and events

- [x] `setSelection`, selection getters, and `caretIndex` retain OpenFL 9.5.2's
  raw indices, including reversed and out-of-range values, while forwarding the
  selection to Flight TextInput.
- [x] `setSelection` follows the caret in OpenFL's 24-pixel horizontal steps
  and scrolls vertically to include the caret line. `CaretScrollProbe` covers
  actual measures, reversed selection, and the distinct trailing line in
  dynamic and input fields. The renderer receives the same selection indices.
- [x] `scrollH` and `scrollV` are rounded and clamped by Flight, mirrored back
  through the scroll signal, and dispatch `Event.SCROLL` only when the effective
  value changes. Maximum and bottom scroll values are layout-derived.
- [x] Appending while pinned to the bottom advances the rendered bottom line
  while preserving the reported `scrollV` quirk captured from OpenFL 9.5.2.
- [x] Basic line, character, and paragraph queries use Flight TextLayout.
  Character bounds stay in layout coordinates. Point queries translate
  viewport coordinates by the current horizontal and vertical scroll offsets.
  `getCharBoundaries`, `getCharIndexAtPoint`, `getLineIndexAtPoint`,
  `getLineIndexOfChar`, line offset/length/text/metrics, and paragraph queries.
- [x] `TextFieldQueryProbe` exercises live proportional glyphs, accents,
  mixed sizes, configured tab stops, and horizontal and vertical scrolling.
  `text/text-field-behavior` captures CR, LF, and CRLF paragraph boundaries and
  verifies that shrinking to one line resets vertical scroll without an event.
- [x] `TextFieldQueryProbe` checks the source offset of trimmed wrapping space
  and the geometry of blank lines. `text/text-field-behavior` captures empty
  text, consecutive CR and LF breaks, and trailing line counts for dynamic and
  input fields, including the final caret line.
- [x] `TextFieldQueryProbe` verifies UTF-16 character bounds and whole-glyph
  hits across a supplementary character and checks the following glyph after
  replacing that character.
- [x] Native keyboard and text ingress delivers ordered key and committed text
  events through both desktop hosts. `NativeDesktopKeyboardSmoke` exercises
  SDL and Winit with HashLink and hxcpp.
- [x] `PublicDesktopTextProbe` verifies native Stage focus and editing from
  physical X11 pointer and keyboard input on SDL and Winit with both runtimes.
- [x] Generic Stage focus assignment dispatches bubbling OpenFL `FOCUS_IN` and
  `FOCUS_OUT` events to a TextField.
- [x] `PublicDesktopTextProbe` verifies word and line selection from double
  and triple clicks on the public Stage path.
- [x] `PublicDesktopTextProbe` selects a character range with a real X11 drag
  and verifies wheel direction and `mouseWheelEnabled` on SDL and Winit
  with HashLink and hxcpp.
- [x] Desktop mouse-up dispatches bubbling `TextEvent.LINK` for `event:` URLs.
  `PublicDesktopTextProbe` verifies the event from a real anchor click.
- [x] Desktop TextField hyperlinks delegate external URLs to the SDL system
  opener. The X11 text probe verifies the full URL received by `xdg-open`.
- [x] A Flight-originated text mutation is mirrored to `text`, formats,
  selection, and auto-size, then produces OpenFL `Event.CHANGE`; a programmatic
  assignment is ignored by the callback after the adapter has already updated
  its shadow string.
- [x] Input changes dispatch bubbling `Event.CHANGE`. Desktop and browser
  insertion check the cancellable `TextEvent.TEXT_INPUT` before editing.
  The public probes cancel the insertion from a parent listener.
- [x] Flight-originated scroll changes produce OpenFL `Event.SCROLL`; the event
  is non-bubbling, matching the 9.5.2 setter path.
- [x] `PublicDesktopTextProbe` verifies native clipboard shortcuts and
  keyboard selection on the public Stage path. The frame probe round-trips
  UTF-8 clipboard text on both native hosts.
- [x] `PublicDesktopTextProbe` observes consecutive native caret visibility
  changes at the 600 ms cadence, then changes focus with a real click and
  checks that the old field hides its caret and collapses the selection.
- [x] `restrict`, `maxChars`, password mode/character, `selectable`, mouse-wheel
  enablement, and multiline mode are retained and passed to Flight.
- [x] `NativeDesktopTextLayoutSmoke` verifies selection, restrictions, and
  keyboard editing using the native Flight text state on HashLink and hxcpp.

## TextFormat ranges and defaults

- [x] `defaultTextFormat` is clone-on-read and merge-on-write. Existing
  per-character formats remain unchanged while subsequent plain assignment or
  inserted text uses the merged default.
- [x] `setTextFormat` implements the public index defaults and range errors,
  merges only non-null fields, synchronizes format ranges to Flight, and
  invalidates layout/auto-size.
- [x] All public OpenFL 9.5.2 `TextFormat` fields used by the text renderer are
  mapped to and from Flight: alignment, margins/indent, bold/italic/underline/
  strikethrough, color, family/size, kerning/leading/letter spacing, bullets,
  tab stops, URL, and target.
- [x] `getTextFormat(begin, end)` compares the runs at the range boundaries and
  nulls properties that differ. The OpenFL 9.5.2 `text/text-field-behavior`
  capture covers an interior-only change, mixed boundaries, tab-stop identity,
  omitted endpoints, and an explicit start at the end of the text.
- [x] Text format synchronization coalesces adjacent equal formats before
  creating Flight ranges, with the same traversal on web, desktop, and eval.
  `text/text-field-behavior` checks format reads after appending to text with a
  supplementary character. Its measured geometry is tracked under queries.

## HTML text and StyleSheet

- [x] `htmlText` rejects `null`, keeps the raw HTML shadow for readback, updates
  plain `text`, resets selection to the end, and supports basic entity decoding.
- [x] The carried OpenFL 9.5.2 `HTMLParser` handles entities, multiline breaks,
  links, paragraphs, bullets, nested styles, font face and size, and
  `textformat` margins, leading and tab stops. The adapter copies its ranges
  into the Flight RichText formats. `text/surface` compares the resulting
  text and format ranges with reference captures.
- [x] `StyleSheet` retains the 9.5.2 case-insensitive registry, clear/get/set
  behavior, live style-name cache quirks, style-object copy on assignment, and
  merge-on-`parseCSS` behavior used by the harness.
- [x] The supported StyleSheet-to-TextFormat conversions match 9.5.2, including
  first-family selection and `mono`/`sans-serif`/`serif` aliases. The 9.5.2
  numeric regex quirks (integer prefix, ignored sign/fraction in several
  properties) are deliberately retained.
- [x] `StyleSheet` uses OpenFL 9.5.2's CSS parser. The quoted-declaration
  fixture captures the reference parser's output for delimiters inside a
  quoted URL and font family. At-rule scanning advances past its matches.
- [x] Assigning a StyleSheet reparses HTML and forces `type=DYNAMIC`. The
  HTML parser applies tag, class, compound, and `a:link` styles.
- [x] StyleSheet `display` and `kerning` conversion remain unimplemented exactly
  as in OpenFL 9.5.2; they are not new adapter regressions.

## TextEngine replacement: line construction, glyphs, and bounds

- [x] Flight TextLayout provides line-break discovery, multiline termination,
  word wrapping, long-word splitting, per-line ascent/descent/leading/height/
  width arrays, per-run format groups, alignment, margins, indent, bullets,
  kerning-aware advances, letter spacing, and tab-stop/default-tab advances.
- [x] Flight returns group offsets, per-character advances, line indices, text
  width/height, and line/character query helpers; TextField consumes these
  rather than carrying OpenFL's private TextEngine/TextLayout classes.
- [x] Explicit newlines and ordinary space wrapping follow the same broad
  pipeline as OpenFL 9.5.2, including gutter-based measurements and a final
  line.
- [x] The Flight wrapping patches match ten measured OpenFL 9.5.2 cases in
  Rust and TypeScript, including hyphens, tabs, leading and repeated spaces,
  CR/CRLF, combining marks, supplementary characters, and words spanning a
  format boundary. The public known-font probe also checks overwide words
  preceding whitespace and hard breaks in Chromium, SDL, and Winit.
- [x] The public field rectangle supplies display bounds. Flight layout
  measures text bounds separately from the field rectangle.
- [x] The browser and native desktop supply Flight with text measurement
  providers. `NativeDesktopTextLayoutSmoke` checks actual widths and line
  heights with a fixture font. The headless compatibility harness still
  measures zero glyph widths.
- [x] The Flight RichText node supplies the actual renderer-facing embedded/
  device family string and bold/italic selection rather than retaining the old
  target-specific TextEngine render branches.
- [x] The adapter applies `embedFonts` when it sends a TextField's formats to
  RichText. It requires a registered embedded face for visible glyphs when
  enabled. The original TextFormat remains available through the public API.

## Font registration, enumeration, and matching

- [x] `Font.registerFont` accepts both a Font subclass and an instance, creates
  the subclass when necessary, appends the instance to the global registered
  list, and replaces the exact-name map entry, matching 9.5.2.
- [x] Native Lime/Cairo registration forwards the Lime font and its regular,
  bold, italic, or bold-italic style to Flight's maintained `LimeFonts` bridge.
  This is the path that makes registered embedded fonts available to native
  Flight text rendering.
- [x] `enumerateFonts(false)` returns the registered backing array, including
  its 9.5.2 live-array behavior. Native `enumerateFonts(true)` extends a copy
  with device `.ttf` files, preserving the reference implementation path.
- [x] Font name state is mirrored into the Flight font entity, and async Lime
  font adoption updates that name.
- [x] TextField looks up registered names, desktop paths and basenames, and
  family variants with the ` Bold`, ` Italic`, and ` Bold Italic` suffixes.
  The native probe measures the exact path, basename, and a newly registered
  Bold variant in SDL and Winit with HashLink and hxcpp.
- [x] Font keeps its loaded Flight family alongside the public name.
  `PublicDesktopTextProbe` registers an actual font before creating the
  host, checks duplicate registration order, and observes the changed
  metrics when a variant is registered later. `BrowserEmbeddedFontSmoke`
  checks the late variant through the public async file loader.
- [x] The adapter resolves registered embedded families and style variants
  before supplying the RichText format when `embedFonts` is enabled.

## Display and geometry interactions

- [x] x/y/scale/rotation and `Transform.matrix` mutations immediately update the
  OpenFL matrix and Flight node. Matrix reads are clones, and
  `concatenatedMatrix` is freshly rebuilt from the parent chain, so later parent
  and child mutations cannot leave a stale OpenFL matrix cache.
- [x] `localToGlobal` and `globalToLocal` delegate to Flight's scene graph and
  have coverage for nested transforms and `scrollRect` origin changes.
- [x] Vector/local bounds are transformed through all four rectangle corners;
  container bounds recursively union child geometry in the requested target
  coordinate space. Basic translation/scale/rotation cases match the fixtures.
- [x] `getRect` delegates to `getBounds`, matching OpenFL 9.5.2's current source
  implementation even though the API documentation distinguishes stroke
  handling.
- [x] The [advanced display fixture](../test/fixtures/display/advanced.json)
  compares masks, zero-axis scale, empty and line-only children, `scrollRect`,
  filter bounds, a rotated TextField and disposed Bitmaps. A disposed Bitmap
  keeps its transformed origin as a zero-area point in logical bounds.
- [x] `Transform.colorTransform` is clone-on-read and copy-on-write, and setting
  its alpha multiplier updates `DisplayObject.alpha` as the current harness
  expects.
- [x] The [browser appearance probe](../test/flight-app/PublicStageAppearanceWebSmoke.hx)
  and [native Stage pixel check](../test/display-smoke/check-native.sh)
  verify ancestor offsets and multipliers on solid and bitmap artwork,
  including a parent color edit after presentation. The native check covers
  SDL GLX, SDL EGL and Winit with HashLink and hxcpp.
- [x] On guarded OpenFL 9.5.2 and Flight, `concatenatedColorTransform` remains
  an identity and `pixelBounds` stays empty after the Stage renders a nested,
  translated and recolored bitmap. The
  [Cairo color transform probe](../test/display-smoke/src/NativeCairoColorTransformProbe.hx)
  checks the fields on a live SDL GLX, SDL EGL and Winit Stage.
- [x] Whole `Transform` assignment follows OpenFL 9.5.2. Assigning a 3D-only source clears
  the destination's 2D flag and retains its affine values and 3D flag. Assigning a 2D source
  copies the affine values while preserving the destination's flags. The guarded
  [assignment fixture](../test/fixtures/integration/xpkg.json) also checks object identity,
  `DisplayObject.alpha`, and color alpha when cached.

## Display filters and cacheAsBitmap

- [x] Filter assignment clones every non-null filter and stores an independent
  array. Getter calls return distinct arrays containing the stored filter
  objects, matching OpenFL 9.5.2: mutating the returned array is isolated, while
  mutating a returned filter changes the stored filter.
- [x] A non-empty filter list forces the observable `cacheAsBitmap` getter to
  true regardless of the explicitly assigned cache flag; clearing filters
  reveals the explicit flag again.
- [x] Filter list order is retained, and filter property setters keep their
  Flight effect descriptors synchronized.
- [x] `ColorMatrixFilter` values are attached to the Flight node as ordered
  color adjustments, so this filter family participates in normal rendering.
- [x] Public Stage pixel probes cover filters on browser, SDL, and Winit. Desktop covers blur,
  color matrix, bevel, glow, shadow, and convolution.
- [x] The browser and desktop cache targets use each supported filter's four extensions. The
  probes verify halos outside nested cache bounds and unchanged public `getBounds()`.
- [x] The desktop probe verifies that removing filters releases the implicit child cache and
  restores its original pixels inside an explicit parent cache.
- [x] Native ShaderFilter and displacement match the guarded display crops
  within one RGB level on SDL GLX, SDL EGL, and Winit. The captures cover
  cache invalidation after live edits, mask clipping, first and retained
  blend passes, and filter ordering.
  [Filter pixel capture](../test/display-smoke/src/FilterPixelCapture.hx)
  · [Filter behavior audit](spec-filters.md)

## BitmapData.draw and Bitmap display interaction

- [x] `Bitmap.bitmapData` retains the assigned reference, resets `smoothing` to
  false like OpenFL 9.5.2, rebuilds the Flight texture, updates local bitmap
  bounds, invalidates node appearance, and marks the Stage for OpenFL render
  events.
- [x] Bitmap pixel changes mutate a shared versioned Flight bitmap source, so
  Bitmap instances continue to share the same underlying BitmapData content.
- [x] Bitmap smoothing selects Flight's clamp-linear sampler when true and the
  pixel-art/nearest sampler when false.
- [x] A smoothing assignment invalidates the Bitmap for the next render.
  `BitmapData.draw` reads both the Bitmap and draw smoothing settings without
  an intervening frame. The
  [sampling probe](../test/harness/probes/BitmapDrawSamplingProbe.hx) checks
  all four combinations in bitmap-only and mixed captures.
- [x] `BitmapData.draw(BitmapData, ...)` applies the supplied matrix in
  destination coordinates, uses nearest/bilinear sampling from `smoothing`,
  applies the explicit color transform, clips in destination space, and
  composites with the mapped blend mode.
- [x] `NativeCairoPlainDrawProbe` checks native Cairo `BitmapData.draw`
  without render listeners. It covers a transformed vector source, a bitmap
  under a mask and scroll rectangle, a bitmap color-matrix cache, and mixed
  artwork with a destination color transform, clip and blend mode.
- [x] `BitmapData.draw(DisplayObject, ...)` applies the supplied matrix in the
  root's local coordinates, retains descendant transforms and restores root visibility.
  [BitmapCaptureStateProbe](../test/harness/probes/BitmapCaptureStateProbe.hx)
- [x] Without a scene renderer (Flight ESM in Node, or native capture after
  Cairo declines), `BitmapData.draw` renders bitmap trees in software. It
  supports scroll rectangles, color transforms, `opaqueBackground`, masks,
  filters and blend modes, and refuses vectors, text and shaders by leaving the
  bitmap unchanged. [PortableDrawProbe](../test/display-smoke/src/PortableDrawProbe.hx)
  matches native Cairo byte for byte on Node and HashLink, and checks Flash
  group blends and alpha masks. The legacy flattener refuses what it cannot
  draw. Browser capture keeps the WebGL path, and native capture keeps
  Cairo. [Portable BitmapData.draw](flight-gaps.md#portable-bitmapdata-draw)
- [x] Native mixed-tree BitmapData capture uses Flight's vector rasterization
  and the shared Cairo renderer. The Cairo draw, cache and filter probes cover
  mixed artwork and compositions with masks, scroll rectangles and filters.
- [x] The [plain Cairo draw probe](../test/display-smoke/src/NativeCairoPlainDrawProbe.hx)
  compares the destination matrix, transformed source root, mask and scroll
  clips, filter order, color transform, blend mode and restored visibility
  against guarded OpenFL 9.5.2. The scaled-vector case records separate hashes
  for stock cache resampling and Flight destination-scale rasterization.
- [x] Disposing BitmapData clears the Flight texture and bounds of existing
  Bitmap users. The same probe checks the original and cached Bitmaps and
  their captured pixels after both retain a disposed BitmapData.
- [x] Calls made directly on disposed BitmapData return the inert, null, or
  zero results enforced by the readable and handle guards.

## Highest-value follow-up coverage

- [x] The shared `TextFieldQueryProbe` uses the bundled Noto Serif in the
  browser and native public TextField probes. Its measured assertions cover
  mixed format runs, wrapping, tabs, accented and supplementary characters,
  character bounds, and point queries.
- [x] The OpenFL 9.5.2 `text/html` capture covers the parser's tags and attributes,
  named and numeric entities, nested format ranges, and tag, class, compound,
  and `a:link` styles. The native public probe checks bubbling link events
  from an actual anchor click. The `text/surface` fixture covers link signal
  translation.
- [x] The public TextField probes cover focus, keyboard editing, pointer selection, clipboard
  operations, and caret scrolling. The [guarded Stage commit probe](../test/flight-app/TextFieldCommitProbe.hx)
  captures `TEXT_INPUT` cancellation, bubbling `CHANGE`, restrictions, and `maxChars`.
- [x] Live Stage probes check inherited color and the public transform
  fields after rendering. The native Stage pixel check covers filter order,
  expanded artwork and the final pixels after filter removal and cache edits.
- [x] The plain Cairo probe checks transformed roots and nested artwork with
  masks, scroll rectangles, colors, filters and blend modes. The
  [sampling probe](../test/harness/probes/BitmapDrawSamplingProbe.hx) checks
  smoothing and the [capture state probe](../test/harness/probes/BitmapCaptureStateProbe.hx)
  checks shared BitmapData disposal while cached and uncached Bitmaps retain it.

## Verification

- [x] `haxe test/harness/compare.hxml` passes all 90 scenarios after this audit.
  The pass establishes that the documented gaps are not regressions against the
  current fixture set; the follow-up list above identifies the behavior those
  fixtures do not yet exercise.
