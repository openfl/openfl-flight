import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { withClosureBinding } from './flight-esm-runtime.mjs';

const [entry, output] = process.argv.slice(2).map(filename => path.resolve(filename));
if (!entry || !output) throw new Error("Pass the generated Haxe source and bundled module paths");
if (!process.env.FLIGHT_HX_ROOT) throw new Error('Set FLIGHT_HX_ROOT to your clean, pinned Flight-hx checkout');
const flight = path.resolve(process.env.FLIGHT_HX_ROOT);
const head = spawnSync('git', ['rev-parse', 'HEAD'], { cwd: flight, encoding: 'utf8' });
const status = spawnSync('git', ['status', '--porcelain'], { cwd: flight, encoding: 'utf8' });
const expected = 'b3a8d979db12cfc592d23488f2b74899c5e3ede9';
if (head.status !== 0 || head.stdout.trim() !== expected || status.status !== 0 || status.stdout.trim()) {
  throw new Error(`Use a clean Flight-hx checkout at ${expected}`);
}
const { bundleFlightJs } = await import(pathToFileURL(path.join(flight, 'tools/esm/bundle.mjs')));
const temporary = mkdtempSync(path.join(path.dirname(output), '.flight-bundle-'));
try {
  writeFileSync(entry, withClosureBinding(readFileSync(entry, 'utf8')));
  const bundle = path.join(temporary, path.basename(output));
  const metafile = await bundleFlightJs({ entry, outfile: bundle, platform: 'browser' });
  renameSync(bundle, output);
  writeFileSync(output + '.flight-meta.json', JSON.stringify({ flightHx: expected, metafile }, null, 2) + '\n');
} finally {
  rmSync(temporary, { recursive: true, force: true });
}
