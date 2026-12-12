import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createMonoPcmWave } from './pcm-wave.mjs';

const commandLine = process.argv.slice(2);
const staticOnly = commandLine[0] === '--static';
const vorbis = commandLine[0] === '--vorbis';
const suspend = commandLine[0] === '--suspend';
const openalStatic = commandLine[0] === '--openal-static';
const openalQueue = commandLine[0] === '--openal-queue';
const openalSpatial = commandLine[0] === '--openal-spatial';
const limeListener = commandLine[0] === '--lime-listener';
const openal = openalStatic || openalQueue || openalSpatial || limeListener;
const deviceCapture = suspend || openal;
if (staticOnly || deviceCapture || vorbis) commandLine.shift();
const [command, ...args] = commandLine;
if (!command) throw new Error('Supply the command for the native audio probe');

const work = await mkdtemp(join(tmpdir(), 'openfl-audio-capture-'));
const output = join(work, 'mixed.f32le');
const clip = join(work, 'pending.wav');
const sampleRate = 44100;
let timer;
try {
  if (!deviceCapture && !vorbis) await writeFile(clip, createMonoPcmWave(sampleRate, 3528, () => -16384));
  const input = vorbis ? fileURLToPath(new URL('../fixtures/media/vorbis-left-tone.ogg', import.meta.url)) : clip;
  const probe = spawn(command, deviceCapture ? args : [...args, input], {
    stdio: 'inherit',
    env: {
      ...process.env,
      SDL_AUDIO_DRIVER: 'disk',
      SDL_AUDIO_DISK_OUTPUT_FILE: output,
      SDL_AUDIO_DISK_TIMESCALE: '1',
      SDL_AUDIO_FORMAT: 'F32LE',
      SDL_AUDIO_CHANNELS: '2',
      SDL_AUDIO_FREQUENCY: String(sampleRate),
      ...(vorbis ? { OPENFL_FLIGHT_AUDIO_STALL: '1' } : {}),
      ...(openal ? { OPENFL_AL_CAPTURE: '1' } : {}),
    },
  });
  timer = setTimeout(() => probe.kill(), 15000);
  const [code, signal] = await once(probe, 'exit');
  assert.equal(code, 0, 'The native audio probe exited with ' + (signal ?? code));

  const audio = await readFile(output);
  assert.equal(audio.length % 8, 0);
  if (openalStatic) checkOpenALStaticCapture(audio);
  else if (openalQueue) checkOpenALQueueCapture(audio);
  else if (openalSpatial || limeListener) checkOpenALSpatialCapture(audio, limeListener);
  else if (suspend) checkSuspendedCapture(audio);
  else if (vorbis) checkVorbisRepeat(audio);
  else checkSoundCapture(audio);
} finally {
  clearTimeout(timer);
  await rm(work, { recursive: true, force: true });
}

function checkVorbisRepeat(audio) {
  const loopBytes = 2048 * 8;
  const silent = offset => audio.readFloatLE(offset) === 0 && audio.readFloatLE(offset + 4) === 0;
  let start = 0;
  while (start < audio.length && silent(start)) start += 8;
  const end = start + loopBytes * 2;
  assert(end <= audio.length, 'The Vorbis capture ended before two loops');
  for (let offset = start; offset < end; offset += 8) {
    assert(!silent(offset), 'The Vorbis repeat contains a silent frame');
  }
  assert(audio.subarray(start, start + loopBytes).equals(audio.subarray(start + loopBytes, end)),
    'The two Vorbis loops contain different samples');
  console.log('PASS contiguous native Vorbis repeats during an application-thread stall');
}

