// The Flight build this library targets. Apps are built against a Flight package of this version
// from flight-hx at this commit, which pins Flight at flightSourceCommit.
export const flightPackageVersion = '0.8.0';
export const flightHxCommit = '9c79f1b1b3b92fa1e8b5325ff4e27898ade3fd66';
export const flightSourceCommit = '5b2a561c5ce5b31dd3b176a5ab6b5e246d9cf603';
// [Flight source file(s), patch path relative to lime/] applied when bundling Flight's ESM sources.
export const webSourcePatches = [
  [['packages/render-gl/src/glTextureUpload.ts'], 'native/flight/gl-data-upload/unpack-premultiply-reset.patch'],
];
// Flight patches the desktop build applies, relative to lime/: [patch, path in Flight-hx's patch manifest], then the
// patches appended to the generated overlay patch.
export const nativeManifestPatches = [
  ['native/flight/desktop-text-canvas/flight-canvas.patch', 'patches/flight/openfl-desktop-text-canvas.patch'],
];
export const nativeOverlayPatches = [
  'native/flight/desktop-window/sdl-gl-context-sharing.patch',
];
