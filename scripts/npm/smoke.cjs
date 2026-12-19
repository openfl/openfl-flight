const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const diagnostics = require('node:diagnostics_channel');
const { readFileSync } = require('node:fs');
const { pathToFileURL } = require('node:url');
const { createServer } = require('node:http');
const { endianness, loadavg } = require('node:os');
const path = require('node:path');
const { monitorEventLoopDelay } = require('node:perf_hooks');
const vm = require('node:vm');

// The smoke test serves its HTTP fixtures on loopback. Node configures its
// environment proxy at startup, so run the test in a child with it disabled.
if (process.env.NODE_USE_ENV_PROXY === '1' || process.execArgv.includes('--use-env-proxy')) {
  const env = { ...process.env };
  delete env.NODE_USE_ENV_PROXY;
  const args = process.execArgv.filter(arg => arg !== '--use-env-proxy');
  const result = spawnSync(process.execPath, [...args, ...process.argv.slice(1)], { env, stdio: 'inherit' });
  if (result.error) throw result.error;
  process.exit(result.status ?? 1);
}

const root = path.resolve(process.argv[2] ?? 'build/npm/openfl');
const referenceRoot = process.argv[3] ? path.resolve(process.argv[3]) : null;
const referenceDictionary = referenceRoot && require(path.join(referenceRoot, 'lib/openfl/utils/Dictionary.js')).default;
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
RoyalePoint.prototype.ROYALE_CLASS_INFO = { names: [{ name: 'RoyalePoint', qName: 'interop.RoyalePoint', kind: 'class' }] };
const getQualifiedClassName = require(path.join(root, 'lib/openfl/utils/getQualifiedClassName')).default;
const getDefinitionByName = require(path.join(root, 'lib/openfl/utils/getDefinitionByName')).default;
const describeType = require(path.join(root, 'lib/openfl/utils/describeType')).default;
globalThis.interop = { RoyalePoint };
assert.equal(getDefinitionByName('interop::RoyalePoint'), RoyalePoint);
assert.equal(getQualifiedClassName(RoyalePoint), 'interop::RoyalePoint');
assert.equal(getQualifiedClassName(new RoyalePoint()), 'interop::RoyalePoint');
assert.equal(getQualifiedClassName(new Point()), 'openfl.geom::Point');
assert.equal(getDefinitionByName('openfl.geom::Point'), Point);
assert.match(String(describeType(new RoyalePoint())), /name="interop::RoyalePoint"/);
assert.match(String(describeType(RoyalePoint)), /<factory type="interop::RoyalePoint">/);
delete globalThis.interop;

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
assert.equal(openfl.AssetManifest, require(path.join(root, 'lib/openfl/utils/AssetManifest')).default);

function testAssetManifest(api, check) {
  const manifest = new api.AssetManifest();
  manifest.rootPath = 'data';
  manifest.addBytes('data.bin');
  const read = api.AssetManifest.parse(manifest.serialize(), 'base');
  check.equal(read.rootPath, 'base/data');
  check.equal(read.assets[0].id, 'data.bin');
  check.equal(read.assets[0].type, 'BINARY');
}

function testSimpleButton(api, check) {
  const button = new api.display.SimpleButton();
  for (const field of ['enabled', 'useHandCursor']) {
    check.equal(Object.getOwnPropertyDescriptor(button, field)?.value, true);
    button[field] = false;
    check.equal(button[field], false);
  }
}

function testDictionarySurface(Dictionary, reference) {
  function surface(ctor) {
    const dictionary = new ctor(true);
    const properties = object => Object.getOwnPropertyNames(object).sort().map(name => {
      const { writable, enumerable, configurable } = Object.getOwnPropertyDescriptor(object, name);
      return [name, writable, enumerable, configurable];
    });
    assert.ok(dictionary instanceof ctor);
    assert.equal(dictionary.constructor, ctor);
    assert.equal(ctor.length, 1);
    assert.deepEqual(Object.keys(dictionary), []);
    assert.deepEqual(Object.getOwnPropertyNames(ctor.prototype), ['constructor']);
    dictionary.example = 3;
    assert.equal(dictionary.example, 3);
    assert.deepEqual(Object.keys(dictionary), ['example']);
    assert.equal(delete dictionary.example, true);
    assert.equal(dictionary.example, undefined);
    return [properties(ctor), properties(ctor.prototype), properties(dictionary)];
  }
  const actual = surface(Dictionary);
  if (reference) assert.deepEqual(actual, surface(reference));
}

