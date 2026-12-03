# Fixture provenance audit

## Registration evidence

The workspace OpenFL dev registration file was created on **November 16,
2026 at 11:11:53 PST**. The file was last written on **December 2, 2026 at
10:12:22 PST**. It now points to this adapter checkout, and running
`haxelib libpath openfl:9.5.2` from the checkout resolves to that path.
File metadata cannot recover the original dev target. No matching
registration command was available in the readable local shell histories.

Commit `91386df` first documented the version-shadowing risk in the
harness on November 16 at 12:42 PST. This audit uses the earlier file
creation time as the conservative cutoff. The npm checks use the
published OpenFL 9.5.2 package independently of that registration.

## Guarded bitmap filter captures

The capture registry resolved `../haxelib/openfl/9,5,2/src/openfl/Lib.hx`
from the builder checkout, outside the adapter repository. The guard verified
SHA-256 `4830dd5e466a07334ffeaa0b9f6f94b66bf62a15a6ca7aa33ea58ef8e8609b70`.
The interpreter capture verifies the bitmap filter pixels in
`test/fixtures/filters/properties.json`, including
`/bitmapApplications/colorMatrixLinearOffset`. A separate Lime 8.3.2 HTML5
build from that same guarded Haxe package ran in Chromium and supplied the
`/bitmapApplications` browser overlay in `properties.browser.json`.

## Audited fixture changes

The following 30 commits change comparison fixtures and have an
author or first-parent commit date after the cutoff. The records include
fixture changes whose capture command or source path could not be
reconstructed. An adapter comparison passing does not establish the
fixture's reference origin. The keys are JSON pointers. A pointer to an
array covers the entire array value. A row marked formatting only has
identical parsed JSON.

### `b577f1a410d7` · 2026-12-03 · Consume Stage invalidation only on an eligible render frame

- **Verified by guarded recapture** · `test/fixtures/display/advanced.json` · `/stageInvalidation/firstRenderAlpha`

### `37df3ff754c3` · 2026-12-03 · Read the native application ID from live application metadata

- **Verified by guarded recapture** · `test/fixtures/desktop/application-identity.json` · `/assigned`, `/changed`, `/removed`

### `d235eabb581a` · 2026-12-03 · Capture Event clone metadata after real display dispatch

- **Verified by guarded recapture** · `test/fixtures/events/advanced.json` · `/nullDispatch/dispatcher`, `/nullDispatch/displayObject`
- **Verified by guarded recapture** · `test/fixtures/events/clone-inventory.json` · `/mouse/cloneClass`, `/mouse/fields/__updateAfterEventFlag/clone`, `/mouse/fields/__updateAfterEventFlag/original`, `/mouse/fields/clickCount/clone`, `/mouse/fields/clickCount/original`, `/mouse/fields/localX/clone`, `/mouse/fields/localX/original`, `/mouse/fields/localY/clone`, `/mouse/fields/localY/original`, `/mouse/fields/stageX/cloneMatchesConstructor`, `/mouse/fields/stageX/original`, `/mouse/fields/stageY/cloneMatchesConstructor`, `/mouse/fields/stageY/original`, `/mouse/metadata/currentTargetCopied`, `/mouse/metadata/phase`, `/mouse/metadata/targetCopied`, `/screenMouse/fields/stageX/cloneMatchesConstructor`, `/screenMouse/fields/stageX/original`, `/screenMouse/fields/stageY/cloneMatchesConstructor`, `/screenMouse/fields/stageY/original`, `/touch/fields/__updateAfterEventFlag/clone`, `/touch/fields/__updateAfterEventFlag/original`, `/touch/fields/stageX/cloneMatchesConstructor`, `/touch/fields/stageX/original`, `/touch/fields/stageY/cloneMatchesConstructor`, `/touch/fields/stageY/original`

### `2a0150c55639` · 2026-12-03 · Capture OpenFL HTML formatting and record native text interaction coverage

- **Verified by guarded recapture** · `test/fixtures/text/html.json` · `/entities`, `/multiline`, `/styles`, `/tagFormats`

### `79064d4136d7` · 2026-12-03 · Capture eager Stage3D slots on desktop and mobile

- **Verified by guarded recapture** · `test/fixtures/display3d/eager-slots.json` · `/countMatchesTarget`, `/defaults`, `/distinct`

### `5e5c4f5ec19d` · 2026-12-03 · Capture transactional rejection of null display filters

- **Verified by guarded recapture** · `test/fixtures/integration/filters-display.json` · `/nullElement/cacheAsBitmap`, `/nullElement/rejected`, `/nullElement/retainedFilter`

