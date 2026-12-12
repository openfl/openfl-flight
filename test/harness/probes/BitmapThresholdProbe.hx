import openfl.display.BitmapData;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class BitmapThresholdProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final self = new BitmapData(4, 1, false);
		for (x in 0...4) self.setPixel32(x, 0, 0xFF000000 | ((x + 1) << 16));
		final count = self.threshold(self, new Rectangle(0, 0, 3, 1), new Point(1, 0), "==", 0xFF010000, 0xFF010000);
		if (count != 3) throw "Self-overlap did not read the earlier writes.";
		expectPixels(self, [0xFF010000, 0xFF010000, 0xFF010000, 0xFF010000], "self overlap");

		final source = new BitmapData(6, 2, false, 0xFF000000);
		for (y in 0...2) for (x in 0...6) source.setPixel32(x, y, 0xFF000000 | (x + 1));
		final dest = new BitmapData(4, 1, false, 0xFFFF0000);
		function copy(rect:Rectangle, point:Point, expected:Array<Int>, label:String):Void
		{
			dest.fillRect(dest.rect, 0xFFFF0000);
			if (dest.threshold(source, rect, point, "==", 0, 0xFFEEEEEE, -1, true) != 0)
				throw "Pixels copied on a miss must not count as matches.";
			expectPixels(dest, expected, label);
		}
		copy(new Rectangle(0, 0, 4, 1), new Point(-2, 0), [0xFF000001, 0xFF000002, 0xFF000003, 0xFF000004], "negative destination");
		copy(new Rectangle(-2, 0, 4, 1), new Point(), [0xFF000001, 0xFF000002, 0xFF000003, 0xFF000004], "negative source");
		copy(new Rectangle(4, 0, 4, 1), new Point(), [0xFF000005, 0xFF000006, 0xFFFF0000, 0xFFFF0000], "partly outside source");
		copy(new Rectangle(10, 0, 4, 1), new Point(), [0xFFFF0000, 0xFFFF0000, 0xFFFF0000, 0xFFFF0000], "outside source");
		copy(new Rectangle(0.5, 0, 2.5, 1), new Point(0.5, 0), [0xFFFF0000, 0xFF000002, 0xFF000003, 0xFFFF0000], "fractional origins");

		final ordered = new BitmapData(2, 1, true);
		ordered.setPixel32(0, 0, 0xFF110000);
		ordered.setPixel32(1, 0, 0xBBFF0000);
		final output = new BitmapData(2, 1, true, 0);
		if (output.threshold(ordered, ordered.rect, new Point(), ">", 0xCC800000, 0xFF00FF00) != 1)
			throw "The packed comparison should match exactly one pixel.";
		expectPixels(output, [0x00000000, 0xFF00FF00], "RGBA channel order");
		output.fillRect(output.rect, 0);
		if (output.threshold(ordered, ordered.rect, new Point(), "==", 0xFFFF0000, 0xFF00FF00, 0x00FF0000) != 0)
			throw "Threshold bits outside the mask must still participate.";
		expectPixels(output, [0x00000000, 0x00000000], "masked source with full threshold");
		#if js
		js.Browser.document.body.dataset.bitmapThreshold = "pass";
		#else
		Sys.println("PASS BitmapData threshold clipping and ordering");
		#end
	}

	static function expectPixels(bitmap:BitmapData, expected:Array<Int>, label:String):Void
	{
		for (x in 0...expected.length)
		{
			final actual = bitmap.getPixel32(x, 0);
			if (actual != expected[x]) throw '$label pixel $x expected ${StringTools.hex(expected[x], 8)}, got ${StringTools.hex(actual, 8)}';
		}
	}
}
