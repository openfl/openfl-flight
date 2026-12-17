export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = 'a735a08d34ae062243ee2d3973ea16606d97aebd';
export const flightSourceCommit = '6b9d68927289955e5e23ca2e0dafbd9d71c75587';
export const webSourcePatches = [
];

export const nativeManifestPatches = [
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-window/winit-x11-notices.patch',
];