### `241f4ccb811e` · 2026-12-03 · Preserve the OpenFL Matrix3D inversion cutoff and raw position values

- **Verified by guarded recapture** · `test/fixtures/geom/matrix3d-inversion.json` · `/atLimit/inverseScale`, `/atLimit/inverseTranslation`, `/atLimit/projectiveColumn`, `/atLimit/sameData`, `/atLimit/success`, `/atLimit/unchangedScale`, `/exactPosition/otherValueUnchanged`, `/exactPosition/position`, `/exactPosition/sameData`, `/nearLimit/inverseScale`, `/nearLimit/inverseTranslation`, `/nearLimit/projectiveColumn`, `/nearLimit/sameData`, `/nearLimit/success`, `/nearLimit/unchangedScale`, `/notANumber/inverseScale`, `/notANumber/inverseTranslation`, `/notANumber/projectiveColumn`, `/notANumber/sameData`, `/notANumber/success`, `/notANumber/unchangedScale`, `/singular/inverseScale`, `/singular/inverseTranslation`, `/singular/projectiveColumn`, `/singular/sameData`, `/singular/success`, `/singular/unchangedScale`, `/small/inverseScale`, `/small/inverseTranslation`, `/small/projectiveColumn`, `/small/sameData`, `/small/success`, `/small/unchangedScale`

### `0e3eb8b599b0` · 2026-12-03 · Keep DisplayObject invalidation separate from Stage RENDER requests

- **Verified by guarded recapture** · `test/fixtures/display/advanced.json` · `/stageInvalidation/childInvalidate/childDirty`, `/stageInvalidation/childInvalidate/renderBroadcastRequested`, `/stageInvalidation/childInvalidate/stageDirty`

### `6cb1158ade3a` · 2026-12-03 · Match DisplayObject filter bounds and masked point queries

- **Verified by guarded recapture** · `test/fixtures/display/advanced.json` · `/bounds/childAndParentFilters/height`, `/bounds/childAndParentFilters/width`, `/bounds/childAndParentFilters/x`, `/bounds/childAndParentFilters/y`, `/bounds/emptyFiltered/height`, `/bounds/emptyFiltered/width`, `/bounds/emptyFiltered/x`, `/bounds/emptyFiltered/y`, `/bounds/filterUnion/height`, `/bounds/filterUnion/width`, `/bounds/filterUnion/x`, `/bounds/filterUnion/y`, `/bounds/scrollRectRenderUnion/height`, `/bounds/scrollRectRenderUnion/width`, `/bounds/scrollRectRenderUnion/x`, `/bounds/scrollRectRenderUnion/y`
- **Verified by guarded recapture** · `test/fixtures/display/container.json` · `/objectsUnderPoint/bitmapEdge`, `/objectsUnderPoint/branchOwnGraphics`, `/objectsUnderPoint/hiddenBranch`, `/objectsUnderPoint/insideBitmapMask`, `/objectsUnderPoint/maskedChild`, `/objectsUnderPoint/maskedOut`, `/objectsUnderPoint/outsideBitmapMask`, `/objectsUnderPoint/withHitArea`

### `734ab1573f1c` · 2026-12-03 · Capture Stage focus caching and Tab traversal against OpenFL

- **Verified by guarded recapture** · `test/fixtures/events/advanced.json` · `/tabCandidates/backwardWrap/canceled`, `/tabCandidates/backwardWrap/focus`, `/tabCandidates/closedBranch/canceled`, `/tabCandidates/closedBranch/focus`, `/tabCandidates/forwardWrap/canceled`, `/tabCandidates/forwardWrap/focus`, `/tabCandidates/onlyCandidate/canceled`, `/tabCandidates/onlyCandidate/focus`, `/tabCandidates/sibling/canceled`, `/tabCandidates/sibling/focus`, `/windowFocus/log`

### `86d3e0ac9b82` · 2026-12-03 · Match DisplayObject invalidation for empty filters and equal scale grids

- **Verified by guarded recapture** · `test/fixtures/display/render-invalidation.json` · `/addFilter`, `/addMask`, `/addScaleGrid`, `/addShader`, `/cache`, `/cacheMatrix`, `/emptyFilters`, `/equalScaleGrid`, `/removeFilter`, `/removeMask`, `/removeScaleGrid`, `/sameCache`, `/sameCacheMatrix`, `/sameEmptyFilters`, `/sameEmptyScaleGrid`, `/sameMask`, `/sameShader`

### `1efcf099c7f2` · 2026-12-03 · Preserve empty lines and wrapped whitespace in TextField queries

