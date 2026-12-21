// The Flight build this library targets. Apps are built against a Flight package of this version
// from flight-hx at this commit, which pins Flight at flightSourceCommit.
export const flightPackageVersion = '0.8.0-alpha.1';
export const flightHxCommit = 'dfbafe0ac828c72296f693e3b1e335cae9877007';
export const flightSourceCommit = '524eb19652bdd9b8808b6df1a0ed1f33b0054c7b';
// [Flight source file(s), patch path relative to host/] applied when bundling Flight's ESM sources.
export const webSourcePatches = [
];
