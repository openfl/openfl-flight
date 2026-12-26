// Compiles the npm package's Haxe entry (OpenFLNpm) with the package build's own class paths and defines, without the
// OpenFL 9.5.2 npm reference the full build reads its module list from. The gate runs it on every machine, so a change
// that breaks the npm route's Haxe side fails there even where the reference, Royale and the AS3 checks are not set up.
// Usage: node scripts/npm/check-haxe.mjs <Flight-hx checkout>
import { spawnSync } from 'node:child_process';
import { mkdtempSync, rmSync, statSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { npmHaxeArgs, root } from './haxe-args.mjs';

const [flightArg] = process.argv.slice(2);
if (!flightArg) throw new Error('Usage: node scripts/npm/check-haxe.mjs <Flight-hx checkout>');
const directory = mkdtempSync(path.join(os.tmpdir(), 'openfl-npm-haxe-'));
try {
  // The package build writes the owned-export table per runtime; an empty one types the same entry
  writeFileSync(path.join(directory, 'NpmOwned.hx'), 'class NpmOwned {\n  public static function add(api:Dynamic):Dynamic return api;\n}\n');
  const output = path.join(directory, 'openfl.js');
  const result = spawnSync(process.env.HAXE_COMMAND ?? 'haxe', [
    ...npmHaxeArgs(path.resolve(flightArg), [path.join(root, 'scripts/npm'), directory]),
    '-D', 'openfl_big_endian', '-D', 'no-inline', '-dce', 'full', '--macro', 'EsmGenerator.use()',
    '-main', 'OpenFLNpm', '-js', output,
  ], { cwd: directory, stdio: 'inherit' });
  if (result.status !== 0) throw new Error(`The npm package's Haxe entry did not compile (${result.status ?? result.signal})`);
  console.log(`PASS npm package Haxe entry compiles (${statSync(output).size} bytes of JavaScript)`);
} finally {
  rmSync(directory, { recursive: true, force: true });
}
