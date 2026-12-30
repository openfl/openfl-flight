// One page using the npm ESM package's display, input and media runtimes together: each must reach the same Flight host
// state (the window registry, the input ingress, the audio device) that the lime runtime set up (review-f131e81e).
import Stage from 'openfl/display/Stage';
import Sprite from 'openfl/display/Sprite';
import StageDisplayState from 'openfl/display/StageDisplayState';
import Event from 'openfl/events/Event';
import FullScreenEvent from 'openfl/events/FullScreenEvent';
import KeyboardEvent from 'openfl/events/KeyboardEvent';
import SampleDataEvent from 'openfl/events/SampleDataEvent';
import Sound from 'openfl/media/Sound';
import Keyboard from 'openfl/ui/Keyboard';

const data = document.body.dataset;
function fail(message) {
  data.error = message;
  throw new Error(message);
}

const stage = new Stage(160, 100, 0x336699);
document.body.appendChild(stage.element);

// display: the stage keeps rendering
const box = new Sprite();
box.graphics.beginFill(0xffcc00);
box.graphics.drawRect(0, 0, 40, 40);
stage.addChild(box);
let frames = 0;
stage.addEventListener(Event.ENTER_FRAME, () => {
  frames++;
  box.x = frames % 120;
  data.frames = String(frames);
  data.displayState = String(stage.displayState);
  data.browserFullscreen = String(document.fullscreenElement != null);
});

// input: a key the browser delivers to the focused canvas reaches the stage, named by the input runtime's Keyboard
stage.addEventListener(KeyboardEvent.KEY_DOWN, event => {
  if (event.keyCode === Keyboard.A) data.key = 'a';
});

// media: a generated sound plays while the stage renders; the audio device asking for samples again and again is the
// sound playing
let sampleRequests = 0;
const sound = new Sound();
sound.addEventListener(SampleDataEvent.SAMPLE_DATA, event => {
  sampleRequests++;
  for (let i = 0; i < 2048; i++) {
    const sample = Math.sin((event.position + i) / 20) * 0.1;
    event.data.writeFloat(sample);
    event.data.writeFloat(sample);
  }
});
const channel = sound.play();
if (!channel) fail('Sound.play returned no channel');
const started = performance.now();
const watchSound = () => {
  data.soundPosition = String(channel.position);
  if (sampleRequests > 3 && frames > 2) {
    data.sound = 'playing';
    return;
  }
  if (performance.now() - started > 8000) fail(`The sound did not play while the stage rendered (${sampleRequests} sample requests, frames ${frames})`);
  requestAnimationFrame(watchSound);
};
requestAnimationFrame(watchSound);

// display through the window the lime runtime registered: fullscreen goes through host-web's window registry
stage.addEventListener(FullScreenEvent.FULL_SCREEN, event => {
  const inBrowser = document.fullscreenElement != null;
  if (event.fullScreen !== inBrowser) fail('Stage dispatched fullscreen before the browser confirmed it');
  if (event.fullScreen) {
    if (stage.displayState !== StageDisplayState.FULL_SCREEN_INTERACTIVE) fail('Stage did not report fullscreen');
    data.fullscreen = 'entered';
  } else if (data.fullscreen === 'entered') {
    if (stage.displayState !== StageDisplayState.NORMAL) fail('Stage did not leave fullscreen');
    data.fullscreen = 'pass';
  }
});
const button = document.createElement('button');
button.id = 'fullscreen-button';
button.textContent = 'Enter fullscreen';
// Above the stage's element, which may cover the page
button.style.cssText = 'position: fixed; top: 4px; right: 4px; z-index: 10;';
button.onclick = () => {
  data.clicked = 'true';
  try {
    stage.displayState = StageDisplayState.FULL_SCREEN_INTERACTIVE;
  } catch (error) {
    fail(`Setting displayState threw: ${error}`);
  }
};
document.body.appendChild(button);
data.ready = 'true';
