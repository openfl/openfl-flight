import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.geom.Matrix;

class BitmapDrawSamplingProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final source = new BitmapData(2, 1, true, 0xFFFF0000);
		source.setPixel32(1, 0, 0xFF0000FF);
		final sprite = new Sprite();
		final bitmap = new Bitmap(source);
		sprite.addChild(bitmap);
		final vector = new Shape();
		vector.graphics.beginFill(0xFFFFFF);
		vector.graphics.drawRect(7, 0, 1, 1);
		vector.graphics.endFill();
		sprite.addChild(vector);
		for (mixed in [false, true])
			for (imageSmooth in [false, true])
				for (drawSmooth in [false, true]) check(sprite, bitmap, mixed, imageSmooth, drawSmooth);
		#if js
		js.Browser.document.body.dataset.bitmapDrawSampling = "pass";
		#else
		Sys.println("PASS BitmapData draw honors both smoothing settings");
		#end
	}

	static function check(sprite:Sprite, bitmap:Bitmap, mixed:Bool, imageSmooth:Bool, drawSmooth:Bool):Void
	{
		bitmap.smoothing = imageSmooth;
		final capture = new BitmapData(8, 3, true, 0);
		capture.draw(mixed ? sprite : cast bitmap, new Matrix(3, 0, 0, 3), null, null, null, drawSmooth);
		final smooth = imageSmooth && drawSmooth;
		final expected = smooth
			? #if js [0xFFFF0000, 0xFFAA0055, 0xFF5500AA, 0xFF0000FF] #else [0xFFFF0000, 0xFFAB0053, 0xFF5500A9, 0xFF0000FF] #end
			: [0xFFFF0000, 0xFFFF0000, 0xFF0000FF, 0xFF0000FF];
		for (index in 0...expected.length)
		{
			final actual = capture.getPixel32(index + 1, 1);
			if (actual != expected[index])
				throw 'Incorrect sample at ${index + 1},1. Mixed $mixed, Bitmap smoothing $imageSmooth, draw smoothing $drawSmooth. '
					+ 'Expected ${StringTools.hex(expected[index], 8)}, got ${StringTools.hex(actual, 8)}.';
		}
		if (bitmap.smoothing != imageSmooth) throw "Capture changed the Bitmap smoothing setting.";
		capture.dispose();
	}
}
