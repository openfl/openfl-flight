import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { exerciseStarling } from './check-starling.mjs';
import { afterInput, artworkChange, beforeInput, captureArtwork, captureAtFrame, connectedGamepad, waitForArtworkFrame } from './haxeflixel-artwork.mjs';
import { frameClockScript, framesFor } from './haxeflixel-clock.mjs';
import { canvasUploadCommitScript } from './canvas-upload-commit.mjs';
import { browserGLArgs, swiftShaderGLArgs } from '../harness/browser-gl.mjs';

const url = process.argv[2];
assert(url, 'Supply the served smoke app URL.');
const as3Startup = process.argv[3] === '--as3-startup';
const haxeflixel = process.argv[3] === '--haxeflixel';
const flxInvaders = haxeflixel && process.argv[4] === 'FlxInvaders';
const flixelArtwork = haxeflixel && process.argv[5] ? JSON.parse(await readFile(process.argv[5], 'utf8')) : null;
const starlingSample = as3Startup && process.argv[4] === 'starling/v2.8';
const flixelSample = as3Startup && process.argv[4] === 'flixel/mode';
const swfSample = as3Startup && !starlingSample && !flixelSample ? process.argv[4] : null;
const chromiumStartupTimeout = 30000;
const renderReadinessTimeout = 30000;
const canvasOnly = process.argv[3] === '--canvas';
const stage3DComposition = {
  marker: 'stage3dComposition', label: 'Stage3D composition', viewport: true,
  message: 'HTML5 Stage3D presentation, scissor and display list order'
};
const stage3DZoom = {
  marker: 'stage3dZoom', label: 'Stage3D zoom frames',
  message: 'Stage3D zoom, backing dimensions, and layer placement'
};
const stage3D = new Map([
  ['--stage3d', stage3DComposition],
  ['--stage3d-hidpi', { ...stage3DComposition, dpr: 2 }],
  ['--stage3d-dom', { marker: 'stage3dDom', label: 'DOM Stage3D restored frame', message: 'DOM Stage3D resize and restored frame' }],
  ['--stage3d-video', { marker: 'stage3dVideo', label: 'Stage3D video frames', viewport: true, message: 'HTML5 Stage3D VideoTexture frames' }],
  ['--stage3d-buffers', { marker: 'stage3dBuffers', label: 'Stage3D back buffers', viewport: true, message: 'Lime-free WebGL2 Stage3D buffers and composition' }],
  ['--stage3d-pipeline', { marker: 'stage3dPipeline', label: 'Stage3D pipeline state', viewport: true, message: 'HTML5 Stage3D render targets and pipeline state' }],
  ['--stage3d-program', { marker: 'stage3dProgram', label: 'Stage3D program reflection', viewport: true, message: 'WebGL Stage3D shader reflection and lifetime' }],
  ['--stage3d-zoom', stage3DZoom],
  ['--stage3d-zoom-hidpi', { ...stage3DZoom, dpr: 2 }],
  ['--stage3d-triangle', { marker: 'result', label: 'Stage3D triangle', message: 'WebGL AGAL Context3D triangle and texture sampling' }],
  ['--stage3d-npm', { marker: 'stage3d', label: 'npm Stage3D composition', message: 'minified npm Stage3D creation, textured quad, 2D composition, and profile request' }],
  ['--stage3d-profile', { marker: 'stage3dProfile', label: 'Stage3D profile',
    expected: 'create:standard', message: 'WebGL Stage3D profile create:standard' }],
]).get(process.argv[3]);
const deviceScaleFactor = stage3D?.dpr ?? 1;
// A HaxeFlixel artwork page starts blank, so its page scripts (the canvas-upload commit, and the frame
// clock when the profile asks for it) are installed before any of the demo's scripts run.
const startupUrl = stage3D || flixelArtwork ? 'about:blank' : url;
const flightApp = process.argv[3] === '--flight-app';
const pageFillResize = process.argv[3] === '--page-fill-resize';
const stockOpenFLTools = process.argv[3] === '--stock-openfl-tools';
const limeAudio = process.argv[3] === '--lime-audio';
const limeHapticInputValues = process.argv[3] === '--lime-haptic-input-values';
const sharedLimeBootstrap = process.argv[3] === '--shared-lime-bootstrap';
const sharedLimeTouch = process.argv[3] === '--shared-lime-touch';
const sharedLimeGamepad = process.argv[3] === '--shared-lime-gamepad';
const publicStage = process.argv[3] === '--public-stage';
const publicStageTouch = process.argv[3] === '--public-stage-touch';
const publicStageContact = process.argv[3] === '--public-stage-contact';
const publicStageFullscreen = process.argv[3] === '--public-stage-fullscreen';
const npmSharedHost = process.argv[3] === '--npm-shared-host';
const npmNativeEsm = process.argv[3] === '--npm-native-esm';
const publicStageZoom = process.argv[3] === '--public-stage-zoom';
const publicClipboard = process.argv[3] === '--public-clipboard';
const renderEvent = process.argv[3] === '--public-render-event';
const cachedRenderEvent = process.argv[3] === '--cached-render-event';
const portableDraw = process.argv[3] === '--portable-draw';
const bitmapMaskCapture = process.argv[3] === '--bitmap-mask-capture';
const publicText = process.argv[3] === '--public-text';
const displayListContainment = process.argv[3] === '--display-list-containment';
const wholeTransformAssignment = process.argv[3] === '--whole-transform-assignment';
const scale9SwiftShader = process.argv[3] === '--scale9-shader-quads-swiftshader';
const shapePaint = new Map([
  ['--scale9-triangle-paint', { label: 'scale9 triangle paint', ready: 'triangleOverlap', fixture: 'scale9-triangle-paint.json' }],
  ['--scale9-gradient-strokes', { label: 'scale9 gradient strokes', ready: 'gradientStroke', fixture: 'scale9-gradient-strokes.json' }],
  ['--scale9-bitmap-strokes', { label: 'scale9 bitmap strokes', ready: 'bitmapStroke', fixture: 'scale9-bitmap-strokes.json' }],
  ['--scale9-shader-fills', { label: 'scale9 shader fills', ready: 'shaderFill', fixture: 'scale9-shader-fills.json' }],
  ['--shader-fill-triangles', { label: 'shader fill triangles', ready: 'shaderTriangles', fixture: 'shader-fill-triangles.json' }],
  ['--premultiplied-upload-order', { label: 'premultiplied upload order', ready: 'premultipliedUpload', fixture: 'premultiplied-upload-order.json' }],
  [scale9SwiftShader ? '--scale9-shader-quads-swiftshader' : '--scale9-shader-quads',
    { label: 'scale9 shader quads', ready: 'shaderQuads', fixture: 'scale9-shader-quads.json' }],
]).get(process.argv[3]);
const textFieldCommit = process.argv[3] === '--text-field-commit';
const alignedTextLines = process.argv[3] === '--aligned-text-lines';
const embeddedFont = process.argv[3] === '--embedded-font';
const royaleFont = process.argv[3] === '--royale-font';
const consumerWrap = process.argv[3] === '--consumer-wrap';
const assetStartup = process.argv[3] === '--asset-startup';
const profile = await mkdtemp(join(tmpdir(), 'openfl-display-smoke-'));
const launchStarted = performance.now();
const browser = spawn(process.env.CHROMIUM || 'chromium', [
  '--headless', '--no-first-run', '--remote-debugging-port=0',
  `--user-data-dir=${profile}`, flixelArtwork ? '--window-size=1280,960' : haxeflixel ? '--window-size=800,650'
    : swfSample || starlingSample || flixelSample ? '--window-size=640,550' : '--window-size=320,240',
  `--force-device-scale-factor=${deviceScaleFactor}`, ...(scale9SwiftShader ? swiftShaderGLArgs : browserGLArgs),
  ...(flixelArtwork ? ['--disable-background-networking', '--hide-scrollbars'] : []),
  ...(stage3D ? ['--disable-background-networking', '--disable-component-update'] : []),
  ...(stage3D && url.startsWith('file:') ? ['--allow-file-access-from-files'] : []),
  ...(limeAudio || npmSharedHost ? ['--autoplay-policy=no-user-gesture-required'] : []),
  ...(canvasOnly ? ['--disable-webgl'] : []), startupUrl
], { stdio: ['ignore', 'ignore', 'inherit'] });
const exited = new Promise(resolve => {
  browser.once('exit', resolve);
  browser.once('error', resolve);
});

