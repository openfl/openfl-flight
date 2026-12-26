// Compares PortableDrawProbe output from the portable BitmapData.draw path with the native Cairo capture.
//
// Usage: node test/display-smoke/check-portable-draw.mjs <portable log> <cairo log> [browser log]
//
// Produce the logs with lime/tools/flight/build-flight-app.mjs:
//   portable: build `web` and run `node app.mjs` in the output directory (Flight ESM without a document),
//             or build `hl`/`cpp` with a project HXML containing `-D openfl_portable_draw`;
//   cairo:    build `hl` or `cpp` normally and run the app;
//   browser:  build `web` and load index.html in Chromium (the probe prints its lines into the page).
// Each log must end with DONE, which means the probe's Flash expectations held on that path. Every case
// must match Cairo byte for byte, except the vector cases, which the portable path refuses
// (agents/flight-gaps.md#portable-bitmapdata-draw).
// A browser log must match the portable log on every bitmap case. Its vector case comes from the WebGL
// scene renderer and must match Cairo.
import { readFileSync } from 'node:fs';

// Native Cairo follows Flash on group blends and masks too, so only the refused vector cases differ.
const flashCases = new Set(['vector', 'vector scroll rect']);
// Vector cases are refused on the portable path. The browser captures them with the WebGL scene renderer.
const vectorCases = new Set(['vector', 'vector scroll rect']);
// Recorded browser capture gaps (agents/flight-gaps.md#browser-capture-gaps): reported, not failed.
const knownBrowserGaps = new Set(['vector scroll rect']);
const known = [];
const [portablePath, cairoPath, browserPath] = process.argv.slice(2);
if (!portablePath || !cairoPath) throw new Error('Supply the portable and Cairo PortableDrawProbe logs');

function load(path) {
  const cases = new Map();
  let done = null;
  for (const line of readFileSync(path, 'utf8').split('\n')) {
    const draw = /^DRAW (.+) ([0-9A-F]+)$/.exec(line.trim());
    if (draw) cases.set(draw[1], draw[2]);
    else if (/^(DONE|FAIL) PortableDrawProbe/.test(line.trim())) done = line.trim();
  }
  return { cases, done };
}

const portable = load(portablePath);
const cairo = load(cairoPath);
const failures = [];
if (portable.done !== 'DONE PortableDrawProbe portable') failures.push(`portable probe: ${portable.done ?? 'no result line'}`);
if (cairo.done !== 'DONE PortableDrawProbe scene renderer') failures.push(`Cairo probe: ${cairo.done ?? 'no result line'}`);
for (const [name, pixels] of cairo.cases) {
  if (flashCases.has(name)) continue;
  const actual = portable.cases.get(name);
  if (actual === undefined) failures.push(`${name}: missing from the portable log`);
  else if (actual !== pixels) {
    let differing = 0;
    for (let i = 0; i < pixels.length; i += 8) if (pixels.slice(i, i + 8) !== actual.slice(i, i + 8)) differing++;
    failures.push(`${name}: ${differing} pixels differ from Cairo`);
  }
}
function compare(name, expected, actual, label) {
  if (actual === undefined) return `${name}: missing from the browser log`;
  if (actual === expected) return null;
  let differing = 0;
  for (let i = 0; i < expected.length; i += 8) if (expected.slice(i, i + 8) !== actual.slice(i, i + 8)) differing++;
  return `${name}: ${differing} browser pixels differ from ${label}`;
}
if (browserPath) {
  const browser = load(browserPath);
  if (browser.done !== 'DONE PortableDrawProbe browser') failures.push(`browser probe: ${browser.done ?? 'no result line'}`);
  for (const [name, pixels] of portable.cases) {
    const failure = vectorCases.has(name)
      ? compare(name, cairo.cases.get(name), browser.cases.get(name), 'Cairo')
      : compare(name, pixels, browser.cases.get(name), 'the portable path');
    if (failure) (knownBrowserGaps.has(name) ? known : failures).push(failure);
  }
  for (const name of knownBrowserGaps)
    if (!known.some((line) => line.startsWith(`${name}:`))) failures.push(`${name}: now matches; remove it from the known browser gaps`);
}
if (known.length) console.log(`KNOWN ${known.join('; ')}`);
if (failures.length) {
  console.error(failures.join('\n'));
  process.exit(1);
}
console.log(`PASS portable BitmapData.draw matches Cairo on ${cairo.cases.size - vectorCases.size} cases and refuses ${vectorCases.size} vector cases`
  + (browserPath ? '; the browser matches the portable path' : ''));
