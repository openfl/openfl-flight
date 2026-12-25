// Writes the probe tone the Lime audio probes load from assets/pitch.wav: two seconds of a 441 Hz sine wave,
// mono, 16-bit PCM at 44.1 kHz (test/harness/README.md, "Lime audio pitch").
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';

const [target] = process.argv.slice(2);
if (!target) throw new Error('Usage: write-pitch-wav.mjs <output .wav>');
const rate = 44100, frames = rate * 2;
const wav = Buffer.alloc(44 + frames * 2);
wav.write('RIFF', 0); wav.writeUInt32LE(36 + frames * 2, 4); wav.write('WAVE', 8);
wav.write('fmt ', 12); wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(1, 22);
wav.writeUInt32LE(rate, 24); wav.writeUInt32LE(rate * 2, 28); wav.writeUInt16LE(2, 32); wav.writeUInt16LE(16, 34);
wav.write('data', 36); wav.writeUInt32LE(frames * 2, 40);
for (let i = 0; i < frames; i++) wav.writeInt16LE(Math.round(16000 * Math.sin(2 * Math.PI * 441 * i / rate)), 44 + i * 2);
mkdirSync(dirname(target), { recursive: true });
writeFileSync(target, wav);
