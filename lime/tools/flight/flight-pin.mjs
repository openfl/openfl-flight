// The Flight build this library targets. Apps are built against a Flight package of this version
// from flight-hx at this commit, which pins Flight at flightSourceCommit.
export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = '211d540c28db787a3e7c520ce5694de3e9199104';
export const flightSourceCommit = 'd3f6ae64448130d0ea0fd71187376c127b6f5fd6';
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
