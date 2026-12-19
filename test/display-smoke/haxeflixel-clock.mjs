// A frame clock injected before any page script, for demos whose artwork depends on time and Math.random
// (particles, trails). The reference and the candidate get the same seed and the same frames, so a
// capture after N frames shows the same game state on both, however fast the machine renders.
//
// Once installed, requestAnimationFrame callbacks only run when the check steps the clock, and every
// step advances performance.now() and Date.now() by exactly one 60 Hz frame.
export function frameClockScript(seed) {
  return `(() => {
  let state = ${seed >>> 0};
  Math.random = () => {
    // mulberry32
    state = (state + 0x6D2B79F5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  const frame = 1000 / 60;
  const epoch = Date.UTC(2026, 0, 1);
  let now = 0;
  let queue = [];
  let nextId = 1;
  performance.now = () => now;
  Date.now = () => epoch + Math.floor(now);
  // The browser's own frames still present the canvas; the check waits on them after a step.
  const nativeFrame = window.requestAnimationFrame.bind(window);
  window.__flixelPresented = () => new Promise(resolve => nativeFrame(() => nativeFrame(resolve)));
  window.requestAnimationFrame = callback => { const id = nextId++; queue.push([id, callback]); return id; };
  window.cancelAnimationFrame = id => { queue = queue.filter(entry => entry[0] !== id); };
  window.__flixelFrames = 0;
  window.__flixelStep = count => {
    for (let index = 0; index < count; index++) {
      now += frame;
      const due = queue;
      queue = [];
      for (const [, callback] of due) callback(now);
      window.__flixelFrames++;
    }
    return window.__flixelFrames;
  };
})();`;
}

export function framesFor(ms) {
  return Math.max(1, Math.round((ms ?? 0) * 60 / 1000));
}
