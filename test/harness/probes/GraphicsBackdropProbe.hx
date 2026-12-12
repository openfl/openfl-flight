import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.Shape;
import openfl.display.Sprite;

class GraphicsBackdropProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		check(BlendMode.DARKEN, 0xFF552244, 0xFF902255);
		check(BlendMode.LIGHTEN, 0xFFCCCC66, 0xFFCC7766);
		check(BlendMode.DIFFERENCE, 0xFF77AA22, 0xFFA26644);
		check(BlendMode.HARDLIGHT, 0xFF88A736, 0xFFA9644E);
		check(BlendMode.OVERLAY, 0xFFBB3636, 0xFFC32C4E);
		#if js
		js.Browser.document.body.dataset.graphicsBackdrop = "pass";
		#else
		Sys.println("PASS Graphics backdrop blend commands");
		#end
	}

	static function check(mode:BlendMode, opaque:Int, translucent:Int):Void
	{
		final backdrop = new Shape();
		backdrop.graphics.beginFill(0x2299AA);
		backdrop.graphics.drawRect(0, 0, 18, 8);
		backdrop.graphics.endFill();
		final root = new Sprite();
		root.x = 19;
		root.addChild(backdrop);
		for (alpha in [1.0, 0.5])
		{
			final paint = new Shape();
			final graphics = paint.graphics;
			graphics.beginFill(0xCC2266);
			graphics.drawRect(0, 0, 10, 6);
			graphics.endFill();
			graphics.overrideBlendMode(mode);
			graphics.beginFill(0x55CC44, alpha);
			graphics.drawRect(4, 0, 10, 6);
			graphics.endFill();
			graphics.overrideBlendMode(BlendMode.NORMAL);
			graphics.beginFill(0x331177);
			graphics.drawRect(10, 0, 2, 6);
			graphics.endFill();

			final copy = new Shape();
			copy.graphics.copyFrom(graphics);
			copy.cacheAsBitmap = true;
			for (candidate in [paint, copy])
			{
				root.addChild(candidate);
				final pixels = new BitmapData(18, 8, true, 0);
				pixels.draw(root);
				expect(pixels, 1, 0xFFCC2266, 0, mode);
				expect(pixels, 5, alpha == 1 ? opaque : translucent, alpha == 1 ? 0 : 1, mode);
				expect(pixels, 11, 0xFF331177, 0, mode);
				expect(pixels, 13, alpha == 1 ? 0xFF55CC44 : 0xFF3BB277, alpha == 1 ? 0 : 1, mode);
				expect(pixels, 16, 0xFF2299AA, 0, mode);
				root.removeChild(candidate);
				pixels.dispose();
			}
		}
	}

	static function expect(pixels:BitmapData, x:Int, expected:Int, tolerance:Int, mode:BlendMode):Void
	{
		final actual = pixels.getPixel32(x, 3);
		for (channel in 0...4)
		{
			final shift = channel * 8;
			if (Math.abs((actual >>> shift & 0xFF) - (expected >>> shift & 0xFF)) > tolerance)
				throw 'Graphics $mode at ($x, 3) expected ${StringTools.hex(expected, 8)}, got ${StringTools.hex(actual, 8)}.';
		}
	}
}