- **Verified by guarded recapture** · `test/fixtures/text/text-field-behavior.json` · `/emptyLineQueries`

### `a1bd774ac9b2` · 2026-12-03 · Capture live display-list mutation during stage lifecycle events

- **Verified by guarded recapture** · `test/fixtures/integration/display-lifecycle-mutation.json` · `/adding/children`, `/adding/lastCurrentTarget`, `/adding/lastTarget`, `/adding/movedWithinStage`, `/adding/removedFromStage`, `/adding/visits`, `/removing/descendantFocusRetained`, `/removing/directFocusCleared`, `/removing/directFocusEvents`, `/removing/lastTarget`, `/removing/parentOfFocused`, `/removing/stageCleared`, `/removing/visits`

### `5745359d62e1` · 2026-12-03 · Match mixed TextFormat reads and coalesce renderer ranges

- **Verified by guarded recapture** · `test/fixtures/text/text-field-behavior.json` · `/formatRanges/editAfterSupplementary/after/bold`, `/formatRanges/editAfterSupplementary/after/color`, `/formatRanges/editAfterSupplementary/after/font`, `/formatRanges/editAfterSupplementary/after/size`, `/formatRanges/editAfterSupplementary/after/tabs`, `/formatRanges/editAfterSupplementary/supplementary/bold`, `/formatRanges/editAfterSupplementary/supplementary/color`, `/formatRanges/editAfterSupplementary/supplementary/font`, `/formatRanges/editAfterSupplementary/supplementary/size`, `/formatRanges/editAfterSupplementary/supplementary/tabs`, `/formatRanges/editAfterSupplementary/text`, `/formatRanges/emptyDefault/bold`, `/formatRanges/emptyDefault/color`, `/formatRanges/emptyDefault/font`, `/formatRanges/emptyDefault/size`, `/formatRanges/emptyDefault/tabs`, `/formatRanges/emptyExplicit/rangeError`, `/formatRanges/queries`

### `351b7983c30e` · 2026-12-03 · Match Stage layout and fullscreen crop transforms

- **Verified by guarded recapture** · `test/fixtures/display/stage-layout.json` · `/defaultLayout/matrix`, `/defaultLayout/size`, `/exactFit/matrix`, `/exactFit/size`, `/fullScreenCrop/matrix`, `/fullScreenCrop/size`, `/noBorder/matrix`, `/noBorder/size`, `/resizeEvents`, `/restored/matrix`, `/restored/size`, `/showAll/matrix`, `/showAll/size`, `/unscaled/matrix`, `/unscaled/size`, `/windowedCrop/matrix`, `/windowedCrop/size`

### `14100f689b18` · 2026-12-03 · Match measured TextField hit and paragraph queries

- **Verified by guarded recapture** · `test/fixtures/text/text-field-behavior.json` · `/paragraphQueries`, `/scrolledQueries/boundsStable`, `/scrolledQueries/newLineCount`, `/scrolledQueries/scrollEvents`, `/scrolledQueries/scrolledLine`, `/scrolledQueries/updatedScrollV`

### `894fb75f71c0` · 2026-12-03 · Match deferred TextField auto-size and wrapped bounds

- **Verified by guarded recapture** · `test/fixtures/text/text-field.json` · `/autoSizeWrappingAndScale/empty/height`, `/autoSizeWrappingAndScale/empty/textHeight`, `/autoSizeWrappingAndScale/empty/textWidth`, `/autoSizeWrappingAndScale/empty/width`, `/autoSizeWrappingAndScale/empty/x`, `/autoSizeWrappingAndScale/fixed/height`, `/autoSizeWrappingAndScale/fixed/textHeight`, `/autoSizeWrappingAndScale/fixed/textWidth`, `/autoSizeWrappingAndScale/fixed/width`, `/autoSizeWrappingAndScale/fixed/x`, `/autoSizeWrappingAndScale/resized/height`, `/autoSizeWrappingAndScale/resized/textHeight`, `/autoSizeWrappingAndScale/resized/textWidth`, `/autoSizeWrappingAndScale/resized/width`, `/autoSizeWrappingAndScale/resized/x`, `/autoSizeWrappingAndScale/unwrapped/height`, `/autoSizeWrappingAndScale/unwrapped/textHeight`, `/autoSizeWrappingAndScale/unwrapped/textWidth`, `/autoSizeWrappingAndScale/unwrapped/width`, `/autoSizeWrappingAndScale/unwrapped/x`, `/autoSizeWrappingAndScale/wrapped/height`, `/autoSizeWrappingAndScale/wrapped/textHeight`, `/autoSizeWrappingAndScale/wrapped/textWidth`, `/autoSizeWrappingAndScale/wrapped/width`, `/autoSizeWrappingAndScale/wrapped/x`, `/multilineToggle/afterToggle`, `/multilineToggle/initiallySingleLine`, `/multilineToggle/multiline`, `/multilineToggle/text`

