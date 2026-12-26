package openfl._internal.flight;

#if js
import js.Syntax;

/**
	Works around a Chromium race: under CPU or browser load, uploading a 2D canvas as a WebGL texture
	(`texImage2D`/`texSubImage2D` with the canvas as source) can miss the draws issued to that canvas just
	before, so a frame shows the canvas as it was. Reading one pixel of the canvas commits those draws first.
	A one-pixel drawImage into a scratch canvas does not, and neither do CPU-backed (willReadFrequently)
	canvases; see agents/flight-gaps.md, "Chromium canvas-upload race".

	Installed on one context instance, so other WebGL users on the page are unaffected.
**/
class WebGlCanvasCommit
{
	public static function install(context:Dynamic):Void
	{
		if (context == null || Syntax.code("{0}.__flightCanvasCommit === true", context)) return;
		Syntax.code("(function (gl) {
			var commit = function (source) {
				var isCanvas = (typeof HTMLCanvasElement !== 'undefined' && source instanceof HTMLCanvasElement)
					|| (typeof OffscreenCanvas !== 'undefined' && source instanceof OffscreenCanvas);
				if (!isCanvas || !source.width || !source.height) return;
				var canvas2d = source.getContext('2d');
				if (canvas2d) canvas2d.getImageData(0, 0, 1, 1);
			};
			['texImage2D', 'texSubImage2D'].forEach(function (name) {
				var upload = gl[name];
				Object.defineProperty(gl, name, { configurable: true, writable: true, value: function () {
					for (var i = 0; i < arguments.length; i++) commit(arguments[i]);
					return upload.apply(gl, arguments);
				}});
			});
			Object.defineProperty(gl, '__flightCanvasCommit', { value: true });
		})({0})", context);
	}
}
#end
