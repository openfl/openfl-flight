package graphics;

import lime._internal.graphics.ImageDataUtil;
import lime.graphics.Image;
import lime.graphics.ImageType;
import lime.math.Vector2;
import lime.math.Vector4;
import utest.Assert;
import utest.Test;

/**
	lime-flight's own cases for ImageDataUtil.displaceMap at its edges, as Flash's DisplacementMapFilter: a pixel whose
	map sample is outside the map is not displaced, and a displaced read outside the source follows the mode. Lime 8.4.0
	read past the map and the source there, which libhxcpp 6.2.2 throws on (agents/lime-upstream.md, displaceMap reads
	outside the map and the source; agents/flight-gaps.md).

	The source is one row of four opaque pixels. The map is two pixels wide, each with red 0xFF, which with the
	x component below displaces by 3.5 source widths' worth of a quarter, floored to 3 pixels to the right.
**/
class DisplaceMapFlightTest extends Test
{
	static inline final P0 = 0xFF0000FF;
	static inline final P1 = 0x00FF00FF;
	static inline final P2 = 0x0000FFFF;
	static inline final P3 = 0xFFFF00FF;

	public function new()
	{
		super();
	}

	public function testOutOfMapPixelsAreNotDisplaced():Void
	{
		final target = apply("wrap", new Vector2(0, 0));
		Assert.equals(P3, pixel(target, 0), "x 0 reads the source 3 to the right");
		Assert.equals(P2, pixel(target, 2), "x 2 has no map sample, so it is not displaced");
		Assert.equals(P3, pixel(target, 3), "x 3 has no map sample, so it is not displaced");
	}

	public function testAMapOffsetLeavesPixelsBeforeItUndisplaced():Void
	{
		// With the map one pixel to the right, x 0 is before it and x 1 reads the map's first pixel
		final target = apply("clamp", new Vector2(1, 0));
		Assert.equals(P0, pixel(target, 0), "x 0 is before the map, so it is not displaced");
		Assert.equals(P3, pixel(target, 1), "x 1 reads past the right edge and clamps to it");
		Assert.equals(P3, pixel(target, 3), "x 3 is past the map, so it is not displaced");
	}

	public function testWrapReadsFromTheOtherEdge():Void
	{
		Assert.equals(P0, pixel(apply("wrap", new Vector2(0, 0)), 1), "x 1 reads x 4, which wraps to x 0");
	}

	public function testClampReadsTheEdge():Void
	{
		Assert.equals(P3, pixel(apply("clamp", new Vector2(0, 0)), 1), "x 1 reads x 4, which clamps to x 3");
	}

	public function testIgnoreKeepsTheSourcePixel():Void
	{
		Assert.equals(P1, pixel(apply("ignore", new Vector2(0, 0)), 1), "x 1 reads x 4, so it keeps its own pixel");
	}

	public function testColorUsesTheFilterColor():Void
	{
		Assert.equals(0x336699FF, pixel(apply("color", new Vector2(0, 0), 0x336699, 1), 1), "x 1 reads x 4, so it takes the color");
	}

	public function testSmoothingStaysInsideTheImages():Void
	{
		// The smoothed reads take the neighbouring map and source pixels too, past both edges
		final target = apply("clamp", new Vector2(0, 0), 0, 0, true);
		Assert.equals(4, target.width);
		Assert.equals(P3, pixel(target, 3), "x 3 has no map sample, so it is not displaced");
	}

	private static function apply(mode:String, mapPoint:Vector2, color:Int = 0, alpha:Float = 0, smooth:Bool = false):Image
	{
		final source = new Image(null, 0, 0, 4, 1, 0, ImageType.DATA);
		for (x => value in [P0, P1, P2, P3]) source.setPixel32(x, 0, value, RGBA32);
		final map = new Image(null, 0, 0, 2, 1, 0, ImageType.DATA);
		for (x in 0...2) map.setPixel32(x, 0, 0xFF8080FF, RGBA32);
		final target = new Image(null, 0, 0, 4, 1, 0, ImageType.DATA);
		// disX = (0xFF - 128) / 255 * componentX.x; times the width 4, floored: 3
		final componentX = new Vector4(0.875 * 255 / 127, 0, 0, 0);
		ImageDataUtil.displaceMap(target, source, map, mapPoint, componentX, new Vector4(0, 0, 0, 0), smooth, mode, color, alpha);
		return target;
	}

	private static function pixel(image:Image, x:Int):Int
	{
		return image.getPixel32(x, 0, RGBA32);
	}
}
