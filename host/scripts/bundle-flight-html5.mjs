import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { withHaxeRuntime } from './flight-esm-runtime.mjs';
import { createOpenflFlightBundler } from './flight-web-bundle.mjs';
import { flightHxCommit as expected } from './flight-source-patches.mjs';

const [entry, output] = process.argv.slice(2).map(filename => path.resolve(filename));
if (!entry || !output) throw new Error("Pass the generated Haxe source and bundled module paths");
if (!process.env.FLIGHT_HX_ROOT) throw new Error('Set FLIGHT_HX_ROOT to your clean, pinned Flight-hx checkout');
const flight = path.resolve(process.env.FLIGHT_HX_ROOT);
const head = spawnSync('git', ['rev-parse', 'HEAD'], { cwd: flight, encoding: 'utf8' });
const status = spawnSync('git', ['status', '--porcelain'], { cwd: flight, encoding: 'utf8' });
if (head.status !== 0 || head.stdout.trim() !== expected || status.status !== 0 || status.stdout.trim()) {
  throw new Error(`Use a clean Flight-hx checkout at ${expected}`);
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
