# Remaining compatibility work

This index ranks open work after the public desktop Stage, BitmapData, TextField
and mixed-fill changes. The first group for each owner lists likely Starling
integration and AS3 regression priorities. The paired sample gate passed 22 of
22 on Flight and 17 of 22 on OpenFL 9.5.2. A local unmodified Starling 2.8 AS3
source checkout is the prerequisite for identifying measured Starling blockers.

## builder (134 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize Stage3D render targets, resource lifetime, render-state changes, texture and upload edges, and BitmapData capture.

- `DisplayObject` · `checklist-display.md` · [92](checklist-display.md?plain=1#L92)
- `Tile`, `TileContainer`, `Tileset`, and `Tilemap` · `checklist-display.md` · [326](checklist-display.md?plain=1#L326)
- `BitmapData` · `checklist-display.md` · [395](checklist-display.md?plain=1#L395)
- `SimpleButton` · `checklist-display.md` · [456](checklist-display.md?plain=1#L456)
- `Stage3D` · `spec-display3d.md` · [16](spec-display3d.md?plain=1#L16), [21](spec-display3d.md?plain=1#L21), [33](spec-display3d.md?plain=1#L33), [35](spec-display3d.md?plain=1#L35)
- `Context3D` · `spec-display3d.md` · [49](spec-display3d.md?plain=1#L49), [51](spec-display3d.md?plain=1#L51), [70](spec-display3d.md?plain=1#L70), [93](spec-display3d.md?plain=1#L93), [100](spec-display3d.md?plain=1#L100), [102](spec-display3d.md?plain=1#L102), [104](spec-display3d.md?plain=1#L104), [105](spec-display3d.md?plain=1#L105), [110](spec-display3d.md?plain=1#L110), [112](spec-display3d.md?plain=1#L112), [115](spec-display3d.md?plain=1#L115), [117](spec-display3d.md?plain=1#L117), [119](spec-display3d.md?plain=1#L119)
- Programs and buffers · `spec-display3d.md` · [136](spec-display3d.md?plain=1#L136), [137](spec-display3d.md?plain=1#L137), [140](spec-display3d.md?plain=1#L140), [145](spec-display3d.md?plain=1#L145), [153](spec-display3d.md?plain=1#L153), [155](spec-display3d.md?plain=1#L155), [157](spec-display3d.md?plain=1#L157)
- Textures · `spec-display3d.md` · [164](spec-display3d.md?plain=1#L164), [169](spec-display3d.md?plain=1#L169), [171](spec-display3d.md?plain=1#L171), [173](spec-display3d.md?plain=1#L173), [175](spec-display3d.md?plain=1#L175)
- Context3D value types · `spec-display3d.md` · [220](spec-display3d.md?plain=1#L220)

### 2. Broader parity

- `DisplayObject` · `checklist-display.md` · [26](checklist-display.md?plain=1#L26), [30](checklist-display.md?plain=1#L30), [34](checklist-display.md?plain=1#L34), [38](checklist-display.md?plain=1#L38), [44](checklist-display.md?plain=1#L44), [48](checklist-display.md?plain=1#L48), [52](checklist-display.md?plain=1#L52), [56](checklist-display.md?plain=1#L56), [58](checklist-display.md?plain=1#L58), [68](checklist-display.md?plain=1#L68), [81](checklist-display.md?plain=1#L81), [91](checklist-display.md?plain=1#L91)
- `DisplayObjectContainer` · `checklist-display.md` · [120](checklist-display.md?plain=1#L120), [124](checklist-display.md?plain=1#L124), [130](checklist-display.md?plain=1#L130), [133](checklist-display.md?plain=1#L133), [137](checklist-display.md?plain=1#L137)
- `Graphics` · `checklist-display.md` · [227](checklist-display.md?plain=1#L227), [231](checklist-display.md?plain=1#L231), [234](checklist-display.md?plain=1#L234), [238](checklist-display.md?plain=1#L238), [241](checklist-display.md?plain=1#L241), [248](checklist-display.md?plain=1#L248), [252](checklist-display.md?plain=1#L252), [256](checklist-display.md?plain=1#L256), [268](checklist-display.md?plain=1#L268), [272](checklist-display.md?plain=1#L272), [283](checklist-display.md?plain=1#L283), [288](checklist-display.md?plain=1#L288), [293](checklist-display.md?plain=1#L293), [296](checklist-display.md?plain=1#L296), [300](checklist-display.md?plain=1#L300)
- `BitmapData` · `checklist-display.md` · [349](checklist-display.md?plain=1#L349), [366](checklist-display.md?plain=1#L366), [374](checklist-display.md?plain=1#L374), [377](checklist-display.md?plain=1#L377), [383](checklist-display.md?plain=1#L383), [387](checklist-display.md?plain=1#L387), [400](checklist-display.md?plain=1#L400), [408](checklist-display.md?plain=1#L408), [415](checklist-display.md?plain=1#L415)
- `SimpleButton` · `checklist-display.md` · [444](checklist-display.md?plain=1#L444)
- Renderer-owned side effects noted, not adopted · `checklist-display.md` · [477](checklist-display.md?plain=1#L477), [481](checklist-display.md?plain=1#L481), [488](checklist-display.md?plain=1#L488)
- Highest-value fixture gaps · `checklist-display.md` · [494](checklist-display.md?plain=1#L494), [498](checklist-display.md?plain=1#L498), [501](checklist-display.md?plain=1#L501)
- Display and geometry interactions · `checklist-text-and-xpkg.md` · [213](checklist-text-and-xpkg.md?plain=1#L213), [220](checklist-text-and-xpkg.md?plain=1#L220), [222](checklist-text-and-xpkg.md?plain=1#L222), [226](checklist-text-and-xpkg.md?plain=1#L226)
- Display filters and cacheAsBitmap · `checklist-text-and-xpkg.md` · [243](checklist-text-and-xpkg.md?plain=1#L243), [245](checklist-text-and-xpkg.md?plain=1#L245), [249](checklist-text-and-xpkg.md?plain=1#L249), [251](checklist-text-and-xpkg.md?plain=1#L251)
- BitmapData.draw and Bitmap display interaction · `checklist-text-and-xpkg.md` · [266](checklist-text-and-xpkg.md?plain=1#L266), [274](checklist-text-and-xpkg.md?plain=1#L274), [277](checklist-text-and-xpkg.md?plain=1#L277), [281](checklist-text-and-xpkg.md?plain=1#L281), [283](checklist-text-and-xpkg.md?plain=1#L283), [286](checklist-text-and-xpkg.md?plain=1#L286)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [304](checklist-text-and-xpkg.md?plain=1#L304), [307](checklist-text-and-xpkg.md?plain=1#L307)
- `Context3D` · `spec-display3d.md` · [55](spec-display3d.md?plain=1#L55)
- `BitmapFilter` · `spec-filters.md` · [12](spec-filters.md?plain=1#L12), [15](spec-filters.md?plain=1#L15), [19](spec-filters.md?plain=1#L19), [27](spec-filters.md?plain=1#L27), [34](spec-filters.md?plain=1#L34)
- `BevelFilter` · `spec-filters.md` · [44](spec-filters.md?plain=1#L44), [46](spec-filters.md?plain=1#L46), [50](spec-filters.md?plain=1#L50)
- `BlurFilter` · `spec-filters.md` · [57](spec-filters.md?plain=1#L57), [61](spec-filters.md?plain=1#L61), [65](spec-filters.md?plain=1#L65), [71](spec-filters.md?plain=1#L71)
- `ColorMatrixFilter` · `spec-filters.md` · [79](spec-filters.md?plain=1#L79), [84](spec-filters.md?plain=1#L84)
- `ConvolutionFilter` · `spec-filters.md` · [95](spec-filters.md?plain=1#L95), [99](spec-filters.md?plain=1#L99), [104](spec-filters.md?plain=1#L104)
- `DisplacementMapFilter` · `spec-filters.md` · [113](spec-filters.md?plain=1#L113), [116](spec-filters.md?plain=1#L116)
- `DropShadowFilter` · `spec-filters.md` · [122](spec-filters.md?plain=1#L122), [127](spec-filters.md?plain=1#L127), [129](spec-filters.md?plain=1#L129), [133](spec-filters.md?plain=1#L133), [136](spec-filters.md?plain=1#L136)
- `GlowFilter` · `spec-filters.md` · [144](spec-filters.md?plain=1#L144), [146](spec-filters.md?plain=1#L146), [150](spec-filters.md?plain=1#L150), [154](spec-filters.md?plain=1#L154)
- `ShaderFilter` · `spec-filters.md` · [169](spec-filters.md?plain=1#L169), [176](spec-filters.md?plain=1#L176)
- `Matrix3D` · `spec-geom.md` · [78](spec-geom.md?plain=1#L78), [87](spec-geom.md?plain=1#L87), [106](spec-geom.md?plain=1#L106), [118](spec-geom.md?plain=1#L118)
- `Transform` · `spec-geom.md` · [133](spec-geom.md?plain=1#L133)

## builder2 (72 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize touch delivery from real mouse input, hit targets, focus and keyboard cancellation, and event ordering used by the acceptance probe.

- `Stage` · `checklist-display.md` · [184](checklist-display.md?plain=1#L184), [204](checklist-display.md?plain=1#L204)
- Highest-value fixture gaps · `checklist-display.md` · [503](checklist-display.md?plain=1#L503)
- 1. EventDispatcher core · `checklist-events.md` · [120](checklist-events.md?plain=1#L120)
- 2. Mouse event dispatch · `checklist-events.md` · [137](checklist-events.md?plain=1#L137), [156](checklist-events.md?plain=1#L156), [173](checklist-events.md?plain=1#L173), [176](checklist-events.md?plain=1#L176), [185](checklist-events.md?plain=1#L185)
- 3. Keyboard and text input dispatch · `checklist-events.md` · [202](checklist-events.md?plain=1#L202), [204](checklist-events.md?plain=1#L204), [206](checklist-events.md?plain=1#L206), [209](checklist-events.md?plain=1#L209)
- 4. Focus and tab behavior · `checklist-events.md` · [225](checklist-events.md?plain=1#L225), [228](checklist-events.md?plain=1#L228), [232](checklist-events.md?plain=1#L232), [235](checklist-events.md?plain=1#L235), [240](checklist-events.md?plain=1#L240), [247](checklist-events.md?plain=1#L247), [251](checklist-events.md?plain=1#L251)
- 6. Display-list lifecycle events · `checklist-events.md` · [315](checklist-events.md?plain=1#L315)
- 8. Priority captures and implementation order · `checklist-events.md` · [407](checklist-events.md?plain=1#L407)

### 2. Broader parity

- `DisplayObjectContainer` · `checklist-display.md` · [111](checklist-display.md?plain=1#L111), [116](checklist-display.md?plain=1#L116)
- `Stage` · `checklist-display.md` · [151](checklist-display.md?plain=1#L151), [156](checklist-display.md?plain=1#L156), [171](checklist-display.md?plain=1#L171), [174](checklist-display.md?plain=1#L174), [177](checklist-display.md?plain=1#L177), [189](checklist-display.md?plain=1#L189), [199](checklist-display.md?plain=1#L199), [208](checklist-display.md?plain=1#L208), [211](checklist-display.md?plain=1#L211)
- Highest-value fixture gaps · `checklist-display.md` · [496](checklist-display.md?plain=1#L496)
- 1. EventDispatcher core · `checklist-events.md` · [42](checklist-events.md?plain=1#L42), [63](checklist-events.md?plain=1#L63), [106](checklist-events.md?plain=1#L106), [117](checklist-events.md?plain=1#L117)
- 5. Frame and render broadcasts · `checklist-events.md` · [263](checklist-events.md?plain=1#L263), [267](checklist-events.md?plain=1#L267), [275](checklist-events.md?plain=1#L275), [282](checklist-events.md?plain=1#L282)
- 6. Display-list lifecycle events · `checklist-events.md` · [306](checklist-events.md?plain=1#L306), [310](checklist-events.md?plain=1#L310)
- 7. Event.clone() contract · `checklist-events.md` · [330](checklist-events.md?plain=1#L330)
- 8. Priority captures and implementation order · `checklist-events.md` · [410](checklist-events.md?plain=1#L410), [412](checklist-events.md?plain=1#L412), [414](checklist-events.md?plain=1#L414)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [301](checklist-text-and-xpkg.md?plain=1#L301)
- `NativeApplication` · `spec-desktop.md` · [51](spec-desktop.md?plain=1#L51), [53](spec-desktop.md?plain=1#L53), [59](spec-desktop.md?plain=1#L59), [62](spec-desktop.md?plain=1#L62), [65](spec-desktop.md?plain=1#L65), [67](spec-desktop.md?plain=1#L67), [75](spec-desktop.md?plain=1#L75), [79](spec-desktop.md?plain=1#L79), [81](spec-desktop.md?plain=1#L81), [84](spec-desktop.md?plain=1#L84), [86](spec-desktop.md?plain=1#L86), [90](spec-desktop.md?plain=1#L90)
- `NativeWindow` · `spec-desktop.md` · [113](spec-desktop.md?plain=1#L113), [116](spec-desktop.md?plain=1#L116), [118](spec-desktop.md?plain=1#L118), [123](spec-desktop.md?plain=1#L123), [159](spec-desktop.md?plain=1#L159)
- Clipboard · `spec-desktop.md` · [201](spec-desktop.md?plain=1#L201), [206](spec-desktop.md?plain=1#L206), [216](spec-desktop.md?plain=1#L216)
- `openfl.external.ExternalInterface` · `spec-remaining.md` · [124](spec-remaining.md?plain=1#L124), [127](spec-remaining.md?plain=1#L127)
- `openfl.profiler.Telemetry` · `spec-remaining.md` · [374](spec-remaining.md?plain=1#L374)

## builder3 (97 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize font selection, text measurement and layout, plus asset and HTTP behavior that can affect startup.

- TextField content, layout state, and invalidation · `checklist-text-and-xpkg.md` · [31](checklist-text-and-xpkg.md?plain=1#L31), [39](checklist-text-and-xpkg.md?plain=1#L39), [45](checklist-text-and-xpkg.md?plain=1#L45)
- TextField selection, scrolling, interaction, and events · `checklist-text-and-xpkg.md` · [66](checklist-text-and-xpkg.md?plain=1#L66)
- TextFormat ranges and defaults · `checklist-text-and-xpkg.md` · [115](checklist-text-and-xpkg.md?plain=1#L115), [118](checklist-text-and-xpkg.md?plain=1#L118)
- TextEngine replacement: line construction, glyphs, and bounds · `checklist-text-and-xpkg.md` · [158](checklist-text-and-xpkg.md?plain=1#L158)
- Font registration, enumeration, and matching · `checklist-text-and-xpkg.md` · [189](checklist-text-and-xpkg.md?plain=1#L189), [193](checklist-text-and-xpkg.md?plain=1#L193)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [297](checklist-text-and-xpkg.md?plain=1#L297)
- URL requests and loading · `spec-net.md` · [79](spec-net.md?plain=1#L79)
- Asset registry · `spec-utils.md` · [274](spec-utils.md?plain=1#L274)
- Remaining public utility types · `spec-utils.md` · [360](spec-utils.md?plain=1#L360)

### 2. Broader parity

-  · `checklist-text-and-xpkg.md` · [11](checklist-text-and-xpkg.md?plain=1#L11)
- TextField selection, scrolling, interaction, and events · `checklist-text-and-xpkg.md` · [54](checklist-text-and-xpkg.md?plain=1#L54), [79](checklist-text-and-xpkg.md?plain=1#L79), [96](checklist-text-and-xpkg.md?plain=1#L96)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [299](checklist-text-and-xpkg.md?plain=1#L299)
- Textures · `spec-display3d.md` · [180](spec-display3d.md?plain=1#L180), [182](spec-display3d.md?plain=1#L182)
- `Sound` · `spec-media.md` · [27](spec-media.md?plain=1#L27), [38](spec-media.md?plain=1#L38), [41](spec-media.md?plain=1#L41), [53](spec-media.md?plain=1#L53), [56](spec-media.md?plain=1#L56), [60](spec-media.md?plain=1#L60), [63](spec-media.md?plain=1#L63), [67](spec-media.md?plain=1#L67), [70](spec-media.md?plain=1#L70), [74](spec-media.md?plain=1#L74), [80](spec-media.md?plain=1#L80), [91](spec-media.md?plain=1#L91), [95](spec-media.md?plain=1#L95), [98](spec-media.md?plain=1#L98), [101](spec-media.md?plain=1#L101), [104](spec-media.md?plain=1#L104)
- `SoundChannel` · `spec-media.md` · [123](spec-media.md?plain=1#L123)
- `SoundMixer` · `spec-media.md` · [141](spec-media.md?plain=1#L141), [147](spec-media.md?plain=1#L147), [151](spec-media.md?plain=1#L151)
- `Video` · `spec-media.md` · [181](spec-media.md?plain=1#L181), [188](spec-media.md?plain=1#L188)
- URL requests and loading · `spec-net.md` · [43](spec-net.md?plain=1#L43), [99](spec-net.md?plain=1#L99), [117](spec-net.md?plain=1#L117)
- Stream and datagram sockets · `spec-net.md` · [173](spec-net.md?plain=1#L173), [188](spec-net.md?plain=1#L188), [193](spec-net.md?plain=1#L193)
- Local files · `spec-net.md` · [280](spec-net.md?plain=1#L280)
- `NetConnection`, `NetStream`, and companions · `spec-net.md` · [350](spec-net.md?plain=1#L350), [373](spec-net.md?plain=1#L373)
- `openfl.sensors` · `spec-remaining.md` · [44](spec-remaining.md?plain=1#L44), [67](spec-remaining.md?plain=1#L67), [72](spec-remaining.md?plain=1#L72), [83](spec-remaining.md?plain=1#L83), [87](spec-remaining.md?plain=1#L87), [90](spec-remaining.md?plain=1#L90), [94](spec-remaining.md?plain=1#L94)
- `openfl.printing` · `spec-remaining.md` · [109](spec-remaining.md?plain=1#L109), [111](spec-remaining.md?plain=1#L111), [115](spec-remaining.md?plain=1#L115)
- `openfl.filesystem` · `spec-remaining.md` · [153](spec-remaining.md?plain=1#L153), [158](spec-remaining.md?plain=1#L158), [164](spec-remaining.md?plain=1#L164), [169](spec-remaining.md?plain=1#L169), [174](spec-remaining.md?plain=1#L174), [178](spec-remaining.md?plain=1#L178), [190](spec-remaining.md?plain=1#L190), [192](spec-remaining.md?plain=1#L192), [202](spec-remaining.md?plain=1#L202), [220](spec-remaining.md?plain=1#L220), [223](spec-remaining.md?plain=1#L223), [226](spec-remaining.md?plain=1#L226), [230](spec-remaining.md?plain=1#L230), [245](spec-remaining.md?plain=1#L245), [254](spec-remaining.md?plain=1#L254), [258](spec-remaining.md?plain=1#L258), [261](spec-remaining.md?plain=1#L261), [264](spec-remaining.md?plain=1#L264)
- `System` · `spec-system.md` · [72](spec-system.md?plain=1#L72), [75](spec-system.md?plain=1#L75)
- `Capabilities` · `spec-system.md` · [109](spec-system.md?plain=1#L109), [112](spec-system.md?plain=1#L112), [115](spec-system.md?plain=1#L115), [127](spec-system.md?plain=1#L127), [130](spec-system.md?plain=1#L130), [134](spec-system.md?plain=1#L134), [137](spec-system.md?plain=1#L137), [140](spec-system.md?plain=1#L140)
- `Multitouch` · `spec-ui.md` · [57](spec-ui.md?plain=1#L57), [61](spec-ui.md?plain=1#L61)
- `ByteArray` · `spec-utils.md` · [116](spec-utils.md?plain=1#L116), [119](spec-utils.md?plain=1#L119)
- Asset registry · `spec-utils.md` · [207](spec-utils.md?plain=1#L207), [212](spec-utils.md?plain=1#L212), [223](spec-utils.md?plain=1#L223), [238](spec-utils.md?plain=1#L238)

