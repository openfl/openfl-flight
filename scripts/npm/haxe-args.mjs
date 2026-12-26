// The Haxe class paths and defines the npm package compiles with: openfl, its lime-flight dependency (which holds the
// Flight host layer), and Flight-hx's ESM bindings. scripts/npm/build.mjs and scripts/npm/check-haxe.mjs share them, so
// the check compiles exactly what the package build compiles.
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { flightPackageVersion } from '../flight-source-patches.mjs';

export const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');

export function npmHaxeArgs(flight, classPaths = []) {
  return [
    '-cp', path.join(root, 'openfl/src'), '-cp', path.join(root, 'lime/src'), ...classPaths.flatMap(directory => ['-cp', directory]),
    '-cp', path.join(flight, 'lib'), '--macro', 'flight_hx.Package.configure()',
    '-D', `flight=${flightPackageVersion}`, '-D', 'flight_esm', '-D', 'openfl=9.5.2', '-D', 'openfljs', '-D', 'html5',
    '--macro', 'openfl.utils._internal.ExtraParamsMacro.configureFlightWeb()',
  ];
}
