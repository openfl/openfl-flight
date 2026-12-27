import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.BitmapFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.geom.Rectangle;

class NativeCairoGlowShadowProbe
{
	private static final background = 0x1C3050;
	private static final artwork = 0x225C96;
	private static final shadowColor = 0xCE7D2D;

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
			final pixels = new BitmapData(150, 54, false, 0xFF000000 | background);
			pixels.draw(root);
			final actual = [for (x in [13, 18, 28, 45, 54, 70, 77, 97, 105]) pixels.getPixel(x, 12)];
			final expected = neutral ? [artwork, artwork, background, artwork, background, artwork, artwork, artwork, artwork]
				: [background, shadowColor, shadowColor, background, shadowColor, shadowColor, artwork, shadowColor, background];
			if (actual.join(",") != expected.join(",")) throw 'Unexpected Cairo shadow pixels. $actual';
			if (!neutral) checkBlur();
			Sys.println("PASS Cairo glow and shadow BitmapData.draw pixels");
			return;
		}
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo glow and shadow", width: 150, height: 54, context: {hardware: hardware}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if ((window.context.type == "cairo") == hardware) throw "Unexpected glow and shadow render context.";
		final stage = window.stage;
		stage.color = background;
		final group = populate(stage, neutral, !hardware && !neutral);
		final shadow:DropShadowFilter = cast group.filters[0];
		var bakes = 0;
		group.getChildAt(0).addEventListener(RenderEvent.RENDER_CAIRO, _ -> bakes++);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			++frame;
			if (!hardware && !neutral && frame >= 2 && frame <= 5)
			{
				final expected = frame == 2 || frame == 3 ? 1 : frame - 2;
				if (bakes != expected) throw 'Unexpected glow and shadow cache bakes in frame $frame. Expected $expected, got $bakes.';
			}
			if (!neutral) switch (frame)
			{
				case 3: shadow.hideObject = false;
				case 4: shadow.color = 0xA05CB7;
				default:
			}
			if (hardware && (frame == 3 || frame == 4)) group.filters = [shadow];
			if (frame == 5) Sys.println("OPENFL_CAIRO_GLOW_SHADOW_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, neutral:Bool, nested:Bool):Sprite
	{
		final parent = new Sprite();
		parent.cacheAsBitmap = nested;
		root.addChild(parent);
		final opaque = new BitmapData(24, 16, true, 0);
		opaque.fillRect(new Rectangle(6, 4, 12, 8), 0xFF000000 | artwork);
		final translucent = new BitmapData(24, 16, true, 0);
		translucent.fillRect(new Rectangle(6, 4, 12, 8), neutral ? 0xFF0000FF : 0x800000FF);
		final first = add(parent, opaque, 6, 6, new DropShadowFilter(5, 0, shadowColor, neutral ? 0 : 1, 0, 0, 1, 1, false, !neutral, !neutral));
		add(parent, opaque, 34, 6, new DropShadowFilter(5, 0, shadowColor, neutral ? 0 : 1, 0, 0, 1, 1, false, !neutral));
		add(parent, opaque, 62, 6, new DropShadowFilter(5, 0, shadowColor, neutral ? 0 : 1, 0, 0, 1, 1, !neutral));
		add(parent, opaque, 90, 6, new DropShadowFilter(5, 0, shadowColor, neutral ? 0 : 1, 0, 0, 1, 1, !neutral, !neutral));
		add(parent, opaque, 118, 6, new DropShadowFilter(5, 0, shadowColor, neutral ? 0 : 1, 0, 0, 1, 1, false, false, !neutral));
		add(parent, translucent, 6, 29, new GlowFilter(0xFF0000, neutral ? 0 : 1, 0, 0, 1, 1, !neutral));
		add(parent, translucent, 34, 29, new GlowFilter(0xFF0000, neutral ? 0 : 1, 0, 0, 1, 1, !neutral, !neutral));
		add(parent, translucent, 62, 29, new GlowFilter(0xFF0000, neutral ? 0 : 1, 0, 0, 1, 1, false, !neutral));
		return first;
	}

	private static function add(parent:DisplayObjectContainer, source:BitmapData, x:Int, y:Int, filter:BitmapFilter):Sprite
	{
		final group = new Sprite();
		group.x = x;
		group.y = y;
		group.addChild(new Bitmap(source));
		group.filters = [filter];
		parent.addChild(group);
		return group;
	}

	private static function checkBlur():Void
	{
		final pixels = new BitmapData(20, 16, true, 0);
		pixels.fillRect(new Rectangle(3, 3, 14, 10), 0xFF404080);
		final root = new Sprite();
		add(root, pixels, 0, 0, new GlowFilter(0xFF0000, 1, 4, 4, 1, 1, true, true));
		final result = new BitmapData(20, 16, true, 0);
		result.draw(root);
		final edge = result.getPixel32(3, 6);
		if ((edge >>> 24) == 0 || (edge & 0xFFFFFF) != 0xFF0000 || result.getPixel32(9, 7) != 0 || result.getPixel32(2, 6) != 0)
			throw "An inner blur did not confine the glow to the source edge.";
	}
}
