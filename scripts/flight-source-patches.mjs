// The Flight pin and patch lists live with the build tooling in lime/tools/flight (flight-pin.mjs). Native patch
// paths are relative to host/.
export { flightPackageVersion, flightHxCommit, flightSourceCommit, webSourcePatches, nativeManifestPatches, nativeOverlayPatches } from '../lime/tools/flight/flight-pin.mjs';

// The flight-hx tree for the repository's own checks and builds: a flight-hx clone at the pinned tag as it is, or, for
// the flight 0.8.0 release from lib.haxe.org, lime-flight's copy of flight-hx at that tag, fetched once
// (lime/tools/flight/flight-producer.mjs)
export { flightHxTree } from './flight-hx-tree.mjs';
