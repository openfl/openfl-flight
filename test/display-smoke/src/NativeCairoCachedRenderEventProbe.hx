import haxe.crypto.Sha256;
import haxe.io.BytesBuffer;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObjectContainer;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.ColorMatrixFilter;
import openfl.geom.Matrix;

class NativeCairoCachedRenderEventProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final calls:Array<String> = [];
		if (Sys.args().contains("--bitmap"))
		{
			final expected = [
				"2101f25fa881eb9514b22a3e523f0f63e6bfeb1a0d08945f265befd5049b2366",
				"2101f25fa881eb9514b22a3e523f0f63e6bfeb1a0d08945f265befd5049b2366",
				"6f65a110ae8a1436b9beb3dd772d1d92219fc70c2154980a11ab111522b75bcb",
				"da3dac71976b4cb5c5fecd20f2ba926169113aac60ae4f71d542af67077930bc"
			];
			final root = new Sprite();
			final cached = createGroup(root, "cached", 8, calls, null);
			final filtered = createGroup(root, "filtered", 44, calls, null);
			for (frame in 1...5)
			{
				if (frame == 3) paint(cast cached.getChildAt(0), 0x117755);
				if (frame == 4) filtered.x += 2;
				final image = new BitmapData(76, 32, true, 0xFF14283C);
				image.draw(root, new Matrix(1, 0, 0, 1, 1, 1));
				report(frame, calls, true);
				final pixels = new BytesBuffer();
				for (y in 0...image.height)
					for (x in 0...image.width)
						pixels.addInt32(image.getPixel32(x, y));
				final digest = Sha256.make(pixels.getBytes()).toHex();
				image.dispose();
				if (digest != expected[frame - 1]) throw 'Unexpected Cairo BitmapData.draw pixels in frame $frame. $digest';
				Sys.println(digest);
			}
			return;
		}

		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo cached render event",
			width: 128,
			height: 64,
			context: {hardware: false},
			parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if (window.context.type != "cairo") throw "A Cairo window is required.";
		final stage = window.stage;
		stage.color = 0x14283C;
		createGroup(stage, "plain", 8, calls, window.context.cairo);
		final cached = createGroup(stage, "cached", 48, calls, window.context.cairo);
		createGroup(stage, "filtered", 88, calls, window.context.cairo);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (++frame > 1 && frame <= 5) report(frame - 1, calls);
			if (frame <= 4) stage.color = 0x14283C + frame;
			if (frame == 3) paint(cast cached.getChildAt(0), 0x117755);
			if (frame == 4) cached.x += 2;
			if (frame == 5) Sys.println("OPENFL_CAIRO_CACHE_READY");
		});
		app.exec();
	}

	private static function createGroup(root:DisplayObjectContainer, name:String, x:Int, calls:Array<String>, screen:Dynamic):Sprite
	{
		final sprite = new Sprite();
		sprite.x = x;
		sprite.y = 8;
		final child = new Shape();
		child.x = 3;
		child.y = 4;
		paint(child, 0x215FA0);
		sprite.addChild(child);
		if (name == "cached")
		{
			sprite.cacheAsBitmap = true;
			sprite.cacheAsBitmapMatrix = new Matrix(2, 0, 0, 2);
		}
		if (name == "filtered")
		{
			sprite.filters = [new ColorMatrixFilter([
				0, 0, 1, 0, 0,
				0, 1, 0, 0, 0,
				1, 0, 0, 0, 0,
				0, 0, 0, 1, 0
			])];
		}
		root.addChild(sprite);
		var ownerRenderer:CairoRenderer = null;
		sprite.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final matrix = event.objectMatrix;
			if (matrix.tx != sprite.x || matrix.ty != sprite.y) throw "The cache owner received the wrong event matrix.";
			ownerRenderer = cast event.renderer;
			calls.push(name + (screen == null || ownerRenderer.cairo != screen ? " image" : " screen"));
		});
		child.addEventListener(RenderEvent.RENDER_CAIRO, event -> {
			final matrix = event.objectMatrix;
			if (matrix.tx != sprite.x + child.x || matrix.ty != sprite.y + child.y)
				throw "The cache child received the wrong event matrix.";
			final renderer:CairoRenderer = cast event.renderer;
			if (ownerRenderer != renderer) throw "The cache owner and child received different renderers.";
			calls.push(name + " child");
			if (name == "plain") return;
			renderer.applyMatrix(matrix);
			renderer.cairo.setSourceRGB(0.8, 0.2, 0.4);
			renderer.cairo.rectangle(4, 4, 3, 3);
			renderer.cairo.fill();
		});
		return sprite;
	}

	private static function report(frame:Int, calls:Array<String>, bitmap:Bool = false):Void
	{
		final actual = calls.join("|");
		final expected = if (bitmap) "cached image|cached child|cached image|filtered image|filtered child|filtered image" else switch (frame)
		{
			case 1: "plain screen|plain child|cached image|cached child|cached screen|filtered image|filtered child|filtered screen";
			case 2, 4: "plain screen|plain child|cached screen|filtered screen";
			case 3: "plain screen|plain child|cached image|cached child|cached screen|filtered screen";
			default: throw 'Unexpected cache fixture frame $frame.';
		};
		if (actual != expected) throw 'Unexpected Cairo callbacks in frame $frame. $actual';
		Sys.println('frame $frame $actual');
		calls.resize(0);
	}

	private static function paint(shape:Shape, color:Int):Void
	{
		shape.graphics.clear();
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(0, 0, 14, 12);
		shape.graphics.endFill();
	}
}
