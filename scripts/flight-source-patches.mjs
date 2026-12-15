export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = '1c0a5ae0fc1c39899fc8d2ed688e2146cf915347';
export const flightSourceCommit = 'edba4918294319709a8d6307ba14663227490ab4';
export const webSourcePatches = [
  [['packages/textlayout/src/textLayout.ts', 'packages/textformat/src/textFormat.ts'], 'scripts/flight-wrap-web.patch'],
  [['packages/textlayout/src/textLayoutGroup.ts', 'packages/textlayout/src/contract.ts'], 'scripts/flight-text-group-spacing-web.patch'],
  [['packages/compression/src/deflate.ts', 'packages/compression/src/types.ts'], 'scripts/flight-zlib-stream-web.patch'],
  ['packages/effects-wgpu/src/wgpuConvolutionEffect.ts', 'scripts/flight-wgpu-convolution-web.patch'],
  ['packages/effects-gl/src/glConvolutionEffect.ts', 'scripts/flight-gl-convolution-size-web.patch'],
];

export const nativeManifestPatches = [
  ['native/desktop-gamepad/flight-service-event-pump.patch', 'patches/flight/openfl-sdl-service-event-pump.patch'],
  ['native/desktop-audio-samples/flight-sample-streams.patch', 'patches/flight/openfl-audio-sample-streams.patch'],
  ['native/desktop-filters/wgpu-backdrop-pass.patch', 'patches/flight/openfl-desktop-wgpu-backdrop-pass.patch'],
  ['native/desktop-text/flight-wrap.patch', 'patches/flight/openfl-text-wrap.patch'],
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
  ['native/desktop-scene/bindgen-native-host-types.patch', 'patches/flight/bindgen-native-host-types.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-bitmap/wgpu-bitmap-upload.patch',
  'native/desktop-text/short-text-runs.patch',
  'native/compression/flight-zlib-stream.patch',
  'shared/native/process/flight-shell-process.patch',
  'native/desktop-graphics/scale9-shape-raster.patch',
  'native/desktop-input/sdl-touch-pointer.patch',
  'native/desktop-input/lime-touch-metadata.patch',
  'native/desktop-display/video-subsystem-lease.patch',
  'native/desktop-window/window-controls.patch',
  'native/desktop-window/winit-relative-mouse.patch',
  'native/desktop-window/winit-x11-notices.patch',
  'native/desktop-window/winit-presented-readback.patch',
  'native/desktop-window/sdl-context-loss.patch',
  'native/desktop-stage3d-wgpu/wgpu-frame-prefix.patch',
  'native/desktop-filters/wgpu-convolution-alpha.patch',
  'native/desktop-filters/wgpu-convolution-kernel-texture.patch',
  'native/desktop-filters/gl-convolution-size.patch',
];
