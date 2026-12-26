import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { withHaxeRuntime } from './flight-esm-runtime.mjs';
import { createOpenflFlightBundler } from './flight-web-bundle.mjs';
import { flightHxCommit as expected } from './flight-pin.mjs';

const [entry, output] = process.argv.slice(2).map(filename => path.resolve(filename));
if (!entry || !output) throw new Error("Pass the generated Haxe source and bundled module paths");
// The Flight-hx clone: FLIGHT_HX_ROOT, or the registered flight haxelib, which is that clone
const flight = path.resolve(process.env.FLIGHT_HX_ROOT ?? registeredFlight());
const head = spawnSync('git', ['rev-parse', 'HEAD'], { cwd: flight, encoding: 'utf8' });
const status = spawnSync('git', ['status', '--porcelain'], { cwd: flight, encoding: 'utf8' });
if (head.status !== 0) throw new Error(`${flight} is not a Flight-hx clone: register one with haxelib dev flight <flight-hx clone>, or set FLIGHT_HX_ROOT`);
if (head.stdout.trim() !== expected) {
  throw new Error(`The Flight-hx clone ${flight} is at ${head.stdout.trim()}; openfl-flight needs ${expected}. ` +
    `Run git -C ${flight} checkout ${expected}, then npm ci and npm run rehydrate there.`);
}
if (status.status !== 0 || status.stdout.trim()) throw new Error(`The Flight-hx clone ${flight} has local changes; the build needs it clean at ${expected}`);
const bundleFlightJs = await createOpenflFlightBundler(flight);
const temporary = mkdtempSync(path.join(path.dirname(output), '.flight-bundle-'));
try {
  writeFileSync(entry, withHaxeRuntime(readFileSync(entry, 'utf8')));
  const bundle = path.join(temporary, path.basename(output));
  const metafile = await bundleFlightJs({ entry, outfile: bundle, platform: 'browser' });
  renameSync(bundle, output);
  writeFileSync(output + '.flight-meta.json', JSON.stringify({ flightHx: expected, metafile }, null, 2) + '\n');
} finally {
  rmSync(temporary, { recursive: true, force: true });
}

function registeredFlight() {
  const result = spawnSync('haxelib', ['libpath', 'flight'], { encoding: 'utf8' });
  if (result.status !== 0 || !result.stdout.trim()) throw new Error('Register the Flight-hx clone with haxelib dev flight <flight-hx clone>, or set FLIGHT_HX_ROOT');
  return result.stdout.trim();
}
