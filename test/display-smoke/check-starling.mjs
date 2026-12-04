import { createHash } from 'node:crypto';
import { mkdir, writeFile } from 'node:fs/promises';
import path from 'node:path';

const game = 'starling.core.Starling.current.root';
const menu = game + '.Game__mainMenu';
const currentScene = game + '.Game__currentScene';
const menuReady = `Boolean(globalThis.starling?.core?.Starling?.current?.root?.Game__mainMenu?.parent)`;
const firstError = 'document.documentElement.dataset.openflError';
const pause = milliseconds => new Promise(resolve => setTimeout(resolve, milliseconds));
const coreScenes = ['TextureScene', 'TouchScene', 'TextScene', 'AnimationScene', 'CustomHitTestScene', 'MovieScene',
  'FilterScene', 'BlendModeScene', 'RenderTextureScene', 'BenchmarkScene', 'MaskScene', 'Sprite3DScene'];

export async function exerciseStarling(send, evaluate, output) {
  await mkdir(output, { recursive: true });
  await send('Emulation.setDeviceMetricsOverride', { width: 640, height: 560, deviceScaleFactor: 1, mobile: false });
  await poll(() => evaluate(`(() => {
    const parent = openfl.Lib.current;
    const demo = Array.from({ length: parent.numChildren }, (_, index) => parent.getChildAt(index))
      .find(child => child instanceof Demo_Web);
    return demo != null && demo.Demo_Web__background == null && demo.Demo_Web__progressBar == null;
  })()`), 4000, 'loading overlay removal');
  const layout = await evaluate(`(() => {
    const menu = ${menu};
    const rect = document.querySelector('canvas').getBoundingClientRect();
    const children = Array.from({ length: menu.numChildren }, (_, index) => menu.getChildAt(index));
    const bounds = item => ({ x: item.x, y: item.y, width: item.width, height: item.height });
    return {
      canvas: { x: rect.x, y: rect.y, width: rect.width, height: rect.height },
      driver: bounds(children[0]),
      buttons: children.filter(item => item.name?.startsWith('scenes::'))
        .map(item => ({ ...bounds(item), name: item.name, label: item.text, font: item.textFormat.font })),
    };
  })()`);
  const screenshot = () => capture(send, layout.canvas);
  const menuFrame = await screenshot();
  await saveFrame(output, 'menu', menuFrame);
  let pixels;
  try {
    pixels = await evaluate(pixelComparison(menuFrame, layout));
  } catch (error) {
    pixels = { pass: false, error: error.message };
  }
  const scenes = [];
  const inputProfiles = {};
  for (const button of layout.buttons) {
    for (const input of ['mouse', 'touch']) {
      const result = { scene: button.name, label: button.label, input, entered: false, firstFrameMs: null, returned: false };
      const started = performance.now();
      scenes.push(result);
      try {
        await send('Emulation.setTouchEmulationEnabled', { enabled: input === 'touch' });
        await poll(() => evaluate(menuReady), 8000, 'main menu');
        inputProfiles[input] ??= await evaluate(`({
          version: openfl.system.Capabilities.version,
          playerType: openfl.system.Capabilities.playerType,
          touchscreenType: openfl.system.Capabilities.touchscreenType,
          supportsCursor: openfl.ui.Mouse.supportsCursor,
          supportsTouchEvents: openfl.ui.Multitouch.supportsTouchEvents,
          inputMode: openfl.ui.Multitouch.inputMode,
          maxTouchPoints: navigator.maxTouchPoints,
          devicePixelRatio
        })`);
        await evaluate(`(() => {
          delete ${firstError};
          const installed = Array.isArray(window.starlingExerciseInput);
          window.starlingExerciseInput = [];
          if (!installed) {
            for (const type of ['mousedown', 'mouseup', 'touchstart', 'touchend']) {
              document.addEventListener(type, () => window.starlingExerciseInput.push(type), true);
            }
          }
        })()`);
        const before = digest(await screenshot());
        const start = performance.now();
        await click(send, layout.canvas, button, input);
        await poll(async () => {
          const error = await evaluate(firstError);
          if (error) throw new Error(error);
          return evaluate(`globalThis.starling?.core?.Starling?.current?.root?.Game__currentScene != null`);
        }, 1800, 'scene entry from the menu');
        result.entered = true;
        try {
          await poll(async () => {
            const error = await evaluate(firstError);
            if (error) throw new Error(error);
            const frame = await screenshot();
            if (digest(frame) === before) return false;
            result.firstFrameMs = Math.round(performance.now() - start);
            const filename = button.name.split('::').at(-1) + '-' + input;
            await saveFrame(output, filename, frame);
            result.frame = filename + '.png';
            return true;
          }, 1200, 'first changed frame');
        } catch (error) {
          result.frameError = error.message;
        }
        if (button.name === 'scenes::TextScene') {
          const frame = await screenshot();
          result.bitmapFont = await evaluate(bitmapFontComparison(frame, currentScene));
        }
        const back = await evaluate(`(() => {
          const star = starling.core.Starling.current;
          const button = ${currentScene}?.getChildByName('backButton');
          if (!button) return null;
          const bounds = button.getBounds(star.stage);
          // Starling applies its default 15-point bottom gesture margin to
          // the WEB platform. Part of the Back button sits inside that margin.
          const bottom = star.stage.stageHeight - (star.discardSystemGestures ? 15 : 0);
          return { x: bounds.x, y: bounds.y, width: bounds.width, height: Math.min(bounds.bottom, bottom) - bounds.y };
        })()`);
        if (!back || back.height <= 0) throw new Error('Back button has no clickable area inside the viewport');
        result.back = { bounds: back, ...await click(send, layout.canvas, back, input) };
        await poll(() => evaluate(menuReady), 1800, 'return to the menu');
        result.returned = true;
      } catch (error) {
        result.error = error.message;
      }
      result.exception = await evaluate(firstError) ?? null;
      result.events = await evaluate('window.starlingExerciseInput ?? []');
      result.elapsedMs = Math.round(performance.now() - started);
      await writeFile(path.join(output, 'progress.json'), JSON.stringify({ pixels, scenes, inputProfiles }, null, 2) + '\n');
      if (!result.returned && (result.exception || !(await evaluate(menuReady)))) {
        const previousPage = await evaluate('performance.timeOrigin');
        await send('Page.reload');
        try {
          await poll(() => evaluate(`performance.timeOrigin !== ${previousPage} && (${menuReady})`).catch(() => false),
            8000, 'menu after reloading');
        } catch (error) {
          return { pass: false, pixels, scenes, inputProfiles, recoveryError: error.message };
        }
      }
    }
  }
  const missingScenes = coreScenes.filter(name => !layout.buttons.some(button => button.name === 'scenes::' + name));
  const pass = pixels.pass && !missingScenes.length && scenes.every(scene => scene.entered && scene.returned
    && scene.firstFrameMs !== null && !scene.exception && (!scene.bitmapFont || scene.bitmapFont.pass));
  return { pass, pixels, scenes, inputProfiles, missingScenes, videoPresent: layout.buttons.some(button => /video/i.test(button.name)) };
}

