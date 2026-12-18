export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = 'a659a6e6ccdf2f8c9112e15e43dcb0f8de7b9a7e';
export const flightSourceCommit = '29972c0c719f6bbd7fb211d4d73f637a16d21c18';
export const webSourcePatches = [
];

export const nativeManifestPatches = [
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-window/winit-x11-notices.patch',
  'native/desktop-window/winit-focus-request.patch',
  'native/desktop-stage3d-wgpu/wgpu-compressed-edge-blocks.patch',
];
