// Holds openfl's own Flight C externs (openfl/src/openfl/_internal/flight/FlightNative.hx) to the Flight package an
// application links, and keeps flight-hx's generated nativeapi bindings out of lime and openfl.
//
//   node scripts/check-flight-native-externs.mjs [<Flight desktop package>]
//
// The package defaults to lime's cached one for the pinned flight-hx with this repo's patches (lime rebuild linux
// makes it). Every HashLink and hxcpp declaration in FlightNative must equal flight-hx's own declaration of that
// function in the package's generated externs, metadata and signature both, and name a function flight_ffi.h declares
// with as many parameters; each FlightNative function needs both. The flight_* functions the same openfl files call
// through untyped __cpp__ must be declared by a header in the package. No Haxe source in lime or openfl may name
// flight.nativeapi: parsing those modules costs every compile several seconds (16 MB of bindings).
import { spawnSync } from 'node:child_process';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const externsFile = path.join(root, 'openfl/src/openfl/_internal/flight/FlightNative.hx');
const callers = ['openfl/src/openfl/display/_internal/FlightRaw.hx', 'openfl/src/openfl/_internal/flight/DesktopPreferences.hx',
  'openfl/src/openfl/display/_internal/FlightDesktopFilterEffects.hx'];

let packageDirectory = process.argv[2];
if (packageDirectory == null) {
  const result = spawnSync(process.execPath, [path.join(root, 'lime/tools/flight/flight-native.mjs'), '--cached-only'], { encoding: 'utf8' });
  if (result.status !== 0) throw new Error(`No cached Flight desktop package to check against: ${result.stderr.trim()}`);
  packageDirectory = result.stdout.trim();
}
const nativeapi = path.join(packageDirectory, 'generated/externs/flight/nativeapi');
const include = path.join(packageDirectory, 'native/include');
for (const required of [nativeapi, path.join(include, 'flight_ffi.h')])
  if (!existsSync(required)) throw new Error(`${required} is missing; is ${packageDirectory} a Flight desktop package?`);

// Haxe declarations, by function name: the metadata line and the signature line that follows it
const declarations = (text, metaPattern) => {
  const found = new Map();
  for (const match of text.matchAll(new RegExp(`\\t(${metaPattern})\\n\\t(public static function (\\w+)\\(([^\\n]*)\\):[^\\n;]*;)`, 'g')))
    found.set(match[3], { meta: match[1], signature: match[2], parameters: match[4] });
  return found;
};
const branches = text => {
  const split = text.split('\t#else\n');
  if (split.length !== 2) throw new Error('Expected one #if hl ... #else ... #end in the bindings');
  return { hl: split[0], cpp: split[1] };
};
const hlMeta = '@:hlNative\\("flight", "flight_\\w+"\\)';
const cppMeta = '@:native\\("flight_\\w+"\\)';
const cName = meta => /"(flight_\w+)"\)$/.exec(meta)[1];

const ours = branches(readFileSync(externsFile, 'utf8'));
const ourHl = declarations(ours.hl, hlMeta);
const ourCpp = declarations(ours.cpp, cppMeta);

const theirHl = new Map();
const theirCpp = new Map();
for (const name of readdirSync(nativeapi).filter(file => /^Native\w*\.hx$/.test(file))) {
  const text = readFileSync(path.join(nativeapi, name), 'utf8');
  const start = text.indexOf('private extern class Bindings');
  if (start < 0) continue;
  const bindings = branches(text.slice(start, text.indexOf('\n}\n', start)));
  for (const [fn, value] of declarations(bindings.hl, hlMeta)) theirHl.set(fn, value);
  for (const [fn, value] of declarations(bindings.cpp, cppMeta)) theirCpp.set(fn, value);
}

const header = readdirSync(include).filter(file => file.endsWith('.h')).map(file => readFileSync(path.join(include, file), 'utf8')).join('\n');
const cParameters = new Map();
for (const match of readFileSync(path.join(include, 'flight_ffi.h'), 'utf8').matchAll(/^[^\n(;#]*\b(flight_\w+)\(([^)\n]*)\);$/gm))
  cParameters.set(match[1], match[2].trim() === '' || match[2].trim() === 'void' ? 0 : match[2].split(',').length);

const problems = [];
const count = parameters => (parameters.trim() === '' ? 0 : parameters.split(/,(?![^<]*>)/).length);
for (const fn of new Set([...ourHl.keys(), ...ourCpp.keys()])) {
  for (const [target, ourMap, theirMap] of [['HashLink', ourHl, theirHl], ['hxcpp', ourCpp, theirCpp]]) {
    const our = ourMap.get(fn);
    const their = theirMap.get(fn);
    if (our == null) problems.push(`${fn} has no ${target} declaration in FlightNative`);
    else if (their == null) problems.push(`${fn}: flight-hx declares no ${target} binding for it in ${nativeapi}`);
    else if (our.meta !== their.meta || our.signature !== their.signature)
      problems.push(`${fn} (${target}) differs from flight-hx's declaration:\n    ours:   ${our.meta} ${our.signature}\n    theirs: ${their.meta} ${their.signature}`);
    if (our == null) continue;
    const c = cName(our.meta);
    if (!cParameters.has(c)) problems.push(`${fn} (${target}): flight_ffi.h declares no ${c}`);
    else if (cParameters.get(c) !== count(our.parameters))
      problems.push(`${fn} (${target}): ${count(our.parameters)} parameters, but flight_ffi.h declares ${c} with ${cParameters.get(c)}`);
  }
}
for (const caller of callers) {
  const text = readFileSync(path.join(root, caller), 'utf8');
  for (const match of text.matchAll(/__cpp__\("([^"]*)"/g))
    for (const call of match[1].matchAll(/\b(flight_\w+)\(/g))
      if (!new RegExp(`\\b${call[1]}\\(`).test(header)) problems.push(`${caller} calls ${call[1]} through __cpp__, which no header in ${include} declares`);
}

const sources = [];
const walk = directory => {
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const file = path.join(directory, entry.name);
    if (entry.isDirectory()) walk(file);
    else if (entry.name.endsWith('.hx')) sources.push(file);
  }
};
for (const directory of ['lime/src', 'lime/tools', 'openfl/src']) walk(path.join(root, directory));
for (const file of sources)
  if (/\bflight\.nativeapi\b/.test(readFileSync(file, 'utf8')))
    problems.push(`${path.relative(root, file)} names flight.nativeapi; call the function through openfl._internal.flight.FlightNative instead`);

if (problems.length > 0) {
  console.error(`Flight native externs: ${problems.length} problem(s)\n  ${problems.join('\n  ')}`);
  process.exit(1);
}
console.log(`PASS Flight native externs: ${ourHl.size} functions match flight-hx and flight_ffi.h in ${packageDirectory}; no lime or openfl source names flight.nativeapi`);
