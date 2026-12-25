// The Flight pin and patch lists live with the build tooling in host/ (host/scripts/flight-pin.mjs). Native patch
// paths are relative to host/.
export { flightPackageVersion, flightHxCommit, flightSourceCommit, webSourcePatches, nativeManifestPatches, nativeOverlayPatches } from '../host/scripts/flight-pin.mjs';
