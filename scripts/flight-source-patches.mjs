export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = 'e6e8aedbc6afab2a6fe4b6b54339c1c73adf9cb1';
export const flightSourceCommit = 'bc25c07abee433ae221c1a3b3c275d4acdb2debc';
export const webSourcePatches = [
];

export const nativeManifestPatches = [
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-display/sdl-allow-screensaver.patch',
  'native/desktop-window/winit-x11-notices.patch',
];
