import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BitmapDataChannel;
import openfl.display.DisplayObjectContainer;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.DisplacementMapFilterMode;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class NativeCairoDisplacementProbe
{
	private static final mapBounds = new Rectangle(0, 0, 16, 12);
	private static final background = 0x14283C;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final hardware = Sys.args().contains("--hardware");
		final neutral = Sys.args().contains("--neutral");
		final source = new BitmapData(16, 12, false, 0xFFB43345);
		source.fillRect(new Rectangle(6, 0, 10, 12), 0xFF4FB556);
		source.fillRect(new Rectangle(0, 5, 6, 7), 0xFF446FC1);
		source.fillRect(new Rectangle(6, 5, 10, 7), 0xFFDDAC37);
		final map = new BitmapData(16, 12, true, neutral ? 0xFF808080 : 0x400000FF);
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			populate(root, source, map, neutral);
			final result = new BitmapData(106, 42, false, 0xFF000000 | background);
			result.draw(root);
			final actual = [for (x in [20, 46, 72, 98]) result.getPixel(x, 10)];
			final expected = neutral ? [0x4FB556, 0x4FB556, 0x4FB556, 0x4FB556] : [0x446FC1, 0x4FB556, 0x845E77, 0x4FB556];
			if (actual.join(",") != expected.join(",")) throw 'Unexpected displacement modes. $actual';
			Sys.println("PASS Cairo BitmapData.draw displacement modes");
			return;
		}
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo displacement", width: 106, height: 42, context: {hardware: hardware}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if ((window.context.type == "cairo") == hardware) throw "Unexpected displacement render context.";
		final stage = window.stage;
		stage.color = background;
		populate(stage, source, map, neutral);
		final parent = new Sprite();
		// Verify that a nested map change also invalidates the enclosing Cairo cache.
		parent.cacheAsBitmap = !hardware && !neutral;
		parent.x = 9;
		parent.y = 22;
		stage.addChild(parent);
		final owner = addDisplacement(parent, source, map.clone(), 0, WRAP, neutral);
		owner.scaleX = 2;
		var bakes = 0;
		owner.getChildAt(0).addEventListener(RenderEvent.RENDER_CAIRO, _ -> bakes++);
		final filter:DisplacementMapFilter = cast owner.filters[0];
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			++frame;
			if (!hardware && !neutral && frame >= 2 && frame <= 6)
			{
				final expected = frame == 2 || frame == 3 ? 1 : frame - 2;
				if (bakes != expected) throw 'Unexpected displacement cache bakes in frame $frame. Expected $expected, got $bakes.';
			}
			if (!neutral) switch (frame)
			{
				case 3: filter.mapBitmap.fillRect(mapBounds, 0xFF000000);
				case 4: filter.mapPoint.x += 3;
				case 5: filter.mapBitmap = new BitmapData(16, 12, true, 0x800000FF);
				default:
			}
			if (hardware && (frame == 4 || frame == 5)) owner.filters = [filter];
			if (frame == 6) Sys.println("OPENFL_CAIRO_DISPLACEMENT_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, source:BitmapData, map:BitmapData, neutral:Bool):Void
	{
		final modes:Array<DisplacementMapFilterMode> = [WRAP, CLAMP, COLOR, IGNORE];
		for (index in 0...modes.length)
			addDisplacement(root, source, map, 7 + 26 * index, modes[index], neutral);
	}

	private static function addDisplacement(root:DisplayObjectContainer, source:BitmapData, map:BitmapData, x:Int,
			mode:DisplacementMapFilterMode, neutral:Bool):Sprite
	{
		final owner = new Sprite();
		owner.x = x;
		owner.y = 7;
		owner.addChild(new Bitmap(source));
		owner.filters = [new DisplacementMapFilter(map, neutral ? new Point() : new Point(2, 2),
			neutral ? BitmapDataChannel.RED : BitmapDataChannel.BLUE, neutral ? BitmapDataChannel.GREEN : BitmapDataChannel.ALPHA,
			16, 16, mode, 0xCE829E, 0.6)];
		root.addChild(owner);
		return owner;
	}
}
