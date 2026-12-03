# Remaining compatibility work

This index ranks open work after the public desktop Stage, BitmapData, TextField
and mixed-fill changes. The first group for each owner lists likely Starling
integration and AS3 regression priorities. The paired sample gate passed 22 of
22 on Flight and 17 of 22 on OpenFL 9.5.2. A local unmodified Starling 2.8 AS3
source checkout is the prerequisite for identifying measured Starling blockers.

## builder (98 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize Stage3D render targets, resource lifetime, render-state changes, texture and upload edges, and BitmapData capture.

- `Tile`, `TileContainer`, `Tileset`, and `Tilemap` · `checklist-display.md` · [342](checklist-display.md?plain=1#L342)
- `BitmapData` · `checklist-display.md` · [411](checklist-display.md?plain=1#L411)
- `SimpleButton` · `checklist-display.md` · [472](checklist-display.md?plain=1#L472)
- `Stage3D` · `spec-display3d.md` · [21](spec-display3d.md?plain=1#L21), [33](spec-display3d.md?plain=1#L33)
- `Context3D` · `spec-display3d.md` · [56](spec-display3d.md?plain=1#L56), [78](spec-display3d.md?plain=1#L78), [101](spec-display3d.md?plain=1#L101), [108](spec-display3d.md?plain=1#L108), [110](spec-display3d.md?plain=1#L110), [112](spec-display3d.md?plain=1#L112), [113](spec-display3d.md?plain=1#L113), [130](spec-display3d.md?plain=1#L130), [132](spec-display3d.md?plain=1#L132), [134](spec-display3d.md?plain=1#L134)
- Programs and buffers · `spec-display3d.md` · [151](spec-display3d.md?plain=1#L151), [152](spec-display3d.md?plain=1#L152), [155](spec-display3d.md?plain=1#L155), [160](spec-display3d.md?plain=1#L160), [168](spec-display3d.md?plain=1#L168), [170](spec-display3d.md?plain=1#L170), [172](spec-display3d.md?plain=1#L172)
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
- Display filters and cacheAsBitmap · `checklist-text-and-xpkg.md` · [263](checklist-text-and-xpkg.md?plain=1#L263)
- BitmapData.draw and Bitmap display interaction · `checklist-text-and-xpkg.md` · [276](checklist-text-and-xpkg.md?plain=1#L276), [284](checklist-text-and-xpkg.md?plain=1#L284), [287](checklist-text-and-xpkg.md?plain=1#L287), [291](checklist-text-and-xpkg.md?plain=1#L291), [293](checklist-text-and-xpkg.md?plain=1#L293), [296](checklist-text-and-xpkg.md?plain=1#L296)
- Highest-value follow-up coverage · `checklist-text-and-xpkg.md` · [319](checklist-text-and-xpkg.md?plain=1#L319), [322](checklist-text-and-xpkg.md?plain=1#L322)
- `BitmapFilter` · `spec-filters.md` · [28](spec-filters.md?plain=1#L28), [35](spec-filters.md?plain=1#L35)
- `BevelFilter` · `spec-filters.md` · [46](spec-filters.md?plain=1#L46), [47](spec-filters.md?plain=1#L47), [51](spec-filters.md?plain=1#L51)
- `BlurFilter` · `spec-filters.md` · [58](spec-filters.md?plain=1#L58), [62](spec-filters.md?plain=1#L62), [66](spec-filters.md?plain=1#L66)
- `ColorMatrixFilter` · `spec-filters.md` · [80](spec-filters.md?plain=1#L80), [85](spec-filters.md?plain=1#L85)
- `ConvolutionFilter` · `spec-filters.md` · [98](spec-filters.md?plain=1#L98), [100](spec-filters.md?plain=1#L100)
- `DisplacementMapFilter` · `spec-filters.md` · [112](spec-filters.md?plain=1#L112), [115](spec-filters.md?plain=1#L115)
- `DropShadowFilter` · `spec-filters.md` · [121](spec-filters.md?plain=1#L121), [127](spec-filters.md?plain=1#L127), [128](spec-filters.md?plain=1#L128), [132](spec-filters.md?plain=1#L132), [135](spec-filters.md?plain=1#L135)
- `GlowFilter` · `spec-filters.md` · [145](spec-filters.md?plain=1#L145), [146](spec-filters.md?plain=1#L146), [150](spec-filters.md?plain=1#L150), [154](spec-filters.md?plain=1#L154)
- `ShaderFilter` · `spec-filters.md` · [169](spec-filters.md?plain=1#L169), [176](spec-filters.md?plain=1#L176)

## builder2 (13 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize touch delivery from real mouse input, hit targets, focus and keyboard cancellation, and event ordering used by the acceptance probe.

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
- `openfl.profiler.Telemetry` · `spec-remaining.md` · [373](spec-remaining.md?plain=1#L373)

## builder3 (56 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize font selection, text measurement and layout, plus asset and HTTP behavior that can affect startup.


### 2. Broader parity

- `Sound` · `spec-media.md` · [63](spec-media.md?plain=1#L63)
- `Video` · `spec-media.md` · [175](spec-media.md?plain=1#L175), [182](spec-media.md?plain=1#L182)
- URL requests and loading · `spec-net.md` · [43](spec-net.md?plain=1#L43), [101](spec-net.md?plain=1#L101), [119](spec-net.md?plain=1#L119)
- Stream and datagram sockets · `spec-net.md` · [175](spec-net.md?plain=1#L175), [190](spec-net.md?plain=1#L190), [195](spec-net.md?plain=1#L195)
- Local files · `spec-net.md` · [282](spec-net.md?plain=1#L282)
- `NetConnection`, `NetStream`, and companions · `spec-net.md` · [352](spec-net.md?plain=1#L352), [375](spec-net.md?plain=1#L375)
- `openfl.sensors` · `spec-remaining.md` · [44](spec-remaining.md?plain=1#L44), [67](spec-remaining.md?plain=1#L67), [72](spec-remaining.md?plain=1#L72), [83](spec-remaining.md?plain=1#L83), [87](spec-remaining.md?plain=1#L87), [90](spec-remaining.md?plain=1#L90), [94](spec-remaining.md?plain=1#L94)
- `openfl.printing` · `spec-remaining.md` · [109](spec-remaining.md?plain=1#L109), [111](spec-remaining.md?plain=1#L111), [115](spec-remaining.md?plain=1#L115)
- `openfl.filesystem` · `spec-remaining.md` · [152](spec-remaining.md?plain=1#L152), [157](spec-remaining.md?plain=1#L157), [163](spec-remaining.md?plain=1#L163), [168](spec-remaining.md?plain=1#L168), [173](spec-remaining.md?plain=1#L173), [177](spec-remaining.md?plain=1#L177), [189](spec-remaining.md?plain=1#L189), [191](spec-remaining.md?plain=1#L191), [201](spec-remaining.md?plain=1#L201), [219](spec-remaining.md?plain=1#L219), [222](spec-remaining.md?plain=1#L222), [225](spec-remaining.md?plain=1#L225), [229](spec-remaining.md?plain=1#L229), [244](spec-remaining.md?plain=1#L244), [253](spec-remaining.md?plain=1#L253), [257](spec-remaining.md?plain=1#L257), [260](spec-remaining.md?plain=1#L260), [263](spec-remaining.md?plain=1#L263)
- `System` · `spec-system.md` · [72](spec-system.md?plain=1#L72), [75](spec-system.md?plain=1#L75)
- `Capabilities` · `spec-system.md` · [109](spec-system.md?plain=1#L109), [127](spec-system.md?plain=1#L127), [130](spec-system.md?plain=1#L130), [134](spec-system.md?plain=1#L134), [137](spec-system.md?plain=1#L137), [140](spec-system.md?plain=1#L140)
- `Multitouch` · `spec-ui.md` · [57](spec-ui.md?plain=1#L57), [61](spec-ui.md?plain=1#L61)
- `ByteArray` · `spec-utils.md` · [116](spec-utils.md?plain=1#L116), [119](spec-utils.md?plain=1#L119)
- Asset registry · `spec-utils.md` · [207](spec-utils.md?plain=1#L207), [212](spec-utils.md?plain=1#L212), [223](spec-utils.md?plain=1#L223), [238](spec-utils.md?plain=1#L238)