function testDictionaryOps(api) {
  const Dictionary = api.utils.Dictionary;
  assert.equal(Dictionary, api.Dictionary);
  const ops = api.__royaleDictionaryOps;
  assert.equal(Object.getOwnPropertyDescriptor(api, '__royaleDictionaryOps').enumerable, false);
  for (const weakKeys of [false, true]) {
    const dictionary = new Dictionary(weakKeys);
    const first = { toString: () => 'same' };
    const second = { toString: () => 'same' };
    const functionKey = () => 'key';
    assert.equal(ops.set(dictionary, first, 1), 1);
    ops.set(dictionary, second, 2);
    ops.set(dictionary, functionKey, function() { return this === dictionary; });
    ops.set(dictionary, 'same', 3);
    ops.set(dictionary, 1, 4);
    ops.set(dictionary, '01', 5);
    ops.set(dictionary, 0x10000000, 6);
    ops.set(dictionary, '__proto__', 7);
    ops.set(dictionary, null, 8);
    assert.equal(ops.reference(dictionary, first).value++, 1);
    assert.equal(ops.get(dictionary, first), 2);
    assert.equal(ops.get(dictionary, second), 2);
    assert.equal(ops.get(dictionary, 'same'), 3);
    assert.equal(ops.get(dictionary, '1'), 4);
    assert.equal(ops.get(dictionary, '01'), 5);
    assert.equal(ops.get(dictionary, '__proto__'), 7);
    assert.equal(ops.get(dictionary, 'null'), 8);
    assert.equal(Object.getPrototypeOf(dictionary), Dictionary.prototype);
    assert.equal(ops.method(dictionary, functionKey)(), true);
    assert.deepEqual(new Set(ops.keys(dictionary)), new Set([first, second, functionKey, 'same', 1, '01', '268435456', '__proto__', 'null']));
    assert.ok([...ops.values(dictionary)].includes(8));
    assert.equal(ops.has(first, dictionary), true);
    assert.equal(ops.remove(dictionary, first), true);
    assert.equal(ops.remove(dictionary, first), true);
    assert.equal(ops.has(first, dictionary), false);
    assert.equal(ops.get(dictionary, first), undefined);
    assert.ok(![...ops.keys(dictionary)].includes(first));
    assert.equal(ops.has(second, dictionary), true);
  }

  const ordinary = Object.create({ inherited: 'parent' });
  const order = [];
  const computed = { toString() { order.push('convert'); return 'value'; } };
  ordinary.value = 3;
  ops.reference(ordinary, computed).value += (order.push('right'), 2);
  assert.deepEqual(order, ['convert', 'right', 'convert']);
  assert.equal(ordinary.value, 5);
  assert.equal(ops.has('inherited', ordinary), true);
  assert.deepEqual([...ops.keys(ordinary)], ['value', 'inherited']);
  assert.deepEqual([...ops.values(ordinary)], [5, 'parent']);
}

