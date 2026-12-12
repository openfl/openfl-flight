import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.DisplayObject;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

class BitmapMaskCaptureProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		for (cached in [false, true])
			for (bitmapTarget in [false, true])
				for (nested in [false, true])
					for (scaled in [false, true]) check(cached, bitmapTarget, nested, scaled);

		#if js
		js.Browser.document.body.dataset.bitmapMaskCapture = "pass";
		#else
		Sys.println("PASS BitmapData cached and translucent bitmap masks");
		#end
	}

	static function check(cached:Bool, bitmapTarget:Bool, nested:Bool, scaled:Bool):Void
	{
		final root = new Sprite();
		final target:DisplayObject = if (bitmapTarget)
			new Bitmap(new BitmapData(26, 6, true, 0xFFFF5500))
		else
		{
			final shape = new Shape();
			shape.graphics.beginFill(0xFF5500);
			shape.graphics.drawRect(0, 0, 26, 6);
			shape.graphics.endFill();
			shape;
		};
		target.x = 3;
		target.y = 2;
		target.cacheAsBitmap = cached;

		final image = new BitmapData(9, 4, true, 0);
		image.fillRect(new Rectangle(0, 0, 3, 4), 0xFF000000);
		image.fillRect(new Rectangle(3, 0, 3, 4), 0x80000000);
		final bitmap = new Bitmap(image);
		final mask:DisplayObject = if (nested)
		{
			final container = new Sprite();
			bitmap.x = 3;
			container.addChild(bitmap);
			container;
		}
		else bitmap;
		mask.x = 7;
		mask.y = 3;
		mask.alpha = 0.25;
		mask.scaleX = scaled ? 2 : 1;
		mask.cacheAsBitmap = cached;
		root.addChild(target);
		root.addChild(mask);
		target.mask = mask;

		final pixels = new BitmapData(32, 12, true, 0);
		pixels.draw(root, new Matrix(1, 0, 0, 1, 1, 1));
		final right = !scaled ? 17 : nested ? 26 : 30;
		for (y in 0...pixels.height)
			for (x in 0...pixels.width)
			{
				final expected = x >= 8 && x < right && y >= 4 && y < 8 ? 0xFFFF5500 : 0;
				final actual = pixels.getPixel32(x, y);
				if (actual != expected)
					throw 'Incorrect mask pixel ($x, $y). Cached $cached, bitmap target $bitmapTarget, nested $nested, scaled $scaled. '
						+ 'Expected ${StringTools.hex(expected, 8)}, got ${StringTools.hex(actual, 8)}.';
			}
	}
}