### `e77c7bf0e31e` · 2026-12-03 · Use TextField geometry for pointer hits and native link events

- **Verified by guarded recapture** · `test/fixtures/text/text-field-behavior.json` · `/displayHit/defaultHit`, `/displayHit/insideResized`, `/displayHit/outsideResized`

### `165dd35d3f1d` · 2026-12-03 · Carry OpenFL text parsers and apply embedded font selection

- **Verified by guarded recapture** · `test/fixtures/text/style-sheet.json` · `/quotedDeclarations/color`, `/quotedDeclarations/family`, `/quotedDeclarations/image`, `/quotedDeclarations/names`
- **Verified by guarded recapture** · `test/fixtures/text/surface.json` · `/htmlFormatRanges/blockIndent`, `/htmlFormatRanges/color`, `/htmlFormatRanges/font`, `/htmlFormatRanges/leading`, `/htmlFormatRanges/leftMargin`, `/htmlFormatRanges/rightMargin`, `/htmlFormatRanges/singleLine`, `/htmlFormatRanges/size`, `/htmlFormatRanges/tabStops`, `/htmlFormatRanges/text`, `/htmlFormatRanges/url`

### `401315749d47` · 2026-12-03 · Run NativeProcess with asynchronous system pipes

- **Verified by guarded recapture** · `test/fixtures/desktop/native-process.json` · `/process/isSupported`, `/process/startBehavior/didNotThrow`, `/process/startBehavior/runningAfterStart`, `/process/startBehavior/unsupportedNoOp`
- **Verified by guarded recapture** · `test/fixtures/desktop/native-window.json` · `/process/isSupported`

### `ef97dd9a1f4c` · 2026-12-03 · Capture detached browser display trees with rotated clipping

- **Verified by guarded recapture** · `test/fixtures/display/bitmap-data.browser.json` · `/drawShape`

### `34d374f552bd` · 2026-12-03 · Preserve bitmap filter inputs and render browser displacement maps

- **Verified after adopting reference pixels** · `test/fixtures/filters/properties.json` · `/bitmapApplications/colorMatrixSeparateSource`

### `896a4bbe5c5c` · 2026-12-03 · Sum full ARGB palette contributions in BitmapData

- **Verified by guarded recapture** · `test/fixtures/display/bitmap-data.json` · `/paletteMap/crossChannel`

### `209501299564` · 2026-12-02 · Integrate standalone AssetManifest compatibility

- **Verified by guarded recapture** · `test/fixtures/utils/asset-manifest.json` · `/emptyReturnsNull`, `/loaded/id`, `/loaded/libraryArgs`, `/loaded/libraryType`, `/loaded/name`, `/loaded/path`, `/loaded/rootPath`, `/loaded/type`, `/loaded/version`, `/v2/id`, `/v2/libraryArgs`, `/v2/libraryType`, `/v2/name`, `/v2/path`, `/v2/rootPath`, `/v2/type`, `/v2/version`, `/v3/id`, `/v3/libraryArgs`, `/v3/libraryType`, `/v3/name`, `/v3/path`, `/v3/rootPath`, `/v3/type`, `/v3/version`

### `5f79bd7f123c` · 2026-12-02 · Integrate ByteArray LZMA compression

- **Verified by guarded recapture** · `test/fixtures/utils/byte-array-lzma.json` · `/compressed`, `/positionAfterUncompress`, `/positionAtEnd`, `/referenceMatches`, `/roundTripLength`, `/roundTripMatches`
- **Verified by guarded recapture** · `test/fixtures/utils/byte-array.json` · `/lzmaCompression/compressError`, `/lzmaCompression/lengthChanged`, `/lzmaCompression/positionAfterCompress`, `/lzmaCompression/positionAfterUncompress`, `/lzmaCompression/uncompressError`

### `6c2ed7e994cd` · 2026-12-02 · Integrate ByteArray AMF0 and AMF3 object encoding

- **Verified by guarded recapture** · `test/fixtures/utils/byte-array-amf.json` · `/amf0/binary`, `/amf0/bytesAvailable`, `/amf0/decoded`, `/amf0/positionAfterRead`, `/amf0/positionAfterWrite`, `/amf0/wire`, `/amf3/binary`, `/amf3/bytesAvailable`, `/amf3/decoded`, `/amf3/positionAfterRead`, `/amf3/positionAfterWrite`, `/amf3/wire`