async function testUtilityTimers(api) {
  const { setTimeout: schedule, clearTimeout: cancel, setInterval: repeat, clearInterval: stop } = api.utils;
  const event = new api.Event('ready');
  const dispatcher = new api.EventDispatcher();
  const payload = [1, 2];
  let canceled = false;
  let watchdog;
  const expired = new Promise((_, reject) => {
    watchdog = setTimeout(() => reject(new Error('npm utility timer did not call its listener')), 3000);
  });
  try {
    cancel(schedule(() => { canceled = true; }, 1));
    await Promise.race([expired, Promise.all([
      new Promise(resolve => {
        dispatcher.addEventListener(event.type, resolve);
        schedule(dispatcher.dispatchEvent.bind(dispatcher), 1, event);
      }).then(actual => assert.equal(actual, event)),
      new Promise(resolve => schedule((...args) => resolve(args), 1, payload, null, 'last'))
        .then(args => assert.deepEqual(args, [payload, null, 'last'])),
      new Promise(resolve => schedule((...args) => resolve(args)))
        .then(args => assert.deepEqual(args, [])),
      new Promise(resolve => {
        const id = repeat((...args) => { stop(id); resolve(args); }, 1, event, 42);
        assert.equal(typeof id, 'number');
      }).then(args => assert.deepEqual(args, [event, 42])),
      new Promise(resolve => api.Lib.setTimeout((...args) => resolve(args), 1, ['one', 'two']))
        .then(args => assert.deepEqual(args, ['one', 'two'])),
    ])]);
    assert.equal(canceled, false);
  } finally {
    clearTimeout(watchdog);
  }
}

