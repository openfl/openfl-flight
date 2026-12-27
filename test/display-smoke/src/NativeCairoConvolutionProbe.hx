import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObjectContainer;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.RenderEvent;
import openfl.filters.ConvolutionFilter;
import openfl.geom.Rectangle;

class NativeCairoConvolutionProbe
{
	private static final background = 0x162A3E;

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
			final pixels = new BitmapData(80, 52, false, 0xFF000000 | background);
			pixels.draw(root);
			final actual = [pixels.getPixel(20, 8), pixels.getPixel(54, 8), pixels.getPixel(20, 19), pixels.getPixel(54, 19)];
			// Guarded OpenFL 9.5.2 read bias 4 / 255 as +4 per channel: [0x2484C0, 0xC47C34, 0x90B978, 0xC47C34].
			// Flash bias is in channel units, so 4 / 255 rounds away and only the clamp=false edge color remains.
			final expected = neutral ? [0x2080BC, 0x2080BC, 0x8CB574, 0x8CB574] : [0x2080BC, 0xC07830, 0x8CB574, 0xC07830];
			if (actual.join(",") != expected.join(",")) throw 'Unexpected Cairo convolution samples. $actual';
			if (!neutral) checkAlpha();
			Sys.println("PASS Cairo convolution BitmapData.draw pixels");
			return;
		}
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Cairo convolution", width: 80, height: 52, context: {hardware: hardware}, parameters: {}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		if ((window.context.type == "cairo") == hardware) throw "Unexpected convolution render context.";
		final stage = window.stage;
		stage.color = background;
		final group = populate(stage, neutral, !hardware && !neutral);
		final filter:ConvolutionFilter = cast group.filters[0];
		var bakes = 0;
		group.getChildAt(0).addEventListener(RenderEvent.RENDER_CAIRO, _ -> bakes++);
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			++frame;
			if (!hardware && !neutral && frame >= 2 && frame <= 5)
			{
				final expected = frame == 2 || frame == 3 ? 1 : frame - 2;
				if (bakes != expected) throw 'Unexpected convolution cache bakes in frame $frame. Expected $expected, got $bakes.';
			}
			if (!neutral) switch (frame)
			{
				case 3:
					filter.matrix[2] = 0;
					filter.matrix[8] = 2;
				case 4: filter.bias = 8 / 255;
				default:
			}
			if (hardware && (frame == 3 || frame == 4)) group.filters = [filter];
			if (frame == 5) Sys.println("OPENFL_CAIRO_CONVOLUTION_READY");
		});
		app.exec();
	}

	private static function populate(root:DisplayObjectContainer, neutral:Bool, nested:Bool):Sprite
	{
		final parent = new Sprite();
		parent.cacheAsBitmap = nested;
		root.addChild(parent);
		final opaque = new BitmapData(14, 12, false, 0xFFAC4860);
		opaque.fillRect(new Rectangle(6, 0, 8, 6), 0xFF2080BC);
		opaque.fillRect(new Rectangle(0, 6, 6, 6), 0xFF3864A8);
		opaque.fillRect(new Rectangle(6, 6, 8, 6), 0xFF8CB574);
		final alpha = new BitmapData(14, 12, !neutral, neutral ? 0xFF4080C0 : 0x804080C0);
		alpha.fillRect(new Rectangle(6, 0, 8, 12), neutral ? 0xFFC06040 : 0x80C06040);
		final first = makeGroup(parent, opaque, 7, 8, true, false, neutral);
		makeGroup(parent, opaque, 41, 8, false, false, neutral);
		makeGroup(parent, alpha, 7, 32, true, true, neutral);
		makeGroup(parent, alpha, 41, 32, true, false, neutral);
		return first;
	}

	private static function makeGroup(root:DisplayObjectContainer, source:BitmapData, x:Int, y:Int, clamp:Bool,
			preserveAlpha:Bool, neutral:Bool):Sprite
	{
		final group = new Sprite();
		group.x = x;
		group.y = y;
		group.addChild(new Bitmap(source));
		final matrix:Array<Float> = neutral ? [0, 0, 0, 0, 2, 0, 0, 0, 0] : [0, 0, 2, 0, 0, 0, 0, 0, 0];
		group.filters = [new ConvolutionFilter(3, 3, matrix, 2, neutral || preserveAlpha ? 0 : 4 / 255, preserveAlpha, clamp, 0xC07830, 1)];
		root.addChild(group);
		return group;
	}

	private static function checkAlpha():Void
	{
		final source = new BitmapData(2, 1, true, 0x804080C0);
		source.setPixel32(1, 0, 0x4020C060);
		final owner = new Sprite();
		owner.addChild(new Bitmap(source));
		final kernel:Array<Float> = [0, 0, 0, 0, 0, 1, 0, 0, 0];
		for (preserve in [false, true])
		{
			owner.filters = [new ConvolutionFilter(3, 3, kernel, 1, 0, preserve, false, 0xC08040, 0.5)];
			final result = new BitmapData(2, 1, true, 0);
			result.draw(owner);
			final a = result.getPixel32(0, 0);
			final b = result.getPixel32(1, 0);
			// preserveAlpha keeps the convolved premultiplied color under the source alpha, as Flight's GL pass
			// does; Flash leaves translucent arithmetic undocumented. The earlier values followed Flight's WGPU
			// straight-color rescale: 0x8020BF60 and 0x40BF8040.
			if (a != (preserve ? 0x80106030 : 0x4020BF60) || b != (preserve ? 0x40FFFF80 : 0x80BF8040))
				throw 'Unexpected premultiplied convolution samples. ${StringTools.hex(a, 8)}, ${StringTools.hex(b, 8)}';
		}
	}
}
