// The Flight build this library targets. Apps are built against a Flight package of this version
// from flight-hx at this commit, which pins Flight at flightSourceCommit.
export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = '4718ecaf13624c75293fe1048e515ad5f6f2e3a8';
export const flightSourceCommit = '211bba2d8989660814ce28adca90117c491a2406';
// [Flight source file(s), patch path relative to host/] applied when bundling Flight's ESM sources.
export const webSourcePatches = [
  ['packages/host-web/src/webInputIngress.ts', 'patches/web-pointer-exact-position.patch'],
];