function testByteArray(api, check) {
  const { ByteArray, CompressionAlgorithm, Endian, ObjectEncoding } = api;
  check.equal(ByteArray.defaultEndian, Endian.BIG_ENDIAN);
  const initial = new ByteArray();
  check.equal(initial.endian, Endian.BIG_ENDIAN);
  initial.writeUnsignedInt(0x78da0102);
  initial.position = 0;
  check.deepEqual(Array.from({ length: 4 }, () => initial.readUnsignedByte()), [0x78, 0xda, 1, 2]);
  // Zlib-compressed writeUTF("pad"), stored as four big-endian uint words.
  function packedZlib(lastWord) {
    const packed = new ByteArray();
    for (const word of [0x789c6360, 0x2e484c01, 0x00028701, lastWord]) packed.writeUnsignedInt(word);
    return packed;
  }
  for (const length of [13, 14, 15, 16]) {
    const packed = packedZlib(0x39000000);
    packed.length = length;
    packed.uncompress();
    check.equal(packed.position, 0);
    check.equal(packed.readUTF(), 'pad');
    check.equal(packed.bytesAvailable, 0);
  }
  const trailing = packedZlib(0x39abcdef);
  trailing.writeUnsignedInt(0x12345678);
  trailing.uncompress();
  check.equal(trailing.readUTF(), 'pad');
  const invalid = packedZlib(0x3a000000);
  invalid.writeUnsignedInt(0x02870139);
  const position = invalid.position;
  const input = Array.from({ length: invalid.length }, (_, index) => invalid[index]);
  check.throws(() => invalid.uncompress(), { name: 'IOError', errorID: 2058 });
  check.equal(invalid.length, 20);
  check.equal(invalid.position, position);
  check.deepEqual(Array.from({ length: invalid.length }, (_, index) => invalid[index]), input);

  const bytes = ByteArray.fromArrayBuffer(Uint8Array.of(128, 0, 255).buffer);
  check.equal(bytes.length, 3);
  check.equal(bytes[2], 255);
  check.equal(bytes.position, 0);
  check.equal(bytes.readUnsignedByte(), 128);
  bytes.length = 1;
  check.equal(bytes[2], undefined);
  check.equal(bytes.position, 1);
  const indexed = new ByteArray();
  indexed[3] = 300;
  check.deepEqual([indexed[0], indexed[1], indexed[2], indexed[3]], [0, 0, 0, 44]);
  check.equal(indexed.length, 4);
  check.equal(indexed.position, 0);

  function DerivedBytes() { ByteArray.call(this); }
  DerivedBytes.prototype = Object.create(ByteArray.prototype);
  const derived = new DerivedBytes();
  derived.writeUnsignedInt(0xffffffff);
  check.equal(derived[3], 255);
  check(derived instanceof ByteArray);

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

function testPublishedByteOrder(ByteArray) {
  const bytes = new ByteArray();
  const little = endianness() === 'LE';
  assert.equal(bytes.endian, little ? 'littleEndian' : 'bigEndian');
  bytes.writeUnsignedInt(0x78da0102);
  bytes.position = 0;
  assert.deepEqual(Array.from({ length: 4 }, () => bytes.readUnsignedByte()), little ? [2, 1, 0xda, 0x78] : [0x78, 0xda, 1, 2]);
}

if (referenceRoot) testPublishedByteOrder(require(path.join(referenceRoot, 'lib/openfl/utils/ByteArray.js')).default);
testByteArray(openfl, assert);
testAssetManifest(openfl, assert);
testSimpleButton(openfl, assert);
testDictionarySurface(openfl.utils.Dictionary, referenceDictionary);
testDictionaryOps(openfl);

for (const filename of ['dist/openfl.js', 'dist/openfl.min.js']) {
  const context = vm.createContext({ assert });
  vm.runInContext(readFileSync(path.join(root, filename), 'utf8'), context);
  assert.equal(new context.openfl.geom.Point(3, 4).length, 5);
  vm.runInContext(`(${testByteArray.toString()})(openfl, assert)`, context);
  vm.runInContext(`(${testAssetManifest.toString()})(openfl, assert)`, context);
  vm.runInContext(`(${testSimpleButton.toString()})(openfl, assert)`, context);
  let stockDictionary;
  if (referenceRoot) {
    const stock = vm.createContext({ setTimeout, clearTimeout, setInterval, clearInterval });
    vm.runInContext('globalThis.self = globalThis;', stock);
    vm.runInContext(readFileSync(path.join(referenceRoot, filename), 'utf8'), stock);
    stockDictionary = stock.openfl.Dictionary;
    testPublishedByteOrder(stock.openfl.ByteArray);
  }
  testDictionarySurface(context.openfl.utils.Dictionary, stockDictionary);
  testDictionaryOps(context.openfl);
}

async function testImageDecodingPolicy() {
  const loader = new openfl.Loader();
  const context = new openfl.LoaderContext();
  assert.equal(context.imageDecodingPolicy, openfl.ImageDecodingPolicy.ON_DEMAND);
  context.imageDecodingPolicy = openfl.ImageDecodingPolicy.ON_LOAD;
  assert.equal(openfl.Camera.isSupported, false);
  assert.equal(openfl.Camera.getCamera(), null);
  openfl.System.pauseForGCIfCollectionImminent(0);

  const bitmap = globalThis.createImageBitmap;
  const canvas = globalThis.OffscreenCanvas;
  try {
    globalThis.createImageBitmap = async () => ({ width: 1, height: 1, close() {} });
    globalThis.OffscreenCanvas = class {
      getContext() {
        return { drawImage() {}, getImageData: () => ({ data: Uint8ClampedArray.of(0x34, 0x56, 0x78, 0xff) }) };
      }
    };
    const byteArray = openfl.ByteArray.fromArrayBuffer(Uint8Array.of(0x89, 0x50, 0x4e, 0x47, 13, 10, 26, 10).buffer);
    const events = [];
    const done = new Promise((resolve, reject) => {
      loader.contentLoaderInfo.addEventListener(Event.INIT, () => events.push(Event.INIT));
      loader.contentLoaderInfo.addEventListener(Event.COMPLETE, () => {
        events.push(Event.COMPLETE);
        resolve();
      });
      loader.contentLoaderInfo.addEventListener(openfl.IOErrorEvent.IO_ERROR, event => reject(new Error(event.text)));
    });
    loader.loadBytes(byteArray, context);
    assert.equal(loader.content, null);
    await done;
    assert.deepEqual(events, [Event.INIT, Event.COMPLETE]);
    assert.equal(loader.contentLoaderInfo.width, 1);
    assert.equal(loader.content.bitmapData.getPixel32(0, 0) >>> 0, 0xff345678);

    const canceled = new openfl.Loader();
    canceled.contentLoaderInfo.addEventListener(Event.COMPLETE, () => events.push('stale'));
    canceled.loadBytes(byteArray, context);
    canceled.unload();
    await new Promise(resolve => setImmediate(resolve));
    assert.equal(canceled.content, null);
    assert.deepEqual(events, [Event.INIT, Event.COMPLETE]);
  } finally {
    if (bitmap === undefined) delete globalThis.createImageBitmap;
    else globalThis.createImageBitmap = bitmap;
    if (canvas === undefined) delete globalThis.OffscreenCanvas;
    else globalThis.OffscreenCanvas = canvas;
  }
}

function traceFileClient(origin) {
  const address = new URL(origin);
  const start = performance.now();
  const cpuStart = process.cpuUsage();
  const delay = monitorEventLoopDelay({ resolution: 20 });
  delay.enable();
  const stages = [];
  const sockets = new WeakSet();
  const mark = stage => stages.push(`${Math.round(performance.now() - start)} ms ${stage}`);
  const requestName = request => request.origin === origin ? request.path
    : request.method === 'CONNECT' && request.path === address.host ? 'proxy tunnel' : null;
  const isFixture = params => params.hostname === address.hostname && String(params.port) === address.port;
  const observers = Object.entries({
    'undici:request:create': ({ request }) => {
      const name = requestName(request);
      if (name) mark(`${name} dispatched (Undici)`);
    },
    'undici:client:beforeConnect': ({ connectParams }) => {
      if (isFixture(connectParams)) mark('socket connecting');
    },
    'undici:client:connected': ({ connectParams }) => {
      if (isFixture(connectParams)) mark('socket connected');
    },
    'undici:client:connectError': ({ connectParams, error }) => {
      if (isFixture(connectParams)) mark(`socket error (${error.code ?? error.name})`);
    },
    'undici:client:sendHeaders': ({ request, socket }) => {
      const name = requestName(request);
      if (!name) return;
      mark(`${name} headers sent (${sockets.has(socket) ? 'reused' : 'new'} socket)`);
      sockets.add(socket);
    },
    'undici:request:headers': ({ request, response }) => {
      const name = requestName(request);
      if (name) mark(`${name} response headers (HTTP ${response.statusCode})`);
    },
    'undici:request:error': ({ request, error }) => {
      const name = requestName(request);
      if (name) mark(`${name} request error (${error.code ?? error.name})`);
    },
  });
  for (const [channel, listener] of observers) diagnostics.subscribe(channel, listener);
  return {
    mark,
    report() {
      const envProxy = process.env.NODE_USE_ENV_PROXY === '1' || process.execArgv.includes('--use-env-proxy')
        || /(?:^|\s)--use-env-proxy(?:\s|$)/.test(process.env.NODE_OPTIONS ?? '');
      const proxyVars = Object.keys(process.env).filter(name => /^(https?|all|no)_proxy$/i.test(name)).sort();
      const cpu = process.cpuUsage(cpuStart);
      const lag = delay.count === 0 ? 'no samples'
        : `max ${(delay.max / 1e6).toFixed(1)} ms, p99 ${(delay.percentile(99) / 1e6).toFixed(1)} ms`;
      return `${stages.join(', ')}. Node ${process.version}, Undici ${process.versions.undici ?? 'unknown'}, `
        + `environment proxy ${envProxy ? 'enabled' : 'disabled'}, variables present ${proxyVars.join(', ') || 'none'}. `
        + `Event-loop lag ${lag}, process CPU ${Math.round((cpu.user + cpu.system) / 1000)} ms, `
        + `system load ${loadavg().map(load => load.toFixed(2)).join(', ')}`;
    },
    close() {
      delay.disable();
      for (const [channel, listener] of observers) diagnostics.unsubscribe(channel, listener);
    },
  };
}

async function testFileLoading() {
  const payload = Buffer.from([0, 128, 255, 3]);
  const serverStages = new Map();
  const server = createServer((request, response) => {
    serverStages.set(request.url, 'request received');
    response.once('finish', () => serverStages.set(request.url, `response finished (HTTP ${response.statusCode})`));
    response.once('close', () => {
      if (!response.writableFinished) serverStages.set(request.url, 'connection closed before response finished');
    });
    if (request.url === '/library.bundle/library.json?rev=1') {
      response.writeHead(200, { 'Content-Type': 'application/json' });
      response.end(JSON.stringify({ version: 3, rootPath: 'textures', assets: [{ id: 'image', path: 'image.png', type: 'IMAGE' }] }));
      return;
    }
    if (request.url !== '/bytes') {
      response.writeHead(404).end();
      return;
    }
    response.writeHead(200, { 'Content-Type': 'application/octet-stream', 'Content-Length': payload.length }).end(payload);
  });
  await new Promise((resolve, reject) => server.once('error', reject).listen(0, '127.0.0.1', resolve));
  const origin = `http://127.0.0.1:${server.address().port}`;
  const client = traceFileClient(origin);

  function load(startLoad, url, onProgress) {
    let immediate;
    let timeout;
    return new Promise((resolve, reject) => {
      const pathname = new URL(url).pathname;
      client.mark(`${pathname} load started`);
      queueMicrotask(() => client.mark(`${pathname} microtask ran`));
      immediate = setImmediate(() => client.mark(`${pathname} event loop reached check phase`));
      const startedAt = performance.now();
      timeout = setTimeout(() => {
        const stages = Array.from(serverStages, ([path, stage]) => `${path}: ${stage}`).join(', ');
        const elapsed = Math.round(performance.now() - startedAt);
        reject(new Error(`Timed out completing file request ${url} after ${elapsed} ms. `
          + `Server stages: ${stages || 'no requests received'}. Client stages: ${client.report()}`));
      }, 5000);
      startLoad()
        .onProgress(onProgress)
        .onComplete(resolve)
        .onError(error => reject(new Error(String(error))));
    }).finally(() => {
      clearTimeout(timeout);
      clearImmediate(immediate);
    });
  }

  try {
    const progress = [];
    const bytesUrl = origin + '/bytes';
    const bytes = await load(() => openfl.ByteArray.loadFromFile(bytesUrl), bytesUrl, (loaded, total) => progress.push([loaded, total]));
    assert.equal(bytes.position, 0);
    assert.equal(bytes.length, payload.length);
    for (const value of payload) assert.equal(bytes.readUnsignedByte(), value);
    assert.deepEqual(progress.at(-1), [payload.length, payload.length]);
    const missingUrl = origin + '/missing';
    await assert.rejects(load(() => openfl.ByteArray.loadFromFile(missingUrl), missingUrl), /Not Found/);

    const manifestUrl = origin + '/library.bundle/?rev=1';
    const manifest = await load(() => openfl.AssetManifest.loadFromFile(manifestUrl), manifestUrl);
    assert.equal(manifest.rootPath, origin + '/library.bundle/textures');
    assert.equal(manifest.assets[0].id, 'image');
  } finally {
    client.close();
    await new Promise(resolve => server.close(resolve));
  }
}

async function testEsmIdentity() {
  const esm = await import(pathToFileURL(path.join(root, 'lib-esm/openfl/index.js')));
  testDictionarySurface(esm.utils.Dictionary, referenceDictionary);
  await testUtilityTimers(esm);
  for (const group of ['desktop', 'display', 'display3D', 'errors', 'events', 'external', 'filters', 'geom', 'globalization', 'media', 'net', 'printing', 'profiler', 'security', 'sensors', 'system', 'text', 'ui', 'utils']) {
    const common = require(path.join(root, 'lib/openfl', group));
    for (const name of Object.keys(common)) {
      assert.notEqual(common[name], undefined, group + "." + name);
      if (group === 'display3D' && name === 'textures') {
        const namespace = 'openfl/display3D/textures';
        const commonTextures = require(path.join(root, 'lib', namespace));
        const esmTextures = await import(pathToFileURL(path.join(root, 'lib-esm', namespace, 'index.js')));
        assert.equal(common.textures, commonTextures);
        assert.equal(esm.display3D.textures, esmTextures);
        for (const texture of ['CubeTexture', 'RectangleTexture', 'Texture', 'TextureBase', 'VideoTexture']) {
          const basename = path.join(namespace, texture + '.js');
          assert.equal(commonTextures[texture], require(path.join(root, 'lib', basename)).default);
          assert.equal(esmTextures[texture], (await import(pathToFileURL(path.join(root, 'lib-esm', basename)))).default);
        }
        continue;
      }
      const deep = await import(pathToFileURL(path.join(root, 'lib-esm/openfl', group, name + '.js')));
      const commonDeep = require(path.join(root, 'lib/openfl', group, name + '.js'));
      assert.equal(esm[name], deep.default);
      assert.equal(esm[group][name], deep.default);
      assert.equal(common[name], commonDeep.default);
      assert.equal(commonDeep.default, openfl[name]);
      if (name in deep) assert.equal(deep[name], deep.default);
    }
  }
  const commonLib = require(path.join(root, 'lib/openfl/Lib.js')).default;
  const esmLib = await import(pathToFileURL(path.join(root, 'lib-esm/openfl/Lib.js')));
  assert.equal(commonLib, openfl.Lib);
  assert.equal(esmLib.default, esm.Lib);
  for (const runtime of [openfl, esm]) {
    assert.equal(runtime.BlendMode.MULTIPLY, 'multiply');
    assert.equal(runtime.ShaderParameterType.MATRIX3X4, 'matrix3x4');
    assert.equal(runtime.ClipboardFormats.TEXT_FORMAT, 'air:text');
    assert.equal(runtime.ClipboardTransferMode.CLONE_ONLY, 'cloneOnly');
    assert.equal(runtime.LastOperationStatus.NO_ERROR, 'noError');
    assert.equal(runtime.CertificateStatus.NOT_YET_VALID, 'notYetValid');
    assert.equal(runtime.TouchEvent.TOUCH_BEGIN, 'touchBegin');
    assert.equal(runtime.TouchEvent.TOUCH_MOVE, 'touchMove');
    assert.equal(runtime.TouchEvent.TOUCH_END, 'touchEnd');
    assert.equal(runtime.TouchEvent.TOUCH_TAP, 'touchTap');
    assert.ok(new runtime.TouchEvent(runtime.TouchEvent.TOUCH_BEGIN) instanceof runtime.Event);
    assert.ok(new runtime.FileReference() instanceof runtime.EventDispatcher);
    assert.ok(new runtime.SampleDataEvent(runtime.SampleDataEvent.SAMPLE_DATA) instanceof runtime.Event);
    assert.equal(typeof runtime.Capabilities.manufacturer, 'string');
    assert.equal(runtime.Capabilities.version, 'WEB 32,0,0,0');
    assert.equal(typeof runtime.Memory.getByte, 'function');
    const variables = new runtime.URLVariables('first=flight');
    assert.equal(variables.first, 'flight');
    variables.decode('second=openfl');
    assert.equal(variables.toString(), 'second=openfl');
    assert.ok(runtime.Clipboard.generalClipboard instanceof runtime.Clipboard);
    assert.ok(runtime.OpenGLRenderer.prototype instanceof runtime.DisplayObjectRenderer);
    assert.ok(runtime.UncaughtErrorEvents.prototype instanceof runtime.EventDispatcher);
    assert.equal(runtime.UncaughtErrorEvent.UNCAUGHT_ERROR, 'uncaughtError');
    const glow = new runtime.GlowFilter();
    assert.ok(glow instanceof runtime.BitmapFilter);
    glow.blurX = 12;
    assert.equal(glow.blurX, 12);
    const cursor = runtime.Mouse.cursor;
    runtime.Mouse.cursor = runtime.MouseCursor.IBEAM;
    assert.equal(runtime.Mouse.cursor, runtime.MouseCursor.IBEAM);
    runtime.Mouse.cursor = cursor;
    // The constant modules hold the values the runtime stores and compares: Flash's for StageAlign.
    assert.equal(runtime.StageAlign.BOTTOM_LEFT, 'BL');
    assert.equal(runtime.StageAlign.TOP_LEFT, 'TL');
    assert.equal(runtime.Context3DWrapMode.CLAMP_U_REPEAT_V, 'clamp_u_repeat_v');
    assert.equal(typeof runtime.Lib.getTimer, 'function');
    assert.equal(typeof runtime.AssetLibrary.loadFromFile, 'function');
    assert.equal(typeof runtime.AssetLibrary.loadFromManifest, 'function');
    assert.equal(typeof runtime.BitmapData.loadFromFile, 'function');
    assert.equal(typeof runtime.ByteArray.loadFromFile, 'function');
    assert.ok(runtime.NetStream.prototype instanceof runtime.EventDispatcher);
    const manifest = new runtime.AssetManifest();
    manifest.rootPath = 'assets';
    manifest.addBitmapData('image.png', 'image');
    const library = runtime.AssetLibrary.fromManifest(manifest);
    assert.equal(library.getPath('image'), 'assets/image.png');
    runtime.Assets.registerLibrary('npmSmoke', library);
    try {
      assert.equal(runtime.Assets.exists('npmSmoke:image'), true);
      assert.equal(runtime.Assets.getPath('npmSmoke:image'), 'assets/image.png');
    } finally {
      runtime.Assets.unloadLibrary('npmSmoke');
    }
  }
  for (const runtime of [openfl, esm]) {
    const font = new runtime.Font('OpenFL smoke');
    assert.equal(font.fontName, 'OpenFL smoke');
    font.fontType = runtime.FontType.DEVICE;
    assert.equal(font.fontType, runtime.FontType.DEVICE);
    assert.ok(runtime.Font.fromBytes(new runtime.ByteArray()) instanceof runtime.Font);
  }
  for (const runtime of [openfl, esm]) {
    const format = new runtime.TextFormat('sans-serif', 18, 0, true, false);
    assert.equal(format.font, 'sans-serif');
    assert.equal(format.size, 18);
    assert.equal(format.bold, true);
    assert.equal(format.italic, false);
    const sprite = new runtime.Sprite();
    assert.ok(sprite instanceof runtime.DisplayObjectContainer);
    assert.ok(sprite instanceof runtime.EventDispatcher);
    assert.ok(sprite.graphics instanceof runtime.Graphics);
    sprite.alpha = 0.25;
    assert.equal(sprite.alpha, 0.25);
    sprite.x = 12;
    assert.equal(sprite.x, 12);
    assert.ok(sprite.localToGlobal(new runtime.Point()) instanceof runtime.Point);
    assert.ok(new runtime.GameInput() instanceof runtime.EventDispatcher);
    const sound = new runtime.Sound();
    assert.ok(sound instanceof runtime.EventDispatcher);
    assert.equal(sound.length, 0);
    assert.ok(sound.id3 instanceof runtime.ID3Info);
    assert.ok(new runtime.GameInputEvent(runtime.GameInputEvent.DEVICE_ADDED) instanceof runtime.Event);
    assert.equal(runtime.Multitouch.inputMode, runtime.MultitouchInputMode.TOUCH_POINT);
  }
  assert.notEqual(esm.Point, openfl.Point);
  assert.notEqual(esm.ByteArray, openfl.ByteArray);
  assert.notEqual(esm.Vector, openfl.Vector);
  const deepVector = await import(pathToFileURL(path.join(root, 'lib-esm/openfl/Vector.js')));
  assert.equal(esm.Vector, deepVector.default);
  assert.ok(new esm.Matrix3D().rawData instanceof esm.Vector);
  testByteArray(esm, assert);
  const geom = await import(pathToFileURL(path.join(root, 'dist/geom.mjs')));
  const bytesModule = await import(pathToFileURL(path.join(root, 'dist/byte-array.mjs')));
  assert.equal(geom.Point, esm.Point);
  assert.equal(bytesModule.ByteArray, esm.ByteArray);
  assert.equal(bytesModule.default, esm.ByteArray);
}

// Give the loopback requests their own event-loop turns before importing modules and testing compression.
testFileLoading().then(() => Promise.all([testEsmIdentity(), testImageDecodingPolicy(), testUtilityTimers(openfl)])).then(() => {
  console.log('PASS npm module identity, global bundle, events, subclassing, ByteArray and asset manifests');
}, error => {
  console.error(error);
  process.exitCode = 1;
});
