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

function matchesColor(color, expected, tolerance) {
  return [16, 8, 0].every(shift => Math.abs((color >> shift & 255) - (expected >> shift & 255)) <= tolerance);
}

function maskArtworkColor(pixels, color) {
  if (!color) return pixels;
  const [hex, tolerance = 0] = color;
  const expected = Number.parseInt(hex, 16);
  for (let i = 0; i < pixels.length; i += 3) {
    const value = matchesColor(pixels.readUIntBE(i, 3), expected, tolerance) ? 255 : 0;
    pixels.fill(value, i, i + 3);
  }
  return pixels;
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
      if (matchesColor(color, expected, tolerance)) count += samples;
    }
    return count / size >= fraction;
  });
}

export async function captureFlixelArtworkStep(readFrame, step, profile) {
  const marker = { crop: [548 / 640, 4 / 480, 72 / 640, 8 / 480], sampleSize: [72, 8] };
  const deadline = performance.now() + (profile.settleMs ?? 4200) + (profile.timeoutMs ?? 15000);
  while (performance.now() < deadline) {
    const frame = await readFrame();
    if (frame) {
      const pixels = cropPixels(frame, marker);
      const cell = x => pixels.readUIntBE((3 * 72 + x) * 3, 3);
      if (matchesColor(cell(2), 0xff00ff, 30) && matchesColor(cell(70), 0x00ff00, 30)) {
        let counters = 0;
        let complete = true;
        for (let bit = 0; bit < 16; bit++) {
          const color = cell(6 + 4 * bit);
          if (matchesColor(color, 0xffffff, 30)) counters |= 1 << bit;
          else if (!matchesColor(color, 0, 30)) {
            complete = false;
            break;
          }
        }
        if (complete && counters === ((step << 8) | step)) {
          if (!containsArtwork(cropPixels(frame, profile), profile))
            throw new Error(`FlxEffectSprite artwork did not match the scene at step ${step}`);
          return frame;
        }
      }
    }
    await delay(70);
  }
  throw new Error(`Timed out waiting for the presented FlxEffectSprite update and draw ${step}`);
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
            const stabilityPixels = maskArtworkColor(pixels, profile.stabilityColor);
            const variation = previous ? changedPixels(previous, stabilityPixels, 8) : Infinity;
            stable = variation <= (profile.maxMotion ?? 0.005) ? stable + 1 : 1;
            if (!hasMotion) {
              const motion = cropPixels(frame, { crop: profile.motionCrop });
              hasMotion = previousMotion != null && changedPixels(previousMotion, motion, 8) >= 0.0001;
              if (hasMotion) firstMotion = Math.round(performance.now() - started);
              previousMotion = motion;
            }
            if (stable >= (profile.stableSamples ?? 3) && hasMotion) return;
            previous = stabilityPixels;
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
    crop: profile.afterCrop ?? profile.crop,
    settleMs: profile.afterInputMs ?? 400,
    maxMotion: profile.afterMaxMotion ?? profile.maxMotion,
    motionCrop: profile.afterMotionCrop ?? profile.motionCrop,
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
  const frames = [referenceFile, candidateFile].map(file =>
    maskArtworkColor(cropPixels(readFileSync(file), profile), profile.comparisonColor));
  const changed = changedPixels(...frames, profile.channelTolerance ?? 12);
  const limit = profile.maxDifference ?? 0.02;
  return {
    result: changed <= limit ? 'PASS' : 'artwork mismatch',
    changedPixels: changed,
    limit,
  };
}

export function compareMosaicPhases(referenceFile, candidateFile, profile, backdropFile) {
  const backdrop = cropPixels(readFileSync(backdropFile), {});
  const [width, height] = profile.size;
  const [left, top, columns, rows] = profile.crop.map((value, index) => Math.round(value * (index % 2 ? height : width)));
  assert.equal(backdrop.length, width * height * 3, 'MosaicEffect backdrop size');
  const tolerance = profile.channelTolerance ?? 12;
  const capture = [referenceFile, candidateFile].map(file => cropPixels(readFileSync(file), profile));
  const originalDifference = changedPixels(...capture, tolerance);

  function changedAtPhase(pixels, blockSize, stride) {
    const sampleX = Array.from({ length: columns }, (_, x) => Math.floor(Math.floor((left + x + 0.5) / blockSize) * blockSize));
    let changed = 0;
    let samples = 0;
    for (let y = 0; y < rows; y += stride) {
      const sampleY = Math.floor(Math.floor((top + y + 0.5) / blockSize) * blockSize);
      for (let x = 0; x < columns; x += stride) {
        const src = (sampleY * width + sampleX[x]) * 3;
        const dst = (y * columns + x) * 3;
        if (Math.abs(backdrop[src] - pixels[dst]) > tolerance
          || Math.abs(backdrop[src + 1] - pixels[dst + 1]) > tolerance
          || Math.abs(backdrop[src + 2] - pixels[dst + 2]) > tolerance) changed++;
        samples++;
      }
    }
    return changed / samples;
  }

  // The unmodified demo pauses a 1..15 pixel ping-pong tween at whatever phase
  // was presented when Space arrived. Fit that phase independently per host.
  const phases = capture.map(pixels => {
    let coarseStep = 100;
    let best = Infinity;
    for (let step = 100; step <= 1500; step++) {
      const rate = changedAtPhase(pixels, step / 100, 3);
      if (rate < best) {
        coarseStep = step;
        best = rate;
      }
    }

    // A 0.01 step can shift the sampled texel at several block boundaries.
    // Refine the best coarse interval on every pixel, within the same tween.
    const subdivisions = 50;
    const start = Math.max(100, coarseStep - 1) * subdivisions;
    const end = Math.min(1500, coarseStep + 1) * subdivisions;
    let blockSize = coarseStep / 100;
    let difference = changedAtPhase(pixels, blockSize, 1);
    for (let step = start; step <= end; step++) {
      const candidate = step / (100 * subdivisions);
      const rate = changedAtPhase(pixels, candidate, 1);
      if (rate < difference) {
        blockSize = candidate;
        difference = rate;
      }
    }
    return { blockSize, changedPixels: difference };
  });
  const checkedChangedPixels = Math.max(...phases.map(phase => phase.changedPixels));
  return {
    result: checkedChangedPixels <= profile.maxDifference ? 'PASS' : 'artwork mismatch',
    changedPixels: originalDifference, checkedChangedPixels, limit: profile.maxDifference, phases,
  };
}

