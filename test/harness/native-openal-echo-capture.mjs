import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { captureOpenAL } from './native-openal-capture.mjs';

const args = process.argv.slice(2);
const reference = args[0] === '--reference';
if (reference) args.shift();
const [command, ...parameters] = args;
if (!command) throw new Error('Supply the LimeOpenALEchoProbe command.');

const fixture = JSON.parse(await readFile(new URL('../fixtures/media/openal-echo.json', import.meta.url), 'utf8'));
const mono = await captureOpenAL(command, parameters, fixture.sampleRate, reference);
checkEcho(mono, fixture.monoDelayedFrames, (left, right) => left > 0.27 && right > 0.27);
const stereo = await captureOpenAL(command, [...parameters, '--stereo'], fixture.sampleRate, reference);
checkEcho(stereo, fixture.stereoDelayedFrames, (left, right) => left > 0.45 && Math.abs(right) < 0.01);
console.log('PASS OpenAL echo capture (mono and stereo input, two sends, timed taps, damped feedback and detached sends)');

function checkEcho(audio, delayedFrames, isDryImpulse) {
  const frameCount = audio.length / 8;
  const dryPulses = [];
  for (let frame = 0; frame < frameCount; frame++) {
    const left = audio.readFloatLE(frame * 8);
    const right = audio.readFloatLE(frame * 8 + 4);
    assert(Number.isFinite(left) && Number.isFinite(right), 'The echo produced a non-finite sample');
    if (isDryImpulse(left, right)) dryPulses.push(frame);
  }
  assert.equal(dryPulses.length, 2, 'The two input impulses must have distinct positions');

  const [withSends, withoutSends] = dryPulses;
  const tolerance = 0.00003;
  for (const [delay, left, right] of delayedFrames) {
    const index = (withSends + delay) * 8;
    const actual = [audio.readFloatLE(index), audio.readFloatLE(index + 4)];
    assert(Math.abs(actual[0] - left) <= tolerance && Math.abs(actual[1] - right) <= tolerance,
      `Echo at frame ${delay} was ${actual.join(', ')}, expected ${left}, ${right}`);
  }

  assert(frameCount - withoutSends > delayedFrames.at(-1)[0], 'The detached send capture is too short');
  for (let frame = withoutSends + 1; frame < frameCount; frame++) {
    const left = audio.readFloatLE(frame * 8);
    const right = audio.readFloatLE(frame * 8 + 4);
    assert(Math.abs(left) <= tolerance && Math.abs(right) <= tolerance, 'An echo remained after both sends were removed');
  }
}
