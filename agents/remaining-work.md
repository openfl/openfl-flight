# Remaining compatibility work

This index ranks open work after the public desktop Stage, BitmapData, TextField
and mixed-fill changes. The pinned, unmodified Starling 2.8 `Demo_Web`
fails Royale compilation against both Flight and OpenFL 9.5.2. The
stock compiler reported 87 unresolved Flash definitions. The shared
resolver reduces that to two missing definitions and the signature
differences below. Linking XMLJS and CoreJS clears the XML diagnostics.
The paired gate with the resolver passed 22/23 for Flight and 17/23
for OpenFL 9.5.2. The unresolved Flash names are `flash.media.Camera`
and `flash.system.ImageDecodingPolicy`. Starling has yet to reach Chromium.
Integration owns the shared Royale gaps for global Error and ArgumentError,
RegExp return types, and the Flash-to-OpenFL compiler mapping.
Use the pinned archive and the command in the
[Royale acceptance guide](../scripts/npm/README.md) to reproduce the score.

## builder (69 items)

### 1. Starling and AS3 acceptance follow-up

Prioritize Stage3D render targets, resource lifetime, render-state changes, texture and upload edges, and BitmapData capture.

- **Starling compile blocker.** Bridge Royale's native `Vector.<Number>`
  to the AS3 signatures for `Context3D.setProgramConstantsFromVector` and
  `Matrix3D.copyRawDataTo`. Preserve data and offsets at the runtime
  boundary. Start with Starling's `MeshEffect.as` and `MatrixUtil.as`.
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

- **Starling compile blocker.** Verify the Flash behavior for
  `Stage.browserZoomFactor`, `Event.BROWSER_ZOOM_CHANGE`, and `Stage.color`
  when constructing Starling's Stage. Check the `GraphicsPath.data`
  vector returned to Starling's `Canvas.as`.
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

- **Starling compile blocker.** Verify the asset loader's
  `ImageDecodingPolicy.ON_LOAD`, `LoaderContext.imageDecodingPolicy`,
  camera types and `VideoTexture.attachCamera`, and
  `System.pauseForGCIfCollectionImminent`. The demo also reaches Royale's
  direct font-embedding restriction. Any required new OpenFL shim needs
  an API allow-list entry and a recorded Flash behavior reference.

### 2. Broader parity

- `Sound` · `spec-media.md` · [63](spec-media.md?plain=1#L63)
- `Video` · `spec-media.md` · [175](spec-media.md?plain=1#L175)
- `NetStream` · `spec-net.md` · [355](spec-net.md?plain=1#L355)
- `Accelerometer` · `spec-remaining.md` · [44](spec-remaining.md?plain=1#L44)
- `openfl.filesystem` · `spec-remaining.md` · [138](spec-remaining.md?plain=1#L138)
- Streaming music · `spec-utils.md` · [219](spec-utils.md?plain=1#L219)
- Display filters and cacheAsBitmap · `checklist-text-and-xpkg.md` · [263](checklist-text-and-xpkg.md?plain=1#L263)
- `BitmapFilter` · `spec-filters.md` · [28](spec-filters.md?plain=1#L28)
- `BevelFilter` · `spec-filters.md` · [46](spec-filters.md?plain=1#L46), [47](spec-filters.md?plain=1#L47)
- `BlurFilter` · `spec-filters.md` · [58](spec-filters.md?plain=1#L58), [66](spec-filters.md?plain=1#L66)
- `ConvolutionFilter` · `spec-filters.md` · [98](spec-filters.md?plain=1#L98), [100](spec-filters.md?plain=1#L100)
- `DisplacementMapFilter` · `spec-filters.md` · [112](spec-filters.md?plain=1#L112), [115](spec-filters.md?plain=1#L115)
- `DropShadowFilter` · `spec-filters.md` · [121](spec-filters.md?plain=1#L121), [127](spec-filters.md?plain=1#L127), [128](spec-filters.md?plain=1#L128), [132](spec-filters.md?plain=1#L132)
- `GlowFilter` · `spec-filters.md` · [145](spec-filters.md?plain=1#L145), [146](spec-filters.md?plain=1#L146), [150](spec-filters.md?plain=1#L150)
- `ShaderFilter` · `spec-filters.md` · [169](spec-filters.md?plain=1#L169), [176](spec-filters.md?plain=1#L176)

