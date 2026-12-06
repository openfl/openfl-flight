import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { activeSections, captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const extended = args[0] === '--extended';
if (extended) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALBFormatProbe command.');

const fixtureName = extended ? 'openal-bformat-ex.json' : 'openal-bformat.json';
const fixture = JSON.parse(await readFile(new URL('../fixtures/media/' + fixtureName, import.meta.url), 'utf8'));
const audio = await captureOpenAL(command, extended ? [...parameters, '--extended'] : parameters, fixture.sampleRate, reference);
const sections = activeSections(audio);
assert.equal(sections.length, fixture.scenes.length + 1, 'The capture must contain every B-format orientation');
for (const [index, scene] of fixture.scenes.entries()) {
  const section = sections[index];
  const center = fixture.blockFrames / 2;
  const end = scene.stereoGains.length * fixture.blockFrames + center;
  assert(section.last - section.first >= end, `${scene.name} ended early`);
  for (const [input, gains] of scene.stereoGains.entries()) {
    checkStereo(section.first + input * fixture.blockFrames + center, gains, scene.sampleAmplitude, scene.name);
  }
  checkStereo(section.first + end, scene.stereoGains[0], scene.sampleAmplitude, `${scene.name} closing W signal`);
}
const live = sections.at(-1);
for (const sample of fixture.liveSamples) {
  assert(live.last - live.first >= sample.frame, 'Live rotation ended early');
  checkStereo(live.first + sample.frame, sample.stereoGains, 0.25, 'Live rotation');
}
if (!reference) {
  assert.equal(live.last - live.first + 1, 32768, 'Live rotation lost or repeated frames');
  for (let offset = live.first * 8; offset <= live.last * 8; offset += 8) {
    const left = audio.readFloatLE(offset);
    const right = audio.readFloatLE(offset + 4);
    assert(Math.abs(left) + Math.abs(right) > 0.00001, 'Live rotation introduced a gap');
  }
}
console.log('PASS OpenAL B-format stereo playback, speaker orientation and live rotation' + (extended ? ' with configurable ordering and scaling' : ''));

function checkStereo(frame, gains, amplitude, name) {
  for (let output = 0; output < 2; output++) {
    const measured = audio.readFloatLE(frame * 8 + output * 4);
    const expected = gains[output] * amplitude;
    assert(Math.abs(measured - expected) < 0.00001,
      `${name} at frame ${frame}, output ${output} was ${measured}, expected ${expected}`);
  }
}
