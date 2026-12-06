import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { activeSections, captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALMultichannelProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-multichannel.json', import.meta.url), 'utf8'));
const encodings = [
  { name: '8-bit', anchor: 0.125, tone: 0.25 },
  { name: '16-bit', anchor: 0.125, tone: 0.25 },
  { name: 'float32', anchor: 0.125, tone: 0.25 },
  { name: 'mu-law', anchor: 4092 / 32768, tone: 8316 / 32768 },
];
const audio = await captureOpenAL(command, parameters, fixture.sampleRate, reference);
const sections = activeSections(audio);
assert.equal(sections.length, fixture.layouts.length * encodings.length, 'The capture must contain every layout and encoding');
for (const [index, layout] of fixture.layouts.entries()) {
  for (const [format, encoding] of encodings.entries()) {
    const section = sections[index * encodings.length + format];
    const center = fixture.blockFrames / 2;
    const finalBlock = layout.stereoGains.length + 1;
    assert(section.last - section.first >= finalBlock * fixture.blockFrames + center, `${layout.name} ${encoding.name} ended early`);
    for (let output = 0; output < 2; output++) {
      const sample = block => audio.readFloatLE((section.first + block * fixture.blockFrames + center) * 8 + output * 4);
      const anchor = layout.stereoGains.reduce((sum, input) => sum + input[output], 0) * encoding.anchor;
      assert(Math.abs(sample(0) - anchor) < 0.00001 && Math.abs(sample(finalBlock) - anchor) < 0.00001,
        `${layout.name} ${encoding.name} combined signal in output ${output}`);
      for (const [input, gains] of layout.stereoGains.entries()) {
        const expected = gains[output] * encoding.tone;
        const measured = sample(input + 1);
        assert(Math.abs(measured - expected) < 0.00001,
          `${layout.name} ${encoding.name} input ${input} into output ${output} was ${measured}, expected ${expected}`);
      }
    }
  }
}
console.log('PASS OpenAL rear, quad, 5.1, 6.1 and 7.1 stereo playback across all four encodings');
