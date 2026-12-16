export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = 'da77c07e6565b17f327c451716366c66999bc5ba';
export const flightSourceCommit = 'afc19e5d9be897251a0e9109de7099e564c1a611';
export const webSourcePatches = [
];

export const nativeManifestPatches = [
  ['native/desktop-scene/bindgen-typed-host-carriers.patch', 'patches/flight/bindgen-typed-host-carriers.patch'],
  ['native/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];

export const nativeOverlayPatches = [
  'native/desktop-display/sdl-allow-screensaver.patch',
  'native/desktop-window/winit-x11-notices.patch',
];
