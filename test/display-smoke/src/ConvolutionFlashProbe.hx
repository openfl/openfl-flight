import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.filters.ConvolutionFilter;
import openfl.geom.Point;

/**
	Checks Flash convolution bytes computed here from the documented definition: a row-major matrixX by
	matrixY kernel centered at ((matrixX - 1) / 2, (matrixY - 1) / 2), the sum divided by divisor (0 acts
	as 1) plus bias in channel units, clamped to 0..255, with outside samples taken from the nearest edge
	or as color and alpha. `applyFilter` is checked at every pixel. The display list (BitmapData.draw of a
	filtered Bitmap) is checked away from the edges, where only the kernel, orientation and bias apply.
	[AIR ConvolutionFilter](https://airsdk.dev/reference/actionscript/3.0/flash/filters/ConvolutionFilter.html)
**/
class ConvolutionFlashProbe
{
	static final WIDTH = 21;
	static final HEIGHT = 19;

	static function main():Void
	{
		#if js
		try run() catch (error:Dynamic)
		{
			log("ERROR " + Std.string(error));
			throw error;
		}
		#else
		run();
		#end
	}

	static function run():Void
	{
		final source = new BitmapData(WIDTH, HEIGHT, false, 0);
		for (y in 0...HEIGHT)
			for (x in 0...WIDTH)
				source.setPixel32(x, y, 0xFF000000 | ((x * 12) << 16) | ((y * 13) << 8) | ((x + y) * 6));
		final cases:Array<{name:String, filter:ConvolutionFilter}> = [
			{name: "asymmetric-5x5", filter: new ConvolutionFilter(5, 5, [
				0, 0, 1, 0, 0,
				0, 2, 0, 0, 0,
				1, 0, 3, 0, 0,
				0, 0, 0, 0, 2,
				0, 0, 0, 1, 0], 10, 0, true, true)},
			{name: "edge-bias-128", filter: new ConvolutionFilter(3, 3, [0, -1, 0, -1, 4, -1, 0, -1, 0], 1, 128, true, true)},
			{name: "outside-color", filter: new ConvolutionFilter(3, 3, [1, 1, 1, 1, 1, 1, 1, 1, 1], 9, 0, true, false, 0x336699, 1)},
			{name: "zero-divisor", filter: new ConvolutionFilter(3, 3, [0, 0, 0, 0, 2, 0, 0, 0, 0], 0, -40, true, true)},
			{name: "asymmetric-9x9", filter: new ConvolutionFilter(9, 9, [for (i in 0...81) (i * 7) % 5 == 0 ? (i < 40 ? 2 : 1) : 0], 20, 16, true,
				true)},
			{name: "lopsided-15x15", filter: new ConvolutionFilter(15, 15, [for (i in 0...225) i == 0 ? 6 : (i % 16 == 0 ? 1 : 0)], 20, -8, true,
				true)},
			{name: "convolved-alpha", filter: new ConvolutionFilter(3, 1, [0.25, 0.25, 0.25], 1, -32, false, true)}
		];
		#if (sys && openfl_flight_native_host)
		if (Sys.args().contains("--screen"))
		{
			screen(source, cases);
			return;
		}
		#end
		for (entry in cases)
		{
			final ties = [];
			final expected = reference(source, entry.filter, ties);
			final applied = new BitmapData(WIDTH, HEIGHT, true, 0);
			applied.applyFilter(source, source.rect, new Point(), entry.filter);
			compare(entry.name + " applyFilter", applied, expected, 0, ties);
			final drawn = new BitmapData(WIDTH, HEIGHT, true, 0);
			final container = new Sprite();
			final bitmap = new Bitmap(source);
			bitmap.filters = [entry.filter];
			container.addChild(bitmap);
			drawn.draw(container);
			final margin = Std.int(Math.max(entry.filter.matrixX, entry.filter.matrixY) / 2) + 1;
			compare(entry.name + " display list", drawn, expected, margin, ties);
			log("PASS " + entry.name);
		}
		log("PASS Flash convolution");
		#if js
		js.Browser.document.body.dataset.flightApp = "pass";
		#end
	}

