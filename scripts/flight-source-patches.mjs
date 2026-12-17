export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = '1c06696f5de177851a3d356de94ec27479f9687b';
export const flightSourceCommit = '97fe0b0fb3a5c20f167745b4a29a28e272dda1c9';
export const webSourcePatches = [
];

export const nativeManifestPatches = [
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-window/winit-x11-notices.patch',
];
