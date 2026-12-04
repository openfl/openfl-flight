import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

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

  const request = first.requestContext3D.bind(first, 'auto', 'enhanced');
  const context = await requestContext(first, request);
  context.configureBackBuffer(32, 32, 0, false);
  context.clear(1, 0, 0, 1);
  const pixels = new openfl.display.BitmapData(32, 32, false, 0);
  context.drawToBitmapData(pixels);
  requireResult(pixels.getPixel(16, 16) === 0xff0000, 'Stage3D clear did not reach the back buffer');
  context.present();
  pixels.dispose();
  requireResult(await requestContext(first, request) === context, 'Expected the existing Stage3D context');

  const profiles = new openfl.Vector(2);
  profiles[0] = 'baseline';
  profiles[1] = 'standard';
  const matching = await requestContext(second, second.requestContext3DMatchingProfiles.bind(second, profiles));
  requireResult(matching.profile === 'standard', 'Expected the OpenFL 9.5.2 standard profile');
  document.body.dataset.stage3d = 'pass';
}

window.addEventListener('error', event => { document.body.dataset.error = event.message; });
check().catch(error => { document.body.dataset.error = String(error); });
</script>
</body>
`);
  const chrome = spawnSync(process.env.CHROMIUM ?? 'chromium', [
    '--headless', '--no-first-run', '--disable-background-networking',
    '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader',
    `--user-data-dir=${path.join(directory, 'profile')}`,
    '--virtual-time-budget=4000', '--dump-dom', pathToFileURL(page).href,
  ], { encoding: 'utf8', timeout: 30000 });
  assert.equal(chrome.status, 0, String(chrome.error ?? chrome.stderr));
  const body = chrome.stdout.match(/<body[^>]*>/)?.[0] ?? '';
  assert.match(body, /data-stage3d="pass"/, body);
  assert.doesNotMatch(body, /data-error=/);
  console.log('PASS minified npm Stage3D creation, clear, present, and profile request');
} finally {
  rmSync(directory, { recursive: true, force: true });
}
