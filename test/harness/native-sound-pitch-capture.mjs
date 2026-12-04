import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const [command, ...args] = process.argv.slice(2);
if (!command) throw new Error('Supply the command for SoundChannelPitchProbe');

const directory = await mkdtemp(join(tmpdir(), 'openfl-pitch-'));
const output = join(directory, 'pitch.f32le');
let timer;
try {
  const probe = spawn(command, args, {
    stdio: 'inherit',
    env: {
      ...process.env,
      SDL_AUDIO_DRIVER: 'disk',
      SDL_AUDIO_DISK_OUTPUT_FILE: output,
      SDL_AUDIO_DISK_TIMESCALE: '1',
      SDL_AUDIO_FORMAT: 'F32LE',
      SDL_AUDIO_CHANNELS: '2',
      SDL_AUDIO_FREQUENCY: '44100',
    },
  });
  timer = setTimeout(() => probe.kill(), 15000);
  const [code, signal] = await once(probe, 'exit');
  assert.equal(code, 0, 'SoundChannelPitchProbe exited with ' + (signal ?? code));
  const audio = await readFile(output);

  const leftPeriod = medianPeriod(audio, 0);
  const rightPeriod = medianPeriod(audio, 4);
  assert(Math.abs(leftPeriod - 200) <= 2, `Half-speed period was ${leftPeriod} frames`);
  assert(Math.abs(rightPeriod - 50) <= 2, `Double-speed period was ${rightPeriod} frames`);
  console.log(`PASS captured SDL PCM at 220.5 Hz and 882 Hz (${leftPeriod} and ${rightPeriod} frames per cycle)`);
} finally {
  clearTimeout(timer);
  await rm(directory, { recursive: true, force: true });
}

function medianPeriod(samples, channelOffset) {
  let previousSample = 0;
  let previousCrossing = -1;
  const periods = [];
  for (let offset = channelOffset; offset + 4 <= samples.length; offset += 8) {
    const sample = samples.readFloatLE(offset);
    if (previousSample <= 0 && sample > 0) {
      const frame = (offset - channelOffset) / 8;
      if (previousCrossing >= 0) periods.push(frame - previousCrossing);
      previousCrossing = frame;
    }
    previousSample = sample;
  }
  assert(periods.length > 20, 'The capture contained too few audible cycles');
  periods.sort((left, right) => left - right);
  return periods[Math.floor(periods.length / 2)];
}
