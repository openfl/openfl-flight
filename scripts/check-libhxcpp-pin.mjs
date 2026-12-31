// The gate and CI build C++ on the libhxcpp that `lime setup` installs, at the version pinned in .libhxcpp-version
// (README, "The C++ toolchain"): the hxcpp haxelib must resolve to libhxcpp at that version. Run from the repository root.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import path from 'node:path';

const pin = readFileSync('.libhxcpp-version', 'utf8').trim();
const fix = `haxelib install libhxcpp ${pin} && haxelib run libhxcpp setup`;
let dir = '';
try {
  dir = execFileSync('haxelib', ['libpath', 'hxcpp'], { encoding: 'utf8' }).trim().split('\n').pop();
} catch {}
let found = null;
try {
  found = JSON.parse(readFileSync(path.join(dir, 'haxelib.json'), 'utf8'));
} catch {}
if (!found) {
  console.error(`The hxcpp haxelib is not installed. Run: ${fix}`);
  process.exit(1);
}
if (found.name !== 'libhxcpp' || found.version !== pin) {
  console.error(`The hxcpp haxelib is ${found.name} ${found.version} (${dir}); the gate runs on libhxcpp ${pin}. Run: ${fix}`);
  process.exit(1);
}
console.log(`PASS hxcpp is libhxcpp ${pin}`);
