// A project whose icon is a custom SVG (test/flight-app/svg-icon/icon.svg: linear and radial gradients with
// pad, reflect and repeat spreads and a focal point, an even-odd fill with a hole, round, square and bevel strokes, a
// curve, transparency) gets icons drawn like stock Lime 8.4.0's: svg.n through Cairo there, lime-flight's rasteriser
// in Haxe's interpreter here (lime/tools/flight/svg-raster). The fixtures are stock's own files: the html5
// favicon.png (192 px) and Linux's icon.png (256 px, the same for HashLink and C++).
// The rasteriser takes stock's Graphics cache clip, Cairo's curve flattening, stroker points and pen and Cairo's own
// coverage (TorCoverage), so the check holds it to stock as review ruled (2026-12-31), on premultiplied values: no
// channel of any pixel more than 25 levels (10%) from stock's, and at most 4 pixels more than 10 levels (4%), which
// Cairo's outline stroking leaves at a few stroke joins. Measured 2026-12-31: favicon largest 8, none more than 10;
// icon.png largest 16, one pixel more than 10.
//
//   node test/flight-app/svg-favicon.mjs capture <stock project export dir>     (copies stock's icons to the fixtures)
//   node test/flight-app/svg-favicon.mjs check <project export dir>             (compares the icons with them)
//
// The export directory is the Export folder of the project check-svg-favicon.sh writes, after `lime update html5`,
// `linux` and `linux -hl` (the Linux files are checked where they exist).
import { copyFileSync, existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { decodePng } from './png.mjs';

const fixtures = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../fixtures');
// Each icon file, and the fixture of stock's that it is compared with
const icons = [
  ['html5/bin/favicon.png', 'lime-8.4.0-svg-favicon.png', true],
  ['linux/bin/icon.png', 'lime-8.4.0-svg-icon-linux.png', false],
  ['hl/bin/icon.png', 'lime-8.4.0-svg-icon-linux.png', false],
];
const [command, exportDirectory] = process.argv.slice(2);
if (!['capture', 'check'].includes(command) || !exportDirectory) {
  console.error('Usage: node test/flight-app/svg-favicon.mjs capture|check <Export dir>');
  process.exit(1);
}
const exported = file => path.join(path.resolve(exportDirectory), file);
if (!existsSync(exported(icons[0][0]))) {
  console.error(`FAIL no favicon at ${exported(icons[0][0])}`);
  process.exit(1);
}
if (command === 'capture') {
  for (const [file, fixture] of icons) {
    if (!existsSync(exported(file))) continue;
    copyFileSync(exported(file), path.join(fixtures, fixture));
    console.log(`Wrote ${fixture} from ${file}`);
  }
  process.exit(0);
}
let failed = false;
for (const [file, fixture] of icons) {
  if (!existsSync(exported(file))) continue;
  const expected = decodePng(readFileSync(path.join(fixtures, fixture)));
  const actual = decodePng(readFileSync(exported(file)));
  if (actual.width !== expected.width || actual.height !== expected.height) {
    console.error(`FAIL ${file} is ${actual.width}x${actual.height}, stock's ${expected.width}x${expected.height}`);
    failed = true;
    continue;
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
  const summary = `${file}: largest channel difference ${Math.round(largest)}, ${over10} of ${count} pixels more than 10 levels from stock's`;
  if (largest > 25 || over10 > 4) {
    console.error(`FAIL SVG icon ${summary}`);
    failed = true;
  } else {
    console.log(`PASS SVG icon ${summary}`);
  }
}
process.exit(failed ? 1 : 0);