	#if (sys && openfl_flight_native_host)
	// Presents each opaque case through the hardware display list and prints its interior pixels for
	// check-native-convolution.sh to compare with the captured window.
	static function screen(source:BitmapData, cases:Array<{name:String, filter:ConvolutionFilter}>):Void
	{
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Flash convolution", width: 200, height: 32, context: {hardware: true}, parameters: {},
			storageRoot: Sys.args()[Sys.args().length - 1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
		});
		final stage = window.stage;
		stage.color = 0x000000;
		var slot = 0;
		for (entry in cases)
		{
			if (!entry.filter.preserveAlpha) continue;
			final bitmap = new Bitmap(source);
			bitmap.x = 4 + (slot % 6) * (WIDTH + 8);
			bitmap.y = 4;
			bitmap.filters = [entry.filter];
			stage.addChild(bitmap);
			final ties = [];
			final expected = reference(source, entry.filter, ties);
			final margin = Std.int(Math.max(entry.filter.matrixX, entry.filter.matrixY) / 2) + 1;
			for (y in margin...HEIGHT - margin)
				for (x in margin...WIDTH - margin)
					if (ties[y * WIDTH + x] == 0) Sys.println('OPENFL_CONVOLUTION_EXPECT ${entry.name} ${Std.int(bitmap.x) + x} ${Std.int(bitmap.y) + y} '
						+ StringTools.hex(expected[y * WIDTH + x] & 0xFFFFFF, 6));
			slot++;
		}
		var frame = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> if (++frame == 4) Sys.println("OPENFL_CONVOLUTION_READY"));
		app.exec();
	}
	#end

	static function compare(label:String, actual:BitmapData, expected:Array<Int>, margin:Int, ?ties:Array<Int>):Void
	{
		for (y in margin...HEIGHT - margin)
			for (x in margin...WIDTH - margin)
			{
				var pixel = actual.getPixel32(x, y);
				var want = expected[y * WIDTH + x];
				// Flash does not document whether a translucent result convolves straight or premultiplied color,
				// so a result below full alpha is checked by its alpha alone.
				if (want >>> 24 != 255)
				{
					pixel = pixel >>> 24;
					want = want >>> 24;
				}
				if (pixel != want && !withinTies(pixel, want, ties == null ? 0 : ties[y * WIDTH + x])) throw label + " at " + x + "," + y + ": expected " + StringTools.hex(want, 8) + ", got "
					+ StringTools.hex(pixel, 8);
			}
	}

	// A channel whose exact result is n.5 may round either way; every other channel must match exactly.
	static function withinTies(pixel:Int, want:Int, ties:Int):Bool
	{
		for (shift in [24, 16, 8, 0])
		{
			final difference = ((pixel >>> shift) & 255) - ((want >>> shift) & 255);
			if (difference != 0 && !((ties >>> shift) & 1 == 1 && difference == -1)) return false;
		}
		return true;
	}

	static function reference(source:BitmapData, filter:ConvolutionFilter, ?ties:Array<Int>):Array<Int>
	{
		final columns = filter.matrixX;
		final rows = filter.matrixY;
		final divisor = filter.divisor == 0 ? 1.0 : filter.divisor;
		final result = [];
		for (y in 0...HEIGHT)
			for (x in 0...WIDTH)
			{
				final sums = [0.0, 0.0, 0.0, 0.0];
				for (ky in 0...rows)
					for (kx in 0...columns)
					{
						final weight = filter.matrix[ky * columns + kx];
						final sx = x + kx - ((columns - 1) >> 1);
						final sy = y + ky - ((rows - 1) >> 1);
						final inside = sx >= 0 && sy >= 0 && sx < WIDTH && sy < HEIGHT;
						final pixel = inside || filter.clamp
							? source.getPixel32(Std.int(Math.max(0, Math.min(WIDTH - 1, sx))), Std.int(Math.max(0, Math.min(HEIGHT - 1, sy))))
							: (Math.round(filter.alpha * 255) << 24) | (filter.color & 0xFFFFFF);
						sums[0] += (pixel >>> 24) * weight;
						sums[1] += (pixel >>> 16 & 255) * weight;
						sums[2] += (pixel >>> 8 & 255) * weight;
						sums[3] += (pixel & 255) * weight;
					}
				final channel = (sum:Float) -> Std.int(Math.round(Math.max(0, Math.min(255, sum / divisor + filter.bias))));
				// Flash does not document how a result of exactly n.5 rounds; GPU conversion may round it down.
				final tie = (sum:Float) -> (sum / divisor + filter.bias) % 1 == 0.5 ? 1 : 0;
				final alpha = filter.preserveAlpha ? source.getPixel32(x, y) >>> 24 : channel(sums[0]);
				result.push((alpha << 24) | (channel(sums[1]) << 16) | (channel(sums[2]) << 8) | channel(sums[3]));
				if (ties != null) ties.push((filter.preserveAlpha ? 0 : tie(sums[0]) << 24) | (tie(sums[1]) << 16) | (tie(sums[2]) << 8) | tie(sums[3]));
			}
		return result;
	}

	static function log(line:String):Void
	{
		#if js
		js.Browser.console.log(line);
		#else
		Sys.println(line);
		#end
	}
}