function checkOpenALSpatialCapture(audio, limeListener) {
  const cone = Math.SQRT1_2 / 16;
  const levels = [[0, 0.05], [0.05, 0], [0.2, 0], [0.1, 0],
    ...(limeListener ? [[0.1, -0.05], [0.375, 0], [0.4375, -0.375]] : [[cone, cone], [0, 0.25], [0.375, 0]])];
  const counts = levels.map(() => 0);
  const order = [];
  const near = (value, level) => Math.abs(value - level) < 0.0005;
  let first = -1;
  let last = -1;
  for (let offset = 0; offset < audio.length; offset += 8) {
    const left = audio.readFloatLE(offset);
    const right = audio.readFloatLE(offset + 4);
    const phase = levels.findIndex(([l, r]) => near(left, l) && near(right, r));
    if (phase < 0) {
      assert(near(left, 0) && near(right, 0), `Unexpected OpenAL spatial gains ${left}/${right}`);
      continue;
    }
    if (order.at(-1) !== phase) order.push(phase);
    counts[phase]++;
    if (phase < 4) {
      if (first < 0) first = offset / 8;
      last = offset / 8;
    }
  }
  assert.deepEqual(order, [0, 1, 2, 3, 4, 5, 6], 'OpenAL spatial controls took effect out of order');
  assert(counts[0] >= 8192, 'OpenAL applied a listener change before its context was selected or processed');
  assert(counts.slice(0, 4).every(count => count >= 2048), 'A live listener change did not reach the mixer');
  assert.equal(counts.slice(0, 4).reduce((sum, count) => sum + count), 32768, 'Changing listener settings repeated or skipped PCM');
  assert.equal(last - first + 1, 32768, 'Changing listener settings interrupted playback');
  if (limeListener) {
    assert.deepEqual(counts.slice(4, 6), [4096, 8192], 'Lime AudioSource lost stereo or Doppler playback frames');
    assert(counts[6] >= 4096 && counts[6] < 16384, 'Destroying the context did not stop the live Lime source');
    console.log('PASS Lime AudioSource listener capture (context isolation, stereo, Doppler, shutdown and muted Vorbis)');
  } else {
    assert.deepEqual(counts.slice(4), [4096, 4096, 8192], 'Cone, relative position or Doppler playback changed duration');
    console.log('PASS OpenAL spatial capture (live listener, distance and cone gain, relative position and Doppler)');
  }
}

function checkOpenALQueueCapture(audio) {
  const values = [[0.25, -0.125], [-0.5, 0.125], [0.375, -0.25], [-0.125, -0.375], [0.125, 0.5], [0, 0.0625]];
  const counts = [0, 0, 0];
  const order = [];
  let streamStart = -1;
  let streamEnd = -1;
  let loopStart = -1;
  let loopEnd = -1;
  let loopFrames = 0;
  const near = (value, expected) => Math.abs(value - expected) < 0.0005;
  for (let offset = 0; offset < audio.length; offset += 8) {
    const left = audio.readFloatLE(offset);
    const right = audio.readFloatLE(offset + 4);
    const frame = offset / 8;
    const tag = values.findIndex(([l, r]) => near(left, l) && near(right, r));
    if (tag < 0) {
      assert(near(left, 0) && near(right, 0), 'OpenAL emitted an unexpected queued sample');
    } else if (tag < counts.length) {
      if (streamStart < 0) streamStart = frame;
      streamEnd = frame;
      if (order.at(-1) !== tag) order.push(tag);
      counts[tag]++;
    } else {
      if (loopStart < 0) loopStart = frame;
      loopEnd = frame;
      const position = (frame - loopStart) % 768;
      const expected = position === 255 || position === 767 ? 5 : position < 255 ? 3 : 4;
      assert.equal(tag, expected, 'OpenAL changed the order of the looped buffers');
      loopFrames++;
    }
  }
  assert.deepEqual(counts, [8192, 6144, 4096], 'OpenAL skipped or repeated queued PCM');
  assert.deepEqual(order, [0, 1, 2], 'OpenAL changed the queue order when appending');
  assert.equal(streamEnd - streamStart + 1, counts.reduce((sum, count) => sum + count, 0), 'OpenAL inserted silence during a live refill');
  assert(loopFrames >= 4096, 'The OpenAL queue stopped looping early');
  assert.equal(loopEnd - loopStart + 1, loopFrames, 'OpenAL inserted silence inside a queue loop');
  console.log(`PASS OpenAL queue capture (${counts.join('/')} ordered frames, ${loopFrames} gapless loop frames)`);
}