### `fd7285841594` · 2026-12-01 · Integrate reviewed desktop host and native value changes

- **Verified by guarded recapture** · `test/fixtures/display/graphics-values.json` · `/endIsFill`, `/enums/bitmapDataChannel`, `/enums/blendMode`, `/enums/capsStyle`, `/enums/gradientType`, `/enums/graphicsPathCommand`, `/enums/graphicsPathWinding`, `/enums/interpolationMethod`, `/enums/jointStyle`, `/enums/lineScaleMode`, `/enums/pixelSnapping`, `/enums/spreadMethod`, `/enums/stageAlign`, `/enums/stageQuality`, `/enums/stageScaleMode`, `/enums/triangleCulling`, `/gradient/alphas`, `/gradient/colors`, `/gradient/focalPointRatio`, `/gradient/interpolation`, `/gradient/ratios`, `/gradient/retainsMatrix`, `/gradient/spread`, `/gradient/type`, `/path/commands`, `/path/data`, `/path/winding`, `/solid/alpha`, `/solid/color`, `/stroke/caps`, `/stroke/joints`, `/stroke/miterLimit`, `/stroke/pixelHinting`, `/stroke/retainsFill`, `/stroke/scaleMode`, `/stroke/thickness`, `/triangles/culling`, `/triangles/indices`, `/triangles/uvIsNull`, `/triangles/vertices`
- **Verified by guarded recapture** · `test/fixtures/filters/values.json` · `/baseCloneIsDistinct`, `/bevel/clone/angle`, `/bevel/clone/blurX`, `/bevel/clone/blurY`, `/bevel/clone/distance`, `/bevel/clone/highlightAlpha`, `/bevel/clone/highlightColor`, `/bevel/clone/knockout`, `/bevel/clone/quality`, `/bevel/clone/shadowAlpha`, `/bevel/clone/shadowColor`, `/bevel/clone/strength`, `/bevel/clone/type`, `/bevel/cloneIsDistinct`, `/bevel/defaults/angle`, `/bevel/defaults/blurX`, `/bevel/defaults/blurY`, `/bevel/defaults/distance`, `/bevel/defaults/highlightAlpha`, `/bevel/defaults/highlightColor`, `/bevel/defaults/knockout`, `/bevel/defaults/quality`, `/bevel/defaults/shadowAlpha`, `/bevel/defaults/shadowColor`, `/bevel/defaults/strength`, `/bevel/defaults/type`, `/bevel/mutated/angle`, `/bevel/mutated/blurX`, `/bevel/mutated/blurY`, `/bevel/mutated/distance`, `/bevel/mutated/highlightAlpha`, `/bevel/mutated/highlightColor`, `/bevel/mutated/knockout`, `/bevel/mutated/quality`, `/bevel/mutated/shadowAlpha`, `/bevel/mutated/shadowColor`, `/bevel/mutated/strength`, `/bevel/mutated/type`, `/blur/clone/blurX`, `/blur/clone/blurY`, `/blur/clone/quality`, `/blur/cloneIsDistinct`, `/blur/defaults/blurX`, `/blur/defaults/blurY`, `/blur/defaults/quality`, `/blur/mutated/blurX`, `/blur/mutated/blurY`, `/blur/mutated/quality`, `/colorMatrix/clone/matrix`, `/colorMatrix/cloneIsDistinct`, `/colorMatrix/defaults/matrix`, `/colorMatrix/mutated/matrix`, `/convolution/clone/alpha`, `/convolution/clone/bias`, `/convolution/clone/clamp`, `/convolution/clone/color`, `/convolution/clone/divisor`, `/convolution/clone/matrix`, `/convolution/clone/matrixX`, `/convolution/clone/matrixY`, `/convolution/clone/preserveAlpha`, `/convolution/cloneIsDistinct`, `/convolution/defaults/alpha`, `/convolution/defaults/bias`, `/convolution/defaults/clamp`, `/convolution/defaults/color`, `/convolution/defaults/divisor`, `/convolution/defaults/matrix`, `/convolution/defaults/matrixX`, `/convolution/defaults/matrixY`, `/convolution/defaults/preserveAlpha`, `/convolution/mutated/alpha`, `/convolution/mutated/bias`, `/convolution/mutated/clamp`, `/convolution/mutated/color`, `/convolution/mutated/divisor`, `/convolution/mutated/matrix`, `/convolution/mutated/matrixX`, `/convolution/mutated/matrixY`, `/convolution/mutated/preserveAlpha`, `/dropShadow/clone/alpha`, `/dropShadow/clone/angle`, `/dropShadow/clone/blurX`, `/dropShadow/clone/blurY`, `/dropShadow/clone/color`, `/dropShadow/clone/distance`, `/dropShadow/clone/hideObject`, `/dropShadow/clone/inner`, `/dropShadow/clone/knockout`, `/dropShadow/clone/quality`, `/dropShadow/clone/strength`, `/dropShadow/cloneIsDistinct`, `/dropShadow/defaults/alpha`, `/dropShadow/defaults/angle`, `/dropShadow/defaults/blurX`, `/dropShadow/defaults/blurY`, `/dropShadow/defaults/color`, `/dropShadow/defaults/distance`, `/dropShadow/defaults/hideObject`, `/dropShadow/defaults/inner`, `/dropShadow/defaults/knockout`, `/dropShadow/defaults/quality`, `/dropShadow/defaults/strength`, `/dropShadow/mutated/alpha`, `/dropShadow/mutated/angle`, `/dropShadow/mutated/blurX`, `/dropShadow/mutated/blurY`, `/dropShadow/mutated/color`, `/dropShadow/mutated/distance`, `/dropShadow/mutated/hideObject`, `/dropShadow/mutated/inner`, `/dropShadow/mutated/knockout`, `/dropShadow/mutated/quality`, `/dropShadow/mutated/strength`, `/glow/clone/alpha`, `/glow/clone/blurX`, `/glow/clone/blurY`, `/glow/clone/color`, `/glow/clone/inner`, `/glow/clone/knockout`, `/glow/clone/quality`, `/glow/clone/strength`, `/glow/cloneIsDistinct`, `/glow/defaults/alpha`, `/glow/defaults/blurX`, `/glow/defaults/blurY`, `/glow/defaults/color`, `/glow/defaults/inner`, `/glow/defaults/knockout`, `/glow/defaults/quality`, `/glow/defaults/strength`, `/glow/mutated/alpha`, `/glow/mutated/blurX`, `/glow/mutated/blurY`, `/glow/mutated/color`, `/glow/mutated/inner`, `/glow/mutated/knockout`, `/glow/mutated/quality`, `/glow/mutated/strength`
- **Verified by guarded recapture** · `test/fixtures/system/capability-defaults.json` · `/language`, `/pixelAspectRatio`, `/screenDPI`, `/screenResolutionX`, `/screenResolutionY`
- **Verified by guarded recapture** · `test/fixtures/text/font-metadata.json` · `/classEntry/name`, `/classEntry/style`, `/classEntry/type`, `/countAdded`, `/instanceEntry/name`, `/instanceEntry/style`, `/instanceEntry/type`, `/retainsInstance`
- **Verified by guarded recapture** · `test/fixtures/text/value-types.json` · `/defaults/bold`, `/defaults/color`, `/defaults/font`, `/defaults/italic`, `/defaults/size`, `/enums/antiAliasType`, `/enums/fontStyle`, `/enums/fontType`, `/enums/gridFitType`, `/enums/textFieldAutoSize`, `/enums/textFieldType`, `/enums/textFormatAlign`, `/format/align`, `/format/blockIndent`, `/format/bold`, `/format/color`, `/format/font`, `/format/indent`, `/format/italic`, `/format/leading`, `/format/leftMargin`, `/format/letterSpacing`, `/format/rightMargin`, `/format/size`, `/format/tabStops`, `/format/target`, `/format/underline`, `/format/url`, `/metrics`
- **Verified by guarded recapture** · `test/fixtures/ui/defaults.json` · `/cursors`, `/keyCodes`, `/keyLocations`, `/touch/gesture`, `/touch/initialMode`, `/touch/maxTouchPoints`, `/touch/none`, `/touch/supportedGestures`, `/touch/supportsGestureEvents`, `/touch/supportsTouchEvents`

