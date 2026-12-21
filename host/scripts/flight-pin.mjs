// The Flight build this library targets. Apps are built against a Flight package of this version
// from flight-hx at this commit, which pins Flight at flightSourceCommit.
export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = '9f8331448a79b47e4a2ecb3016547a5742dd1c6f';
export const flightSourceCommit = '4c413c7db2a10813389f2cf8b7d5f6fa4582c7f3';
// [Flight source file(s), patch path relative to host/] applied when bundling Flight's ESM sources.
export const webSourcePatches = [
  ['packages/host-web/src/webInputIngress.ts', 'patches/web-pointer-exact-position.patch'],
];