let socket;
try {
  const port = await until(async () => {
    if (browser.exitCode != null || browser.signalCode != null) throw new Error('Chromium exited during startup.');
    try {
      return Number((await readFile(join(profile, 'DevToolsActivePort'), 'utf8')).split('\n')[0]);
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
    }
  }, 'Chromium debugging port', chromiumStartupTimeout);
  const chromiumStartupMs = Math.round(performance.now() - launchStarted);
  const page = await until(async () => {
    const targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
    return targets.find(target => target.type === 'page' && target.url === startupUrl);
  }, 'Smoke page');

  socket = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    socket.addEventListener('open', resolve, { once: true });
    socket.addEventListener('error', reject, { once: true });
  });
  let nextId = 0;
  let demoException;
  const pending = new Map();
  socket.addEventListener('message', message => {
    const reply = JSON.parse(message.data);
    if ((flixelArtwork || stage3D) && reply.method === 'Runtime.exceptionThrown') {
      const { exception, text, stackTrace } = reply.params.exceptionDetails;
      // A bare Error's description is just "Error", so name where it was thrown
      const frames = (stackTrace?.callFrames ?? []).slice(0, 8)
        .map(frame => `\n    at ${frame.functionName || '<anonymous>'} (${frame.url.split('/').pop()}:${frame.lineNumber + 1}:${frame.columnNumber + 1})`).join('');
      demoException ??= new Error((exception?.description ?? text) + frames);
      console.error('Demo exception', demoException.message);
    }
    const callback = pending.get(reply.id);
    if (!callback) return;
    pending.delete(reply.id);
    if (reply.error) callback.reject(new Error(reply.error.message));
    else callback.resolve(reply.result);
  });
  socket.addEventListener('close', () => {
    for (const { reject } of pending.values()) reject(new Error('Chromium DevTools connection closed.'));
    pending.clear();
  });
  function send(method, params = {}) {
    return new Promise((resolve, reject) => {
      if (socket.readyState !== WebSocket.OPEN) {
        reject(new Error('Chromium DevTools connection is unavailable.'));
        return;
      }
      const id = ++nextId;
      pending.set(id, { resolve, reject });
      socket.send(JSON.stringify({ id, method, params }));
    });
  }
  async function evaluate(expression) {
    const result = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true });
    if (result.exceptionDetails) throw new Error(result.exceptionDetails.exception?.description || result.exceptionDetails.text);
    return result.result.value;
  }

  if (!as3Startup && !haxeflixel && (!stage3D || stage3D.viewport)) {
    await send('Emulation.setDeviceMetricsOverride', {
      width: alignedTextLines ? 360 : publicStageTouch || publicStageContact ? 240 : 160,
      height: alignedTextLines ? 180 : publicStageTouch || publicStageContact || shapePaint ? 140 : 100,
      deviceScaleFactor, mobile: false
    });
  }
  if (flixelArtwork) {
    await send('Page.bringToFront');
    if (flixelArtwork.size) {
      const [width, height] = flixelArtwork.size;
      await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
    }
    await send('Runtime.enable');
    await send('Page.enable');
    // The same workaround in both pages: see canvas-upload-commit.mjs.
    await send('Page.addScriptToEvaluateOnNewDocument', { source: canvasUploadCommitScript });
    if (flixelArtwork.frameClock) {
      await send('Page.addScriptToEvaluateOnNewDocument', { source: frameClockScript(flixelArtwork.frameClock.seed ?? 1) });
    }
    const navigation = await send('Page.navigate', { url });
    assert(!navigation.errorText, navigation.errorText);
    try {
      await checkHaxeFlixelArtwork(send, expression => {
        if (demoException) throw demoException;
        return evaluate(expression);
      }, flixelArtwork, process.argv[6]);
    } catch (error) {
      try {
        const { data } = await send('Page.captureScreenshot', { format: 'png' });
        await writeFile(process.argv[6].replace(/\.png$/, '-failure.png'), Buffer.from(data, 'base64'));
      } catch (captureError) {
        console.error('Could not capture the failed demo', captureError.message);
      }
      throw error;
    }
    console.log('PASS HTML5 HaxeFlixel artwork');
  } else if (haxeflixel) {
    await until(async () => {
      const canvas = await evaluate(`(() => {
        const node = document.querySelector('canvas');
        const rect = node?.getBoundingClientRect();
        return rect?.width > 0 && rect?.height > 0 ? rect.toJSON() : null;
      })()`);
      if (!canvas) return false;
      if (flxInvaders) return checkFlxInvadersArtwork(send, evaluate, canvas);
      const points = Array.from({ length: 81 }, (_, index) => [
        Math.round(canvas.width * ((index % 9) + 1) / 10),
        Math.round(canvas.height * (Math.floor(index / 9) + 1) / 10),
      ]);
      const pixels = await samplePixels(send, evaluate, canvas, points);
      return new Set(pixels.map(color => color.join(','))).size > 2;
    }, flxInvaders ? 'FlxInvaders alien sprites and welcome text' : 'HaxeFlixel canvas with rendered artwork', renderReadinessTimeout);
    console.log('PASS HaxeFlixel HTML5 startup and artwork');
  } else if (royaleFont) {
    await until(async () => {
      const error = await evaluate('document.body?.dataset.error');
      if (error) throw new Error(error);
      const canvas = await evaluate('document.querySelector("canvas")?.getBoundingClientRect().toJSON()');
      if (!canvas || !await evaluate("document.body.dataset.result === 'pass' && document.body.dataset.embeddedAssets === 'pass'")) return false;
      const points = Array.from({ length: 600 }, (_, index) => [(index % 40) * 2, Math.floor(index / 40) * 2]);
      const pixels = await samplePixels(send, evaluate, canvas, points);
      return pixels.some(([r, g, b]) => r > 200 && g < 50 && b < 50);
    }, 'Royale embedded font glyphs');
    console.log('PASS Royale font glyphs, ByteArray bytes, synchronous Bitmap pixels and MP3 decoding');
  } else if (as3Startup) {
    const state = () => evaluate(`({
      canvas: document.querySelector('canvas') !== null,
      error: document.documentElement?.dataset.openflError,
      stack: document.documentElement?.dataset.openflStack,
      readyState: document.readyState,
      loadedResources: performance.getEntriesByType('resource').length
    })`);
    try {
      let startup;
      await until(async () => {
        startup = await state();
        return startup.canvas || startup.error;
      }, () => `Royale sample canvas or startup error (document ${startup.readyState}, ${startup.loadedResources} loaded resources)`, renderReadinessTimeout);
      if (starlingSample) {
        await until(async () => {
          const startup = await state();
          if (startup.error) return true;
          return evaluate(`(() => {
            const type = globalThis.starling?.core?.Starling;
            const current = type?.get_current?.() ?? type?.current;
            return !!(current?.get_root?.() ?? current?.root);
          })()`);
        }, 'Starling root creation', renderReadinessTimeout);
        await until(async () => {
          if ((await state()).error) return true;
          return evaluate(`(() => {
            const type = globalThis.starling?.core?.Starling;
            const current = type?.get_current?.() ?? type?.current;
            const root = current?.get_root?.() ?? current?.root;
            return !!root?.Game__mainMenu && root.Game__mainMenu.parent === root;
          })()`);
        }, 'Starling main menu after asset loading', renderReadinessTimeout);
      } else if (flixelSample) {
        await until(async () => {
          if ((await state()).error) return true;
          return evaluate(`(() => {
            const flixel = globalThis.org?.flixel?.FlxG;
            return !!(flixel?.get_state?.() ?? flixel?.state);
          })()`);
        }, 'Flixel state creation', renderReadinessTimeout);
      } else if (swfSample) {
        let firstFrame;
        await until(async () => {
          const startup = await state();
          if (startup.error) return true;
          const canvas = await evaluate("document.querySelector('canvas')?.getBoundingClientRect().toJSON()");
          const samples = swfSample === 'demos/NyanCat' ? [[30, 30], [60, 60], [100, 70]] : [[24, 18], [35, 40], [90, 50]];
          const pixels = await samplePixels(send, evaluate, canvas, samples);
          if (!pixels.some(pixel => !closeColor(pixel, [255, 255, 255]))) return false;
          if (swfSample !== 'demos/NyanCat') return true;
          const screenshot = (await send('Page.captureScreenshot', { format: 'png' })).data;
          firstFrame ??= screenshot;
          return screenshot !== firstFrame;
        }, swfSample === 'demos/NyanCat' ? 'SWFLite animation' : 'SWFLite artwork', renderReadinessTimeout);
      } else {
        await delay(200);
      }
      console.log('OPENFL_AS3_RESULT ' + JSON.stringify({ ...await state(), chromiumStartupMs }));
      const exerciseOutput = starlingSample && process.env.OPENFL_STARLING_EXERCISE_OUTPUT;
      if (exerciseOutput && !(await state()).error) {
        let result;
        try {
          result = await exerciseStarling(send, evaluate, exerciseOutput);
        } catch (error) {
          result = { pass: false, error: error.message, scenes: [] };
        }
        await writeFile(join(exerciseOutput, 'result.json'), JSON.stringify(result, null, 2) + '\n');
        console.log(`Starling exercise: menu pixels ${result.pixels?.pass ? 'passed' : 'failed'}, ${result.scenes.length} scene/input attempts`);
      }
    } finally {
      if (starlingSample) {
        const trace = await evaluate('window.openflStarlingTrace');
        if (trace) console.log('OPENFL_STARLING_TRACE ' + JSON.stringify(trace));
      }
    }
  } else if (publicStageZoom) {
    assert.equal(await until(() => evaluate("document.body?.dataset.zoomReady"), 'OpenFL Stage browser zoom'), '1');
    for (const [index, factor] of [1.5, 2, 1].entries()) {
      await send('Emulation.setDeviceMetricsOverride', { width: 160, height: 100, deviceScaleFactor: factor, mobile: false });
      const changes = await until(async () => {
        const records = await evaluate("JSON.parse(document.body.dataset.zoomChanges || '[]')");
        return records.length === index + 1 ? records : null;
      }, 'Stage browser-zoom event');
      assert.deepEqual(changes[index], { factor, contents: 1, width: String(100 * factor), color: 0xff112233 | 0,
        targeted: true, bubbles: false, cancelable: false });
    }
    console.log('PASS Stage browser zoom, backing scale, and event properties');
  } else if (npmNativeEsm) {
    // The npm package's lib-esm loaded by the browser with no bundler: request count and time to the first frame
    await until(async () => {
      const error = await evaluate('document.body?.dataset.error ?? null');
      if (error) throw new Error(`The native ESM page failed to load: ${error}`);
      return evaluate("document.body?.dataset.ready === 'true'");
    }, 'native ESM page first frame', 60000);
    const metrics = JSON.parse(await evaluate('JSON.stringify(document.body.dataset)'));
    console.log(`NATIVE-ESM requests=${metrics.requests} bytes=${metrics.transferred} imported_ms=${Math.round(Number(metrics.imported))} first_frame_ms=${Math.round(Number(metrics.firstFrame))}`);
  } else if (npmSharedHost) {
    // The npm ESM package's display, input and media runtimes on one page share the Flight host the lime runtime set up
    const failed = () => evaluate('document.body?.dataset.error ?? null');
    const state = () => evaluate('JSON.stringify(document.body?.dataset ?? null)');
    const ready = async (check, description) => {
      try {
        await until(async () => {
          const error = await failed();
          if (error) throw new Error(error);
          return evaluate(check);
        }, description);
      } catch (error) {
        throw new Error(`${error.message} Page state: ${await state()}`);
      }
    };
    await ready("document.body?.dataset.ready === 'true' && Number(document.body.dataset.frames) > 2", 'npm page rendering');
    await evaluate("document.querySelector('canvas').focus()");
    const keyA = { key: 'a', code: 'KeyA', windowsVirtualKeyCode: 65 };
    await send('Input.dispatchKeyEvent', { type: 'keyDown', ...keyA, text: 'a' });
    await send('Input.dispatchKeyEvent', { type: 'keyUp', ...keyA });
    await ready("document.body.dataset.key === 'a'", 'input runtime keyboard on the stage');
    await ready("document.body.dataset.sound === 'playing'", 'media runtime sound while the stage renders');
    const position = await until(() => evaluate(`(() => {
      const button = document.getElementById('fullscreen-button');
      if (!button) return null;
      const bounds = button.getBoundingClientRect();
      return { x: bounds.x + bounds.width / 2, y: bounds.y + bounds.height / 2 };
    })()`), 'fullscreen button');
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', ...position, button: 'left', clickCount: 1 });
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...position, button: 'left', clickCount: 1 });
    await ready("document.body.dataset.fullscreen === 'entered'", 'display runtime fullscreen through the shared window registry');
    await evaluate('document.exitFullscreen()');
    await ready("document.body.dataset.fullscreen === 'pass'", 'display runtime fullscreen exit');
    const frames = Number(await evaluate('document.body.dataset.frames'));
    await until(async () => Number(await evaluate('document.body.dataset.frames')) > frames, 'stage still rendering');
    console.log('PASS npm ESM display, input and media share one Flight host: keyboard, sound while rendering, fullscreen');
  } else if (publicStageFullscreen) {
    const position = await until(() => evaluate(`(() => {
      const button = document.getElementById('fullscreen-button');
      if (!button) return null;
      const bounds = button.getBoundingClientRect();
      return { x: bounds.x + bounds.width / 2, y: bounds.y + bounds.height / 2 };
    })()`), 'Stage fullscreen button');
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', ...position, button: 'left', clickCount: 1 });
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...position, button: 'left', clickCount: 1 });
    await until(() => evaluate("document.body.dataset.fullscreen === 'entered'"), 'Stage entered fullscreen');
    await evaluate('document.exitFullscreen()');
    await until(() => evaluate("document.body.dataset.fullscreen === 'pass'"), 'Stage exited fullscreen');
    console.log('PASS browser-confirmed fullscreen transitions and Stage source rectangle');
  } else if (publicClipboard) {
    await send('Browser.grantPermissions', { origin: new URL(url).origin, permissions: ['clipboardReadWrite', 'clipboardSanitizedWrite'] });
    await until(() => evaluate("document.body?.dataset.clipboard === 'ready'"), 'OpenFL clipboard');
    await send('Runtime.evaluate', { expression: "document.getElementById('clipboard-write').click()", userGesture: true });
    await until(() => evaluate("navigator.clipboard.readText().then(text => text === '<b>adapter clipboard</b>')"), 'OpenFL system clipboard write');
    await evaluate("document.querySelector('canvas').focus(); navigator.clipboard.writeText('external replacement あ')");
    const paste = { key: 'v', code: 'KeyV', windowsVirtualKeyCode: 86, modifiers: 2 };
    await send('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...paste });
    await send('Input.dispatchKeyEvent', { type: 'keyUp', ...paste });
    await until(() => evaluate("document.body.dataset.clipboard === 'pass'"), 'OpenFL clipboard paste');
    await until(() => evaluate("navigator.clipboard.readText().then(text => text === '')"), 'OpenFL system clipboard clear');
    console.log('PASS browser system clipboard write, paste, and clear');
  } else if (renderEvent) {
    await until(() => evaluate("document.body?.dataset.renderEvent === 'pass'"), 'Public RenderEvent', renderReadinessTimeout);
    console.log('PASS Lime-free public RenderEvent and custom draw order');
  } else if (cachedRenderEvent) {
    await until(() => evaluate("document.body?.dataset.renderEvent === 'pass'"), 'Cached RenderEvent', renderReadinessTimeout);
    console.log('PASS browser cache rebuild, reuse, repaint and translation with OpenFL reference pixels');
  } else if (portableDraw) {
    // PortableDrawProbe prints one <pre> per line; check-portable-draw.mjs compares the saved log.
    assert(process.argv[4], 'Supply the PortableDrawProbe browser log path.');
    await until(() => evaluate("/^(DONE|FAIL) PortableDrawProbe/m.test(document.body?.innerText ?? '')"),
      'PortableDrawProbe completion', renderReadinessTimeout);
    const log = await evaluate("[...document.querySelectorAll('pre')].map(node => node.textContent).join('\\n')");
    await writeFile(process.argv[4], log + '\n');
    console.log(log.split('\n').at(-1));
  } else if (bitmapMaskCapture) {
    const result = await until(() => evaluate('document.body?.dataset.bitmapMaskCapture'), 'Bitmap mask capture', renderReadinessTimeout);
    assert.equal(result, 'pass');
    console.log('PASS BitmapData cached and translucent bitmap masks');
  } else if (stage3D) {
    // Subscribe before navigation so startup exceptions are visible even if the first frame fails.
    const hardDeadline = setTimeout(() => browser.kill('SIGKILL'), renderReadinessTimeout + 1000);
    try {
      await send('Runtime.enable');
      assert.equal(await evaluate('devicePixelRatio'), deviceScaleFactor, 'Stage3D device scale');
      const navigation = await send('Page.navigate', { url });
      assert(!navigation.errorText, navigation.errorText);
      await until(async () => {
        if (demoException) throw demoException;
        const { marker, error } = await evaluate(`({ marker: document.body?.dataset[${JSON.stringify(stage3D.marker)}],
          error: document.body?.dataset.error })`);
        if (demoException) throw demoException;
        if (error) throw new Error(error);
        if (marker && stage3D.expected) assert.equal(marker, stage3D.expected, stage3D.label);
        assert.notEqual(marker, 'fail', stage3D.label);
        return marker === (stage3D.expected ?? 'pass');
      }, stage3D.label, renderReadinessTimeout);
    } finally {
      clearTimeout(hardDeadline);
    }
    const showDpr = stage3D.marker === 'stage3dComposition' || stage3D.marker === 'stage3dZoom';
    console.log(`PASS ${stage3D.message}${showDpr ? ` at DPR ${deviceScaleFactor}` : ''}`);
  } else if (embeddedFont) {
    await until(() => evaluate("document.body?.dataset.embeddedFont === 'pass'"), 'Public embedded font selection');
    console.log('PASS Lime-free embedded font loading and per-field selection');
  } else if (consumerWrap) {
    await until(() => evaluate("document.body?.dataset.consumerWrap === 'pass'"), 'haxelib TextField wrapping');
    console.log('PASS haxelib Chromium TextField wrapping');
  } else if (assetStartup) {
    await until(() => evaluate("document.body?.dataset.assetStartup === 'pass'"), 'Asset library startup');
    console.log('PASS Lime-free manifest startup, deferred assets, and unload');
  } else if (publicText) {
    const canvas = await until(() => evaluate(`document.body?.dataset.flightApp === 'ready'
      ? document.querySelector('canvas').getBoundingClientRect().toJSON() : null`), 'Public TextField layout and focus');
    const glyphRegion = [];
    for (let y = 11; y < 29; y++) {
      for (let x = 12; x < 32; x++) glyphRegion.push([x, y]);
    }
    await until(async () => {
      const [background, ...glyphs] = await samplePixels(send, evaluate, canvas, [[112, 35], ...glyphRegion]);
      return closeColor(background, [255, 255, 255]) && glyphs.some(pixel => closeColor(pixel, [20, 40, 56]));
    }, 'Public TextField background and glyph pixels');
    for (const [key, code, keyCode] of [['a', 'KeyA', 65], ['Backspace', 'Backspace', 8], ['x', 'KeyX', 88]]) {
      const data = { key, code, windowsVirtualKeyCode: keyCode };
      await send('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...data });
      await send('Input.dispatchKeyEvent', { type: 'keyUp', ...data });
    }
    await until(() => evaluate("document.body?.dataset.flightApp === 'editor' && document.activeElement?.tagName === 'INPUT'"),
      'Public TextField native editor');
    for (const text of ['x9', '1bc', 'more']) await send('Input.insertText', { text });
    await until(() => evaluate("document.body?.dataset.flightApp === 'pass'"), 'Public TextField keyboard and change events');
    console.log('PASS Lime-free public TextField pixels, focus and keyboard editing');
  } else if (sharedLimeGamepad) {
    const result = await until(() => evaluate('document.body?.dataset.sharedLimeGamepad'), 'Lime gamepad lifecycle');
    console.log(result);
    console.log('PASS shared Lime gamepad');
  } else if (limeHapticInputValues) {
    const result = await until(() => evaluate('document.body?.dataset.limeHapticInputValues'), 'Lime haptics and controller values');
    console.log(result);
    console.log('PASS Lime haptics and controller values');
  } else if (displayListContainment) {
    await until(() => evaluate("document.body?.dataset.displayListContainment === 'pass'"), 'Public display list containment');
    console.log('PASS public display list containment');
  } else if (wholeTransformAssignment) {
    const result = await until(() => evaluate('document.body?.dataset.wholeTransformAssignment'), 'Public whole Transform assignment');
    const fixture = JSON.parse(await readFile(new URL('../fixtures/integration/xpkg.json', import.meta.url), 'utf8'));
    assert.deepEqual(JSON.parse(result), fixture.transformAssignment);
    console.log(result);
    console.log('PASS whole Transform assignment');
  } else if (shapePaint) {
    const { label, ready, fixture } = shapePaint;
    const bounds = await until(() => evaluate(`document.body?.dataset.${ready} === 'ready'
      ? document.querySelector('canvas')?.getBoundingClientRect().toJSON() : null`), label);
    const { browser } = JSON.parse(await readFile(new URL(`../fixtures/display/${fixture}`, import.meta.url), 'utf8'));
    const pixels = await evaluateScreenshot(send, evaluate, `${JSON.stringify(browser.samples)}.map(([x, y]) =>
      Array.from(context.getImageData(x + ${bounds.x}, y + ${bounds.y}, 1, 1).data).slice(0, 3)
        .map(value => value.toString(16).padStart(2, '0')).join('').toUpperCase())`);
    const tolerance = browser.maxChannelDelta ?? 0;
    const observations = scale9SwiftShader ? browser.swiftShaderEdgeSamples : [];
    for (const [index, [x, y, expected]] of browser.samples.entries()) {
      const matches = color => pixels[index].length === 6 && [0, 2, 4].every(channel =>
        Math.abs(Number.parseInt(pixels[index].slice(channel, channel + 2), 16) -
          Number.parseInt(color.slice(channel, channel + 2), 16)) <= tolerance);
      const edge = observations.find(([px, py]) => px === x && py === y)?.[2];
      assert(matches(expected) || (edge && matches(edge)),
        `${label} pixel (${x}, ${y}) was ${pixels[index]}, expected ${expected}${edge ? ` or ${edge}` : ''}`);
    }
    console.log(JSON.stringify(pixels));
    console.log(`PASS ${label}`);
  } else if (alignedTextLines) {
    const bounds = await until(() => evaluate(`document.body?.dataset.alignedText === 'ready'
      ? document.querySelector('canvas')?.getBoundingClientRect().toJSON() : null`), 'Aligned text lines');
    const { browser } = JSON.parse(await readFile(new URL('../fixtures/display/aligned-text-lines.json', import.meta.url), 'utf8'));
    // Each line's first ink column in each field box: a pixel brighter than the threshold starts ink, and a row with
    // none ends a line.
    const starts = await evaluateScreenshot(send, evaluate, `${JSON.stringify(browser.boxes)}.map(({ box: [x0, y0, width, height] }) => {
      const data = context.getImageData(x0 + ${bounds.x}, y0 + ${bounds.y}, width, height).data;
      const lines = [];
      let inLine = false;
      for (let y = 0; y < height; y++) {
        let first = -1;
        for (let x = 0; x < width; x++) {
          const at = (y * width + x) * 4;
          if ((data[at] + data[at + 1] + data[at + 2]) / 3 > ${browser.threshold}) { first = x; break; }
        }
        if (first < 0) inLine = false;
        else if (!inLine) { lines.push(first); inLine = true; }
        else lines[lines.length - 1] = Math.min(lines[lines.length - 1], first);
      }
      return lines;
    })`);
    for (const [index, { name, starts: expected }] of browser.boxes.entries()) {
      console.log(`${name}: ${starts[index].join(' ')}`);
      assert.deepEqual(starts[index], expected, `${name} line starts`);
    }
    console.log('PASS aligned text lines');
  } else if (textFieldCommit) {
    const trace = await until(() => evaluate('document.body?.dataset.textCommit'), 'Public TextField committed input order');
    for (const event of JSON.parse(trace)) console.log(`text-commit ${event}`);
    console.log('PASS public TextField committed input order');
  } else if (publicStageContact) {
    const canvas = await until(() => evaluate(`document.body?.dataset.contactReady === '1'
      ? document.querySelector('canvas').getBoundingClientRect().toJSON() : null`), 'Public Stage browser contact probe');
    await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 2 });
    const first = { x: canvas.x + 70, y: canvas.y + 30, id: 1, force: 0.625 };
    const second = { x: canvas.x + 140, y: canvas.y + 30, id: 2, force: 0.75 };
    const contact = (type, ...touchPoints) => send('Input.dispatchTouchEvent', { type, touchPoints });
    const records = () => evaluate("JSON.parse(document.body.dataset.contactEvents || '[]')");
    await contact('touchStart', first);
    await contact('touchStart', first, second);
    await contact('touchMove', { ...first, x: first.x + 12 }, second);
    await until(async () => (await records()).find(event => event.type === 'touchMove'), 'Movement of the first contact');
    await contact('touchEnd');
    const events = await until(async () => {
      const contacts = await records();
      return contacts.filter(event => event.type === 'touchTap').length === 2 ? contacts : null;
    }, 'Two independent contact taps');
    for (const [target, primary, stageX, pressure] of [['left', true, 30, 0.625], ['right', false, 100, 0.75]]) {
      const onTarget = events.filter(event => event.target === target);
      const direct = onTarget.filter(event => event.type.startsWith('touch'));
      assert.deepEqual(direct.filter(event => event.type !== 'touchMove').map(event => event.type), ['touchBegin', 'touchEnd', 'touchTap']);
      assert(direct[0].id > 0);
      assert(direct.every(event => event.id === direct[0].id && event.primary === primary && event.stageY === 30));
      assert.deepEqual([direct[0].stageX, direct[0].localX, direct[0].pressure], [stageX, 10, pressure]);
      assert.deepEqual(onTarget.filter(event => event.type !== 'touchMove').map(event => event.type),
        primary ? ['touchBegin', 'mouseDown', 'touchEnd', 'touchTap', 'mouseUp', 'click'] : ['touchBegin', 'touchEnd', 'touchTap']);
    }
    assert.notEqual(events.find(event => event.type === 'touchBegin' && event.target === 'left').id,
      events.find(event => event.type === 'touchBegin' && event.target === 'right').id);
    await contact('touchStart', first);
    await contact('touchCancel');
    const afterCancel = await records();
    assert.deepEqual(afterCancel.slice(events.length).map(event => event.type), ['touchBegin', 'mouseDown', 'touchEnd']);
    await send('Emulation.setTouchEmulationEnabled', { enabled: false });
    await send('Emulation.setDeviceMetricsOverride', { width: 240, height: 140, deviceScaleFactor: 2, mobile: false });
    const scaled = await until(() => evaluate(`(() => {
      const canvas = document.querySelector('canvas');
      if (canvas.width !== 400 || canvas.height !== 200) return null;
      canvas.style.transformOrigin = 'top left';
      canvas.style.transform = 'translate(12px, 8px) scale(0.8)';
      return canvas.getBoundingClientRect().toJSON();
    })()`), 'Stage backing store at device pixel ratio 2');
    assert.deepEqual([scaled.width, scaled.height], [160, 80]);
    const position = { x: scaled.x + 56, y: scaled.y + 24, button: 'left', clickCount: 1 };
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', ...position });
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...position });
    const scaledMouse = (await records()).slice(afterCancel.length).filter(event => !event.type.startsWith('touch'));
    assert.deepEqual(scaledMouse.map(event => [event.type, event.target, event.stageX, event.stageY, event.localX]), [
      ['mouseDown', 'left', 30, 30, 10], ['mouseUp', 'left', 30, 30, 10], ['click', 'left', 30, 30, 10]
    ]);
    console.log('PASS two browser contacts, primary mouse compatibility, cancellation, and Stage coordinates with CSS scaling and DPR 2');
  } else if (publicStageTouch) {
    const canvas = await until(() => evaluate(`document.body?.dataset.flightApp === 'ready'
      ? document.querySelector('canvas').getBoundingClientRect().toJSON() : null`), 'Public Stage touch probe');
    const pointer = (type, x, button, buttons, y = 30) => send('Input.dispatchMouseEvent', {
      type, x: canvas.x + x, y: canvas.y + y, button, buttons, clickCount: 1
    });
    await evaluate(`window.addEventListener('error', event => {
      document.body.dataset.stageInputError = event.message;
    })`);
    const waitForPhase = (phase, description) => until(() => evaluate(`(() => {
      if (document.body.dataset.stageInputError) throw new Error(document.body.dataset.stageInputError);
      return document.body.dataset.flightApp === ${JSON.stringify(phase)};
    })()`), description);
    await pointer('mouseMoved', 180, 'none', 0, 70);
    await pointer('mouseMoved', 218, 'none', 0, 70);
    await waitForPhase('window-left', 'Public Stage pointer leave after motion');
    await pointer('mouseMoved', 70, 'none', 0);
    await pointer('mousePressed', 70, 'left', 1);
    await pointer('mouseMoved', 130, 'none', 1);
    await waitForPhase('left-held', 'Mouse dragged from the plain Sprite onto the button Sprite');
    assert.equal(await evaluate("document.querySelector('canvas').style.cursor"), 'default');
    await pointer('mouseReleased', 130, 'left', 0);
    for (let i = 0; i < 2; i++) {
      await pointer('mousePressed', 130, 'left', 1);
      await pointer('mouseReleased', 130, 'left', 0);
    }
    await waitForPhase('keyboard', 'Mouse-derived touch and click sequence');
    await evaluate(`(() => {
      window.stageKeyDefaults = [];
      for (const type of ['keydown', 'keyup']) {
        window.addEventListener(type, event => {
          if (event.code === 'KeyX' || (event.code === 'Tab' && type === 'keydown')) {
            window.stageKeyDefaults.push([event.code, type, event.defaultPrevented]);
          }
        });
      }
    })()`);
    for (const [key, code, keyCode, modifiers] of [
      ['c', 'KeyC', 67, 2], ['x', 'KeyX', 88, 2], [' ', 'Space', 32, 0],
      ['Tab', 'Tab', 9, 0], ['Tab', 'Tab', 9, 0], ['a', 'KeyA', 65, 0], ['x', 'KeyX', 88, 0]
    ]) {
      for (const type of ['rawKeyDown', 'keyUp']) {
        await send('Input.dispatchKeyEvent', { type, key, code, windowsVirtualKeyCode: keyCode, modifiers });
      }
    }
    await waitForPhase('focus', 'Public Stage keyboard and Tab focus sequence');
    assert.deepEqual(await evaluate('window.stageKeyDefaults'), [
      ['KeyX', 'keydown', true], ['KeyX', 'keyup', true], ['Tab', 'keydown', true],
      ['Tab', 'keydown', true], ['KeyX', 'keydown', true], ['KeyX', 'keyup', true]
    ]);
    await evaluate("document.querySelector('canvas').blur()");
    await waitForPhase('blurred', 'Public Stage canvas blur');
    await evaluate("document.querySelector('canvas').focus()");
    await waitForPhase('drag', 'Public Stage canvas focus restoration');
    for (const [type, x, y, button, buttons] of [
      ['mouseMoved', 50, 70, 'none', 0], ['mousePressed', 50, 70, 'left', 1],
      ['mouseMoved', 149, 86, 'none', 1], ['mouseReleased', 149, 86, 'left', 0], ['mouseMoved', 120, 89, 'none', 0]
    ]) {
      await pointer(type, x, button, buttons, y);
      if (type === 'mouseMoved') await delay(50);
    }
    await waitForPhase('button', 'Public Stage drag bounds and drop target');
    await until(() => evaluate("document.querySelector('canvas').style.cursor === 'text'"), 'Selectable TextField cursor');
    await pointer('mouseMoved', 175, 'none', 0, 68);
    await until(() => evaluate("document.querySelector('canvas').style.cursor === 'pointer'"), 'TextField link cursor');
    await pointer('mouseMoved', 90, 'none', 0, 70);
    await delay(50);
    await pointer('mousePressed', 90, 'left', 1, 70);
    await pointer('mouseReleased', 90, 'left', 0, 70);
    await pointer('mouseMoved', 120, 'none', 0, 89);
    await waitForPhase('pass', 'Public Stage SimpleButton and window closure');
    console.log('PASS public Stage touch, keyboard, window focus, drag, and button state');
  } else if (limeAudio) {
    await until(async () => {
      const error = await evaluate("document.body?.dataset.error");
      if (error) throw new Error(error);
      return evaluate("document.body?.dataset.flightApp === 'pass'");
    }, 'Lime audio playback and pitch', renderReadinessTimeout);
    console.log(await evaluate("document.body.textContent"));
  } else if (sharedLimeBootstrap) {
    await until(() => evaluate("document.body?.dataset.flightApp === 'pass'"), 'Lime bootstrap shared window and metadata');
    console.log('PASS Lime and OpenFL share the existing window, context and close events');
  } else if (sharedLimeTouch) {
    const trace = await until(() => evaluate('document.body?.dataset.limeTouch'), 'Lime touch event trace');
    console.log(trace);
    console.log('PASS Lime touch IDs, pressure, deltas, cancellation and browser mouse emulation');
  } else if (stockOpenFLTools) {
    // Stock OpenFL 9.5.2 built by lime-flight's tools: its document class reaches a 64 x 48 stage
    const message = await until(() => evaluate('document.body?.dataset.stockOpenfl ?? null'), 'the stock OpenFL document on the stage');
    assert(message.startsWith('PASS'), message);
    console.log(message);
  } else if (pageFillResize) {
    // A window of width 0 and height 0 fills the page and follows each browser resize with a resize event, and its
    // canvas takes the new size
    const sized = (width, height) => evaluate(`(() => {
      const [size, resizes] = (document.body?.dataset.pageFill ?? '').split(':');
      const canvas = document.querySelector('canvas');
      return size === '${width}x${height}' && canvas?.style.width === '${width}px' && canvas?.style.height === '${height}px'
        && canvas.width === ${width} && canvas.height === ${height} ? { resizes: Number(resizes) } : null;
    })()`);
    const state = () => evaluate(`JSON.stringify({ pageFill: document.body?.dataset.pageFill,
      canvas: [...document.querySelectorAll('canvas')].map(c => [c.width, c.height, c.style.width, c.style.height]) })`);
    let first, second;
    try {
      first = await until(() => sized(160, 100), 'the page-filling window at 160 x 100');
      await send('Emulation.setDeviceMetricsOverride', { width: 300, height: 200, deviceScaleFactor, mobile: false });
      second = await until(() => sized(300, 200), 'the page-filling window following the browser to 300 x 200');
    } catch (error) {
      console.error(`Page-filling window state: ${await state()}`);
      throw error;
    }
    assert(second.resizes > first.resizes, `The window reported no resize event for the browser resize (${first.resizes} then ${second.resizes})`);
    console.log('PASS page-filling window follows browser resizes');
  } else if (flightApp || publicStage) {
    const canvas = await until(() => evaluate(`document.body?.dataset.flightApp === 'ready'
      ? document.querySelector('canvas').getBoundingClientRect().toJSON() : null`), 'Flight app pixels and asset', renderReadinessTimeout);
    if (publicStage) {
      await until(() => evaluate("document.body?.dataset.buttonCursor === 'pass'"), 'stationary SimpleButton cursor');
      await until(() => evaluate("document.body?.dataset.detachedDraw === 'pass'"), 'detached display tree capture');
      await until(() => evaluate("document.body?.dataset.vectorMaskDraw === 'pass'"), 'display tree vector mask capture');
      await until(() => evaluate("document.body?.dataset.stageMask === 'pass'"), 'public Stage vector mask pixels');
      await until(() => evaluate("document.body?.dataset.bitmapDecode === 'pass'"), 'BitmapData image decoding');
      await until(() => evaluate("document.body?.dataset.bitmapCache === 'pass'"), 'public bitmap cache lifetime');
      await until(() => evaluate("document.body?.dataset.nodeFilters === 'pass'"), 'ordered display object filters');
      await until(() => evaluate("document.body?.dataset.graphicsBlend === 'pass'"), 'ordered Graphics blend overrides');
      await until(() => evaluate("document.body?.dataset.shaderFilter === 'pass'"), 'display ShaderFilter GLSL and uniforms');
      await until(() => evaluate("document.body?.dataset.graphicsShaderFill === 'pass'"), 'Graphics shader paint pixels and cache refresh');
      await until(() => evaluate("document.body?.dataset.tileRendering === 'pass'"), 'Tilemap flags, shaders, blends and clipping');
      await until(() => evaluate("document.body?.dataset.displacementMap === 'pass'"), 'display displacement map and edge modes');
      let scale9Pixels;
      await until(async () => {
        scale9Pixels = await samplePixels(send, evaluate, canvas, [[91, 35], [95, 35], [108, 35], [112, 35], [126, 34], [129, 35], [132, 35]]);
        const expected = [[255, 68, 51], [68, 204, 85], [68, 204, 85], [51, 102, 255], [221, 136, 68], [255, 68, 51], [51, 102, 255]];
        return expected.every((color, index) => closeColor(scale9Pixels[index], color));
      }, () => `scale9Grid pixels (sampled ${JSON.stringify(scale9Pixels)})`);
      await until(async () => {
        const pixels = await samplePixels(send, evaluate, canvas, [[28, 12], [90, 54], [85, 20], [130, 22], [86, 74], [99, 74]]);
        const expected = [[22, 75, 220], [17, 17, 17], [187, 48, 76], [240, 160, 64], [34, 204, 136], [17, 17, 17]];
        return expected.every((color, index) => closeColor(pixels[index], color));
      }, 'Public Sprite, Bitmap, Shape and Tilemap pixels');
    }
    const pointer = { x: canvas.x + 28, y: canvas.y + 12, button: 'left', clickCount: 1 };
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', ...pointer });
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...pointer });
    if (publicStage) {
      assert.equal(await evaluate("document.body?.dataset.flightApp"), 'ready');
      await send('Input.dispatchMouseEvent', { type: 'mousePressed', ...pointer, clickCount: 2 });
      await send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...pointer, clickCount: 2 });
    }
    await until(() => evaluate("document.body?.dataset.flightApp === 'pass'"), 'Flight web pointer ingress');
    console.log(publicStage ? 'PASS Lime-free public display pixels, image decoding, Stage events and click order'
      : 'PASS Lime-free browser asset, WebGL frame, and mouse input');
  } else {
    await checkDisplay(send, evaluate, canvasOnly);
  }
} finally {
  socket?.close();
  browser.kill();
  await exited;
  await rm(profile, { recursive: true, force: true, maxRetries: 5 });
}

