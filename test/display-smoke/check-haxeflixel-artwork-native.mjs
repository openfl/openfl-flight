import { spawn, spawnSync } from 'node:child_process';
import { once } from 'node:events';
import { readFileSync, writeFileSync } from 'node:fs';
import { setTimeout as delay } from 'node:timers/promises';
import { afterInput, captureArtwork } from './haxeflixel-artwork.mjs';

const [profileFile, frameFile, command, ...args] = process.argv.slice(2);
if (!command) throw new Error('Supply a demo profile, a frame PNG path, and the native app command.');
const profile = JSON.parse(readFileSync(profileFile, 'utf8'));
const env = { ...process.env };
if (env.HAXEFLIXEL_APP_PRELOAD) env.LD_PRELOAD = [env.HAXEFLIXEL_APP_PRELOAD, env.LD_PRELOAD].filter(Boolean).join(' ');
const child = spawn(command, args, { stdio: 'inherit', env });
let failure;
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
    if (child.exitCode != null) throw new Error(`Demo exited with status ${child.exitCode} before opening its window`);
    const found = tool('xdotool', ['search', '--onlyvisible', '--pid', String(child.pid)]);
    window = found.stdout?.toString().trim().split('\n')[0];
    if (!window) await delay(50);
  }
  if (!window) throw new Error('The native demo did not open a visible window');
  if (tool('xdotool', ['windowfocus', window]).status !== 0) throw new Error('Could not focus the native demo window');
  function readFrame() {
    if (child.exitCode != null) throw new Error(`Demo exited with status ${child.exitCode} while capturing artwork`);
    const result = tool('import', ['-window', window, 'png:-']);
    return result.status === 0 ? result.stdout : null;
  }
  if (profile.gamepad) {
    await captureArtwork(readFrame, frameFile.replace(/\.png$/, '-before.png'), { ...profile, minColors: 2, minForeground: 0.001 });
    writeFileSync(env.OPENFL_GAMEPAD_ARTWORK_TRIGGER, '');
  }
  if (profile.actions?.length) {
    await captureArtwork(readFrame, frameFile.replace(/\.png$/, '-before.png'), {
      ...profile, requiredColors: profile.beforeRequiredColors ?? profile.requiredColors,
      motionCrop: profile.beforeMotionCrop ?? profile.motionCrop, maxMotion: profile.compareBefore ? profile.maxMotion : 1,
    });
    const geometry = tool('xdotool', ['getwindowgeometry', '--shell', window]).stdout.toString();
    const width = Number(geometry.match(/^WIDTH=(\d+)$/m)?.[1]);
    const height = Number(geometry.match(/^HEIGHT=(\d+)$/m)?.[1]);
    if (!width || !height) throw new Error('Could not measure the native demo window');
    for (const action of profile.actions) {
      const click = action.click?.map((fraction, axis) => String(Math.round(fraction * (axis ? height : width))));
      const args = action.key ? ['keydown', action.key] : ['mousemove', '--window', window, ...click, 'mousedown', '1'];
      const finish = action.key ? ['keyup', action.key] : ['mouseup', '1'];
      if (tool('xdotool', args).status !== 0) throw new Error('Could not send native demo input');
      await delay(action.holdMs ?? 80);
      if (tool('xdotool', finish).status !== 0) throw new Error('Could not release native demo input');
      await delay(action.afterMs ?? 100);
    }
  }
  await captureArtwork(readFrame, frameFile, profile.actions?.length || profile.gamepad ? afterInput(profile) : profile);
  console.log('PASS native HaxeFlixel artwork');
} finally {
  child.kill('SIGKILL');
  await exited;
}