### `54daa79e9ff0` · 2026-12-01 · Complete reviewed geometry and utility integration

- **Verified by guarded recapture** · `test/fixtures/geom/matrix.json` · `/edgeCases/deltaOutputReused`, `/edgeCases/exactDelta`, `/edgeCases/exactTransform`, `/edgeCases/selfConcat/a`, `/edgeCases/selfConcat/b`, `/edgeCases/selfConcat/c`, `/edgeCases/selfConcat/d`, `/edgeCases/selfConcat/tx`, `/edgeCases/selfConcat/ty`, `/edgeCases/transformOutputReused`
- **Verified by guarded recapture** · `test/fixtures/geom/point.json` · `/edgeCases/aliasedDifference/x`, `/edgeCases/aliasedDifference/y`, `/edgeCases/aliasedExtrapolation/x`, `/edgeCases/aliasedExtrapolation/y`, `/edgeCases/aliasedSum/x`, `/edgeCases/aliasedSum/y`, `/edgeCases/distinguishesFloat32Neighbors`, `/edgeCases/exactDistance`, `/edgeCases/exactSum`, `/edgeCases/nullableOutput`, `/edgeCases/sameOutput`, `/edgeCases/zeroNormalized/x`, `/edgeCases/zeroNormalized/y`, `/equals/nullPoint`
- **Verified by guarded recapture** · `test/fixtures/geom/rectangle.json` · `/edgeCases/exactRight`, `/edgeCases/exactTopLeft`, `/edgeCases/excludesBottomEdge`, `/edgeCases/excludesRightEdge`, `/edgeCases/includesLeftEdge`, `/edgeCases/intersection/height`, `/edgeCases/intersection/width`, `/edgeCases/intersection/x`, `/edgeCases/intersection/y`, `/edgeCases/intersectionOutputReused`, `/edgeCases/union/height`, `/edgeCases/union/width`, `/edgeCases/union/x`, `/edgeCases/union/y`, `/edgeCases/unionOutputReused`
- **Verified by guarded recapture** · `test/fixtures/geom/utils3d.json` · `/edgeCases/aliased/w`, `/edgeCases/aliased/x`, `/edgeCases/aliased/y`, `/edgeCases/aliased/z`, `/edgeCases/appendedExactProjection`, `/edgeCases/onlyWritesT`, `/edgeCases/rejectsIncompleteInput`, `/edgeCases/reused`, `/edgeCases/zeroDepth`, `/orientation/matchConstants`, `/orientation/names`, `/orientation/unknownIsNull`
- **Verified by guarded recapture** · `test/fixtures/geom/vector3d.json` · `/edgeCases/aliasedCross/w`, `/edgeCases/aliasedCross/x`, `/edgeCases/aliasedCross/y`, `/edgeCases/aliasedCross/z`, `/edgeCases/crossOutputReused`, `/edgeCases/exactProjection`, `/edgeCases/zeroLengthPreservesComponents`, `/edgeCases/zeroW`
- **Verified by guarded recapture** · `test/fixtures/utils/dictionary.json` · `/nullableValues/firstRemove`, `/nullableValues/replacement`, `/nullableValues/secondRemove`, `/nullableValues/values/missingNull`, `/nullableValues/values/presentNull`, `/nullableValues/values/presentZero`

