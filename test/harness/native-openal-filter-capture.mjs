import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const auxiliary = args[0] === '--auxiliary';
if (auxiliary) args.shift();
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the OpenAL filter probe command.');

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
console.log('PASS OpenAL ' + (auxiliary ? 'auxiliary-send filter' : 'direct-filter') + ' waveform ' + JSON.stringify(measured));
if (!reference) {
  if (auxiliary) checkLiveAuxiliaryChanges(audio, sections[4]);
  else checkLiveChanges(audio, sections[4]);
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
  const phases = [0.5, 0.25, 1].map(gain => [gain * 0.5, gain * 0.25]);
  const counts = gainPhaseCounts(audio, section, phases, [0, 1, 2]);
  assert(counts[0] >= 12288, 'Mutating the filter object changed its attached snapshot');
  assert(counts[1] >= 4096 && counts[2] >= 4096, 'A live filter change missed the audio queue');
  console.log('PASS OpenAL direct-filter snapshot, reattachment and removal with 32768 continuous frames');
}

function checkLiveAuxiliaryChanges(audio, section) {
  const dry = [0.25, 0.125];
  const phases = [dry, dry.map(value => value + 0.1875), dry.map(value => value + 0.09375)];
  const counts = gainPhaseCounts(audio, section, phases, [0, 1, 2, 0]);
  assert.equal(counts[0], 3087, 'The first wet samples arrived at the wrong output frame');
  assert(counts[1] >= 12288, 'Mutating the filter object changed its send snapshot');
  assert(counts[2] >= 4096 && counts[3] >= 4096, 'A live send change missed the audio queue');
  console.log('PASS OpenAL live auxiliary-send filter changes and 32768 continuous dry frames');
}

function gainPhaseCounts(audio, section, phases, expectedOrder) {
  const runs = [];
  const near = (value, expected) => Math.abs(value - expected) < 0.0005;
  for (let frame = section.first; frame <= section.last; frame++) {
    const left = audio.readFloatLE(frame * 8);
    const right = audio.readFloatLE(frame * 8 + 4);
    const phase = phases.findIndex(([expectedLeft, expectedRight]) => near(left, expectedLeft) && near(right, expectedRight));
    assert(phase >= 0, 'A live filter change interrupted or distorted the signal');
    if (runs.at(-1)?.phase !== phase) runs.push({ phase, count: 0 });
    runs.at(-1).count++;
  }
  assert.deepEqual(runs.map(run => run.phase), expectedOrder, 'Attaching and removing live filters changed the gain order');
  const counts = runs.map(run => run.count);
  assert.equal(counts.reduce((sum, count) => sum + count, 0), 32768, 'A live filter change repeated or dropped PCM');
  return counts;
}
