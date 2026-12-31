import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { withHaxeRuntime } from './flight-esm-runtime.mjs';
import { createOpenflFlightBundler } from './flight-web-bundle.mjs';
import { flightHxCommit as expected } from './flight-pin.mjs';
import { flightProducer } from './flight-producer.mjs';

const [entry, output] = process.argv.slice(2).map(filename => path.resolve(filename));
if (!entry || !output) throw new Error("Pass the generated Haxe source and bundled module paths");
// The registered flight haxelib (or FLIGHT_HX_ROOT): a flight 0.8.0 release, whose flight-hx tools and Flight source
// lime-flight fetches into its cache once, or a flight-hx clone at the 0.8.0 tag, used as it is (flight-producer.mjs)
const registered = path.resolve(process.env.FLIGHT_HX_ROOT ?? registeredFlight());
const flight = flightProducer(registered, { fetch: true, web: true, rebuildCommand: 'lime build html5' });
if (flight === registered) {
  const status = spawnSync('git', ['status', '--porcelain'], { cwd: flight, encoding: 'utf8' });
  if (status.status !== 0 || status.stdout.trim()) throw new Error(`The Flight-hx clone ${flight} has local changes; the build needs it clean at ${expected}`);
}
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
