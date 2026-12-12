import openfl.display.BitmapData;
import openfl.display.Graphics;
import openfl.display.Shape;
import openfl.geom.Matrix;

@:access(openfl.display.Graphics)
class GraphicsRasterCaptureProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final shape = new Shape();
		final graphics = shape.graphics;
		graphics.beginFill(0x335577);
		graphics.drawRect(2, 3, 4, 5);
		graphics.endFill();
		checkDirty(graphics, true);

		final destination = new BitmapData(14, 12, true, 0);
		destination.draw(shape);
		checkDirty(graphics, false);
		checkPixel(destination, 2, 3, 0xFF335577);
		checkPixel(destination, 6, 3, 0);

		graphics.beginFill(0x667733);
		graphics.drawRect(8, 9, 2, 2);
		graphics.endFill();
		checkDirty(graphics, true);

		final clipped = new BitmapData(16, 16, true, 0);
		clipped.draw(shape, new Matrix(2, 0, 0, 2, -5, -7));
		checkDirty(graphics, false);
		checkPixel(clipped, 0, 0, 0xFF335577);
		checkPixel(clipped, 6, 8, 0xFF335577);
		checkPixel(clipped, 7, 8, 0);
		checkPixel(clipped, 11, 11, 0xFF667733);
		checkPixel(clipped, 15, 15, 0);
		#if js
		js.Browser.document.body.dataset.graphicsRasterCapture = "pass";
		#else
		Sys.println("PASS Graphics raster clipping and dirty acknowledgment");
		#end
	}

	static function checkDirty(graphics:Graphics, expected:Bool):Void
	{
		if (graphics.__dirty != expected || graphics.__softwareDirty != expected || !graphics.__hardwareDirty || !graphics.__transformDirty)
			throw 'Unexpected Graphics dirtiness. Expected dirty $expected, software dirty $expected, hardware and transform dirty true.';
	}

	static function checkPixel(pixels:BitmapData, x:Int, y:Int, expected:Int):Void
	{
		final actual = pixels.getPixel32(x, y);
		if (actual != expected)
			throw 'Cairo raster at ($x, $y) expected ${StringTools.hex(expected, 8)}, got ${StringTools.hex(actual, 8)}.';
	}
}