async function click(send, canvas, bounds, input) {
  const x = canvas.x + Math.min(319, bounds.x + bounds.width / 2) * canvas.width / 320;
  const y = canvas.y + Math.min(479, bounds.y + bounds.height / 2) * canvas.height / 480;
  if (input === 'touch') {
    await send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
    await send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  } else {
    await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
    const position = { x, y, button: 'left', clickCount: 1 };
    await send('Input.dispatchMouseEvent', { type: 'mousePressed', ...position });
    await send('Input.dispatchMouseEvent', { type: 'mouseReleased', ...position });
  }
  return { x, y };
}

async function poll(check, timeout, description) {
  const end = performance.now() + timeout;
  do {
    if (await check()) return;
    await pause(50);
  } while (performance.now() < end);
  throw new Error('Timed out waiting for ' + description);
}

async function capture(send, clip) {
  return (await send('Page.captureScreenshot', { format: 'png', clip: { ...clip, scale: 1 }, captureBeyondViewport: true })).data;
}

function digest(frame) {
  return createHash('sha256').update(frame).digest('hex');
}

function saveFrame(output, name, frame) {
  return writeFile(path.join(output, name + '.png'), Buffer.from(frame, 'base64'));
}

function pixelComparison(frame, layout) {
  return `(async () => {
    const load = async url => {
      const source = new Image();
      source.src = url;
      await source.decode();
      const canvas = document.createElement('canvas');
      canvas.width = source.naturalWidth;
      canvas.height = source.naturalHeight;
      const context = canvas.getContext('2d', { willReadFrequently: true });
      context.drawImage(source, 0, 0);
      return { width: canvas.width, height: canvas.height, pixels: context.getImageData(0, 0, canvas.width, canvas.height).data };
    };
    const [actual, background, atlas, atlasXml] = await Promise.all([
      load('data:image/png;base64,' + ${JSON.stringify(frame)}),
      load('./starling-expected/background.jpg'),
      load('./starling-expected/atlas.png'),
      fetch('./starling-expected/atlas.xml').then(response => response.text())
    ]);
    const { buttons, driver } = ${JSON.stringify(layout)};
    const region = new DOMParser().parseFromString(atlasXml, 'application/xml').querySelector('SubTexture[name="button"]');
    if (!region) throw new Error('Pinned atlas lacks the button texture');
    const atlasX = Number(region.getAttribute('x'));
    const atlasY = Number(region.getAttribute('y'));
    const frameY = Number(region.getAttribute('frameY'));
    const pixel = (image, x, y) => image.pixels.subarray((Math.floor(y) * image.width + Math.floor(x)) * 4, (Math.floor(y) * image.width + Math.floor(x)) * 4 + 4);
    const current = (x, y) => pixel(actual, x * actual.width / 320, y * actual.height / 480);
    const backdrop = (x, y) => pixel(background, x * background.width / 320, y * background.height / 480);
    const distance = (a, b) => Math.max(...[0, 1, 2].map(i => Math.abs(a[i] - b[i])));
    const score = (errors, tolerance) => {
      const matches = errors.filter(value => value <= tolerance).length;
      return { pass: errors.length > 0 && matches / errors.length >= 0.8, matches, samples: errors.length, tolerance };
    };
    const backgroundErrors = [];
    for (let y = 150; y < 395; y += 9)
      for (const x of [4, 12, 160, 304, 314])
        backgroundErrors.push(distance(current(x, y), backdrop(x, y)));

    const buttonResults = buttons.map(button => {
      const errors = [];
      const corner = current(button.x + 10, button.y + 10);
      let textured = false;
      for (let y = 2; y < 12; y++) {
        for (let x = 2; x < 12; x++) {
          const expected = pixel(atlas, atlasX + x, atlasY + y + frameY);
          if (expected[3] > 240) {
            const observed = current(button.x + x, button.y + y);
            errors.push(distance(observed, expected));
            textured ||= distance(observed, corner) > 8;
          }
        }
      }
      let ink = 0;
      for (let y = 12; y < 30; y++) {
        const bodyColor = current(button.x + 14, button.y + y);
        for (let x = 18; x < button.width - 18; x++) {
          if (distance(current(button.x + x, button.y + y), bodyColor) > 40) ink++;
        }
      }
      const texture = score(errors, 32);
      texture.pass &&= textured;
      return { label: button.label, font: button.font, texture, labelInk: { pass: ink >= 18, pixels: ink } };
    });

    let ink = 0;
    for (let y = 435; y < Math.min(475, driver.y + driver.height); y++) {
      for (let x = driver.x + 4; x < driver.x + driver.width - 4; x++) {
        const sample = current(x, y);
        if (distance(sample, backdrop(x, y)) > 32
            && distance(sample, current(x + 2, y)) > 30) ink++;
      }
    }
    const backgroundResult = score(backgroundErrors, 16);
    return {
      pass: backgroundResult.pass && buttonResults.length > 0
        && buttonResults.every(button => button.texture.pass && button.labelInk.pass) && ink >= 30,
      background: backgroundResult, buttons: buttonResults, driverLabel: { pass: ink >= 30, pixels: ink }
    };
  })()`;
}

