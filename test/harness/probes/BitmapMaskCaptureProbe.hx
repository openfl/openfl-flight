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
		final known:Array<String> = [];
		final failure:String = try
		{
			run(known);
			null;
		}
		catch (error:Dynamic) Std.string(error);

		#if js
		final body = js.Browser.document.body;
		body.dataset.bitmapMaskKnown = known.join("\n");
		body.dataset.bitmapMaskCapture = failure == null ? "pass" : "fail: " + failure;
		#else
		if (failure != null) throw failure;
		Sys.println("PASS BitmapData cached and translucent bitmap masks");
		#end
	}

	static function run(known:Array<String>):Void
	{
		for (cached in [false, true])
			for (bitmapTarget in [false, true])
				for (nested in [false, true])
					for (scaled in [false, true])
					{
						final label = 'cached $cached, bitmap target $bitmapTarget, nested $nested, scaled $scaled';
						if (!expectedFailure(cached, bitmapTarget))
						{
							check(cached, bitmapTarget, nested, scaled);
							continue;
						}
						final error:String = try
						{
							check(cached, bitmapTarget, nested, scaled);
							null;
						}
						catch (error:String) error;
						if (error == null) throw 'Expected failure now passes ($label); remove its mark';
						known.push(error);
					}
	}

	// Chromium captures a Shape target with the WebGL scene renderer, which clips a cached
	// mask instead of masking by its alpha. Remove this when that Stage gap is closed
	// (agents/flight-gaps.md, WebGL cacheAsBitmap alpha masks).
	static function expectedFailure(cached:Bool, bitmapTarget:Bool):Bool
	{
		#if (js && !harness_capture)
		return cached && !bitmapTarget;
		#else
		return false;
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
		final scale = scaled ? 2 : 1;
		final left = nested ? 8 + 3 * scale : 8;
		for (y in 0...pixels.height)
			for (x in 0...pixels.width)
			{
				#if harness_capture
				// OpenFL 9.5.2 sizes the mask with the Bitmap's public dimensions,
				// applies the root mask transform again, and clips to the shape.
				final right = !scaled ? 17 : nested ? 26 : 30;
				final expected = x >= 8 && x < right && y >= 4 && y < 8 ? 0xFFFF5500 : 0;
				#else
				// Flash places the bitmap rectangle once under the mask's transform
				// chain. When both objects cache as bitmaps, the mask's pixel alpha
				// is the coverage and the mask's own alpha is ignored.
				final column = Std.int((x - left) / scale);
				final inside = x >= left && x < 30 && column < 9 && y >= 4 && y < 8;
				final coverage = !inside ? 0 : !cached ? 0xFF : column < 3 ? 0xFF : column < 6 ? 0x80 : 0;
				final expected = coverage == 0 ? 0 : (coverage << 24) | 0xFF5500;
				#end
				final actual = pixels.getPixel32(x, y);
				if (!matches(actual, expected))
					throw 'Incorrect mask pixel ($x, $y). Cached $cached, bitmap target $bitmapTarget, nested $nested, scaled $scaled. '
						+ 'Expected ${StringTools.hex(expected, 8)}, got ${StringTools.hex(actual, 8)}.';
			}
	}

	// Translucent pixels are stored premultiplied, so unpremultiplied color
	// channels may differ by one; alpha must match exactly.
	static function matches(actual:Int, expected:Int):Bool
	{
		if (actual == expected) return true;
		if ((actual >>> 24) != (expected >>> 24) || (expected >>> 24) == 0xFF) return false;
		for (shift in [0, 8, 16])
			if (Std.int(Math.abs(((actual >> shift) & 0xFF) - ((expected >> shift) & 0xFF))) > 1) return false;
		return true;
	}
}
