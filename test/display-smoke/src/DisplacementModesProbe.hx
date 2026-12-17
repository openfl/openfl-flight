import openfl.display.BitmapData;
import openfl.display.BitmapDataChannel;
import openfl.filters.DisplacementMapFilter;
import openfl.filters.DisplacementMapFilterMode;
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
	Flash's DisplacementMapFilter edge modes on BitmapData.applyFilter, at the filtered region's edges.
	https://airsdk.dev/reference/actionscript/3.0/flash/filters/DisplacementMapFilter.html#mode

	A map that pushes every tap far outside the region makes each mode observable on every region pixel:
	WRAP reads the wrapped position, CLAMP the edge, IGNORE the undisplaced pixel, COLOR the filter's color and alpha.
	Guarded OpenFL 9.5.2 reads transparent black there in every mode (bounded linear reads); that is the stock
	record, recorded in agents/flight-gaps.md, and not asserted here.
**/
@:access(openfl.filters.BitmapFilter)
class DisplacementModesProbe
{
	private static inline var WIDTH = 6;
	private static inline var HEIGHT = 4;
	private static inline var FILL = 0x123456;

	static function main():Void
	{
		final source = new BitmapData(WIDTH, HEIGHT, true, 0);
		for (y in 0...HEIGHT)
			for (x in 0...WIDTH)
				source.setPixel32(x, y, color(x, y));
		for (axis in ["x", "y"])
		{
			// Component value 0 is -128: the farthest displacement, beyond the region on every pixel.
			final map = new BitmapData(WIDTH, HEIGHT, true, axis == "x" ? 0xFF008000 : 0xFF800000);
			for (smooth in [false, true])
			{
				checkRegion(source, map, axis, smooth, new Rectangle(0, 0, WIDTH, HEIGHT), new Point());
				checkRegion(source, map, axis, smooth, new Rectangle(1, 1, 4, 2), new Point(1, 1));
			}
		}
		// A neutral map displaces nothing, so every mode copies the region.
		final neutral = new BitmapData(WIDTH, HEIGHT, true, 0xFF808080);
		for (mode in modes())
		{
			final target = applied(source, neutral, "x", false, mode, new Rectangle(0, 0, WIDTH, HEIGHT), new Point());
			for (y in 0...HEIGHT)
				for (x in 0...WIDTH)
					expect('neutral $mode', x, y, target.getPixel32(x, y), color(x, y));
		}
		trace("PASS DisplacementModesProbe");
	}

	private static function checkRegion(source:BitmapData, map:BitmapData, axis:String, smooth:Bool, rect:Rectangle, at:Point):Void
	{
		final left = Std.int(rect.x), top = Std.int(rect.y), width = Std.int(rect.width), height = Std.int(rect.height);
		for (mode in modes())
		{
			final target = applied(source, map, axis, smooth, mode, rect, at);
			final label = '$mode $axis ${smooth ? "smooth" : "nearest"} region ${width}x$height';
			for (y in 0...HEIGHT)
				for (x in 0...WIDTH)
				{
					final actual = target.getPixel32(x, y);
					final rx = x - Std.int(at.x), ry = y - Std.int(at.y);
					if (rx < 0 || ry < 0 || rx >= width || ry >= height)
					{
						expect(label + " outside", x, y, actual, background(x, y));
						continue;
					}
					switch (mode)
					{
						case IGNORE:
							expect(label, x, y, actual, color(left + rx, top + ry));
						case COLOR:
							expect(label, x, y, actual, 0xFF000000 | FILL);
						case CLAMP:
							// Every tap clamps to the region's first column (x) or row (y).
							final cx = axis == "x" ? 0 : rx, cy = axis == "y" ? 0 : ry;
							near(label, x, y, actual, color(left + cx, top + cy), smooth ? 1 : 0);
						default:
							// WRAP: the displaced position wraps inside the region. Nearest reads one wrapped pixel; smooth
							// blends it with the next wrapped pixel, so each channel lies between the two.
							final offset = displacement(axis, width, height);
							final whole = Math.floor(offset);
							final size = axis == "x" ? width : height;
							final first = wrap((axis == "x" ? rx : ry) + whole, size);
							final second = wrap(first + 1, size);
							final a = axis == "x" ? color(left + first, top + ry) : color(left + rx, top + first);
							final b = axis == "x" ? color(left + second, top + ry) : color(left + rx, top + second);
							if (smooth) between(label, x, y, actual, a, b) else expect(label, x, y, actual, a);
					}
				}
		}
	}

	private static function applied(source:BitmapData, map:BitmapData, axis:String, smooth:Bool, mode:DisplacementMapFilterMode, rect:Rectangle,
			at:Point):BitmapData
	{
		final target = new BitmapData(WIDTH, HEIGHT, true, 0);
		for (y in 0...HEIGHT)
			for (x in 0...WIDTH)
				target.setPixel32(x, y, background(x, y));
		final filter = new DisplacementMapFilter(map, new Point(), BitmapDataChannel.RED, BitmapDataChannel.GREEN, axis == "x" ? 20 : 0,
			axis == "y" ? 20 : 0, mode, FILL, 1);
		filter.__smooth = smooth;
		target.applyFilter(source, rect, at, filter);
		return target;
	}

	/** The kernel's offset for component value 0: (0 - 128) / 255 of the scale per map pixel, over the region. **/
	private static function displacement(axis:String, width:Int, height:Int):Float
		return axis == "x" ? -128 / 255 * (20 / WIDTH) * width : -128 / 255 * (20 / HEIGHT) * height;

	private static function modes():Array<DisplacementMapFilterMode>
		return [DisplacementMapFilterMode.WRAP, DisplacementMapFilterMode.CLAMP, DisplacementMapFilterMode.IGNORE, DisplacementMapFilterMode.COLOR];

	private static inline function wrap(value:Int, size:Int):Int return (value % size + size) % size;

	private static inline function color(x:Int, y:Int):Int return 0xFF000000 | ((x * 40 + 10) << 16) | ((y * 60 + 20) << 8) | 0x30;

	private static inline function background(x:Int, y:Int):Int return 0xFF000000 | ((x * 10) << 16) | 0xE0 << 8 | (y * 10);

	private static function expect(label:String, x:Int, y:Int, actual:Int, expected:Int):Void
		near(label, x, y, actual, expected, 0);

	private static function near(label:String, x:Int, y:Int, actual:Int, expected:Int, tolerance:Int):Void
	{
		for (shift in [0, 8, 16, 24])
			if (Math.abs(((actual >>> shift) & 255) - ((expected >>> shift) & 255)) > tolerance)
				throw '$label at $x,$y produced ${StringTools.hex(actual, 8)}, expected ${StringTools.hex(expected, 8)}.';
	}

	private static function between(label:String, x:Int, y:Int, actual:Int, a:Int, b:Int):Void
	{
		for (shift in [0, 8, 16, 24])
		{
			final value = (actual >>> shift) & 255, low = Std.int(Math.min((a >>> shift) & 255, (b >>> shift) & 255)),
				high = Std.int(Math.max((a >>> shift) & 255, (b >>> shift) & 255));
			if (value < low - 1 || value > high + 1)
				throw '$label at $x,$y produced ${StringTools.hex(actual, 8)}, outside ${StringTools.hex(a, 8)}..${StringTools.hex(b, 8)}.';
		}
	}
}
