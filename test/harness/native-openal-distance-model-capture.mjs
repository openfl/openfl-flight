import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { activeSections, captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALDistanceModelProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-source-distance-model.json', import.meta.url), 'utf8'));
const audio = await captureOpenAL(command, parameters, fixture.sampleRate, reference);
const sections = activeSections(audio);
assert.equal(sections.length, fixture.scenes.length + 1, 'The capture must contain all distance model cases');
const baseline = sections[fixture.baselineSection];
const amplitudes = [0, 1].map(channel => audio.readFloatLE((baseline.first + 4096) * 8 + channel * 4));
assert(amplitudes.every(amplitude => amplitude > 0.25 && amplitude < 0.4), 'The unattenuated mono reference is outside its expected range');
for (const [index, scene] of fixture.scenes.entries()) {
  checkGain(sections[index], 4096, scene.gain, scene.name);
}
const live = sections.at(-1);
if (!reference) assert.equal(live.last - live.first + 1, 32768, 'Live model changes lost or repeated frames');
for (const sample of fixture.live) {
  checkGain(live, sample.frame, sample.gain, 'Live source distance model');
}
console.log('PASS OpenAL global and source distance models, clamping and live capability changes');

function checkGain(section, frame, expected, name) {
  assert(section.last - section.first >= frame, `${name} ended early`);
  for (const [channel, amplitude] of amplitudes.entries()) {
    const measured = audio.readFloatLE((section.first + frame) * 8 + channel * 4) / amplitude;
    assert(Math.abs(measured - expected) < 0.00001, `${name} was ${measured} of the unattenuated level, expected ${expected}`);
  }
}