async function checkDisplay(send, evaluate, canvasOnly) {
  const rect = await until(() => evaluate(`(() => {
    const canvas = document.querySelector('canvas');
    const bounds = canvas?.getBoundingClientRect();
    return bounds?.width === 160 && bounds.height === 100 ? bounds.toJSON() : null;
  })()`), 'OpenFL canvas');
  const samples = [[20, 22], [85, 28], [130, 55]];
  let pixels;
  await until(async () => {
    pixels = await samplePixels(send, evaluate, rect, samples);
    return closeColor(pixels[0], [228, 67, 50]) && closeColor(pixels[1], [41, 168, 111]) && closeColor(pixels[2], [17, 17, 17]);
  }, () => `Graphics, Bitmap and Stage background pixels (sampled ${JSON.stringify(pixels)})`);
  for (const clickCount of [1, 2]) {
    for (const type of ['mousePressed', 'mouseReleased']) {
      await send('Input.dispatchMouseEvent', { type, x: rect.left + 20, y: rect.top + 22, button: 'left', clickCount });
    }
  }
  await until(() => evaluate("document.body.getAttribute('data-openfl-mouse-down') === 'graphics'"), 'OpenFL mouse-down on Graphics');
  assert.equal(await evaluate("document.body.getAttribute('data-openfl-clicks')"),
    'mouseUp,click,mouseUp,click,doubleClick');
  console.log(`PASS HTML5 ${canvasOnly ? 'Canvas2D' : 'WebGL'} Graphics, Bitmap, and mouse click order`);
}

