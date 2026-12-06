import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { activeSections, captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALBufferLoopProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-loop-points.json', import.meta.url), 'utf8'));
const audio = await captureOpenAL(command, parameters, fixture.sampleRate, reference);
const sections = activeSections(audio);
assert.equal(sections.length, reference ? 3 : 4, 'The capture lost a loop playback phase');

const { blockFrames, loopStart, loopEnd, tailSeek, levels } = fixture;
const frameCount = blockFrames * levels.length;
const period = loopEnd - loopStart;
const levelAt = frame => levels[Math.floor(frame / blockFrames)];
const loopFrame = frame => frame < loopEnd ? frame : loopStart + (frame - loopStart) % period;
const sample = frame => audio.readFloatLE(frame * 8);
const scale = sample(sections[0].first + 64);
assert(scale > 0, 'The reference intro amplitude must be positive');
checkFrames(sections[0], loopStart + 4 * period, frame => levelAt(loopFrame(frame)));

let tailFrames = 0;
for (let frame = sections[0].first + loopStart + 4 * period; frame <= sections[0].last; frame++) {
  if (sample(frame) / scale > levels.at(-2) + 0.25) tailFrames++;
}
assert(tailFrames > 0, 'Turning looping off must play the tail');

const seek = sections[1];
assert(seek.last - seek.first < frameCount, 'A seek beyond the loop end repeated');
if (!reference) {
  assert.equal(tailFrames, blockFrames, 'Turning looping off did not play the complete tail');
  assert.equal(seek.last - seek.first + 1, frameCount - tailSeek, 'A seek beyond the loop end skipped or added frames');
  checkFrames(seek, frameCount - tailSeek, () => levels.at(-1));
  checkFrames(sections[2], frameCount * 3, frame => levelAt(frame % frameCount));
  checkFrames(sections[3], (loopStart + 2 * period) * 2, frame => {
    const base = Math.floor(frame / 2);
    const first = levelAt(loopFrame(base));
    if (frame % 2 === 0) return first;
    return (first + levelAt(loopFrame(base + 1))) / 2;
  });
} else {
  let tailRuns = 0;
  let wasTail = false;
  for (let frame = sections[2].first; frame <= sections[2].last; frame++) {
    const atTail = sample(frame) / scale > levels.at(-2) + 0.25;
    if (atTail && !wasTail) tailRuns++;
    wasTail = atTail;
  }
  assert(tailRuns >= 2, 'Queued buffers must repeatedly play their full lengths');
}

console.log('PASS OpenAL buffer loop points, intro, tail and full streaming loops');
if (!reference) console.log('PASS OpenAL interpolates across the custom loop boundary');

function checkFrames(section, count, expected) {
  assert(section.last - section.first + 1 >= count, 'The playback phase ended early');
  for (let frame = 0; frame < count; frame++) {
    const actual = sample(section.first + frame) / scale;
    const value = expected(frame);
    assert(Math.abs(actual - value) < 0.002, `Loop sample ${frame} was ${actual}, expected ${value}`);
  }
}