### `bb92ce536482` · 2026-12-01 · Integrate reviewed geometry and utility changes

- **Verified by guarded recapture** · `test/fixtures/utils/binary-values.json` · `/bytes/bigEndian`, `/bytes/caughtEOF`, `/bytes/endianName`, `/bytes/exactDouble`, `/bytes/littleEndian`, `/bytes/positionAfterEOF`, `/bytes/signedRoundTrip`, `/enumValues/compressionConstants`, `/enumValues/compressionNames`, `/enumValues/unknownCompressionIsNull`, `/enumValues/unknownEndianIsNull`, `/manifest/ids`, `/manifest/soundPaths`, `/manifest/typesMatch`, `/vectors/fixed`, `/vectors/fixedValues`, `/vectors/originalPrecision`, `/vectors/sliceIndependent`
- **Verified by guarded recapture** · `test/fixtures/utils/byte-array-compression.json` · `/malformed/error`, `/malformed/length`, `/malformed/position`, `/methods/compressedPositionAtEnd`, `/methods/positionAfterInflate`, `/methods/roundTripMatches`, `/raw/positionAfterUncompress`, `/raw/positionAtCompressedEnd`, `/raw/roundTripMatches`, `/truncated/inflatedLength`, `/truncated/positionAtEnd`, `/truncated/roundTripMatches`, `/zlib/positionAfterUncompress`, `/zlib/positionAtCompressedEnd`, `/zlib/roundTripMatches`
- **Verified by guarded recapture** · `test/fixtures/utils/core.json` · `/byteArrayFuture/callbackLength`, `/byteArrayFuture/completed`, `/byteArrayFuture/nullInputCompletes`, `/byteArrayFuture/position`, `/data/minimumShort`, `/data/unsignedIntPreserved`, `/functionResult`, `/futureChain/delayedError`, `/futureChain/immediateError`, `/futureChain/nextInput`, `/futureChain/progress`, `/futureChain/readyIdentity`, `/futureChain/result`, `/futureChain/stillPending`, `/manifest`, `/names/invalidPrefixIsNull`, `/names/localName`, `/names/reservedPrefixIsNull`, `/names/uri`, `/names/validPrefix`, `/numericFuture/failureIsNull`, `/numericFuture/pendingIsNull`, `/numericFuture/zeroIsPresent`, `/projection`, `/promise/completions`, `/promise/errors`, `/promise/hasFailed`, `/promise/resolvedValue`

