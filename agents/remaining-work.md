# Remaining compatibility work

This index ranks open work after the public desktop Stage, BitmapData, TextField
and mixed-fill changes. The first group for each owner lists likely Starling
integration and AS3 regression priorities. The paired sample gate passed 22 of
22 on Flight and 17 of 22 on OpenFL 9.5.2. A local unmodified Starling 2.8 AS3
source checkout is the prerequisite for identifying measured Starling blockers.

## builder (111 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize Stage3D render targets, resource lifetime, render-state changes, texture and upload edges, and BitmapData capture.

- `Tile`, `TileContainer`, `Tileset`, and `Tilemap` · `checklist-display.md` · [332](checklist-display.md?plain=1#L332)
- `BitmapData` · `checklist-display.md` · [401](checklist-display.md?plain=1#L401)
- `SimpleButton` · `checklist-display.md` · [462](checklist-display.md?plain=1#L462)
- `Stage3D` · `spec-display3d.md` · [16](spec-display3d.md?plain=1#L16), [21](spec-display3d.md?plain=1#L21), [33](spec-display3d.md?plain=1#L33), [35](spec-display3d.md?plain=1#L35)
- `Context3D` · `spec-display3d.md` · [49](spec-display3d.md?plain=1#L49), [51](spec-display3d.md?plain=1#L51), [70](spec-display3d.md?plain=1#L70), [93](spec-display3d.md?plain=1#L93), [100](spec-display3d.md?plain=1#L100), [102](spec-display3d.md?plain=1#L102), [104](spec-display3d.md?plain=1#L104), [105](spec-display3d.md?plain=1#L105), [110](spec-display3d.md?plain=1#L110), [112](spec-display3d.md?plain=1#L112), [115](spec-display3d.md?plain=1#L115), [117](spec-display3d.md?plain=1#L117), [119](spec-display3d.md?plain=1#L119)
- Programs and buffers · `spec-display3d.md` · [136](spec-display3d.md?plain=1#L136), [137](spec-display3d.md?plain=1#L137), [140](spec-display3d.md?plain=1#L140), [145](spec-display3d.md?plain=1#L145), [153](spec-display3d.md?plain=1#L153), [155](spec-display3d.md?plain=1#L155), [157](spec-display3d.md?plain=1#L157)
- Textures · `spec-display3d.md` · [164](spec-display3d.md?plain=1#L164), [169](spec-display3d.md?plain=1#L169), [171](spec-display3d.md?plain=1#L171), [173](spec-display3d.md?plain=1#L173), [175](spec-display3d.md?plain=1#L175)
- Context3D value types · `spec-display3d.md` · [220](spec-display3d.md?plain=1#L220)

### 2. Broader parity

- `Graphics` · `checklist-display.md` · [233](checklist-display.md?plain=1#L233), [237](checklist-display.md?plain=1#L237), [240](checklist-display.md?plain=1#L240), [244](checklist-display.md?plain=1#L244), [247](checklist-display.md?plain=1#L247), [254](checklist-display.md?plain=1#L254), [258](checklist-display.md?plain=1#L258), [262](checklist-display.md?plain=1#L262), [274](checklist-display.md?plain=1#L274), [278](checklist-display.md?plain=1#L278), [289](checklist-display.md?plain=1#L289), [294](checklist-display.md?plain=1#L294), [299](checklist-display.md?plain=1#L299), [302](checklist-display.md?plain=1#L302), [306](checklist-display.md?plain=1#L306)
- `BitmapData` · `checklist-display.md` · [355](checklist-display.md?plain=1#L355), [372](checklist-display.md?plain=1#L372), [380](checklist-display.md?plain=1#L380), [383](checklist-display.md?plain=1#L383), [389](checklist-display.md?plain=1#L389), [393](checklist-display.md?plain=1#L393), [406](checklist-display.md?plain=1#L406), [414](checklist-display.md?plain=1#L414), [421](checklist-display.md?plain=1#L421)
- `SimpleButton` · `checklist-display.md` · [450](checklist-display.md?plain=1#L450)
- Renderer-owned side effects noted, not adopted · `checklist-display.md` · [483](checklist-display.md?plain=1#L483), [487](checklist-display.md?plain=1#L487), [494](checklist-display.md?plain=1#L494)
- Highest-value fixture gaps · `checklist-display.md` · [500](checklist-display.md?plain=1#L500), [504](checklist-display.md?plain=1#L504), [507](checklist-display.md?plain=1#L507)
- Display and geometry interactions · `checklist-text-and-xpkg.md` · [210](checklist-text-and-xpkg.md?plain=1#L210), [217](checklist-text-and-xpkg.md?plain=1#L217), [219](checklist-text-and-xpkg.md?plain=1#L219), [223](checklist-text-and-xpkg.md?plain=1#L223)
- Display filters and cacheAsBitmap · `checklist-text-and-xpkg.md` · [240](checklist-text-and-xpkg.md?plain=1#L240), [242](checklist-text-and-xpkg.md?plain=1#L242), [246](checklist-text-and-xpkg.md?plain=1#L246), [248](checklist-text-and-xpkg.md?plain=1#L248)
- BitmapData.draw and Bitmap display interaction · `checklist-text-and-xpkg.md` · [263](checklist-text-and-xpkg.md?plain=1#L263), [271](checklist-text-and-xpkg.md?plain=1#L271), [274](checklist-text-and-xpkg.md?plain=1#L274), [278](checklist-text-and-xpkg.md?plain=1#L278), [280](checklist-text-and-xpkg.md?plain=1#L280), [283](checklist-text-and-xpkg.md?plain=1#L283)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [301](checklist-text-and-xpkg.md?plain=1#L301), [304](checklist-text-and-xpkg.md?plain=1#L304)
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

## builder2 (93 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize touch delivery from real mouse input, hit targets, focus and keyboard cancellation, and event ordering used by the acceptance probe.

- `DisplayObject` · `checklist-display.md` · [92](checklist-display.md?plain=1#L92)
- `Stage` · `checklist-display.md` · [190](checklist-display.md?plain=1#L190), [210](checklist-display.md?plain=1#L210)
- Highest-value fixture gaps · `checklist-display.md` · [509](checklist-display.md?plain=1#L509)
- 1. EventDispatcher core · `checklist-events.md` · [120](checklist-events.md?plain=1#L120)
- 2. Mouse event dispatch · `checklist-events.md` · [155](checklist-events.md?plain=1#L155), [172](checklist-events.md?plain=1#L172), [175](checklist-events.md?plain=1#L175), [184](checklist-events.md?plain=1#L184)
- 3. Keyboard and text input dispatch · `checklist-events.md` · [201](checklist-events.md?plain=1#L201), [203](checklist-events.md?plain=1#L203), [205](checklist-events.md?plain=1#L205), [208](checklist-events.md?plain=1#L208)
- 4. Focus and tab behavior · `checklist-events.md` · [224](checklist-events.md?plain=1#L224), [230](checklist-events.md?plain=1#L230), [233](checklist-events.md?plain=1#L233), [238](checklist-events.md?plain=1#L238), [245](checklist-events.md?plain=1#L245), [249](checklist-events.md?plain=1#L249)
- 6. Display-list lifecycle events · `checklist-events.md` · [313](checklist-events.md?plain=1#L313)
- 8. Priority captures and implementation order · `checklist-events.md` · [405](checklist-events.md?plain=1#L405)

### 2. Broader parity

- `DisplayObject` · `checklist-display.md` · [26](checklist-display.md?plain=1#L26), [30](checklist-display.md?plain=1#L30), [34](checklist-display.md?plain=1#L34), [38](checklist-display.md?plain=1#L38), [44](checklist-display.md?plain=1#L44), [48](checklist-display.md?plain=1#L48), [52](checklist-display.md?plain=1#L52), [56](checklist-display.md?plain=1#L56), [58](checklist-display.md?plain=1#L58), [68](checklist-display.md?plain=1#L68), [81](checklist-display.md?plain=1#L81), [91](checklist-display.md?plain=1#L91)
- `DisplayObjectContainer` · `checklist-display.md` · [111](checklist-display.md?plain=1#L111), [116](checklist-display.md?plain=1#L116), [120](checklist-display.md?plain=1#L120), [124](checklist-display.md?plain=1#L124), [130](checklist-display.md?plain=1#L130), [133](checklist-display.md?plain=1#L133), [137](checklist-display.md?plain=1#L137)
- `Stage` · `checklist-display.md` · [151](checklist-display.md?plain=1#L151), [156](checklist-display.md?plain=1#L156), [171](checklist-display.md?plain=1#L171), [174](checklist-display.md?plain=1#L174), [177](checklist-display.md?plain=1#L177), [195](checklist-display.md?plain=1#L195), [205](checklist-display.md?plain=1#L205), [214](checklist-display.md?plain=1#L214), [217](checklist-display.md?plain=1#L217)
- Highest-value fixture gaps · `checklist-display.md` · [502](checklist-display.md?plain=1#L502)
- 1. EventDispatcher core · `checklist-events.md` · [42](checklist-events.md?plain=1#L42), [63](checklist-events.md?plain=1#L63), [106](checklist-events.md?plain=1#L106), [117](checklist-events.md?plain=1#L117)
- 5. Frame and render broadcasts · `checklist-events.md` · [261](checklist-events.md?plain=1#L261), [265](checklist-events.md?plain=1#L265), [273](checklist-events.md?plain=1#L273), [280](checklist-events.md?plain=1#L280)
- 6. Display-list lifecycle events · `checklist-events.md` · [304](checklist-events.md?plain=1#L304), [308](checklist-events.md?plain=1#L308)
- 7. Event.clone() contract · `checklist-events.md` · [328](checklist-events.md?plain=1#L328)
- 8. Priority captures and implementation order · `checklist-events.md` · [408](checklist-events.md?plain=1#L408), [410](checklist-events.md?plain=1#L410), [412](checklist-events.md?plain=1#L412)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [298](checklist-text-and-xpkg.md?plain=1#L298)
- `NativeApplication` · `spec-desktop.md` · [51](spec-desktop.md?plain=1#L51), [53](spec-desktop.md?plain=1#L53), [59](spec-desktop.md?plain=1#L59), [62](spec-desktop.md?plain=1#L62), [65](spec-desktop.md?plain=1#L65), [67](spec-desktop.md?plain=1#L67), [75](spec-desktop.md?plain=1#L75), [79](spec-desktop.md?plain=1#L79), [81](spec-desktop.md?plain=1#L81), [84](spec-desktop.md?plain=1#L84), [86](spec-desktop.md?plain=1#L86), [90](spec-desktop.md?plain=1#L90)
- `NativeWindow` · `spec-desktop.md` · [113](spec-desktop.md?plain=1#L113), [116](spec-desktop.md?plain=1#L116), [118](spec-desktop.md?plain=1#L118), [123](spec-desktop.md?plain=1#L123), [159](spec-desktop.md?plain=1#L159)
- Clipboard · `spec-desktop.md` · [201](spec-desktop.md?plain=1#L201), [206](spec-desktop.md?plain=1#L206), [216](spec-desktop.md?plain=1#L216)
- `Matrix3D` · `spec-geom.md` · [78](spec-geom.md?plain=1#L78), [87](spec-geom.md?plain=1#L87), [106](spec-geom.md?plain=1#L106), [118](spec-geom.md?plain=1#L118)
- `Transform` · `spec-geom.md` · [133](spec-geom.md?plain=1#L133)
- `openfl.external.ExternalInterface` · `spec-remaining.md` · [124](spec-remaining.md?plain=1#L124), [127](spec-remaining.md?plain=1#L127)
- `openfl.profiler.Telemetry` · `spec-remaining.md` · [374](spec-remaining.md?plain=1#L374)

## builder3 (93 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize font selection, text measurement and layout, plus asset and HTTP behavior that can affect startup.

- TextField selection, scrolling, interaction, and events · `checklist-text-and-xpkg.md` · [63](checklist-text-and-xpkg.md?plain=1#L63)
- TextFormat ranges and defaults · `checklist-text-and-xpkg.md` · [112](checklist-text-and-xpkg.md?plain=1#L112), [115](checklist-text-and-xpkg.md?plain=1#L115)
- TextEngine replacement: line construction, glyphs, and bounds · `checklist-text-and-xpkg.md` · [155](checklist-text-and-xpkg.md?plain=1#L155)
- Font registration, enumeration, and matching · `checklist-text-and-xpkg.md` · [186](checklist-text-and-xpkg.md?plain=1#L186), [190](checklist-text-and-xpkg.md?plain=1#L190)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [294](checklist-text-and-xpkg.md?plain=1#L294)
- URL requests and loading · `spec-net.md` · [79](spec-net.md?plain=1#L79)
- Asset registry · `spec-utils.md` · [274](spec-utils.md?plain=1#L274)
- Remaining public utility types · `spec-utils.md` · [360](spec-utils.md?plain=1#L360)

### 2. Broader parity

- TextField selection, scrolling, interaction, and events · `checklist-text-and-xpkg.md` · [51](checklist-text-and-xpkg.md?plain=1#L51), [76](checklist-text-and-xpkg.md?plain=1#L76), [93](checklist-text-and-xpkg.md?plain=1#L93)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [296](checklist-text-and-xpkg.md?plain=1#L296)
- Textures · `spec-display3d.md` · [180](spec-display3d.md?plain=1#L180), [182](spec-display3d.md?plain=1#L182)
- `Sound` · `spec-media.md` · [27](spec-media.md?plain=1#L27), [38](spec-media.md?plain=1#L38), [41](spec-media.md?plain=1#L41), [53](spec-media.md?plain=1#L53), [56](spec-media.md?plain=1#L56), [58](spec-media.md?plain=1#L58), [60](spec-media.md?plain=1#L60), [64](spec-media.md?plain=1#L64), [67](spec-media.md?plain=1#L67), [71](spec-media.md?plain=1#L71), [77](spec-media.md?plain=1#L77), [88](spec-media.md?plain=1#L88), [92](spec-media.md?plain=1#L92), [95](spec-media.md?plain=1#L95), [98](spec-media.md?plain=1#L98), [101](spec-media.md?plain=1#L101)
- `SoundChannel` · `spec-media.md` · [120](spec-media.md?plain=1#L120)
- `SoundMixer` · `spec-media.md` · [138](spec-media.md?plain=1#L138), [144](spec-media.md?plain=1#L144), [148](spec-media.md?plain=1#L148)
- `Video` · `spec-media.md` · [178](spec-media.md?plain=1#L178), [185](spec-media.md?plain=1#L185)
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

