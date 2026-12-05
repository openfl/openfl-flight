export const flightHxCommit = 'b3a8d979db12cfc592d23488f2b74899c5e3ede9';
export const flightSourceCommit = '6a8cec10890408e9b494b6c53bd2471a6b0433a0';
export const webSourcePatches = [
  ['packages/textlayout/src/textLayout.ts', 'scripts/flight-wrap-web.patch'],
  ['packages/render/src/renderAppearance.ts', 'scripts/flight-blend-web.patch'],
  ['packages/render/src/enableColorAdjustments.ts', 'scripts/flight-color-web.patch'],
  ['packages/scene2d-gl/src/glCache.ts', 'scripts/flight-cache-stencil-web.patch'],
  ['packages/scene2d-gl/src/glClip.ts', 'scripts/flight-cache-clip-web.patch'],
  ['packages/scene2d-gl/src/glNode2D.ts', 'scripts/flight-render-pass-cleanup-web.patch'],
  ['packages/scene2d-gl/src/glColorAdjustmentMaterialFeature.ts', 'scripts/flight-solid-mesh-web.patch'],
  ['packages/scene2d-gl/src/glRichText.ts', 'scripts/flight-text-sampling-web.patch'],
  ['packages/scene2d-gl/src/glRasterShapeRenderer.ts', 'scripts/flight-atlas-quad-raster-web.patch'],
  ['packages/shape/src/scale9ShapeCommands.ts', 'scripts/flight-scale9-path-web.patch'],
  ['packages/scene2d-canvas/src/canvasFillPattern.ts', 'scripts/flight-gradient-spread-web.patch'],
  ['packages/shape/src/shapeFill.ts', 'scripts/flight-shape-triangles-web.patch'],
  ['packages/shape/src/registerDefaultShapeBoundsCommands.ts', 'scripts/flight-shape-triangle-bounds-web.patch'],
  ['packages/scene2d-canvas/src/canvasShapeCommands.ts', 'scripts/flight-canvas-triangles-web.patch'],
  ['packages/effects-gl/src/glCustomShaderEffect.ts', 'scripts/flight-shader-filter-inputs-web.patch'],
  ['packages/compression/src/deflate.ts', 'scripts/flight-zlib-stream-web.patch'],
];

export const nativeManifestPatches = [
  ['native/desktop-audio-samples/flight-sample-streams.patch', 'patches/flight/openfl-audio-sample-streams.patch'],
  ['native/desktop-filters/gl-cache-color.patch', 'patches/flight/openfl-desktop-cache-color.patch'],
  ['native/desktop-filters/cache-clip.patch', 'patches/flight/openfl-desktop-cache-clip.patch'],
  ['native/desktop-filters/inherited-appearance.patch', 'patches/flight/openfl-desktop-inherited-appearance.patch'],
  ['native/desktop-graphics/gl-vector-clip.patch', 'patches/flight/openfl-desktop-gl-vector-clip.patch'],
  ['native/desktop-graphics/solid-mesh-color.patch', 'patches/flight/openfl-desktop-solid-mesh-color.patch'],
  ['native/desktop-graphics/wgpu-shape-mesh-slots.patch', 'patches/flight/openfl-wgpu-shape-mesh-slots.patch'],
  ['native/desktop-keyboard/winit-focus-keys.patch', 'patches/flight/openfl-winit-focus-keys.patch'],
  ['native/desktop-text/flight-wrap.patch', 'patches/flight/openfl-text-wrap.patch'],
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
  ['native/desktop-window/fullscreen-state.patch', 'patches/flight/openfl-desktop-fullscreen-state.patch'],
  ['native/desktop-window/winit-system-cursor.patch', 'patches/flight/openfl-desktop-winit-system-cursor.patch'],
  ['native/desktop-input/host-pointer-leave.patch', 'patches/flight/openfl-desktop-pointer-leave.patch'],
  ['native/desktop-filters/wgpu-glsl.patch', 'patches/flight/openfl-desktop-wgpu-glsl.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-audio/flight-device-suspend.patch',
  'native/compression/flight-zlib-stream.patch',
  'native/desktop-tiles/wgpu-subtract.patch',
  'native/desktop-graphics/shape-command-numbers.patch',
  'native/desktop-graphics/shape-triangles.patch',
  'native/desktop-graphics/closed-rectangles.patch',
  'native/desktop-graphics/scale9-shape-raster.patch',
  'native/desktop-graphics/gl-quad-precision.patch',
  'native/desktop-input/sdl-touch-pointer.patch',
  'native/desktop-input/lime-touch-metadata.patch',
  'native/desktop-window/sdl-close-requests.patch',
  'native/desktop-window/winit-surface-alpha.patch',
  'native/desktop-window/winit-reuse-event-loop.patch',
  'native/desktop-window/multiple-native-windows.patch',
];