### `18020f1fed97` · 2026-12-01 · Integrate reviewed display focus and event dispatch changes

- **Verified by guarded recapture** · `test/fixtures/display/focus.json` · `/explicitFalseOverridesButtonMode`, `/focusChanges`, `/indexAfterError`, `/rejectsInvalidIndex`, `/retainsFocusWhenTabDisabled`, `/tabEvents`
- **Verified by guarded recapture** · `test/fixtures/events/dispatcher-recovery.json` · `/caughtOriginal`, `/visits`
- **Verified by guarded recapture** · `test/fixtures/events/reparent-during-dispatch.json` · `/captureRoute`, `/targetRoute`
- **Verified by guarded recapture** · `test/fixtures/events/reparented-propagation.json` · `/`
- **Verified by guarded recapture** · `test/fixtures/text/text-field-focus.json` · `/afterSwitchBack`, `/dynamicDefault`, `/explicitChangeEvents`, `/implicitChangeEvents`, `/inputDefault`, `/inputExplicit`, `/styledDefault`, `/styledExplicit`, `/styledType`

## Independently sourced npm observations

The paired Royale sample runs used the published OpenFL 9.5.2 npm
package on the reference side. They did not write Haxe comparison
fixtures. The audited commits do not establish any other fixture key as
independently sourced from a published npm run.

The following supplied browser traces match their paired Flight
observations. They did not update a key in the audit. Their attachments
do not identify the exact reference package path.

- `builder3-eb7d8cf9` carries 10 measured wrap rows in `reference.jsonl`
  and `flight-patched.jsonl`.
- `builder3-bd7b75cc` carries 32 caret-scroll transitions in
  `reference.jsonl` and `final.jsonl`.
- `builder3-f8609e31` carries 16 VideoTexture observations in
  `reference.jsonl` and `flight-fixed.jsonl`.

## Guarded OpenFL 9.5.2 recapture

The release source resolves to tag commit
`b9df4e8d38be928135bb3273ea198b2572e76e5c` with source SHA-256
`4830dd5e466a07334ffeaa0b9f6f94b66bf62a15a6ca7aa33ea58ef8e8609b70`.
The reference captures ran in an isolated haxelib registry. The combined
native and Eval runs produced all 126 registered scenarios. Timer
matched after the guarded harness pumped the Haxe main loop alongside
the thread event loop. Chromium also matched the browser BitmapData
overlay and independently confirmed Timer with asynchronous polling.

- The two event ancestor flags and the bitmap filter pixels now use the
  guarded reference observations.
- The NativeApplication capture path returns its own expected values. It
  cannot establish independent reference provenance.
### Reference defects

- `filesystem/file`, `/deletedFileExists`: in the guarded Linux HashLink
  build with Lime CFFI, OpenFL 9.5.2 returned `true` after deletion while
  the same path returned `false` from `sys.FileSystem.exists`. The
  other observations matched. The fixture keeps `false`. The diagnostic
  is in `verified-hl-file-exists.log` from integration-23372535.
  Standalone HashLink caught Null Access and the no-CFFI hxcpp run
  segfaulted before its File observations.
- `utils/byte-array`, `/utfBytes/roundTrip` and `/writeReadUTF/readBack`:
  Eval returned NUL bytes. HashLink and hxcpp returned `flight` and
  `hello`, which the fixture retains.

### Per-target differences

- `system/capabilities`: Eval and the standalone HashLink and hxcpp
  captures report manufacturer `OpenFL` and an empty OS string. With
  the `linux` define used by Lime's Linux builds, HashLink and hxcpp
  report `OpenFL Linux` and the kernel release prefixed with `Linux `.
  The native Flight probe with the same Linux define matched both
  values on HashLink and hxcpp. The shared fixture records the Eval
  defaults.

## New fixture keys

Append new or changed fixture keys to this audit until a guarded capture
logs the verified reference path and source hash. Keep a separately
sourced browser observation labelled with its exact package and capture
inputs. Recapture the unverified inventory and send the complete diff to
review before changing any committed fixture.
