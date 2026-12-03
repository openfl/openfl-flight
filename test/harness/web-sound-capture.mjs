import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [bundle] = process.argv.slice(2);
if (!bundle) throw new Error('Supply the bundle for WebSoundSamplesProbe');

let processor;
globalThis.window = globalThis;
globalThis.location = new URL('http://localhost/audio');
globalThis.document = {
  createElement: () => ({ getContext: () => ({ fillRect() {} }) }),
  location: globalThis.location,
};
globalThis.openflAudioProbe = {
  connected: () => processor?.connected ?? false,
  advance(frames) {
    const left = new Float32Array(frames);
    const right = new Float32Array(frames);
    if (processor?.connected) {
      processor.onaudioprocess({ outputBuffer: { getChannelData: index => index === 0 ? left : right } });
    }
    return [left[0], right[0], left[frames - 1], right[frames - 1]];
  },
};

globalThis.AudioContext = class {
  sampleRate = 44100;
  destination = {};

  createScriptProcessor(frames, inputs, outputs) {
    if (frames !== 2048 || inputs !== 0 || outputs !== 2) throw new Error('Expected a stereo 2048-frame processor');
    processor = {
      connected: false,
      onaudioprocess: null,
      connect() { this.connected = true; },
      disconnect() { this.connected = false; },
    };
    return processor;
  }

  resume() { return Promise.resolve(); }
};

await import(pathToFileURL(resolve(bundle)).href);