function checkOpenALStaticCapture(audio) {
  let stereo = 0;
  let previousStereo = -1;
  let stereoGap = 0;
  let loop = 0;
  let loopStart = -1;
  let loopEnd = -1;
  const near = (value, expected) => Math.abs(value - expected) < 0.0005;
  for (let offset = 0; offset < audio.length; offset += 8) {
    const left = audio.readFloatLE(offset);
    const right = audio.readFloatLE(offset + 4);
    const frame = offset / 8;
    assert(Number.isFinite(left) && Number.isFinite(right), 'SDL emitted a non-finite OpenAL sample');
    if (near(left, 0.125) && near(right, -0.0625)) {
      if (previousStereo >= 0) stereoGap = Math.max(stereoGap, frame - previousStereo);
      previousStereo = frame;
      stereo++;
    }
    else if (near(right, 0) && (near(left, 0.5) || near(left, -0.25))) {
      if (loopStart < 0) loopStart = frame;
      const expected = (frame - loopStart) % 256 < 128 ? 0.5 : -0.25;
      assert(near(left, expected), 'OpenAL repeated the wrong PCM frame');
      loopEnd = frame;
      loop++;
    } else {
      assert(near(left, 0) && near(right, 0), 'OpenAL emitted an unexpected sample');
    }
  }
  assert.equal(stereo, 16384, 'OpenAL stereo playback lost or repeated samples at double pitch');
  assert(stereoGap >= 4096, 'OpenAL kept playing through suspension');
  assert(loop >= 4096, 'OpenAL stopped a looping source before it was stopped explicitly');
  assert.equal(loopEnd - loopStart + 1, loop, 'OpenAL inserted silence inside a looping source');
  console.log(`PASS OpenAL static capture (${stereo} stereo frames at double pitch, ${loop} gapless loop frames)`);
}

function checkSuspendedCapture(audio) {
  let left = 0;
  let right = 0;
  let firstLeft = -1;
  let firstRight = -1;
  let previousRight = -1;
  let rightGap = 0;
  for (let offset = 0; offset < audio.length; offset += 8) {
    const l = audio.readFloatLE(offset);
    const r = audio.readFloatLE(offset + 4);
    const frame = offset / 8;
    assert(Number.isFinite(l) && Number.isFinite(r), 'SDL emitted a non-finite audio sample');
    if (Math.abs(l - 0.125) < 0.0005) {
      if (firstLeft < 0) firstLeft = frame;
      left++;
    }
    if (Math.abs(r - 0.25) < 0.0005) {
      if (firstRight < 0) firstRight = frame;
      if (previousRight >= 0) rightGap = Math.max(rightGap, frame - previousRight);
      previousRight = frame;
      right++;
    }
  }
  assert.equal(left, 16384, 'Suspending dropped or duplicated decoded frames');
  assert.equal(right, 8192, 'Suspending dropped or duplicated queued frames');
  assert(firstLeft >= 4096 && firstRight >= 4096, 'A source became audible before the first resume');
  assert(rightGap >= 4096, 'The queue continued draining during suspension');
  console.log(`PASS suspend capture (${left} decoded and ${right} queued frames preserved)`);
}

function checkSoundCapture(audio) {
  const tolerance = 0.0005;
  const near = (value, expected) => Math.abs(value - expected) < tolerance;
  let overlap = 0;
  let looping = 0;
  let pending = 0;
  let abandoned = 0;
  let streamed = 0;
  let firstStreamFrame = -1;
  let lastStreamFrame = -1;
  for (let offset = 0; offset < audio.length; offset += 8) {
    const left = audio.readFloatLE(offset);
    const right = audio.readFloatLE(offset + 4);
    assert(Number.isFinite(left) && Number.isFinite(right), 'SDL emitted a non-finite audio sample');
    if (near(left, 0.0625) && near(right, 0.1875)) overlap++;
    else if (near(left, 0.0625) && near(right, 0.0625)) looping++;
    else if (near(left, 0) && near(right, -0.25)) pending++;
    else if (near(left, -0.25) && near(right, 0)) abandoned++;
    else if (near(left, 0.125) && near(right, -0.0625)) {
      lastStreamFrame = offset / 8;
      if (firstStreamFrame < 0) firstStreamFrame = lastStreamFrame;
      streamed++;
    }
  }
  const checkFrames = (label, actual, expected) => {
    assert(Math.abs(actual - expected) <= 64, `${label} occupied ${actual} frames, expected ${expected}`);
  };
  checkFrames('Simultaneous panned clips', overlap, 1764);
  checkFrames('The clip and one repeat from the initial offset', looping + overlap, 14112);
  checkFrames('The most recent pending clip', pending, 3528);
  assert.equal(abandoned, 0, 'An earlier pending clip became audible');
  if (!staticOnly) {
    checkFrames('Three dynamic stereo blocks', streamed, 12288);
    assert.equal(lastStreamFrame - firstStreamFrame + 1, streamed, 'The dynamic queue ran out between blocks');
  }
  console.log(`PASS captured SDL stereo PCM (${overlap} mixed, ${looping + overlap} looped, ${pending} pending, ${streamed} streamed frames)`);
}
