import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [bundle] = process.argv.slice(2);
if (!bundle) throw new Error('Supply the bundle for WebVideoAttachmentProbe');

class VideoElement extends EventTarget {
  plays = 0;
  pauses = 0;
  src = '';
  videoWidth = 0;
  videoHeight = 0;
  readyState = 0;
  duration = Number.NaN;

  setAttribute(name, value) { this[name] = value; }
  removeAttribute(name) { delete this[name]; }
  load() {}

  play() {
    this.plays++;
    return Promise.resolve();
  }

  pause() { this.pauses++; }

  receiveMetadata(width, height, duration) {
    this.readyState = 1;
    this.videoWidth = width;
    this.videoHeight = height;
    this.duration = duration;
    this.dispatchEvent(new Event('loadedmetadata'));
  }
}

globalThis.window = globalThis;
globalThis.location = new URL('http://localhost/video');
globalThis.HTMLVideoElement = VideoElement;
globalThis.document = {
  createElement: name => name === 'video' ? new VideoElement() : { getContext: () => ({ fillRect() {} }) },
  location: globalThis.location,
};
await import(pathToFileURL(resolve(bundle)).href);