async function samplePixels(send, evaluate, rect, samples) {
  return evaluateScreenshot(send, evaluate, `${JSON.stringify(samples)}.map(([x, y]) =>
    Array.from(context.getImageData(x + ${rect.left}, y + ${rect.top}, 1, 1).data.slice(0, 3)))`);
}

async function checkFlxInvadersArtwork(send, evaluate, rect) {
  return evaluateScreenshot(send, evaluate, `(() => {
    const left = Math.max(0, Math.ceil(${rect.left}));
    const top = Math.max(0, Math.ceil(${rect.top}));
    const width = Math.min(canvas.width, Math.floor(${rect.right})) - left;
    const height = Math.min(canvas.height, Math.floor(${rect.bottom})) - top;
    if (width <= 0 || height <= 0) return false;
    const { data } = context.getImageData(left, top, width, height);
    // The pinned demo has five differently tinted rows of animated sprites.
    const palette = [0x0000FF, 0x0080FF, 0x008000, 0xFF8000, 0xFF0000];
    const rows = palette.map(() => new Uint32Array(height));
    let titlePixels = 0;
    for (let y = 0; y < height; y++) {
      for (let x = 0; x < width; x++) {
        const i = (y * width + x) * 4;
        const color = (data[i] << 16) | (data[i + 1] << 8) | data[i + 2];
        const tint = palette.indexOf(color);
        if (tint >= 0) rows[tint][y]++;
        if (y < height * 0.08 && x > width * 0.2 && x < width * 0.8 && color === 0xFFFFFF) titlePixels++;
      }
    }
    return titlePixels >= 50 && rows.every(row => {
      const spriteRows = row.filter(count => count >= width * 0.04);
      // The horizontal coverage varies as scan lines cross the sprite silhouettes.
      return spriteRows.length >= height * 0.012 && Math.max(...spriteRows) >= Math.min(...spriteRows) * 1.5;
    });
  })()`);
}

