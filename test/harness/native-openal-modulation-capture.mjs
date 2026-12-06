import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { activeSections, captureOpenAL, toneLevels } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALModulationProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-automatic-modulation.json', import.meta.url), 'utf8'));
for (const channels of ['mono', 'stereo']) {
  const output = await captureOpenAL(command, channels === 'stereo' ? [...parameters, '--stereo'] : parameters, fixture.sampleRate, reference);
  const phases = fixture[channels];
  const sections = activeSections(output);
  assert.equal(sections.length, phases.length, `The ${channels} capture lost a modulation phase`);
  const levels = sections.map(section => toneLevels(output, section, fixture.sampleRate, fixture.frequencies));
  for (const [index, expected] of phases.entries()) {
    const [low, high] = levels[index];
    compare(low / levels[expected.baseline][0], expected.low, expected.name + ' low-frequency gain');
    compare(high / low, expected.highToLow, expected.name + ' high-to-low ratio');
  }
  console.log('PASS OpenAL ' + channels + ' air absorption, cone and send modulation');
}

function compare(actual, expected, label) {
  assert(Math.abs(actual - expected) < Math.max(0.00003, expected * 0.001),
    `${label} was ${actual}, expected ${expected}`);
}
