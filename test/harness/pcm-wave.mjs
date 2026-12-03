export function createMonoPcmWave(sampleRate, frameCount, sampleAt) {
  const wav = Buffer.alloc(44 + frameCount * 2);
  wav.write('RIFF', 0);
  wav.writeUInt32LE(wav.length - 8, 4);
  wav.write('WAVEfmt ', 8);
  wav.writeUInt32LE(16, 16);
  wav.writeUInt16LE(1, 20);
  wav.writeUInt16LE(1, 22);
  wav.writeUInt32LE(sampleRate, 24);
  wav.writeUInt32LE(sampleRate * 2, 28);
  wav.writeUInt16LE(2, 32);
  wav.writeUInt16LE(16, 34);
  wav.write('data', 36);
  wav.writeUInt32LE(frameCount * 2, 40);
  for (let frame = 0; frame < frameCount; frame++) {
    wav.writeInt16LE(sampleAt(frame), 44 + frame * 2);
  }
  return wav;
}
