import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALFilterProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-direct-filter.json', import.meta.url), 'utf8'));
const audio = await captureOpenAL(command, parameters, fixture.sampleRate, reference);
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
