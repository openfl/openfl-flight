# Remaining compatibility work

The full paired AS3 gate scored 24/24 for Flight and 17/24 for OpenFL
9.5.2 with Starling 2.8 scored on main-menu construction after asset loading.
Unmodified AS3 Flixel Mode also passed through Chromium state creation.

1. **Starling 2.8 startup.** The focused Chromium gate passes root
   creation with the Royale XML reflection bridge and E4X iteration
   overlay. The overlay's browser probe covers filters, descendants,
   attributes, children, wildcard children, and typed method results.
   The Embed classes pass Royale `is Class`, construction and reflection.
   The canonical npm Dictionary and AS3 operations pass the paired probe.
   With the standalone npm timers forwarding rest arguments, Starling
   completes its startup asset queue and constructs the main menu in
   Chromium.

   Indexed npm ByteArray access restored Starling's vertex alpha. The
   optional Chromium exercise matches 140 of 140 background samples and
   passes every button texture, caption and driver label check. It covers
   all 12 scene buttons with mouse and touch. Follow-up in priority order:

   | Owner | Observed failure |
   | --- | --- |
   | builder2 | Chromium delivered native touch start and end events on all 12 attempts. No touch attempt opened a scene. Mouse opened 10 scenes and each produced a changed frame. None returned through Back. |
   | integration | Sprite 3D threw a `TypeError` in `Juggler.tween`. Royale emits a dynamic `QName.objectAccessFormat()` lookup for `Tween.fromPool`, while the function is emitted under `starling_core_starling_internal__fromPool`. |
   | builder3 | Benchmark threw `End of file was encountered.` loading Starling's embedded Mini bitmap font. Builder3 reproduced two ByteArray failures with the pinned vectors. The npm constructor defaults to little-endian, which reverses the bitmap's zlib header when written as uints. The inflater also rejects the font XML stream with its one trailing padding byte. Fixes are in progress. |
   | builder3 | The TextFields scene renders, but its Desyrel glyph comparison scores 0.724 against the 0.75 threshold. The discrepancy still needs to be isolated between rendering and the comparison. |

   The pinned menu captions use Verdana. The TextFields scene exercises
   Desyrel. The pinned web menu contains no video entry.
