import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

export async function captureOpenAL(command, parameters, sampleRate, reference) {
  const directory = await mkdtemp(join(tmpdir(), 'openfl-openal-'));
  let timeout;
  try {
    const output = join(directory, reference ? 'audio.wav' : 'audio.f32le');
    const env = { ...process.env };
    if (reference) {
      const config = join(directory, 'alsoft.conf');
      const settings = ['[general]', 'frequency=' + sampleRate, 'sample-type=float32', 'channels=stereo', '[wave]', 'file=' + output, ''];
      await writeFile(config, settings.join('\n'));
      Object.assign(env, { ALSOFT_DRIVERS: 'wave', ALSOFT_CONF: config });
    } else {
      Object.assign(env, {
        SDL_AUDIO_DRIVER: 'disk',
        SDL_AUDIO_DISK_OUTPUT_FILE: output,
        SDL_AUDIO_DISK_TIMESCALE: '1',
        SDL_AUDIO_FORMAT: 'F32LE',
        SDL_AUDIO_CHANNELS: '2',
        SDL_AUDIO_FREQUENCY: String(sampleRate),
      });
    }
    const probe = spawn(command, parameters, { stdio: 'inherit', env });
    timeout = setTimeout(() => probe.kill(), 15000);
    const [code, signal] = await once(probe, 'exit');
    assert.equal(code, 0, 'The OpenAL probe exited with ' + (signal ?? code));
    const recording = await readFile(output);
    const audio = reference ? wavePCM(recording, sampleRate) : recording;
    assert.equal(audio.length % 8, 0);
    return audio;
  } finally {
    clearTimeout(timeout);
    await rm(directory, { recursive: true, force: true });
  }
}

function wavePCM(file, sampleRate) {
  assert.equal(file.toString('ascii', 0, 4), 'RIFF');
  assert.equal(file.toString('ascii', 8, 12), 'WAVE');
  let expectedFormat = false;
  for (let offset = 12; offset + 8 <= file.length;) {
    const kind = file.toString('ascii', offset, offset + 4);
    const length = file.readUInt32LE(offset + 4);
    offset += 8;
    if (kind === 'fmt ') {
      const encoding = file.readUInt16LE(offset);
      expectedFormat = (encoding === 3 || encoding === 0xfffe && length >= 40 && file.readUInt16LE(offset + 24) === 3)
        && file.readUInt16LE(offset + 2) === 2 && file.readUInt32LE(offset + 4) === sampleRate
        && file.readUInt16LE(offset + 14) === 32;
    } else if (kind === 'data') {
      assert(expectedFormat, 'The reference WAVE recorder must use stereo float PCM');
      assert(offset + length <= file.length);
      return file.subarray(offset, offset + length);
    }
    offset += length + (length % 2);
  }
  throw new Error('The reference WAVE recorder wrote no PCM.');
}
