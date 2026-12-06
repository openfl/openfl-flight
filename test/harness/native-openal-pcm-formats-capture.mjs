import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { activeSections, captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALPCMFormatsProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-pcm-formats.json', import.meta.url), 'utf8'));
for (const mono of [false, true]) {
  const audio = await captureOpenAL(command, mono ? [...parameters, '--mono'] : parameters, fixture.sampleRate, reference);
  const sections = activeSections(audio);
  assert.equal(sections.length, fixture.formats.length, 'The capture must contain one section per PCM format');
  for (const [index, format] of fixture.formats.entries()) {
    checkFormat(audio, sections[index], format, mono);
  }
  console.log('PASS OpenAL ' + (mono ? 'mono' : 'stereo') + ' float32, double, and every A-law and mu-law codeword');
}

function checkFormat(audio, section, format, mono) {
  const sample = (frame, channel) => audio.readFloatLE((section.first + frame) * 8 + channel * 4);
  const scale = mono ? sample(512, 0) / format.anchor[0] : 1;
  assert(scale >= 0.5 && scale <= 1, 'The playback anchor gain is outside the expected range');
  const count = format.samples?.length ?? 256;
  const blockFrames = fixture.payloadFrames / count;
  const decoded = [Buffer.alloc(count * 2), Buffer.alloc(count * 2)];
  for (let channel = 0; channel < 2; channel++) {
    const anchor = format.anchor[mono ? 0 : channel];
    assert(Math.abs(sample(512, channel) / scale - anchor) < 0.00001, `${format.name} anchor in channel ${channel}`);
    for (let index = 0; index < count; index++) {
      const frame = fixture.leadingFrames + index * blockFrames + blockFrames / 2;
      const raw = sample(frame, channel) / scale;
      const valueIndex = !mono && channel === 1 ? count - 1 - index : index;
      if (format.samples) {
        assert(Math.abs(raw - format.samples[valueIndex]) < 0.00001,
          `${format.name} sample ${valueIndex} in channel ${channel} was ${raw}, expected ${format.samples[valueIndex]}`);
      } else {
        decoded[channel].writeInt16LE(Math.round(raw * 32768), valueIndex * 2);
      }
    }
    if (!format.samples) {
      const digest = createHash('sha256').update(decoded[channel]).digest('hex');
      assert.equal(digest, format.pcm16Sha256, `${format.name} codeword table in channel ${channel}`);
    }
  }
}
