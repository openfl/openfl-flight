// The Flight build this library targets. Apps are built against a Flight package of this version
// from flight-hx at this commit, which pins Flight at flightSourceCommit.
export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = '9260bd3d08d4b0423595d8bf9169e7e3fd720a79';
export const flightSourceCommit = '5b2a561c5ce5b31dd3b176a5ab6b5e246d9cf603';
// [Flight source file(s), patch path relative to lime/] applied when bundling Flight's ESM sources.
export const webSourcePatches = [];
// Flight patches the desktop build applies, relative to lime/: [patch, path in Flight-hx's patch manifest], then the
// patches appended to the generated overlay patch.
export const nativeManifestPatches = [
  ['native/flight/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];
export const nativeOverlayPatches = [
  'native/flight/desktop-window/sdl-gl-context-sharing.patch',
];