// The frame-clock path: every wait is a number of 60 Hz frames counted from the first frame showing the
// demo's artwork, so the reference and the candidate capture the same game frame.
async function checkSteppedArtwork(send, readFrame, step, { x, y, width, height }, profile, filename) {
  assert(!profile.gamepad, 'The frame clock does not drive gamepad demos');
  // Declared here, not at module level: the check runs from top-level code before later declarations exist.
  const steppedKeys = {
    Left: ['ArrowLeft', 'ArrowLeft', 37], Right: ['ArrowRight', 'ArrowRight', 39],
    Up: ['ArrowUp', 'ArrowUp', 38], Down: ['ArrowDown', 'ArrowDown', 40],
    space: [' ', 'Space', 32], Return: ['Enter', 'Enter', 13],
  };
  const hasInput = profile.actions?.length;
  const settle = framesFor(profile.settleMs ?? 4200);
  if (hasInput) {
    const before = beforeInput(profile);
    await waitForArtworkFrame(readFrame, step, before);
    await captureAtFrame(readFrame, step, filename.replace(/\.png$/, '-before.png'), before, settle);
    for (const action of profile.actions) {
      if (action.key) {
        assert(!action.holdUntilChange && !action.captureAfterRelease, 'The frame clock holds keys for a fixed number of frames');
        const [key, code, windowsVirtualKeyCode] = steppedKeys[action.key] ??
          [action.key, `Key${action.key.toUpperCase()}`, action.key.toUpperCase().charCodeAt(0)];
        await send('Input.dispatchKeyEvent', { type: 'keyDown', key, code, windowsVirtualKeyCode });
        await step(framesFor(action.holdMs ?? 80));
        await send('Input.dispatchKeyEvent', { type: 'keyUp', key, code, windowsVirtualKeyCode });
        await step(framesFor(action.afterMs ?? 100));
        continue;
      }
      assert(action.click || action.move, 'The frame clock drives key and pointer actions');
      const pointer = { x: x + (action.click ?? action.move)[0] * width, y: y + (action.click ?? action.move)[1] * height };
      await send('Input.dispatchMouseEvent', { type: 'mouseMoved', ...pointer });
      if (action.click) {
        await send('Input.dispatchMouseEvent', { type: 'mousePressed', ...pointer, button: 'left', clickCount: 1 });
        await step(framesFor(action.holdMs ?? 80));
        await send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...pointer, button: 'left', clickCount: 1 });
      }
      await step(framesFor(action.afterMs ?? 100));
    }
    const after = afterInput(profile);
    await captureAtFrame(readFrame, step, filename, after, framesFor(after.settleMs));
  } else {
    await waitForArtworkFrame(readFrame, step, profile);
    await captureAtFrame(readFrame, step, filename, profile, settle);
  }
}

