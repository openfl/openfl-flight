const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { createServer } = require('node:http');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(process.argv[2] ?? 'build/npm/openfl');
const openfl = require(root);
const { Event, EventDispatcher, Point, Timer } = openfl;
assert.equal(Point, require(path.join(root, 'lib/openfl/geom/Point')).default);
assert.equal(Point, openfl.geom.Point);
assert.equal(new Point(3, 4).length, 5);

class DerivedPoint extends Point {}
assert.equal(new DerivedPoint(3, 4).length, 5);

// Royale builds can invoke a superclass constructor using Function.call.
function RoyalePoint(x, y) {
  Point.call(this, x, y);
}
RoyalePoint.prototype = Object.create(Point.prototype);
assert.equal(new RoyalePoint(3, 4).length, 5);

const dispatcher = new EventDispatcher();
let target;
dispatcher.addEventListener('ready', event => { target = event.target; });
dispatcher.dispatchEvent(new Event('ready'));
assert.equal(target, dispatcher);
assert.equal(new Timer(25).delay, 25);

const vector = new openfl.Vector(2, false);
assert(Array.isArray(vector));
assert.equal(vector.length, 2);
const matrix = new openfl.Matrix3D();
matrix.appendTranslation(5, 3, 2);
assert.equal(matrix.position.x, 5);
assert.equal(openfl.Utils3D.projectVector(matrix, new openfl.Vector3D(1, 2, 3)).x, 6);
assert.equal(openfl.EventPhase.AT_TARGET, 2);
assert.equal(new openfl.ProgressEvent('progress', false, false, 2, 5).bytesLoaded, 2);

assert.equal(openfl.ByteArray, require(path.join(root, 'lib/openfl/utils/ByteArray')).default);
assert.equal(openfl.ByteArray, require(path.join(root, 'lib/_gen/openfl/utils/ByteArrayData')).default);
assert.equal(openfl.ByteArray, openfl.utils.ByteArray);
const encodingModule = require(path.join(root, 'lib/openfl/net/ObjectEncoding'));
assert.equal(openfl.ObjectEncoding, encodingModule.default);
assert.equal(encodingModule.ObjectEncoding, encodingModule.default);

function testByteArray(api, check) {
  const { ByteArray, CompressionAlgorithm, Endian, ObjectEncoding } = api;
  const bytes = ByteArray.fromArrayBuffer(Uint8Array.of(128, 0, 255).buffer);
  check.equal(bytes.length, 3);
  check.equal(bytes.readUnsignedByte(), 128);
  bytes.endian = Endian.LITTLE_ENDIAN;
  check.equal(bytes.endian, 'littleEndian');
  for (const encoding of [ObjectEncoding.AMF0, ObjectEncoding.AMF3]) {
    bytes.length = 0;
    bytes.objectEncoding = encoding;
    const values = [encoding === ObjectEncoding.AMF3 ? 'flïght' : 'flight', -17, true];
    bytes.writeObject(values);
    bytes.position = 0;
    check.equal(JSON.stringify(bytes.readObject()), JSON.stringify(values));
    check.equal(bytes.bytesAvailable, 0);
  }
  bytes.length = 0;
  for (let index = 0; index < 256; ++index) bytes.writeByte(index % 4);
  bytes.compress(CompressionAlgorithm.LZMA);
  check(bytes.length < 256);
  check.equal(bytes.position, bytes.length);
  bytes.uncompress(CompressionAlgorithm.LZMA);
  check.equal(bytes.length, 256);
  check.equal(bytes.position, 0);
  for (let index = 0; index < 256; ++index) check.equal(bytes.readUnsignedByte(), index % 4);
}

testByteArray(openfl, assert);

for (const filename of ['dist/openfl.js', 'dist/openfl.min.js']) {
  const context = vm.createContext({ assert });
  vm.runInContext(readFileSync(path.join(root, filename), 'utf8'), context);
  assert.equal(new context.openfl.geom.Point(3, 4).length, 5);
  vm.runInContext(`(${testByteArray.toString()})(openfl, assert)`, context);
}

async function testByteArrayLoad() {
  const payload = Buffer.from([0, 128, 255, 3]);
  const server = createServer((request, response) => {
    if (request.url !== '/bytes') {
      response.writeHead(404).end();
      return;
    }
    response.writeHead(200, { 'Content-Type': 'application/octet-stream', 'Content-Length': payload.length }).end(payload);
  });
  await new Promise((resolve, reject) => server.once('error', reject).listen(0, '127.0.0.1', resolve));
  const origin = `http://127.0.0.1:${server.address().port}`;

  function load(path, onProgress) {
    return new Promise((resolve, reject) => {
      const timeout = setTimeout(() => reject(new Error(`Timed out loading ${path}`)), 5000);
      openfl.ByteArray.loadFromFile(origin + path)
        .onProgress(onProgress)
        .onComplete(bytes => { clearTimeout(timeout); resolve(bytes); })
        .onError(error => { clearTimeout(timeout); reject(new Error(String(error))); });
    });
  }

  try {
    const progress = [];
    const bytes = await load('/bytes', (loaded, total) => progress.push([loaded, total]));
    assert.equal(bytes.position, 0);
    assert.equal(bytes.length, payload.length);
    for (const value of payload) assert.equal(bytes.readUnsignedByte(), value);
    assert.deepEqual(progress.at(-1), [payload.length, payload.length]);
    await assert.rejects(load('/missing'), /Not Found/);
  } finally {
    await new Promise(resolve => server.close(resolve));
  }
}

testByteArrayLoad().then(() => {
  console.log('PASS npm module identity, global bundle, events, subclassing and ByteArray codecs and loading');
}, error => {
  console.error(error);
  process.exitCode = 1;
});
