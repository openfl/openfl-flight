import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { activeSections, captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALADPCMProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-adpcm.json', import.meta.url), 'utf8'));
for (const mono of [false, true]) {
  const audio = await captureOpenAL(command, mono ? [...parameters, '--mono'] : parameters, fixture.sampleRate, reference);
  const sections = activeSections(audio);
  assert.equal(sections.length, fixture.formats.length, 'The capture must contain one section per codec and block alignment');
  for (const [index, format] of fixture.formats.entries()) {
    const section = sections[index];
    const sample = (frame, channel) => audio.readFloatLE((section.first + frame) * 8 + channel * 4) * 32768;
    const scale = mono ? sample(512, 0) / fixture.anchor[0] : 1;
    assert(scale >= 0.5 && scale <= 1, 'The playback anchor gain is outside the expected range');
    for (let channel = 0; channel < 2; channel++) {
      const referenceChannel = mono ? 0 : channel;
      assert(Math.abs(sample(512, channel) / scale - fixture.anchor[referenceChannel]) < 0.01,
        `${format.name} anchor in channel ${channel}`);
      // Check two full blocks at the start of the payload and again after several blocks.
      for (const offset of [0, 6]) {
        const count = 2 * format.blockFrames;
        const start = format.leadingFrames + offset * format.blockFrames;
        assert(section.last - section.first + 1 >= start + count, `${format.name} ended early`);
        const decoded = Buffer.alloc(count * 2);
        for (let frame = 0; frame < count; frame++) {
          decoded.writeInt16LE(Math.round(sample(start + frame, channel) / scale), frame * 2);
        }
        const digest = createHash('sha256').update(decoded).digest('hex');
        assert.equal(digest, format.pcm16Sha256[referenceChannel], `${format.name} block samples in channel ${channel}`);
      }
    }
  }
  console.log('PASS OpenAL ' + (mono ? 'mono' : 'stereo') + ' IMA4 and MS ADPCM default and custom block samples');
}
