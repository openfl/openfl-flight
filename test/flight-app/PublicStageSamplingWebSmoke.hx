import flight.esm.Signals;
import js.Browser;
import js.html.webgl.RenderingContext;
import js.lib.Uint8Array;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.StageQuality;
import openfl.display.Tile;
import openfl.display.Tilemap;
import openfl.display.Tileset;
import openfl.geom.Rectangle;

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
		final bitmap = new Bitmap(pixels);
		Reflect.setField(bitmap, "smoothing", true);
		bitmap.x = 4;
		bitmap.y = 44;
		bitmap.scaleX = bitmap.scaleY = 6;
		Lib.current.addChild(bitmap);
		final tiles = new Tilemap(12, 6, new Tileset(pixels, [new Rectangle(0, 0, 2, 1)]));
		tiles.x = 22;
		tiles.y = 44;
		tiles.addTile(new Tile(0, 0, 0, 6, 6));
		Lib.current.addChild(tiles);

		final frame = (@:privateAccess window.__webWindow).frame;
		final gl = frame.context;
		final sample = new Uint8Array(4);
		var phase = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			for (x in [9, 27])
			{
				gl.readPixels(x, gl.drawingBufferHeight - 47, 1, 1, RenderingContext.RGBA, RenderingContext.UNSIGNED_BYTE, sample);
				if (phase == 0 || (phase == 2 && x == 9))
				{
					if (sample[0] != 255 || sample[2] != 0) throw 'Expected nearest sampling in phase $phase at x=$x.';
				}
				else if (sample[0] <= 64 || sample[0] >= 192 || sample[2] <= 64 || sample[2] >= 192)
				{
					throw 'Expected linear sampling in phase $phase at x=$x.';
				}
			}
			switch (phase++)
			{
				case 0:
					if (Reflect.field(bitmap, "smoothing") != true || !tiles.smoothing) throw "LOW changed a public smoothing value.";
					stage.quality = StageQuality.HIGH;
				case 1:
					Reflect.setField(bitmap, "smoothing", false);
				case 2:
					if (bitmap.smoothing || Reflect.field(bitmap, "smoothing") != false) throw "Bitmap smoothing did not retain the reflected assignment.";
					window.close();
					Browser.document.body.dataset.renderEvent = "pass";
			}
		});
	}
}
