import { spawn, spawnSync } from 'node:child_process';
import { once } from 'node:events';
import { readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { setTimeout as delay } from 'node:timers/promises';
import { afterInput, artworkChange, beforeInput, captureArtwork, captureFlixelArtworkStep, connectedGamepad } from './haxeflixel-artwork.mjs';

const [profileFile, frameFile, command, ...args] = process.argv.slice(2);
if (!command) throw new Error('Supply a demo profile, a frame PNG path, and the native app command.');
const profile = JSON.parse(readFileSync(profileFile, 'utf8'));
const env = { ...process.env };
const steps = profile.flixelArtworkSteps;
const stepFile = `${frameFile}.step`;
if (steps) {
  if (profile.actions?.length !== 1 || !profile.actions[0].click)
    throw new Error('The FlxEffectSprite artwork steps require one pointer click');
  rmSync(stepFile, { force: true });
  env.OPENFL_FLIXEL_ARTWORK_STEP = stepFile;
}
if (env.HAXEFLIXEL_APP_PRELOAD) env.LD_PRELOAD = [env.HAXEFLIXEL_APP_PRELOAD, env.LD_PRELOAD].filter(Boolean).join(' ');
const child = spawn(command, args, { stdio: 'inherit', env });
let failure;
let inputFrame;
const exited = once(child, 'close').catch(error => failure = error);

function tool(program, args) {
  const result = spawnSync(program, args, { timeout: 3000, maxBuffer: 16 * 1024 * 1024 });
  if (result.error && result.error.code !== 'ETIMEDOUT') throw result.error;
  return result;
}

try {
  let window;
  for (let i = 0; i < 200 && !window; i++) {
    if (failure) throw failure;
    if (child.exitCode != null || child.signalCode != null)
      throw new Error(`Demo exited with status ${child.exitCode ?? child.signalCode} before opening its window`);
    const found = tool('xdotool', ['search', '--onlyvisible', '--pid', String(child.pid)]);
    window = found.stdout?.toString().trim().split('\n')[0];
    if (!window) await delay(50);
  }
  if (!window) throw new Error('The native demo did not open a visible window');
  if (tool('xdotool', ['windowfocus', '--sync', window]).status !== 0) throw new Error('Could not focus the native demo window');
  function readFrame() {
    if (child.exitCode != null || child.signalCode != null)
      throw new Error(`Demo exited with status ${child.exitCode ?? child.signalCode} while capturing artwork`);
    const result = tool('import', ['-window', window, 'png:-']);
    return result.status === 0 ? result.stdout : null;
  }
  async function atStep(step, artworkProfile) {
    const pending = `${stepFile}.pending`;
    writeFileSync(pending, `${step}\n`);
    renameSync(pending, stepFile);
    return captureFlixelArtworkStep(readFrame, step, artworkProfile);
  }
  function requireMotion(previous, next, artworkProfile) {
    if (artworkChange(previous, next, { crop: artworkProfile.motionCrop, channelTolerance: 8 }) < 0.0001)
      throw new Error('The FlxEffectSprite did not move between the presented artwork steps');
  }
  async function waitForInputChange(initial, crop, minimum, message) {
    const deadline = performance.now() + 5000;
    let pressed;
    do {
      pressed = readFrame();
      if (pressed && artworkChange(initial, pressed, { crop }) >= minimum) return pressed;
      await delay(70);
    } while (performance.now() < deadline);
    if (pressed) writeFileSync(frameFile.replace(/\.png$/, '-pressed.png'), pressed);
    throw new Error(message);
  }
  const gamepadTrigger = profile.gamepad && env.OPENFL_GAMEPAD_ARTWORK_TRIGGER;
  const hasInput = gamepadTrigger || profile.actions?.length;
  let beforeFrame;
  let hoverFrame;
  if (steps) {
    const artworkProfile = beforeInput(profile);
    const moving = await atStep(steps.motion, artworkProfile);
    beforeFrame = await atStep(steps.before, artworkProfile);
    requireMotion(moving, beforeFrame, artworkProfile);
    writeFileSync(frameFile.replace(/\.png$/, '-before.png'), beforeFrame);
  } else if (hasInput) {
    await captureArtwork(readFrame, frameFile.replace(/\.png$/, '-before.png'), beforeInput(profile));
  }
  if (gamepadTrigger) {
    writeFileSync(gamepadTrigger, '');
    await captureArtwork(readFrame, frameFile.replace(/\.png$/, '-connected.png'), connectedGamepad(profile));
    writeFileSync(env.OPENFL_GAMEPAD_ARTWORK_PRESS, '');
  } else if (profile.actions?.length) {
    const geometry = tool('xdotool', ['getwindowgeometry', '--shell', window]).stdout.toString();
    const width = Number(geometry.match(/^WIDTH=(\d+)$/m)?.[1]);
    const height = Number(geometry.match(/^HEIGHT=(\d+)$/m)?.[1]);
    if (!width || !height) throw new Error('Could not measure the native demo window');
    for (const action of profile.actions) {
      if (action.text != null) {
        const initial = readFrame();
        if (!initial) throw new Error('Could not capture the native demo before typing');
        if (tool('xdotool', ['type', '--clearmodifiers', '--', action.text]).status !== 0) {
          throw new Error('Could not type into the native demo');
        }
        if (profile.minInputChange != null) {
          await waitForInputChange(initial, profile.inputCrop, profile.minInputChange, 'The demo artwork did not respond to typing');
        }
        await delay(action.afterMs ?? 100);
        continue;
      }
      const position = action.click ?? action.move;
      if (position) {
        const point = position.map((fraction, axis) => String(Math.round(fraction * (axis ? height : width))));
        if (tool('xdotool', ['mousemove', '--sync', '--window', window, ...point]).status !== 0) {
          throw new Error('Could not move the native demo pointer');
        }
        await delay(80);
      }
      if (action.move) {
        await delay(action.afterMs ?? 100);
        continue;
      }
      if (steps) hoverFrame = await atStep(steps.hover, beforeInput(profile));
      const args = action.key ? ['keydown', action.key] : ['mousedown', '1'];
      const finish = action.key ? ['keyup', action.key] : ['mouseup', '1'];
      const expectChange = action.pressedCrop || action.holdUntilChange || action.captureAfterRelease;
      const initial = expectChange ? readFrame() : null;
      if (expectChange && !initial) throw new Error('Could not capture the native demo before input');
      if (tool('xdotool', args).status !== 0) throw new Error('Could not send native demo input');
      try {
        if (steps) {
          await atStep(steps.pressed, beforeInput(profile));
        } else if (action.pressedCrop) {
          await waitForInputChange(initial, action.pressedCrop, 0.03, 'The demo button did not show a pressed state');
        } else if (action.holdUntilChange) {
          const responding = await waitForInputChange(initial, profile.inputCrop, profile.minInputChange,
            'The demo artwork did not respond to the held key');
          if (profile.captureHeldInput) inputFrame = responding;
        } else {
          await delay(action.holdMs ?? 80);
        }
      } finally {
        if (tool('xdotool', finish).status !== 0) throw new Error('Could not release native demo input');
      }
      if (action.captureAfterRelease) {
        inputFrame = await waitForInputChange(initial, profile.inputCrop, profile.minInputChange,
          'The demo artwork did not respond after input was released');
      }
      await delay(action.afterMs ?? 100);
    }
  }
  if (steps) {
    const artworkProfile = afterInput(profile);
    const following = await atStep(steps.after, artworkProfile);
    requireMotion(beforeFrame, following, artworkProfile);
    const inputChange = artworkChange(hoverFrame, following, { ...profile, crop: profile.inputCrop });
    if (inputChange < profile.minInputChange)
      throw new Error(`The Outline click changed only ${(100 * inputChange).toFixed(2)}% of the button after hover`);
    writeFileSync(frameFile, following);
    console.log(`Captured presented FlxEffectSprite updates ${steps.before} and ${steps.after}. Outline changed ${(100 * inputChange).toFixed(2)}% after hover.`);
  } else if (inputFrame) writeFileSync(frameFile, inputFrame);
  else await captureArtwork(readFrame, frameFile, hasInput ? afterInput(profile) : profile.gamepad ? beforeInput(profile) : profile);
  console.log('PASS native HaxeFlixel artwork');
} finally {
  child.kill('SIGKILL');
  await exited;
  if (steps) {
    rmSync(stepFile, { force: true });
    rmSync(`${stepFile}.pending`, { force: true });
  }
}
