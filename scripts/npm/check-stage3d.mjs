import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const packagePath = process.argv[2];
assert(packagePath, 'Supply the built OpenFL npm package directory.');

const directory = mkdtempSync(path.join(os.tmpdir(), 'openfl-npm-stage3d-'));
try {
  copyFileSync(path.join(packagePath, 'dist/openfl.min.js'), path.join(directory, 'openfl.min.js'));
  copyFileSync(new URL('../../test/display-smoke/trace-starling.js', import.meta.url),
    path.join(directory, 'trace-starling.js'));
  const page = path.join(directory, 'index.html');
  writeFileSync(page, `<!doctype html>
<title>OpenFL npm Stage3D smoke</title>
<body>
<script src="./trace-starling.js"></script>
<script src="./openfl.min.js"></script>
<script>
function requireResult(result, message) {
  if (!result) throw new Error(message);
}

function requestContext(layer, request) {
  return new Promise((resolve, reject) => {
    let requestReturned = false;
    function cleanup() {
      layer.removeEventListener('context3DCreate', created);
      layer.removeEventListener('error', failed);
    }
    function created() {
      cleanup();
      if (requestReturned && layer.context3D) resolve(layer.context3D);
      else reject(new Error('Expected an asynchronous context3DCreate with a context'));
    }
    function failed(event) {
      cleanup();
      reject(new Error(event.text));
    }
    layer.addEventListener('context3DCreate', created);
    layer.addEventListener('error', failed);
    request();
    requestReturned = true;
  });
}

function checkCompositionPixels(expected) {
  const gl = document.querySelector('canvas').getContext('webgl2');
  return new Promise((resolve, reject) => {
    let attempts = 0;
    function sample() {
      const pixel = new Uint8Array(4);
      const framebuffer = gl.getParameter(gl.READ_FRAMEBUFFER_BINDING);
      gl.bindFramebuffer(gl.READ_FRAMEBUFFER, null);
      const actual = expected.map(([x, y]) => {
        gl.readPixels(x, gl.drawingBufferHeight - y - 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
        return (pixel[0] << 16) | (pixel[1] << 8) | pixel[2];
      });
      gl.bindFramebuffer(gl.READ_FRAMEBUFFER, framebuffer);
      if (expected.every(([, , color], index) => actual[index] === color)) resolve();
      else if (++attempts < 30) requestAnimationFrame(sample);
      else reject(new Error('Stage3D composition pixels were ' + actual.map(value => value.toString(16)).join(', ')));
    }
    requestAnimationFrame(sample);
  });
}

async function drawTexturedQuad(stage, layer, context) {
  stage.color = 0x222222;
  layer.x = layer.y = 8;
  const overlay = new openfl.display.Sprite();
  overlay.graphics.beginFill(0x00ff00);
  overlay.graphics.drawRect(23, 23, 4, 4);
  overlay.graphics.endFill();
  openfl.Lib.current.addChild(overlay);

  const vertexBytes = new openfl.utils.ByteArray();
  vertexBytes.endian = 'littleEndian';
  for (const vertex of [[-0.5, -0.5, 0, 0], [0.5, -0.5, 1, 0], [-0.5, 0.5, 0, 1], [0.5, 0.5, 1, 1]]) {
    for (const value of vertex) vertexBytes.writeFloat(value);
    vertexBytes.writeUnsignedInt(0xffffffff);
    const alpha = vertexBytes[vertexBytes.position - 1];
    vertexBytes.position -= 4;
    vertexBytes.writeUnsignedInt(alpha * 0x01010101);
  }
  const vertices = context.createVertexBuffer(4, 5);
  vertices.uploadFromByteArray(vertexBytes, 0, 0, 4);
  const indexBytes = new openfl.utils.ByteArray();
  indexBytes.endian = 'littleEndian';
  for (const index of [0, 1, 2, 2, 1, 3]) indexBytes.writeShort(index);
  const indices = context.createIndexBuffer(6);
  indices.uploadFromByteArray(indexBytes, 0, 0, 6);
  const bitmap = new openfl.display.BitmapData(2, 2, false, 0xff3366cc);
  const texture = context.createTexture(2, 2, 'bgra', false);
  texture.uploadFromBitmapData(bitmap);
  const program = new openfl.utils.AGALMiniAssembler().assemble2(context, 1,
    'mov op, va0\\nmov v0, va1\\nmov v1, va2',
    'tex ft0, v0, fs0 <2d,nearest,mipnone>\\nmul oc, ft0, v1');

  context.setProgram(program);
  context.setVertexBufferAt(0, vertices, 0, 'float2');
  context.setVertexBufferAt(1, vertices, 2, 'float2');
  context.setVertexBufferAt(2, vertices, 4, 'bytes4');
  context.setTextureAt(0, texture);
  context.setBlendFactors('one', 'oneMinusSourceAlpha');
  context.drawTriangles(indices);
  context.present();
  await checkCompositionPixels([[2, 2, 0x222222], [12, 12, 0xff0000], [19, 19, 0x3366cc], [24, 24, 0x00ff00]]);
  bitmap.dispose();
  texture.dispose();
  vertices.dispose();
  indices.dispose();
  program.dispose();
}

async function check() {
  new openfl.display.Application().createWindow({width: 96, height: 64, background: 0x222222, frameRate: 60});
  const stage = openfl.Lib.current.stage;
  const first = stage.stage3Ds[0];
  const second = stage.stage3Ds[1];
  const arity = first.requestContext3D.length;

  // The trace must preserve inherited methods so Royale binds the Stage3D receiver.
  window.starling = {core: {Starling: class {}}, rendering: {Painter: class {}}};
  window.Demo_Web = class {};
  traceOpenFLStarling(stage);
  requireResult(!Object.hasOwn(first, 'requestContext3D') && first.requestContext3D.length === arity,
    'Stage3D tracing must preserve method binding and arity');

  let unsupported = false;
  try {
    await requestContext(first, first.requestContext3D.bind(first, 'auto', 'enhanced'));
  } catch (error) {
    unsupported = error.message === 'Context3D not available';
  }
  requireResult(unsupported && first.context3D === null, 'Expected an unavailable profile to leave the slot empty');
  const request = first.requestContext3D.bind(first, 'auto', 'baseline');
  const context = await requestContext(first, request);
  context.configureBackBuffer(32, 32, 0, false);
  context.clear(1, 0, 0, 1);
  const pixels = new openfl.display.BitmapData(32, 32, false, 0);
  context.drawToBitmapData(pixels);
  requireResult(pixels.getPixel(16, 16) === 0xff0000, 'Stage3D clear did not reach the back buffer');
  await drawTexturedQuad(stage, first, context);
  pixels.dispose();
  requireResult(await requestContext(first, request) === context, 'Expected the existing Stage3D context');

  const profiles = new openfl.Vector(3);
  profiles[0] = 'baseline';
  profiles[1] = 'standard';
  profiles[2] = 'baselineExtended';
  const matching = await requestContext(second, second.requestContext3DMatchingProfiles.bind(second, profiles));
  requireResult(matching.profile === 'baselineExtended', 'Expected the highest supported matching profile');
  document.body.dataset.stage3d = 'pass';
}

window.addEventListener('error', event => { document.body.dataset.error = event.message; });
check().catch(error => { document.body.dataset.error = String(error); });
</script>
</body>
`);
  const runner = fileURLToPath(new URL('../../test/display-smoke/check-browser.mjs', import.meta.url));
  const result = spawnSync(process.execPath, [runner, pathToFileURL(page).href, '--stage3d-npm'], {
    stdio: 'inherit', timeout: 75000,
  });
  assert.equal(result.status, 0, String(result.error ?? 'The npm Stage3D browser smoke failed.'));
} finally {
  rmSync(directory, { recursive: true, force: true });
}
