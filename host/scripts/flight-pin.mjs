// The Flight build this library targets. Apps are built against a Flight package of this version
// from flight-hx at this commit, which pins Flight at flightSourceCommit.
export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = '5cc4ac98fdaec43521a7d6356a636be06a24d008';
export const flightSourceCommit = 'bb3653c74f6680005e2edc0a54ca7b07c8f395ed';
// [Flight source file(s), patch path relative to host/] applied when bundling Flight's ESM sources.
export const webSourcePatches = [
  ['packages/host-web/src/webInputIngress.ts', 'patches/web-pointer-exact-position.patch'],
];
