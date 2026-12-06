import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { activeSections, captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALSourceRoutingProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-source-routing.json', import.meta.url), 'utf8'));
const audio = await captureOpenAL(command, parameters, fixture.sampleRate, reference);
const sections = activeSections(audio);
const liveSections = fixture.live.reduce((count, scene) => count + scene.sections, 0);
assert.equal(sections.length, fixture.scenes.length + liveSections, 'The capture must contain all source routing cases');
for (const [index, scene] of fixture.scenes.entries()) {
  const section = sections[index];
  const center = fixture.blockFrames / 2;
  const end = (scene.stereoGains.length + 1) * fixture.blockFrames + center;
  assert(section.last - section.first >= end, `${scene.name} ended early`);
  const combined = scene.stereoGains.reduce(([left, right], pair) => [left + pair[0], right + pair[1]], [0, 0]);
  checkStereo(section.first + center, combined, 0.125, `${scene.name} combined input`);
  for (const [input, gains] of scene.stereoGains.entries()) {
    checkStereo(section.first + (input + 1) * fixture.blockFrames + center, gains, 0.25, `${scene.name} input ${input}`);
  }
  checkStereo(section.first + end, combined, 0.125, `${scene.name} combined ending`);
}
let section = fixture.scenes.length;
for (const scene of fixture.live) {
  const first = sections[section].first;
  const last = sections[section + scene.sections - 1].last;
  if (!reference) assert.equal(last - first + 1, 32768, `${scene.name} lost or repeated frames`);
  for (const sample of scene.samples) {
    assert(last - first >= sample.frame, `${scene.name} ended early`);
    checkStereo(first + sample.frame, sample.stereoGains, 0.25, scene.name);
  }
  if (scene.silent) {
    const silence = [0, 0];
    for (let frame = scene.silent[0]; frame < scene.silent[1]; frame++) {
      checkStereo(first + frame, silence, 0.25, scene.name);
    }
  }
  section += scene.sections;
}
console.log('PASS OpenAL stereo angle, direct-channel and live routing captures');

function checkStereo(frame, gains, amplitude, name) {
  for (let output = 0; output < 2; output++) {
    const measured = audio.readFloatLE(frame * 8 + output * 4);
    const expected = gains[output] * amplitude;
    assert(Math.abs(measured - expected) < 0.00001,
      `${name} at frame ${frame}, output ${output} was ${measured}, expected ${expected}`);
  }
}