function bitmapFontComparison(frame, scene) {
  return `(async () => {
    const scene = ${scene};
    const children = Array.from({length: scene.numChildren}, (_, index) => scene.getChildAt(index));
    const label = children.find(item => item.format?.font?.toLowerCase() === 'desyrel');
    if (!label) return { pass: false, reason: 'Desyrel TextField is absent' };
    const [fontXml, atlas, background, screen] = await Promise.all([
      fetch('./starling-expected/desyrel.fnt').then(response => response.text()),
      decode('./starling-expected/desyrel.png'),
      decode('./starling-expected/background.jpg'),
      decode('data:image/png;base64,' + ${JSON.stringify(frame)})
    ]);
    const glyph = new DOMParser().parseFromString(fontXml, 'application/xml').querySelector('char[id="73"]');
    if (!glyph) throw new Error('Pinned Desyrel font lacks capital I');
    const [x, y, width, height] = ['x', 'y', 'width', 'height'].map(key => Number(glyph.getAttribute(key)));
    const mask = [];
    for (let dy = 0; dy < height; dy++) {
      for (let dx = 0; dx < width; dx++) {
        const index = ((y + dy) * atlas.width + x + dx) * 4;
        const alpha = atlas.pixels[index + 3];
        if (alpha > 245 || alpha < 10) mask.push([dx, dy, index, alpha > 245]);
      }
    }
    const ink = mask.filter(pixel => pixel[3]).length;
    const empty = mask.length - ink;
    let best = 0;
    for (let top = Math.ceil(label.y); top + height < Math.min(480, label.y + label.height); top++) {
      for (let left = Math.ceil(label.x); left + width < Math.min(320, label.x + label.width); left++) {
        let hits = 0;
        let misses = 0;
        for (const [dx, dy, index, filled] of mask) {
          const offset = (Math.floor((top + dy) * screen.height / 480) * screen.width
            + Math.floor((left + dx) * screen.width / 320)) * 4;
          const backdropOffset = (Math.floor((top + dy) * background.height / 480) * background.width
            + Math.floor((left + dx) * background.width / 320)) * 4;
          const expected = filled ? atlas.pixels : background.pixels;
          const expectedOffset = filled ? index : backdropOffset;
          const error = Math.max(...[0, 1, 2].map(channel =>
            Math.abs(screen.pixels[offset + channel] - expected[expectedOffset + channel])));
          if (error <= (filled ? 50 : 24)) {
            if (filled) hits++;
            else misses++;
          }
        }
        best = Math.max(best, Math.min(hits / ink, empty > 0 ? misses / empty : 0));
      }
    }
    return { pass: best >= 0.75, font: label.format.font, glyph: 'I', match: best };

    async function decode(url) {
      const source = new Image();
      source.src = url;
      await source.decode();
      const canvas = document.createElement('canvas');
      canvas.width = source.naturalWidth;
      canvas.height = source.naturalHeight;
      const context = canvas.getContext('2d');
      context.drawImage(source, 0, 0);
      return { width: canvas.width, height: canvas.height, pixels: context.getImageData(0, 0, canvas.width, canvas.height).data };
    }
  })()`;
}
