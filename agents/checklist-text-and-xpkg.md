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
- [ ] **Owner builder3.** OpenFL 9.5.2 scrolls the caret into view from `setSelection`; the current
  method only sets the Flight selection. Programmatic selection scrolling and selection rendering
  therefore need an adapter call/test.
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
- [ ] **Owner builder3.** Native drag selection and wheel scrolling need a dedicated host test.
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
- [ ] **Owner builder3.** Native caret blink timing and selection collapse on focus loss need
  dedicated assertions.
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
- [ ] **Owner builder3.** Exact breaking parity is unclear around hyphens, tabs used as break
  opportunities, repeated/leading/trailing whitespace, CR/CRLF, combining marks, surrogate pairs,
  and a format boundary within a word. OpenFL's engine has target-specific UTF8String and
  glyph-position adjustments that the current Haxe adapter does not normalize before calling Flight.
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
- [ ] **Owner builder3.** The old TextEngine matched an exact registered `fontName`, then an exact
  full font path or path basename on native, and selected registered family variants named ` Bold`,
  ` Italic`, or ` Bold Italic`. The current TextField sends only the requested family/style to
  Flight; path/basename fallback and equivalent variant matching have not been demonstrated.
- [ ] **Owner builder3.** `registerFont` only forwards to the render backend when a native
  Lime/Cairo font has non-null source data. HTML5, non-Cairo native, late-loaded font data,
  duplicate names/styles, and registration before initialization need target tests.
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
- [ ] **Owner builder.** Bounds coverage is incomplete for masks, zero-axis scales, empty/line-only
  children, `scrollRect`, filters' render bounds, TextField, and disposed bitmaps. Current
  `Rectangle.isEmpty` union gating can also discard degenerate geometry that the 9.5.2 `__expand`
  path retains.
- [x] `Transform.colorTransform` is clone-on-read and copy-on-write, and setting
  its alpha multiplier updates `DisplayObject.alpha` as the current harness
  expects.
- [ ] **Owner builder.** Extend existing browser and SDL RGB transform checks to exact ancestor
  composition and remaining backend combinations.
- [ ] **Owner builder.** `concatenatedColorTransform` and `pixelBounds` are constructed once and
  never refreshed. The existing fixtures capture OpenFL's pre-render identity/ empty quirk, but
  after an update/render pass OpenFL 9.5.2 populates these from world color state and stage pixel
  bounds; the adapter cannot do so today.
- [ ] **Owner builder.** Assigning a `Transform` whose active representation is `matrix3D` does not
  transfer the 3D/matrix mutual-exclusion state to the destination. The current setter reads only
  `value.matrix` and its color transform.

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
- [ ] **Owner builder.** Browser filters reach live nodes, including blur, bevel, glow, shadow,
  convolution and shader. Complete native attachment and exact browser filter parity.
- [ ] **Owner builder.** OpenFL's internal filter/render bounds expand by each filter's left/top/
  right/bottom extensions. The adapter has no `__getFilterBounds` or equivalent expansion path, so
  cached/offscreen allocation and clipping cannot honor the filters even though public `getBounds`
  correctly remains unexpanded.
- [ ] **Owner builder.** Browser subtree caching is implemented and tested by PublicStageWebSmoke.
  Implement native caching and verify pending allocation, invalidation and filter interactions.
- [ ] **Owner builder.** Full filter render-order contracts are not met: OpenFL applies the list in
  order to a flattened object subtree, with color transform/blend/cache/mask composition around that
  surface. Only the directly attached color adjustments currently execute; mixed and repeated
  filters need the node-effect and offscreen seams above.

## BitmapData.draw and Bitmap display interaction

- [x] `Bitmap.bitmapData` retains the assigned reference, resets `smoothing` to
  false like OpenFL 9.5.2, rebuilds the Flight texture, updates local bitmap
  bounds, invalidates node appearance, and marks the Stage for OpenFL render
  events.
- [x] Bitmap pixel changes mutate a shared versioned Flight bitmap source, so
  Bitmap instances continue to share the same underlying BitmapData content.
- [x] Bitmap smoothing selects Flight's clamp-linear sampler when true and the
  pixel-art/nearest sampler when false.
- [ ] **Owner builder.** `smoothing` is a plain field with no setter; changing it rebuilds the
  sampler only during `Bitmap.__enterFrame`. Immediate render invalidation and rendering without an
  intervening frame are not guaranteed. This is a likely interaction point for the observed bitmap
  smoothing discrepancy.
- [x] `BitmapData.draw(BitmapData, ...)` applies the supplied matrix in
  destination coordinates, uses nearest/bilinear sampling from `smoothing`,
  applies the explicit color transform, clips in destination space, and
  composites with the mapped blend mode.
- [ ] **Owner builder.** `BitmapData.draw(DisplayObject, ...)` incorrectly includes the root source
  object's own local transform. OpenFL 9.5.2 treats the source as library-local and applies only the
  method's matrix to the root, while retaining descendant transforms.
- [ ] **Owner builder.** The portable bitmap-only display-tree flattener handles nested Bitmaps,
  transforms, alpha, visibility, and blend modes, but ignores masks, `scrollRect`, object color
  transforms, filters, shaders, opaque backgrounds, and cache surfaces. Encountering vector graphics
  abandons that path.
- [ ] **Owner builder.** Implement native mixed-tree BitmapData capture using the owned render path.
  Verify filtered, cached and Cairo composition and resource lifetime.
- [ ] **Owner builder.** The Cairo fallback still needs coordinate/order parity checks for the
  source root transform, supplied matrix, scroll rectangle, filters, and source visibility
  restoration against the 9.5.2 software renderer.
- [ ] **Owner builder.** Disposing BitmapData clears its adapter handle, dimensions, rect, and
  readability, but existing Bitmap instances retain their Flight texture and a copied pre-disposal
  local bound. They are not notified or resynchronized, so stale pixels/bounds may continue to
  render until `bitmapData` is reassigned.
- [x] Calls made directly on disposed BitmapData generally return the same
  inert/null/zero forms enforced by the current readable/handle guards; the
  outstanding defect is propagation to display objects that already reference
  it.

## Highest-value follow-up coverage

- [ ] **Owner builder3.** Add a live-measurement TextField fixture with a known font, mixed format
  runs, wrapping, tabs, Unicode, character bounds, and point queries.
- [ ] **Owner builder3.** Add HTML/StyleSheet fixtures covering all 9.5.2 tags, attributes,
  entities, nested tags, tag/class/compound/a:link selectors, and link events.
- [ ] **Owner builder2.** Add Stage input fixtures for focus, keyboard editing, pointer selection,
  `TEXT_INPUT` cancellation, bubbling `CHANGE`, restrictions, maxChars, clipboard operations, and
  caret scrolling.
- [ ] **Owner builder.** Add rendered transform/filter fixtures after an actual frame to cover
  concatenated color, pixel bounds, filter order/expansion, and cache invalidation rather than only
  public property storage.
- [ ] **Owner builder.** Add BitmapData draw fixtures with a transformed root source, nested
  children, mask/scrollRect/color transform/filter/blend composition, smoothing changes, and
  disposal while one or more Bitmaps retain the data.

## Verification

- [x] `haxe test/harness/compare.hxml` passes all 90 scenarios after this audit.
  The pass establishes that the documented gaps are not regressions against the
  current fixture set; the follow-up list above identifies the behavior those
  fixtures do not yet exercise.