2. **Mode compiler profile.** Royale class reflection and the browser stage
   bootstrap clear the previous state creation failure. The stock OpenFL npm
   reference previously stopped at its missing Embed runtime helper.

   The strict diagnostic reports four unqualified reads. The pinned archive
   contains no original compiler settings or built SWF.

   ```text
   FlxObject.as:690    while(i < length)
   FlxObject.as:741    while(i < length)
   FlxTilemap.as:828   while(i < length)
   FlxTilemap.as:870   while(i < length)
   ```

   The non-strict overlay checks these comparison operands. It reads a
   dynamic instance member when present and throws `ReferenceError` when
   the lookup fails. Chromium verified both cases with an iframe present.
   A non-strict SWF probe emitted AVM2 `getlex`. Its specified behavior
   is to throw when the scope lookup fails.
   [Mode source](https://github.com/AdamAtomic/Mode) · [Adobe AVM2 overview](https://jmendeth.com/snapshot/4d9475cfb10af8142e331551dc9b91e1217dc8c6/media/2014-05-17-reverse-engineering-flash/avm2overview.pdf#page=63)
3. **integration, font subsetting.** The browser receives full fonts when
   metadata specifies `unicodeRange`.
Use the pinned archive and the command in the
[Royale acceptance guide](../scripts/npm/README.md) to reproduce the score.

## Lime 8.3.2 public API

The hxcpp signature snapshot has 6,042 declarations. The `--lime-api` report
tracks matches against the entire snapshot by owner.

| Owner | lime-flight present | Lime 8.3.2 expected |
| --- | ---: | ---: |
| builder | 0 | 3594 |
| builder2 | 0 | 801 |
| builder3 | 212 | 1259 |
| integration | 388 | 388 |

The 388 integration matches are vendored tool signatures. Runtime tooling checks
separately cover whether the CLI can compile and run a project.

1. **FlxInvaders HTML5 startup.** Builder3 built unmodified FlxInvaders
   3.3.1 with HaxeFlixel 6.2.1 and Haxe 4.3.7 through both Lime CLIs.
   Chromium verified the reference artwork. Flight now loads both copied
   TTFs and completes the manifest. The rebuilt demo reaches
   `ApplicationMain.start`, `FlxGame.create`, and repeated draw calls.
   With the timer and inherited ESM property reflection fixes, the
   demo exits the splash and reaches `PlayState.create` and
   `PlayState.update`. After the GLSL fix, the candidate runs without a
   shader error and displays thin lines and plain rectangles where the
   stock build draws sprites. The artwork gate still fails.
   The Flight web pitch probe passed
   the live rate assertions. The stock web probe reported 2 on both
   channels after setting independent rates of 0.5 and 2.
2. **integration, SDK packaging.** Verify the generated executables and
   rendered artwork once the application dependencies compile. The reference
   renders both demos on HTML5 and Linux HashLink.

The genuine Linux C++ and HashLink references both pass the X11 artwork
check. The [Linux rerun notes](lime-inventory.md#linux-hxcpp-reference-rerun)
record why the earlier C++ check missed the window.

## builder (68 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize Stage3D render targets, resource lifetime, render-state changes, texture and upload edges, and BitmapData capture.

- `Tile`, `TileContainer`, `Tileset`, and `Tilemap` · `checklist-display.md` · [342](checklist-display.md?plain=1#L342)
- `BitmapData` · `checklist-display.md` · [411](checklist-display.md?plain=1#L411)
- `SimpleButton` · `checklist-display.md` · [472](checklist-display.md?plain=1#L472)
- `Stage3D` · `spec-display3d.md` · [33](spec-display3d.md?plain=1#L33)
- `Context3D` · `spec-display3d.md` · [56](spec-display3d.md?plain=1#L56), [101](spec-display3d.md?plain=1#L101), [108](spec-display3d.md?plain=1#L108), [110](spec-display3d.md?plain=1#L110), [112](spec-display3d.md?plain=1#L112), [113](spec-display3d.md?plain=1#L113), [130](spec-display3d.md?plain=1#L130), [132](spec-display3d.md?plain=1#L132), [134](spec-display3d.md?plain=1#L134)
- Programs and buffers · `spec-display3d.md` · [151](spec-display3d.md?plain=1#L151), [155](spec-display3d.md?plain=1#L155), [160](spec-display3d.md?plain=1#L160), [170](spec-display3d.md?plain=1#L170), [172](spec-display3d.md?plain=1#L172)
- Textures · `spec-display3d.md` · [179](spec-display3d.md?plain=1#L179), [184](spec-display3d.md?plain=1#L184), [186](spec-display3d.md?plain=1#L186), [188](spec-display3d.md?plain=1#L188), [190](spec-display3d.md?plain=1#L190)
- Context3D value types · `spec-display3d.md` · [240](spec-display3d.md?plain=1#L240)

### 2. Broader parity

- Native Stage3D device loss · `spec-display3d.md` · [39](spec-display3d.md?plain=1#L39).
  Detect SDL GL context resets through `GL_ARB_robustness` or `GL_KHR_robustness`
  and WGPU device loss on Winit. Follow the browser sequence for Stage3D disposal,
  recreation, and `Event.CONTEXT3D_CREATE`. A forced-loss smoke on each host
  verifies resource invalidation and event order.
- `Graphics` · `checklist-display.md` · [243](checklist-display.md?plain=1#L243), [247](checklist-display.md?plain=1#L247), [250](checklist-display.md?plain=1#L250), [254](checklist-display.md?plain=1#L254), [257](checklist-display.md?plain=1#L257), [264](checklist-display.md?plain=1#L264), [268](checklist-display.md?plain=1#L268), [272](checklist-display.md?plain=1#L272), [284](checklist-display.md?plain=1#L284), [288](checklist-display.md?plain=1#L288), [299](checklist-display.md?plain=1#L299), [304](checklist-display.md?plain=1#L304), [309](checklist-display.md?plain=1#L309), [312](checklist-display.md?plain=1#L312), [316](checklist-display.md?plain=1#L316)
- `BitmapData` · `checklist-display.md` · [365](checklist-display.md?plain=1#L365), [382](checklist-display.md?plain=1#L382), [390](checklist-display.md?plain=1#L390), [393](checklist-display.md?plain=1#L393), [399](checklist-display.md?plain=1#L399), [403](checklist-display.md?plain=1#L403), [416](checklist-display.md?plain=1#L416), [424](checklist-display.md?plain=1#L424), [431](checklist-display.md?plain=1#L431)
- `SimpleButton` · `checklist-display.md` · [460](checklist-display.md?plain=1#L460)
- Renderer-owned side effects noted, not adopted · `checklist-display.md` · [493](checklist-display.md?plain=1#L493), [497](checklist-display.md?plain=1#L497), [504](checklist-display.md?plain=1#L504)
- Highest-value fixture gaps · `checklist-display.md` · [510](checklist-display.md?plain=1#L510), [515](checklist-display.md?plain=1#L515), [518](checklist-display.md?plain=1#L518)
- Display and geometry interactions · `checklist-text-and-xpkg.md` · [227](checklist-text-and-xpkg.md?plain=1#L227), [234](checklist-text-and-xpkg.md?plain=1#L234), [236](checklist-text-and-xpkg.md?plain=1#L236), [240](checklist-text-and-xpkg.md?plain=1#L240)
- BitmapData.draw and Bitmap display interaction · `checklist-text-and-xpkg.md` · [276](checklist-text-and-xpkg.md?plain=1#L276), [284](checklist-text-and-xpkg.md?plain=1#L284), [287](checklist-text-and-xpkg.md?plain=1#L287), [291](checklist-text-and-xpkg.md?plain=1#L291), [293](checklist-text-and-xpkg.md?plain=1#L293), [296](checklist-text-and-xpkg.md?plain=1#L296)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [319](checklist-text-and-xpkg.md?plain=1#L319), [322](checklist-text-and-xpkg.md?plain=1#L322)

## builder2 (14 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize touch delivery from real mouse input, hit targets, focus and keyboard cancellation, and event ordering used by the acceptance probe.

- **Starling Stage and path diagnostics cleared.** The pinned compile accepts
  the zoom event, Stage color and numeric path coordinates. Chromium verifies
  the zoom event and the Royale vector conversion. See the
  [Stage and path compatibility notes](flight-gaps.md#starling-stage-and-path-compatibility).
- `DisplayObject` · `checklist-display.md` · [86](checklist-display.md?plain=1#L86)

### 2. Broader parity

- `DisplayObject` · `checklist-display.md` · [53](checklist-display.md?plain=1#L53)
- `DisplayObjectContainer` · `checklist-display.md` · [130](checklist-display.md?plain=1#L130)
- `Stage` · `checklist-display.md` · [199](checklist-display.md?plain=1#L199), [228](checklist-display.md?plain=1#L228)
- 5. Frame and render broadcasts · `checklist-events.md` · [281](checklist-events.md?plain=1#L281)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [316](checklist-text-and-xpkg.md?plain=1#L316)
- `NativeApplication` · `spec-desktop.md` · [73](spec-desktop.md?plain=1#L73), [77](spec-desktop.md?plain=1#L77)
- `NativeWindow` · `spec-desktop.md` · [104](spec-desktop.md?plain=1#L104), [146](spec-desktop.md?plain=1#L146)
- `Transform` · `spec-geom.md` · [137](spec-geom.md?plain=1#L137)
- `openfl.profiler.Telemetry` · `spec-remaining.md` · [349](spec-remaining.md?plain=1#L349)

## builder3 (26 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize font selection, text measurement and layout, plus asset and HTTP behavior that can affect startup.

- **Starling follow-up.** The candidate supplies `ImageDecodingPolicy`,
  `LoaderContext.imageDecodingPolicy`, `Camera`, `VideoTexture.attachCamera`, and
  `System.pauseForGCIfCollectionImminent`. The paired run confirms these
  definitions resolve on Flight. Verify behavior from the unmodified demo
  once the generated MeshBatch initializer is corrected. The compiler now
  accepts the Ubuntu font and non-font embeds.

### 2. Broader parity

In order of priority after the Starling and HaxeFlixel gates:

1. `NetConnection.call` over HTTP. Use an `application/x-amf` POST with the
   existing AMF0 and AMF3 `ByteArray` codecs and HTTP transports on browser
   and desktop. Verify the request envelope and `Responder` result and status
   callbacks against a local server.
2. `LocalConnection.connect` and `send`. Use `BroadcastChannel` in the browser
   and local IPC on desktop. Preserve connection name ownership, argument
   order, and send status across two peers.
3. `NetStream.send` and RTMP streaming. Record the browser transport limits
   before adding support on runtimes that can reach an RTMP server.
   [NetStream compatibility notes](flight-gaps.md#flash-remoting-and-streaming-transports)

- `Sound` · `spec-media.md` · [63](spec-media.md?plain=1#L63)
- `Video` · `spec-media.md` · [175](spec-media.md?plain=1#L175)
- `Accelerometer` · `spec-remaining.md` · [44](spec-remaining.md?plain=1#L44)
- `openfl.filesystem` · `spec-remaining.md` · [138](spec-remaining.md?plain=1#L138)
- Streaming music · `spec-utils.md` · [219](spec-utils.md?plain=1#L219)
- Display filters and cacheAsBitmap · `checklist-text-and-xpkg.md` · [263](checklist-text-and-xpkg.md?plain=1#L263)
- `BevelFilter` · `spec-filters.md` · [46](spec-filters.md?plain=1#L46), [47](spec-filters.md?plain=1#L47)
- `BlurFilter` · `spec-filters.md` · [54](spec-filters.md?plain=1#L54)
- `ConvolutionFilter` · `spec-filters.md` · [98](spec-filters.md?plain=1#L98), [100](spec-filters.md?plain=1#L100)
- `DisplacementMapFilter` · `spec-filters.md` · [112](spec-filters.md?plain=1#L112), [115](spec-filters.md?plain=1#L115)
- `DropShadowFilter` · `spec-filters.md` · [121](spec-filters.md?plain=1#L121), [127](spec-filters.md?plain=1#L127), [128](spec-filters.md?plain=1#L128), [132](spec-filters.md?plain=1#L132)
- `GlowFilter` · `spec-filters.md` · [145](spec-filters.md?plain=1#L145), [146](spec-filters.md?plain=1#L146), [150](spec-filters.md?plain=1#L150)
- `ShaderFilter` · `spec-filters.md` · [169](spec-filters.md?plain=1#L169), [176](spec-filters.md?plain=1#L176)

