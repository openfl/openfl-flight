import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALFilterProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-direct-filter.json', import.meta.url), 'utf8'));
const directory = await mkdtemp(join(tmpdir(), 'openfl-direct-filter-'));
let timeout;
try {
  const output = join(directory, reference ? 'filter.wav' : 'filter.f32le');
  const env = { ...process.env };
  if (reference) {
    const config = join(directory, 'alsoft.conf');
    const settings = ['[general]', 'frequency=' + fixture.sampleRate, 'sample-type=float32', 'channels=stereo', '[wave]', 'file=' + output, ''];
    await writeFile(config, settings.join('\n'));
    Object.assign(env, { ALSOFT_DRIVERS: 'wave', ALSOFT_CONF: config });
  } else {
    Object.assign(env, {
      SDL_AUDIO_DRIVER: 'disk',
      SDL_AUDIO_DISK_OUTPUT_FILE: output,
      SDL_AUDIO_DISK_TIMESCALE: '1',
      SDL_AUDIO_FORMAT: 'F32LE',
      SDL_AUDIO_CHANNELS: '2',
      SDL_AUDIO_FREQUENCY: String(fixture.sampleRate),
    });
  }
  const probe = spawn(command, parameters, { stdio: 'inherit', env });
  timeout = setTimeout(() => probe.kill(), 15000);
  const [code, signal] = await once(probe, 'exit');
  assert.equal(code, 0, 'The direct-filter probe exited with ' + (signal ?? code));
  const recording = await readFile(output);
  const audio = reference ? wavePCM(recording) : recording;
  assert.equal(audio.length % 8, 0);
  const sections = activeSections(audio);
  assert.equal(sections.length, reference ? 4 : 5, 'The capture lost a filter playback section');
  const baseline = toneLevels(audio, sections[0]);
  const measured = {};
  for (const [index, [type, expected]] of Object.entries(fixture.relativeLevels).entries()) {
    const levels = toneLevels(audio, sections[index]).map((value, channel) => value / baseline[channel]);
    levels.forEach((value, channel) => assert(Math.abs(value - expected[channel]) < 0.0015,
      `${type} at ${fixture.frequencies[channel]} Hz was ${value} of the unfiltered level, expected ${expected[channel]}`));
    measured[type] = levels.map(value => Number(value.toFixed(8)));
  }
  console.log('PASS OpenAL direct-filter waveform ' + JSON.stringify(measured));
  if (!reference) checkLiveChanges(audio, sections[4]);
} finally {
  clearTimeout(timeout);
  await rm(directory, { recursive: true, force: true });
}

function wavePCM(file) {
  assert.equal(file.toString('ascii', 0, 4), 'RIFF');
  assert.equal(file.toString('ascii', 8, 12), 'WAVE');
  let expectedFormat = false;
  for (let offset = 12; offset + 8 <= file.length;) {
    const kind = file.toString('ascii', offset, offset + 4);
    const length = file.readUInt32LE(offset + 4);
    offset += 8;
    if (kind === 'fmt ') {
      const encoding = file.readUInt16LE(offset);
      expectedFormat = (encoding === 3 || encoding === 0xfffe && length >= 40 && file.readUInt16LE(offset + 24) === 3)
        && file.readUInt16LE(offset + 2) === 2 && file.readUInt32LE(offset + 4) === fixture.sampleRate
        && file.readUInt16LE(offset + 14) === 32;
    } else if (kind === 'data') {
      assert(expectedFormat, 'The reference WAVE recorder must use stereo float PCM');
      assert(offset + length <= file.length);
      return file.subarray(offset, offset + length);
    }
    offset += length + (length % 2);
  }
  throw new Error('The reference WAVE recorder wrote no PCM.');
}

function activeSections(audio) {
  const sections = [];
  let current;
  for (let offset = 0; offset < audio.length; offset += 8) {
    const left = audio.readFloatLE(offset);
    const right = audio.readFloatLE(offset + 4);
    assert(Number.isFinite(left) && Number.isFinite(right), 'The filter produced a non-finite sample');
    if (Math.abs(left) + Math.abs(right) <= 0.00001) continue;
    const frame = offset / 8;
    if (current == null || frame - current.last > 2000) {
      current = { first: frame, last: frame };
      sections.push(current);
    }
    current.last = frame;
  }
  return sections;
}

function toneLevels(audio, section) {
  const start = section.first + 4096;
  const count = 8820;
  assert(section.last >= start + count - 1, 'The filter tone ended before the analysis window');
  return fixture.frequencies.map((frequency, channel) => {
    const step = 2 * Math.PI * frequency / fixture.sampleRate;
    let real = 0;
    let imaginary = 0;
    for (let index = 0; index < count; index++) {
      const sample = audio.readFloatLE((start + index) * 8 + channel * 4);
      real += sample * Math.cos(index * step);
      imaginary += sample * Math.sin(index * step);
    }
    return Math.hypot(real, imaginary);
  });
}

function checkLiveChanges(audio, section) {
  const gains = [0.5, 0.25, 1];
  const counts = [0, 0, 0];
  const order = [];
  const near = (value, expected) => Math.abs(value - expected) < 0.0005;
  for (let frame = section.first; frame <= section.last; frame++) {
    const left = audio.readFloatLE(frame * 8);
    const right = audio.readFloatLE(frame * 8 + 4);
    const phase = gains.findIndex(gain => near(left, gain * 0.5) && near(right, gain * 0.25));
    assert(phase >= 0, 'A live direct-filter change interrupted or distorted the signal');
    if (order.at(-1) !== phase) order.push(phase);
    counts[phase]++;
  }
  assert.deepEqual(order, [0, 1, 2], 'Attaching and removing live filters changed the gain order');
  assert(counts[0] >= 12288, 'Mutating the filter object changed its attached snapshot');
  assert(counts[1] >= 4096 && counts[2] >= 4096, 'A live filter change missed the audio queue');
  assert.equal(counts.reduce((sum, count) => sum + count, 0), 32768, 'A live filter change repeated or dropped PCM');
  console.log('PASS OpenAL direct-filter snapshot, reattachment and removal with 32768 continuous frames');
}
