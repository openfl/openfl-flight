import openfl.display.BitmapData;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class BitmapCopyPixelsProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final source = new BitmapData(6, 1, true, 0xFFFF0000);
		source.setPixel32(1, 0, 0xFF00FF00);
		source.setPixel32(3, 0, 0xFF0000FF);
		final destination = new BitmapData(7, 1, true, 0xFF101080);
		destination.copyPixels(source, new Rectangle(-1, 0, 4, 1), new Point(1, 0));
		check(destination, 0, 0xFF101080, "left of clipped source");
		check(destination, 1, 0xFFFF0000, "clipped source origin");
		check(destination, 2, 0xFF00FF00, "clipped source second pixel");
		check(destination, 4, 0xFF101080, "right of clipped source");

		destination.copyPixels(source, new Rectangle(0, 0, 4, 1), new Point(-1, 0));
		check(destination, 0, 0xFF00FF00, "negative destination origin");

		final fractional = new BitmapData(7, 1, true, 0xFF101080);
		fractional.copyPixels(source, new Rectangle(0.25, 0, 2, 1), new Point(1.75, 0));
		#if (js && html5)
		check(fractional, 1, 0xFFFF0000, "fractional Canvas destination origin");
		#else
		check(fractional, 2, 0xFF00FF00, "fractional data destination origin");
		#end

		final copy = source.clone();
		copy.copyPixels(copy, new Rectangle(0, 0, 4, 1), new Point(1, 0));
		check(copy, 2, 0xFF00FF00, "overlapping source snapshot");
		check(copy, 4, 0xFF0000FF, "last overlapping source pixel");

		final mask = new BitmapData(5, 1, true, 0x80000000);
		mask.setPixel32(3, 0, 0);
		mask.setPixel32(4, 0, 0xFF000000);
		destination.fillRect(destination.rect, 0xFF101080);
		destination.copyPixels(source, new Rectangle(2, 0, 3, 1), new Point(1, 0), mask, new Point(1, 0));
		if (destination.getPixel32(1, 0) >>> 24 != 0) throw "The mask origin must be relative to the clipped source.";
		check(destination, 2, 0xFF0000FF, "opaque mask pixel");
		check(destination, 3, 0xFF101080, "beyond the available mask");

		final translucent = new BitmapData(1, 1, true, 0x80FF0000);
		destination.copyPixels(translucent, translucent.rect, new Point(), translucent);
		check(destination, 0, translucent.getPixel32(0, 0), "identical source and mask");
		final opaque = new BitmapData(3, 1, false, 0xFF000000);
		opaque.copyPixels(translucent, translucent.rect, new Point(1, 0));
		check(opaque, 1, 0xFF800000, "implicit compositing into an opaque bitmap");
		final partialMask = new BitmapData(1, 1, true, 0x80000000);
		opaque.copyPixels(translucent, translucent.rect, new Point(2, 0), partialMask);
		check(opaque, 2, 0xFF400000, "implicit compositing with a translucent mask");
		#if !js
		final sameSize = new BitmapData(1, 1, false, 0xFF000000);
		sameSize.copyPixels(translucent, translucent.rect, new Point());
		check(sameSize, 0, translucent.getPixel32(0, 0), "whole image data copy");
		#end

		#if js
		js.Browser.document.body.dataset.bitmapCopyPixels = "pass";
		#else
		Sys.println("PASS BitmapData copyPixels clipping, overlap, and alpha");
		#end
	}

	static function check(bitmap:BitmapData, x:Int, expected:Int, label:String):Void
	{
		var actual = bitmap.getPixel32(x, 0);
		if (actual != expected) throw 'Unexpected pixel for $label. Got ${StringTools.hex(actual, 8)}, expected ${StringTools.hex(expected, 8)}.';
	}
}
