import flight.esm.Signals;
import js.Browser;
import js.html.CanvasElement;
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
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFormat;

class PublicStageSamplingWebSmoke
{
	static function main():Void
	{
		Font.loadFromFile("assets/NotoSerif-Regular.ttf").onComplete(font -> {
			Font.registerFont(font);
			checkStage("webgl", font, () -> checkStage("canvas", font, () -> {
				Browser.document.body.dataset.renderEvent = "pass";
			}));
		}).onError(error -> throw error);
	}

	private static function checkStage(renderer:String, font:Font, complete:Void->Void):Void
	{
		final app = new Application();
		final host = Browser.document.createDivElement();
		Browser.document.body.appendChild(host);
		final window = app.createWindow({width: 160, height: 100, element: host, renderer: renderer, context: {background: 0x202020}});
		final stage = window.stage;
		stage.frameRate = 45;
		if (window.frameRate != 45) throw "Stage frameRate did not reach the browser window.";
		stage.quality = StageQuality.LOW;

		final gl = (@:privateAccess window.__webWindow).frame.context;
		var bitmap:Bitmap = null;
		var tiles:Tilemap = null;
		if (gl != null)
		{
			final pixels = new BitmapData(2, 1, false, 0xFFFF0000);
			pixels.setPixel(1, 0, 0x0000FF);
			bitmap = new Bitmap(pixels);
			Reflect.setField(bitmap, "smoothing", true);
			bitmap.x = 4;
			bitmap.y = 44;
			bitmap.scaleX = bitmap.scaleY = 6;
			Lib.current.addChild(bitmap);
			tiles = new Tilemap(12, 6, new Tileset(pixels, [new Rectangle(0, 0, 2, 1)]));
			tiles.x = 22;
			tiles.y = 44;
			tiles.addTile(new Tile(0, 0, 0, 6, 6));
			Lib.current.addChild(tiles);
		}
		final paint = new StageSamplingFixture(Lib.current);

		final text = new TextField();
		text.x = 10;
		text.y = 77;
		text.width = 64;
		text.height = 22;
		text.defaultTextFormat = new TextFormat(font.fontName, 12, 0xFFFFFF);
		text.embedFonts = true;
		text.text = "Stage text";
		text.scaleX = 1.05;
		Lib.current.addChild(text);

		final canvas:CanvasElement = cast host.querySelector("canvas");
		function readPixels(x:Int, y:Int, width:Int, height:Int):Uint8Array
		{
			if (gl == null) return new Uint8Array(canvas.getContext2d().getImageData(x, y, width, height).data.buffer);
			final sample = new Uint8Array(width * height * 4);
			gl.readPixels(x, gl.drawingBufferHeight - y - height, width, height, RenderingContext.RGBA, RenderingContext.UNSIGNED_BYTE, sample);
			return sample;
		}
		var initialText:Uint8Array = null;
		var phase = 0;
		Signals.connectSignalTracked(cast window.onRender, _ -> {
			if (gl != null)
			{
				checkSample(readPixels(9, 46, 1, 1), phase != 1, "WebGL Bitmap");
				checkSample(readPixels(27, 46, 1, 1), phase == 0, "WebGL Tilemap");
			}
			checkSample(readPixels(69, 47, 1, 1), (phase == 0 && gl == null) || phase == 2, '$renderer bitmap fill');
			final visibleText = readPixels(10, 77, 64, 22);
			if (initialText == null)
			{
				initialText = visibleText;
				var hasGlyphs = false;
				for (pixel in 0...64 * 22) if (initialText[pixel * 4] > 128) hasGlyphs = true;
				if (!hasGlyphs) throw 'No TextField glyphs in the $renderer frame.';
			}
			else
			{
				for (index in 0...visibleText.length)
					if (visibleText[index] != initialText[index]) throw 'Stage quality changed the $renderer text pixels.';
			}
			switch (phase++)
			{
				case 0:
					if (bitmap != null && (Reflect.field(bitmap, "smoothing") != true || !tiles.smoothing)) throw "LOW changed a public smoothing value.";
					stage.quality = StageQuality.HIGH;
					paint.draw(true);
				case 1:
					if (bitmap != null) Reflect.setField(bitmap, "smoothing", false);
					paint.draw(false);
				case 2:
					if (bitmap != null && (bitmap.smoothing || Reflect.field(bitmap, "smoothing") != false))
						throw "Bitmap smoothing did not retain the reflected assignment.";
					window.close();
					host.remove();
					haxe.Timer.delay(complete, 0);
			}
		});
	}

	private static function checkSample(sample:Uint8Array, nearest:Bool, name:String):Void
	{
		if (nearest)
		{
			if (sample[0] != 255 || sample[2] != 0) throw 'Expected nearest sampling for $name, found ${sample[0]}, ${sample[1]}, ${sample[2]}.';
		}
		else if (sample[0] <= 64 || sample[0] >= 192 || sample[2] <= 64 || sample[2] >= 192)
		{
			throw 'Expected a blended sample for $name, found ${sample[0]}, ${sample[1]}, ${sample[2]}.';
		}
	}
}