async function checkHaxeFlixelArtwork(send, evaluate, demoProfile, filename) {
  // Browser captures wait at least 30 seconds for a demo's scene, before and after input, on both the reference and
  // the candidate: a loaded runner can take longer than the 15-second default, as Tooltips and Transitions did.
  // Declared here, not at module level: the check runs from top-level code before later declarations exist.
  const browserCaptureWindowMs = 30000;
  const profile = {
    ...demoProfile,
    timeoutMs: Math.max(demoProfile.timeoutMs ?? 0, browserCaptureWindowMs),
    beforeTimeoutMs: Math.max(demoProfile.beforeTimeoutMs ?? demoProfile.timeoutMs ?? 0, browserCaptureWindowMs),
  };
  // After a step, wait until the compositor presents it, so a screenshot shows that frame and not the one before.
  const step = async count => { await evaluate(`(window.__flixelStep(${count}), window.__flixelPresented())`); };
  const rect = await until(async () => (profile.frameClock ? await step(1) : null, evaluate(`(() => {
    const bounds = document.querySelector('canvas')?.getBoundingClientRect();
    return bounds?.width > 0 && bounds.height > 0 ? bounds.toJSON() : null;
  })()`)), 'HaxeFlixel canvas', renderReadinessTimeout);
  const { x, y, width, height } = rect;
  const readFrame = async () => {
    const screenshot = await send('Page.captureScreenshot', {
      format: 'png', clip: { x, y, width, height, scale: 1 },
    });
    return Buffer.from(screenshot.data, 'base64');
  };
  if (profile.frameClock) return checkSteppedArtwork(send, readFrame, step, rect, profile, filename);
  const hasInput = profile.gamepad || profile.actions?.length;
  let inputFrame;
  if (hasInput) {
    await captureArtwork(readFrame, filename.replace(/\.png$/, '-before.png'), beforeInput(profile));
  }
  if (profile.gamepad) {
    await evaluate(`(() => {
      const pad = {
        id: 'Virtual Controller', index: 0, connected: true, mapping: 'standard',
        timestamp: performance.now(), axes: [0, 0, 0, 0],
        buttons: Array.from({ length: 17 }, () => ({ pressed: false, touched: false, value: 0 }))
      };
      Object.defineProperty(navigator, 'getGamepads', { value: () => [pad, null, null, null] });
      const connected = new Event('gamepadconnected', { bubbles: true });
      Object.defineProperty(connected, 'gamepad', { value: pad });
      document.querySelector('canvas').dispatchEvent(connected);
    })()`);
    await captureArtwork(readFrame, filename.replace(/\.png$/, '-connected.png'), connectedGamepad(profile));
    await evaluate(`Object.assign(navigator.getGamepads()[0].buttons[0], { pressed: true, touched: true, value: 1 }) && true`);
  } else if (profile.actions?.length) {
    const controls = {
      Left: ['ArrowLeft', 'ArrowLeft', 37], Right: ['ArrowRight', 'ArrowRight', 39],
      Up: ['ArrowUp', 'ArrowUp', 38], Down: ['ArrowDown', 'ArrowDown', 40],
      space: [' ', 'Space', 32], Return: ['Enter', 'Enter', 13],
    };
    for (const action of profile.actions) {
      if (action.text != null) {
        await send('Input.insertText', { text: action.text });
      } else if (action.key) {
        const [key, code, windowsVirtualKeyCode] = controls[action.key] ??
          [action.key, `Key${action.key.toUpperCase()}`, action.key.toUpperCase().charCodeAt(0)];
        const initial = action.holdUntilChange || action.captureAfterRelease ? await readFrame() : null;
        async function waitForInputChange(message) {
          const inputProfile = { ...profile, crop: profile.inputCrop ?? profile.crop };
          return until(async () => {
            const frame = await readFrame();
            return artworkChange(initial, frame, inputProfile) >= profile.minInputChange && frame;
          }, message, 5000);
        }
        await send('Input.dispatchKeyEvent', { type: 'keyDown', key, code, windowsVirtualKeyCode });
        try {
          if (action.holdUntilChange) {
            const responding = await waitForInputChange('HaxeFlixel artwork to respond to the held key');
            if (profile.captureHeldInput) inputFrame = responding;
          } else {
            await delay(action.holdMs ?? 80);
          }
        } finally {
          await send('Input.dispatchKeyEvent', { type: 'keyUp', key, code, windowsVirtualKeyCode });
        }
        if (action.captureAfterRelease) {
          inputFrame = await waitForInputChange('HaxeFlixel artwork to respond after the key was released');
        }
      } else if (action.move) {
        await send('Input.dispatchMouseEvent', {
          type: 'mouseMoved', x: x + action.move[0] * width, y: y + action.move[1] * height,
        });
      } else {
        const pointer = { x: x + action.click[0] * width, y: y + action.click[1] * height, button: 'left', clickCount: 1 };
        await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: pointer.x, y: pointer.y });
        await send('Input.dispatchMouseEvent', { type: 'mousePressed', ...pointer });
        await delay(action.holdMs ?? 80);
        await send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...pointer });
      }
      await delay(action.afterMs ?? 100);
    }
  }
  if (inputFrame) await writeFile(filename, inputFrame);
  else await captureArtwork(readFrame, filename, hasInput ? afterInput(profile) : profile);
}

async function evaluateScreenshot(send, evaluate, readPixels) {
  const { data } = await send('Page.captureScreenshot', { format: 'png' });
  return evaluate(`(async () => {
    const image = new Image();
    image.src = 'data:image/png;base64,${data}';
    await image.decode();
    const canvas = document.createElement('canvas');
    canvas.width = image.width;
    canvas.height = image.height;
    const context = canvas.getContext('2d');
    context.drawImage(image, 0, 0);
    return ${readPixels};
  })()`);
}

function closeColor(actual, expected) {
  return expected.every((value, channel) => Math.abs(actual[channel] - value) <= 3);
}

async function until(check, description, timeout = 10000) {
  const started = performance.now();
  const deadline = started + timeout;
  do {
    const result = await check();
    if (result) return result;
    await delay(100);
  } while (performance.now() < deadline);
  const elapsed = Math.round(performance.now() - started);
  throw new Error(`Timed out waiting for ${typeof description === 'function' ? description() : description} after ${elapsed} ms.`);
}
