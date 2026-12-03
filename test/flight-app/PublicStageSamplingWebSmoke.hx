import flight.esm.Signals;
import js.Browser;
import js.html.webgl.RenderingContext;
import js.lib.Uint8Array;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.StageQuality;

class PublicStageSamplingWebSmoke
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 160, height: 100});
		final stage = window.stage;
		stage.frameRate = 45;
		if (window.frameRate != 45) throw "Stage frameRate did not reach the browser window.";
		stage.quality = StageQuality.LOW;

		final pixels = new BitmapData(2, 1, false, 0xFFFF0000);
		pixels.setPixel(1, 0, 0x0000FF);
		final bitmap = new Bitmap(pixels, null, true);
		bitmap.x = 4;
		bitmap.y = 44;
		bitmap.scaleX = bitmap.scaleY = 6;
		Lib.current.addChild(bitmap);

		final frame = (@:privateAccess window.__webWindow).frame;
		final gl = frame.context;
		final sample = new Uint8Array(4);
		var low = true;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			gl.readPixels(9, gl.drawingBufferHeight - 47, 1, 1, RenderingContext.RGBA, RenderingContext.UNSIGNED_BYTE, sample);
			if (low)
			{
				if (sample[0] != 255 || sample[2] != 0 || !bitmap.smoothing) throw "LOW did not use nearest sampling.";
				low = false;
				stage.quality = StageQuality.HIGH;
				return;
			}
			if (sample[0] <= 64 || sample[0] >= 192 || sample[2] <= 64 || sample[2] >= 192)
				throw "HIGH did not restore linear sampling.";
			window.close();
			Browser.document.body.dataset.renderEvent = "pass";
		});
	}
}
