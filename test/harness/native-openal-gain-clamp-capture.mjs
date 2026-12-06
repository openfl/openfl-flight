import assert from 'node:assert/strict';
import { activeSections, captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALGainClampProbe command.');

const audio = await captureOpenAL(command, parameters, 44100, reference);
const sections = activeSections(audio);
assert.equal(sections.length, 14, 'The recording must contain all gain clamp cases');
const levels = sections.map(({ first, last }) => {
  const frame = first + 4096;
  assert(frame <= last, 'The signal ended before the measurement window');
  return [audio.readFloatLE(frame * 8), audio.readFloatLE(frame * 8 + 4)];
});

const stereo = [
  ['default maximum', 0.0001],
  ['extended minimum', 0.02],
  ['maximum below minimum', 0.01],
  ['source gain before listener attenuation', 0.05],
  ['mixer limit after listener gain', 0.1],
  ['direct filter before limiting', 0.04],
  ['direct filter and listener gain before limiting', 0.1],
  ['infinite source gain at the mixer limit', 0.1],
];
for (const [index, [name, expected]] of stereo.entries()) {
  for (const value of levels[index]) close(value, expected, name);
}

for (const [channel, baseline] of levels[8].entries()) {
  assert(baseline > 0.01 && baseline < 0.015, 'The unattenuated mono reference is outside its expected range');
  close(levels[9][channel], baseline * 5, 'mono gain before panning');
}
for (const [channel, baseline] of levels[10].entries()) {
  assert(baseline > 0.01, 'The echo reference must contain the isolated auxiliary signal');
  close(levels[11][channel], baseline * 5, 'auxiliary gain at the mixer limit');
  close(levels[12][channel], baseline * 5, 'auxiliary limit after listener gain and the send filter');
  close(levels[13][channel], baseline * 2, 'send filter reducing gain below the limit');
}

console.log('PASS OpenAL gain clamping for stereo, spatial mono, direct filters and echo sends');

function close(actual, expected, name) {
  assert(Math.abs(actual - expected) < 0.00001, `${name} produced ${actual}, expected ${expected}`);
}
