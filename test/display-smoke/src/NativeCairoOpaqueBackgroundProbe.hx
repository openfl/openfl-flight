import haxe.crypto.Sha256;
import haxe.io.BytesBuffer;
import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.ColorMatrixFilter;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

private typedef BackgroundObjects =
{
	final shape:Shape;
	final cached:Sprite;
	final bitmap:Bitmap;
}

class NativeCairoOpaqueBackgroundProbe
{
	private static inline var WIDTH = 96;
	private static inline var HEIGHT = 64;
	private static inline var BACKGROUND = 0x14283C;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			final objects = populate(root);
			final initial = "2acae36bc62c38dd416b090b4f4bd321e8495ccb0e8b355067557e9585abe895";
			final expected = [
				initial, initial,
				"8c67f6ec6e10bcf55b70b695031e3f187d3701ba76c913e77f3f284e342ed879",
				"8a26783e60bc8e68dd333dc7c43c3d34a9a2aeee1eb508adee4772ed709e1da5",
				"38427b97cf794c418f914b5cd1218c4f5bc6c4063a1f558861d6f9f4463d4abd"
			];
			for (frame in 1...6)
			{
				update(frame, objects);
				final image = new BitmapData(WIDTH, HEIGHT, true, 0xFF000000 | BACKGROUND);
				image.draw(root, new Matrix(1, 0, 0, 1, 1, 2));
				final pixels = new BytesBuffer();
				for (y in 0...image.height)
					for (x in 0...image.width)
						pixels.addInt32(image.getPixel32(x, y));
				final actual = Sha256.make(pixels.getBytes()).toHex();
				image.dispose();
				if (actual != expected[frame - 1]) throw 'Unexpected Cairo opaque background in frame $frame. SHA-256 $actual.';
			}
			Sys.println("PASS Cairo opaque backgrounds in BitmapData draws");
			return;
		}

		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo opaque background",
			width: WIDTH,
			height: HEIGHT,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		stage.color = BACKGROUND;
		final objects = populate(stage);
		var frame = 0;
		var draws = 0;
		#if (openfl_flight_desktop_bitmap_version || harness_capture)
		final expected = [0, 1, 1, 2, 3, 4, 4];
		#end
		objects.shape.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			if (event.objectMatrix.tx != objects.shape.x || event.objectMatrix.ty != objects.shape.y)
				throw "Unexpected Cairo background callback matrix.";
			draws++;
		});
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frame++;
			#if (openfl_flight_desktop_bitmap_version || harness_capture)
			if (frame <= expected.length && draws != expected[frame - 1]) throw 'Unexpected Cairo redraw count $draws at frame $frame.';
			#end
			update(frame, objects);
			#if harness_capture
			if (frame >= 3 && frame <= 5) stage.invalidate();
			#end
			if (frame == 7) Sys.println("OPENFL_CAIRO_OPAQUE_BACKGROUND_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer):BackgroundObjects
	{
		final shape = new Shape();
		shape.x = 10;
		shape.y = 9;
		shape.alpha = 0.75;
		fill(shape, 0x947446, 0, 0, 6, 14);
		fill(shape, 0x63A030, 24, 19, 8, 12);
		root.addChild(shape);
		final mask = new Shape();
		fill(mask, 0, 12, 10, 28, 33);
		root.addChild(mask);
		shape.mask = mask;

		final cached = new Sprite();
		cached.x = 49;
		cached.y = 13;
		cached.opaqueBackground = 0xB05030;
		final artwork = new Shape();
		fill(artwork, 0x427518, 0, 0, 9, 13);
		fill(artwork, 0x8460C4, 20, 18, 8, 9);
		cached.addChild(artwork);
		cached.filters = [new ColorMatrixFilter([
			0, 0, 1, 0, 0,
			0, 1, 0, 0, 0,
			1, 0, 0, 0, 0,
			0, 0, 0, 1, 0
		])];
		root.addChild(cached);

		final image = new BitmapData(20, 12, true, 0);
		image.fillRect(new Rectangle(3, 3, 13, 5), 0xAA396C8D);
		final bitmap = new Bitmap(image);
		bitmap.x = 14;
		bitmap.y = 45;
		bitmap.opaqueBackground = 0x9A6930;
		root.addChild(bitmap);
		return {shape: shape, cached: cached, bitmap: bitmap};
	}

	private static function fill(shape:Shape, color:Int, x:Int, y:Int, width:Int, height:Int):Void
	{
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(x, y, width, height);
		shape.graphics.endFill();
	}

	private static function update(frame:Int, objects:BackgroundObjects):Void
	{
		switch (frame)
		{
			case 3: objects.shape.opaqueBackground = 0x206A8A;
			case 4: objects.cached.opaqueBackground = 0xDC682E;
			case 5: objects.bitmap.opaqueBackground = null;
			default:
		}
	}
}
