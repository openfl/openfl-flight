// Workaround for a Chromium race, injected into the reference and the candidate page alike. Under load,
// Chromium can upload a 2D canvas as a WebGL texture (texImage2D/texSubImage2D with the canvas as source)
// without the draws issued to that canvas just before, so a frame shows a stale canvas: HaxeFlixel FlxText
// draws its text twice in a frame, and the first draw (before a later alignment or colour change) was shown.
// Real Lime and lime-flight make the same calls and both lose the race under load. Reading one pixel commits
// the canvas's pending draws first. This does not change what either page renders; it only removes the
// browser's race, so the comparison measures the libraries, not the machine's load.
export const canvasUploadCommitScript = `(() => {
  const commit = source => {
    if (!(source instanceof HTMLCanvasElement) || !source.width || !source.height) return;
    const context = source.getContext('2d');
    if (context) context.getImageData(0, 0, 1, 1);
  };
  for (const proto of [window.WebGLRenderingContext && WebGLRenderingContext.prototype,
      window.WebGL2RenderingContext && WebGL2RenderingContext.prototype].filter(Boolean)) {
    for (const name of ['texImage2D', 'texSubImage2D']) {
      const upload = proto[name];
      proto[name] = function(...args) {
        for (const arg of args) commit(arg);
        return upload.apply(this, args);
      };
    }
  }
})();`;
