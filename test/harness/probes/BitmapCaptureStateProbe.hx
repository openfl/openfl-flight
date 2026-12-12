import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.geom.Matrix;

class BitmapCaptureStateProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final root = new Sprite();
		root.x = 101;
		root.y = 23;
		root.scaleX = 2;
		root.visible = false;
		final retained = new BitmapData(4, 4, true, 0xFF556677);
		final first = new Bitmap(retained);
		first.x = 3;
		first.y = 2;
		root.addChild(first);
		final cached = new Bitmap(retained);
		cached.x = 10;
		cached.y = 2;
		cached.cacheAsBitmap = true;
		root.addChild(cached);

		check(root, first, cached, 0xFF556677, 4);
		retained.dispose();
		check(root, first, cached, 0, 0);
		#if js
		js.Browser.document.body.dataset.bitmapCaptureState = "pass";
		#else
		Sys.println("PASS BitmapData capture state and shared disposal");
		#end
	}

	static function check(root:Sprite, first:Bitmap, cached:Bitmap, color:Int, width:Int):Void
	{
		final pixels = new BitmapData(23, 12, true, 0);
		pixels.draw(root, new Matrix(1, 0, 0, 1, 2, 1));
		if (pixels.getPixel32(5, 3) != color || pixels.getPixel32(12, 3) != color)
			throw 'Incorrect capture for bitmap width $width.';
		if (first.width != width || cached.width != width)
			throw 'A Bitmap retained stale bounds. Expected both widths to be $width.';
		if (root.visible || root.x != 101 || root.y != 23 || root.scaleX != 2)
			throw "Capture changed the source root transform or visibility.";
		pixels.dispose();
	}
}
