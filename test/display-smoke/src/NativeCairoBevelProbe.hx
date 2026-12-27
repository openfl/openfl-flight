import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.BevelFilter;
import openfl.geom.Rectangle;

class NativeCairoBevelProbe
{
	private static final background = 0x192F45;
	private static final artwork = 0x37699A;
	private static final highlight = 0xE3B450;
	private static final shadow = 0x803145;

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final hardware = Sys.args().contains("--hardware");
		final neutral = Sys.args().contains("--neutral");
		if (Sys.args().contains("--bitmap"))
		{
			final root = new Sprite();
			populate(root, neutral, false);
			final pixels = new BitmapData(138, 52, false, 0xFF000000 | background);
			pixels.draw(root);
			final actual = [for (x in [10, 13, 22, 42, 45, 57, 74, 79, 118, 121]) pixels.getPixel(x, 16)];
			final expected = neutral ? [background, artwork, artwork, background, artwork, background, background, artwork, artwork, background]
				: [background, shadow, highlight, shadow, artwork, highlight, shadow, artwork, background, highlight];
			if (actual.join(",") != expected.join(",")) throw 'Unexpected Cairo bevel pixels. $actual';
			if (!neutral) checkEdges();
			Sys.println("PASS Cairo bevel BitmapData.draw pixels");
			return;
		}
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo bevel", width: 138, height: 52, context: {hardware: hardware}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if ((window.context.type == "cairo") == hardware) throw "Unexpected bevel render context.";
		final stage = window.stage;
		stage.color = background;
		final group = populate(stage, neutral, !hardware && !neutral);
		final bevel:BevelFilter = cast group.filters[0];
		var bakes = 0;
		group.getChildAt(0).addEventListener(RenderEvent.RENDER_CAIRO, _ -> bakes++);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			++frame;
			if (!hardware && !neutral && frame >= 2 && frame <= 5)
			{
				final expected = frame == 2 || frame == 3 ? 1 : frame - 2;
				if (bakes != expected) throw 'Unexpected bevel cache bakes in frame $frame. Expected $expected, got $bakes.';
			}
			if (!neutral) switch (frame)
			{
				case 3: bevel.angle = 90;
				case 4: bevel.type = "full";
				default:
			}
			if (hardware && (frame == 3 || frame == 4)) group.filters = [bevel];
			if (frame == 5) Sys.println("OPENFL_CAIRO_BEVEL_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, neutral:Bool, nested:Bool):Sprite
	{
		final parent = new Sprite();
		parent.cacheAsBitmap = nested;
		root.addChild(parent);
		final image = new BitmapData(24, 18, true, 0);
		image.fillRect(new Rectangle(6, 4, 12, 10), 0xFF000000 | artwork);
		final first = add(parent, image, 6, "inner", false, neutral);
		add(parent, image, 38, "outer", false, neutral);
		add(parent, image, 70, "full", false, neutral);
		add(parent, image, 102, "full", !neutral, neutral);
		final opaque = new BitmapData(14, 8, false, 0xFF000000 | artwork);
		add(parent, opaque, 12, "outer", false, neutral).y = 35;
		add(parent, opaque, 42, "outer", false, neutral, 90, 0.5).y = 35;
		add(parent, opaque, 72, "outer", false, neutral, -90, 0.5).y = 35;
		return first;
	}

	private static function add(parent:DisplayObjectContainer, source:BitmapData, x:Int, type:String, knockout:Bool, neutral:Bool,
			angle:Float = 0, distance:Float = 3):Sprite
	{
		final group = new Sprite();
		group.x = x;
		group.y = 8;
		group.addChild(new Bitmap(source));
		group.filters = [new BevelFilter(neutral ? 0 : distance, angle, highlight, 1, shadow, 1, 0, 0, 1, 1, type, knockout)];
		parent.addChild(group);
		return group;
	}

	private static function checkEdges():Void
	{
		final root = new Sprite();
		final owner = add(root, new BitmapData(14, 8, false, 0xFF000000 | artwork), 12, "outer", false, false);
		final result = new BitmapData(38, 26, true, 0);
		result.draw(root);
		if (result.getPixel32(10, 12) != (0xFF000000 | shadow) || result.getPixel32(27, 12) != (0xFF000000 | highlight))
			throw "Cairo clipped an outer bevel to one side of the source.";
		owner.filters = [new BevelFilter(3, 0, highlight, 1, shadow, 1, 4, 4, 1, 1, "outer")];
		result.fillRect(result.rect, 0);
		result.draw(root);
		if ((result.getPixel32(10, 12) >>> 24) == 0 || (result.getPixel32(27, 12) >>> 24) == 0
			|| result.getPixel32(18, 12) != (0xFF000000 | artwork))
			throw "Cairo did not blur the bevel on both sides of the artwork.";
	}
}
