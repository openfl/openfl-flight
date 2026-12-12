import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { setTimeout as delay } from 'node:timers/promises';

function cropPixels(png, profile) {
  assert.equal(png.subarray(1, 4).toString(), 'PNG', 'Expected a PNG frame');
  const width = png.readUInt32BE(16);
  const height = png.readUInt32BE(20);
  const dimensions = [width, height, width, height];
  const [left, top, columns, rows] = (profile.crop ?? [0, 0, 1, 1])
    .map((fraction, index) => Math.round(fraction * dimensions[index]));
  const geometry = `${columns}x${rows}+${left}+${top}`;
  const size = profile.sampleSize ?? [columns, rows];
  const result = spawnSync('convert', [
    'png:-', '-crop', geometry, '+repage', '-sample', size.join('x') + '!', '-alpha', 'off', '-depth', '8', 'rgb:-',
  ], { input: png, maxBuffer: 16 * 1024 * 1024 });
  if (result.status !== 0) throw new Error(result.error?.message ?? result.stderr.toString());
  assert.equal(result.stdout.length, 3 * size[0] * size[1], `Artwork crop ${geometry} did not fit ${width}x${height}`);
  return result.stdout;
}

function changedPixels(reference, candidate, tolerance) {
  assert.equal(candidate.length, reference.length, 'Artwork crops have different dimensions');
  let changed = 0;
  for (let i = 0; i < reference.length; i += 3) {
    if (Math.abs(reference[i] - candidate[i]) > tolerance
      || Math.abs(reference[i + 1] - candidate[i + 1]) > tolerance
      || Math.abs(reference[i + 2] - candidate[i + 2]) > tolerance) changed++;
  }
  return changed / (reference.length / 3);
}

function containsArtwork(pixels, profile) {
  const colors = new Map();
  let largest = 0;
  for (let i = 0; i < pixels.length; i += 3) {
    const color = pixels.readUIntBE(i, 3);
    const count = (colors.get(color) ?? 0) + 1;
    colors.set(color, count);
    largest = Math.max(count, largest);
  }
  const size = pixels.length / 3;
  if (colors.size < (profile.minColors ?? 3) || 1 - largest / size < (profile.minForeground ?? 0.01)) return false;
  return (profile.requiredColors ?? []).every(([hex, fraction, tolerance = 0]) => {
    const expected = Number.parseInt(hex, 16);
    if (tolerance === 0) return (colors.get(expected) ?? 0) / size >= fraction;
    let count = 0;
    for (const [color, samples] of colors) {
      if ([16, 8, 0].every(shift => Math.abs((color >> shift & 255) - (expected >> shift & 255)) <= tolerance)) count += samples;
    }
    return count / size >= fraction;
  });
}

export async function captureArtwork(readFrame, filename, profile) {
  // The pinned FlxSplash draws its fifth piece at 0.636 s, then fades for 3 s.
  const started = performance.now();
  const readyAt = started + (profile.settleMs ?? 4200);
  const deadline = readyAt + (profile.timeoutMs ?? 15000);
  let previous;
  let previousMotion;
  let hasMotion = !profile.motionCrop;
  let stable = 0;
  let sampled = 0;
  let matched = 0;
  let firstMatch;
  let firstMotion;
  let last;
  try {
    while (performance.now() < deadline) {
      const frame = await readFrame();
      if (frame) {
        last = frame;
        if (performance.now() >= readyAt) {
          sampled++;
          const pixels = cropPixels(frame, profile);
          if (containsArtwork(pixels, profile)) {
            matched++;
            firstMatch ??= Math.round(performance.now() - started);
            const variation = previous ? changedPixels(previous, pixels, 8) : Infinity;
            stable = variation <= (profile.maxMotion ?? 0.005) ? stable + 1 : 1;
            if (!hasMotion) {
              const motion = cropPixels(frame, { crop: profile.motionCrop });
              hasMotion = previousMotion != null && changedPixels(previousMotion, motion, 8) >= 0.0001;
              if (hasMotion) firstMotion = Math.round(performance.now() - started);
              previousMotion = motion;
            }
            if (stable >= (profile.stableSamples ?? 3) && hasMotion) return;
            previous = pixels;
          } else {
            stable = 0;
            previous = undefined;
          }
        }
      }
      await delay(125);
    }
  } finally {
    if (last) writeFileSync(filename, last);
    if (profile.captureTiming) {
      const elapsed = Math.round(performance.now() - started);
      console.log(`Demo capture ${filename} took ${elapsed} ms, ${matched}/${sampled} scene samples, first match ${firstMatch ?? 'unseen'} ms, first motion ${firstMotion ?? 'unseen'} ms`);
    }
  }
  const expected = profile.motionCrop && !hasMotion ? 'motion in the demo' : 'stable, nonblank demo artwork';
  throw new Error(`Timed out waiting for ${expected} (${matched}/${sampled} frames matched scene colors)`);
}

export function beforeInput(profile) {
  return {
    ...profile,
    crop: profile.beforeCrop ?? profile.crop,
    timeoutMs: profile.beforeTimeoutMs ?? profile.timeoutMs,
    requiredColors: profile.beforeRequiredColors ?? profile.requiredColors,
    motionCrop: profile.beforeMotionCrop ?? profile.motionCrop,
    maxMotion: profile.compareBefore ? profile.maxMotion : 1,
    stableSamples: profile.gamepad ? 1 : profile.stableSamples,
  };
}

export function afterInput(profile) {
  return {
    ...profile,
    settleMs: profile.afterInputMs ?? 400,
    maxMotion: profile.afterMaxMotion ?? profile.maxMotion,
    stableSamples: profile.gamepad ? 1 : profile.stableSamples,
  };
}

export function connectedGamepad(profile) {
  return { ...afterInput(profile), requiredColors: profile.connectedRequiredColors };
}

export function artworkChange(reference, candidate, profile) {
  return changedPixels(cropPixels(reference, profile), cropPixels(candidate, profile), profile.channelTolerance ?? 12);
}

export function compareArtwork(referenceFile, candidateFile, profile) {
  const changed = artworkChange(readFileSync(referenceFile), readFileSync(candidateFile), profile);
  const limit = profile.maxDifference ?? 0.02;
  return {
    result: changed <= limit ? 'PASS' : 'artwork mismatch',
    changedPixels: changed,
    limit,
  };
}
