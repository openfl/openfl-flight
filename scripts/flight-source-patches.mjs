// The Flight pin lives with the app build tooling in host/; development patch lists live here.
export { flightPackageVersion, flightHxCommit, flightSourceCommit, webSourcePatches } from '../host/scripts/flight-pin.mjs';

export const nativeManifestPatches = [
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-window/winit-x11-notices.patch',
  'native/desktop-window/winit-focus-request.patch',
  'native/desktop-stage3d-wgpu/wgpu-compressed-edge-blocks.patch',
];