// The two pinned BlendModes assets are opaque, so the Flash blend formulas
// apply directly to each source and backdrop color channel.
const flashBlendChannels = {
  normal: (source, backdrop) => source,
  darken: Math.min,
  multiply: (source, backdrop) => source * backdrop / 255,
  lighten: Math.max,
  screen: (source, backdrop) => 255 - (255 - source) * (255 - backdrop) / 255,
  overlay: (source, backdrop) => backdrop < 128
    ? 2 * source * backdrop / 255 : 255 - 2 * (255 - source) * (255 - backdrop) / 255,
  hardlight: (source, backdrop) => source < 128
    ? 2 * source * backdrop / 255 : 255 - 2 * (255 - source) * (255 - backdrop) / 255,
  difference: (source, backdrop) => Math.abs(source - backdrop),
  add: (source, backdrop) => Math.min(255, source + backdrop),
  subtract: (source, backdrop) => Math.max(0, backdrop - source),
  invert: (source, backdrop) => 255 - backdrop,
};

export function compareBlendModes(referenceFile, candidateFile, profile, fallbackModes, sourceFile, backdropFile) {
  const [width, height] = profile.size;
  const [reference, candidate] = [referenceFile, candidateFile].map(file => {
    const png = readFileSync(file);
    assert.equal(png.readUInt32BE(16), width, 'BlendModes frame width');
    assert.equal(png.readUInt32BE(20), height, 'BlendModes frame height');
    return cropPixels(png, {});
  });
  const [source, backdrop] = [sourceFile, backdropFile].map(file => cropPixels(readFileSync(file), {}));
  const tolerance = profile.channelTolerance ?? 12;
  const limit = profile.maxDifference ?? 0.02;
  const checkedReference = Buffer.from(reference);
  const regions = Object.fromEntries(Object.entries(profile.regions).map(([mode, bounds]) => {
    const [left, top, columns, rows] = bounds;
    assert.equal(source.length, rows * columns * 3, 'BlendModes source size');
    assert.equal(backdrop.length, source.length, 'BlendModes backdrop size');
    const expected = source.map((channel, index) => Math.round(flashBlendChannels[mode](channel, backdrop[index])));
    const referenceCell = Buffer.alloc(source.length);
    const candidateCell = Buffer.alloc(source.length);
    const guardedFallback = fallbackModes.includes(mode);
    for (let y = 0; y < rows; y++) {
      const start = ((top + y) * width + left) * 3;
      const offset = y * columns * 3;
      reference.copy(referenceCell, offset, start, start + columns * 3);
      candidate.copy(candidateCell, offset, start, start + columns * 3);
      if (guardedFallback) expected.copy(checkedReference, start, offset, offset + columns * 3);
    }
    const changed = changedPixels(referenceCell, candidateCell, tolerance);
    const candidateVsFlash = changedPixels(expected, candidateCell, tolerance);
    const referenceVsFlash = changedPixels(expected, referenceCell, tolerance);
    const referenceVsNormal = changedPixels(source, referenceCell, tolerance);
    const pass = candidateVsFlash <= limit && (guardedFallback ? referenceVsNormal <= limit : changed <= limit);
    return [mode, {
      result: pass ? 'PASS' : 'artwork mismatch', changedPixels: changed, limit,
      candidateVsFlash, referenceVsFlash, referenceVsNormal, guardedFallback,
    }];
  }));
  const changed = changedPixels(reference, candidate, tolerance);
  const checkedChanged = changedPixels(checkedReference, candidate, tolerance);
  return {
    result: checkedChanged <= limit && Object.values(regions).every(region => region.result === 'PASS') ? 'PASS' : 'artwork mismatch',
    changedPixels: changed, checkedChangedPixels: checkedChanged, limit, regions,
  };
}

// The frame-clock capture: `step(n)` advances the page by exactly n 60 Hz frames. Frame 0 is the first
// frame showing the profile's artwork, so the capture lands on the same game frame for every run,
// reference and candidate alike, however long loading took.
export async function waitForArtworkFrame(readFrame, step, profile, limit = 1800) {
  for (let frames = 0; frames < limit; frames++) {
    await step(1);
    const frame = await readFrame();
    if (frame && containsArtwork(cropPixels(frame, profile), profile)) return frame;
  }
  throw new Error(`No demo artwork within ${limit} stepped frames`);
}

export async function captureAtFrame(readFrame, step, filename, profile, frames) {
  if (frames > 0) await step(frames);
  const frame = await readFrame();
  writeFileSync(filename, frame);
  if (!containsArtwork(cropPixels(frame, profile), profile)) {
    throw new Error(`The demo artwork was not on the captured frame (${frames} frames after the last step point)`);
  }
  return frame;
}
