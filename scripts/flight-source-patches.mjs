export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = '032405e826e00fed4d0e541b9c6bdd4d354d4b4b';
export const flightSourceCommit = 'd1878d01d0026862e5e41efcb1c0e3c0ae865533';
export const webSourcePatches = [
  [['packages/textlayout/src/textLayout.ts', 'packages/textformat/src/textFormat.ts'], 'scripts/flight-wrap-web.patch'],
  [['packages/textlayout/src/textLayoutGroup.ts', 'packages/textlayout/src/contract.ts'], 'scripts/flight-text-group-spacing-web.patch'],
  ['packages/scene2d-canvas/src/canvasRichText.ts', 'scripts/flight-text-canvas-spacing-web.patch'],
  ['packages/scene2d-wgpu/src/wgpuRichText.ts', 'scripts/flight-text-wgpu-spacing-web.patch'],
  ['packages/scene2d-dom/src/domRichText.ts', 'scripts/flight-text-dom-spacing-web.patch'],
  ['packages/render/src/renderProxyAdapter.ts', 'scripts/flight-render-proxy-kind-web.patch'],
  ['packages/scene2d-gl/src/glClip.ts', 'scripts/flight-cache-clip-web.patch'],
  ['packages/scene2d-gl/src/glNode2D.ts', 'scripts/flight-render-pass-cleanup-web.patch'],
  [['packages/scene2d-gl/src/glRichText.ts', 'packages/text/src/types.ts'], 'scripts/flight-text-sampling-web.patch'],
  [['packages/scene2d-gl/src/glRasterShapeRenderer.ts', 'packages/shape/src/types/Shape.ts'], 'scripts/flight-atlas-quad-raster-web.patch'],
  ['packages/compression/src/deflate.ts', 'scripts/flight-zlib-stream-web.patch'],
];

export const nativeManifestPatches = [
  ['native/desktop-gamepad/flight-service-event-pump.patch', 'patches/flight/openfl-sdl-service-event-pump.patch'],
  ['native/desktop-audio-samples/flight-sample-streams.patch', 'patches/flight/openfl-audio-sample-streams.patch'],
  ['native/desktop-audio/flight-mp3-dev-profile.patch', 'patches/flight/openfl-mp3-dev-profile.patch'],
  ['native/desktop-text/flight-text-dev-profile.patch', 'patches/flight/openfl-text-dev-profile.patch'],
  ['native/desktop-bitmap/flight-bitmap-dev-profile.patch', 'patches/flight/openfl-bitmap-dev-profile.patch'],
  ['native/desktop-filters/gl-cache-color.patch', 'patches/flight/openfl-desktop-cache-color.patch'],
  ['native/desktop-filters/cache-clip.patch', 'patches/flight/openfl-desktop-cache-clip.patch'],
  ['native/desktop-filters/wgpu-backdrop-pass.patch', 'patches/flight/openfl-desktop-wgpu-backdrop-pass.patch'],
  ['native/desktop-graphics/gl-vector-clip.patch', 'patches/flight/openfl-desktop-gl-vector-clip.patch'],
  ['native/desktop-text/flight-wrap.patch', 'patches/flight/openfl-text-wrap.patch'],
  ['native/desktop-text/system-font-style.patch', 'patches/flight/openfl-system-font-style.patch'],
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
  ['native/desktop-filters/wgpu-glsl.patch', 'patches/flight/openfl-desktop-wgpu-glsl.patch'],
  ['native/desktop-stage3d-wgpu/wgpu-mipmap-layers.patch', 'patches/flight/wgpu-mipmap-layers.patch'],
  ['native/desktop-stage3d-wgpu/wgpu-compressed-copy-extent.patch', 'patches/flight/wgpu-compressed-copy-extent.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-bitmap/packed-region-rows.patch',
  'native/desktop-bitmap/wgpu-bitmap-upload.patch',
  'native/desktop-text/short-text-runs.patch',
  'native/compression/flight-zlib-stream.patch',
  'shared/native/process/flight-shell-process.patch',
  'native/desktop-graphics/shape-command-numbers.patch',
  'native/desktop-graphics/scale9-shape-raster.patch',
  'native/desktop-input/sdl-touch-pointer.patch',
  'native/desktop-input/lime-touch-metadata.patch',
  'native/desktop-window/sdl-close-requests.patch',
  'native/desktop-window/winit-reuse-event-loop.patch',
  'native/desktop-window/multiple-native-windows.patch',
  'native/desktop-input/host-pointer-leave.patch',
  'native/desktop-window/window-controls.patch',
  'native/desktop-window/window-notifications.patch',
  'native/desktop-display/video-subsystem-lease.patch',
  'native/desktop-window/winit-relative-mouse.patch',
  'native/desktop-window/winit-x11-notices.patch',
  'native/desktop-window/winit-presented-readback.patch',
  'native/desktop-window/sdl-context-loss.patch',
  'native/desktop-stage3d-wgpu/wgpu-frame-prefix.patch',
];
