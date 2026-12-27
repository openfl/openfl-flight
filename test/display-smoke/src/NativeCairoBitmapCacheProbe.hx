import haxe.crypto.Sha256;
import haxe.io.BytesBuffer;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObjectContainer;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.ColorMatrixFilter;
import openfl.geom.Rectangle;

class NativeCairoBitmapCacheProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final calls:Array<String> = [];
		final pixels = new BitmapData(14, 12, false, 0xFF215FA0);
		if (Sys.args().contains("--bitmap"))
		{
			final expected = [
				"f10a7950e3bc499978a186c130dde2f4c8f01de328f97acf39d56084a7fb5a70",
				"f10a7950e3bc499978a186c130dde2f4c8f01de328f97acf39d56084a7fb5a70",
				"85bcbb47bdf138fdd4abf503c282f2fb7fd05934a1e1f856de6c9e68572dd866",
				"4b71ca6f92aade14190689ca18cec463826c8671f346e2b6f476124a5807356d"
			];
			final root = new Sprite();
			final outer = populate(root, pixels, calls, null);
			for (frame in 1...5)
			{
				update(frame, outer, pixels);
				final capture = new BitmapData(64, 48, false, 0xFF14283C);
				capture.draw(root);
				report(frame, calls, true);
				final bytes = new BytesBuffer();
				for (y in 0...capture.height)
					for (x in 0...capture.width)
						bytes.addInt32(capture.getPixel32(x, y));
				final digest = Sha256.make(bytes.getBytes()).toHex();
				capture.dispose();
				if (digest != expected[frame - 1]) throw 'Unexpected cached bitmap pixels in frame $frame. $digest';
				Sys.println(digest);
			}
			return;
		}

		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo bitmap cache",
			width: 64,
			height: 48,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		final outer = populate(stage, pixels, calls, window.context.cairo);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frame > 1 && frame <= 5) report(frame - 1, calls);
			if (frame <= 4)
			{
				stage.color = 0x14283C + frame;
				update(frame, outer, pixels);
			}
			if (frame == 5) Sys.println("OPENFL_CAIRO_BITMAP_CACHE_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, pixels:BitmapData, calls:Array<String>, screen:Dynamic):Sprite
	{
		final outer = new Sprite();
		outer.x = 12;
		outer.y = 10;
		outer.cacheAsBitmap = true;
		final bitmap = new Bitmap(pixels);
		bitmap.x = 3;
		bitmap.y = 4;
		bitmap.filters = [new ColorMatrixFilter([
			0, 0, 1, 0, 0,
			0, 1, 0, 0, 0,
			1, 0, 0, 0, 0,
			0, 0, 0, 1, 0
		])];
		outer.addChild(bitmap);
		root.addChild(outer);
		var outerImage:CairoRenderer = null;
		outer.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			if (event.objectMatrix.tx != outer.x || event.objectMatrix.ty != outer.y)
				throw "Unexpected outer cache callback coordinates.";
			final renderer:CairoRenderer = cast event.renderer;
			if (renderer.cairo != screen) outerImage = renderer;
			calls.push(renderer.cairo == screen ? "outer screen" : "outer image");
		});
		bitmap.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final matrix = event.objectMatrix;
			if (matrix.tx != outer.x + bitmap.x || matrix.ty != outer.y + bitmap.y)
				throw "Unexpected bitmap cache callback coordinates.";
			final renderer:CairoRenderer = cast event.renderer;
			final filtered = renderer != outerImage;
			calls.push(filtered ? "bitmap image" : "bitmap composite");
			if (filtered)
			{
				renderer.applyMatrix(matrix);
				renderer.cairo.setSourceRGB(0.8, 0.2, 0.4);
				renderer.cairo.rectangle(4, 4, 3, 3);
				renderer.cairo.fill();
			}
		});
		return outer;
	}

	private static function update(frame:Int, outer:Sprite, pixels:BitmapData):Void
	{
		if (frame == 3) pixels.fillRect(new Rectangle(0, 0, 7, 12), 0xFF207050);
		if (frame == 4) outer.x += 5;
	}

	private static function report(frame:Int, calls:Array<String>, bitmap:Bool = false):Void
	{
		final actual = calls.join("|");
		final expected = bitmap ? "outer image|bitmap image|bitmap composite|outer image"
			: frame == 1 || frame == 3 ? "outer image|bitmap image|bitmap composite|outer screen" : "outer screen";
		if (actual != expected) throw 'Unexpected bitmap cache callbacks in frame $frame. $actual';
		Sys.println('frame $frame $actual');
		calls.resize(0);
	}
}
