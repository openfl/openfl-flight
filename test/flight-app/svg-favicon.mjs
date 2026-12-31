// An html5 project whose icon is a custom SVG (test/flight-app/svg-icon/icon.svg: linear and radial gradients with
// pad, reflect and repeat spreads and a focal point, an even-odd fill with a hole, round, square and bevel strokes, a
// curve, transparency) gets a favicon drawn like stock Lime 8.4.0's: svg.n through Cairo there, lime-flight's
// rasteriser in Haxe's interpreter here (lime/tools/flight/svg-raster). The fixture is stock's favicon.png itself.
// The rasteriser takes stock's Graphics cache clip, Cairo's curve flattening, stroker points and pen and Cairo's own
// coverage (TorCoverage), so the check holds it to stock within 4%, on premultiplied values: no channel of any pixel
// more than 10 levels from stock's. Measured 2026-12-31: largest 8, none more than 10.
//
//   node test/flight-app/svg-favicon.mjs capture <stock project export dir>     (copies stock's favicon to the fixture)
//   node test/flight-app/svg-favicon.mjs check <project export dir>             (compares a favicon with it)
//
// The export directory is the Export folder of the project check-svg-favicon.sh writes, after `lime update html5`.
import { copyFileSync, existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { decodePng } from './png.mjs';

const fixture = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../fixtures/lime-8.4.0-svg-favicon.png');
const [command, exportDirectory] = process.argv.slice(2);
if (!['capture', 'check'].includes(command) || !exportDirectory) {
  console.error('Usage: node test/flight-app/svg-favicon.mjs capture|check <Export dir>');
  process.exit(1);
}
const favicon = path.join(path.resolve(exportDirectory), 'html5/bin/favicon.png');
if (!existsSync(favicon)) {
  console.error(`FAIL no favicon at ${favicon}`);
  process.exit(1);
}
if (command === 'capture') {
  copyFileSync(favicon, fixture);
  console.log(`Wrote ${fixture}`);
  process.exit(0);
}
const expected = decodePng(readFileSync(fixture));
const actual = decodePng(readFileSync(favicon));
if (actual.width !== expected.width || actual.height !== expected.height) {
  console.error(`FAIL favicon is ${actual.width}x${actual.height}, stock's ${expected.width}x${expected.height}`);
  process.exit(1);
}
let largest = 0, over10 = 0;
const count = expected.width * expected.height;
for (let i = 0; i < count; i++) {
  let difference = 0;
  // Premultiplied, so the colour of an almost transparent edge pixel counts only as much as it shows
  const premultiplied = (pixels, k) => k === 3 ? pixels[i * 4 + 3] : pixels[i * 4 + k] * pixels[i * 4 + 3] / 255;
  for (let k = 0; k < 4; k++) difference = Math.max(difference, Math.abs(premultiplied(actual.pixels, k) - premultiplied(expected.pixels, k)));
  largest = Math.max(largest, difference);
  if (difference > 10) over10++;
}
const summary = `largest channel difference ${Math.round(largest)}, ${over10} of ${count} pixels more than 10 levels from stock's`;
if (largest > 10) {
  console.error(`FAIL SVG favicon: ${summary}`);
  process.exit(1);
}
console.log(`PASS SVG favicon: ${summary}`);
