import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.Shape;

class GraphicsContourBlendProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final source = new Shape();
		final graphics = source.graphics;
		graphics.beginFill(0x224466);
		graphics.moveTo(2, 2);
		graphics.lineTo(14, 2);
		graphics.overrideBlendMode(BlendMode.ADD);
		graphics.lineTo(14, 14);
		graphics.overrideBlendMode(BlendMode.NORMAL);
		graphics.lineTo(2, 14);
		graphics.lineTo(2, 2);
		graphics.endFill();

		final copy = new Shape();
		copy.graphics.copyFrom(graphics);
		for (shape in [source, copy])
		{
			final bitmap = new BitmapData(16, 16, true, 0xFF101010);
			bitmap.draw(shape);
			if (bitmap.getPixel32(11, 4) != 0xFF224466 || bitmap.getPixel32(4, 12) != 0xFF224466 || bitmap.getPixel32(6, 6) != 0xFF224466
				|| bitmap.getPixel32(1, 1) != 0xFF101010)
				throw "A blend override split a continuous Graphics contour.";
			bitmap.dispose();
		}
		#if js
		js.Browser.document.body.dataset.graphicsContourBlend = "pass";
		#else
		Sys.println("PASS Graphics contour blend override");
		#end
	}
}
