// What stock Lime 8.4.0's tools write for a project with no icons, Lime's default icon
// (templates/default/icon.svg), as a fixture: the HTML5 favicon, Linux's icon.png, the Windows icon and the macOS
// icon.icns. Each file is reduced to its members' hashes: the decoded pixels of a PNG, the raw bytes of the BMP and
// PackBits members Lime's IconHelper encodes itself, so a PNG encoder's own choices do not count.
//
//   node test/flight-app/default-icon.mjs capture <stock project export dir>     (writes the fixture)
//   node test/flight-app/default-icon.mjs check <project export dir>             (compares with it)
//
// The export directory is a Lime project's Export folder after `lime update html5`, `linux`, `windows -cpp` and `mac`.
import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { inflateSync } from 'node:zlib';

const fixture = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../fixtures/lime-8.4.0-default-icon.json');
// Where each lands under Export: stock's macOS update on Linux goes through its Neko target, and the bundle is named
// by the project's app file
const files = {
  favicon: ['html5/bin/favicon.png'],
  linux: ['linux/bin/icon.png'],
  windows: ['windows/obj/ApplicationMain.ico'],
  mac: ['mac/bin/*/Contents/Resources/icon.icns', 'neko/bin/*/Contents/Resources/icon.icns'],
};

const sha = bytes => createHash('sha256').update(bytes).digest('hex');

/** 8-bit RGBA or RGB PNG to straight RGBA */
function decodePng(bytes) {
  let offset = 8;
  let width = 0, height = 0, colorType = 0;
  const data = [];
  while (offset < bytes.length) {
    const length = bytes.readUInt32BE(offset);
    const type = bytes.toString('latin1', offset + 4, offset + 8);
    const chunk = bytes.subarray(offset + 8, offset + 8 + length);
    if (type === 'IHDR') {
      width = chunk.readUInt32BE(0);
      height = chunk.readUInt32BE(4);
      if (chunk[8] !== 8 || chunk[12] !== 0) throw new Error('Only 8-bit, non-interlaced PNG is read');
      colorType = chunk[9];
    } else if (type === 'IDAT') data.push(chunk);
    offset += 12 + length;
  }
  const channels = colorType === 6 ? 4 : colorType === 2 ? 3 : 0;
  if (channels === 0) throw new Error(`PNG colour type ${colorType} is not read`);
  const raw = inflateSync(Buffer.concat(data));
  const stride = width * channels;
  const pixels = Buffer.alloc(width * height * 4);
  let previous = Buffer.alloc(stride);
  for (let y = 0; y < height; y++) {
    const filter = raw[y * (stride + 1)];
    const line = Buffer.from(raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1)));
    for (let x = 0; x < stride; x++) {
      const a = x >= channels ? line[x - channels] : 0, b = previous[x], c = x >= channels ? previous[x - channels] : 0;
      let predictor = 0;
      if (filter === 1) predictor = a;
      else if (filter === 2) predictor = b;
      else if (filter === 3) predictor = (a + b) >> 1;
      else if (filter === 4) {
        const p = a + b - c, pa = Math.abs(p - a), pb = Math.abs(p - b), pc = Math.abs(p - c);
        predictor = pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
      }
      line[x] = (line[x] + predictor) & 255;
    }
    for (let x = 0; x < width; x++) {
      for (let k = 0; k < 4; k++) pixels[(y * width + x) * 4 + k] = k < channels ? line[x * channels + k] : 255;
    }
    previous = line;
  }
  return { width, height, pixels };
}

const isPng = bytes => bytes.length > 8 && bytes.readUInt32BE(0) === 0x89504e47;
const member = bytes => isPng(bytes) ? `png ${decodePng(bytes).width} ${sha(decodePng(bytes).pixels)}` : `raw ${bytes.length} ${sha(bytes)}`;

function members(name, bytes) {
  if (name === 'windows') {
    const count = bytes.readUInt16LE(4);
    const result = {};
    for (let index = 0; index < count; index++) {
      const entry = 6 + index * 16;
      const size = bytes[entry] || 256;
      const length = bytes.readUInt32LE(entry + 8), start = bytes.readUInt32LE(entry + 12);
      result[`${size === 256 ? `${index}:` : ''}${size}`] = member(bytes.subarray(start, start + length));
    }
    return result;
  }
  if (name === 'mac') {
    const result = {};
    for (let offset = 8; offset < bytes.length;) {
      const type = bytes.toString('latin1', offset, offset + 4);
      const length = bytes.readUInt32BE(offset + 4);
      result[type] = member(bytes.subarray(offset + 8, offset + length));
      offset += length;
    }
    return result;
  }
  return { image: member(bytes) };
}

function locate(exportDirectory, pattern) {
  const [before, after] = pattern.split('*');
  if (after === undefined) return existsSync(path.join(exportDirectory, before)) ? path.join(exportDirectory, before) : null;
  // One folder name is matched: the part before * is the folder it is in
  const directory = path.join(exportDirectory, before);
  if (!existsSync(directory)) return null;
  for (const name of readdirSync(directory)) {
    const location = path.join(directory, name + after);
    if (existsSync(location)) return location;
  }
  return null;
}

function read(exportDirectory) {
  const result = {};
  for (const [name, patterns] of Object.entries(files)) {
    const location = patterns.map(pattern => locate(exportDirectory, pattern)).find(Boolean);
    result[name] = location ? members(name, readFileSync(location)) : null;
  }
  return result;
}

const [command, exportDirectory] = process.argv.slice(2);
if (!['capture', 'check'].includes(command) || !exportDirectory) {
  console.error('Usage: node test/flight-app/default-icon.mjs capture|check <Export dir>');
  process.exit(2);
}
const actual = read(path.resolve(exportDirectory));
if (command === 'capture') {
  writeFileSync(fixture, `${JSON.stringify(actual, null, 2)}\n`);
  console.log(`Wrote ${fixture}`);
  process.exit(0);
}
const expected = JSON.parse(readFileSync(fixture, 'utf8'));
let failures = 0;
for (const [name, want] of Object.entries(expected)) {
  const got = actual[name];
  for (const key of Object.keys(want ?? {})) {
    if (got?.[key] !== want[key]) {
      failures++;
      console.log(`FAIL ${name} ${key}: ${got?.[key] ?? 'missing'} (stock ${want[key]})`);
    }
  }
  if (got != null) for (const key of Object.keys(got)) if (!(key in (want ?? {}))) {
    failures++;
    console.log(`FAIL ${name} ${key}: not in stock's file`);
  }
}
console.log(failures === 0 ? 'PASS default icon matches stock Lime 8.4.0' : `${failures} differences from stock Lime 8.4.0`);
process.exit(failures === 0 ? 0 : 1);
