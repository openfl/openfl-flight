import haxe.crypto.Sha256;
import haxe.io.BytesBuffer;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.DisplayObject;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.filters.ColorMatrixFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

class NativeCairoPlainDrawProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final shape = new Shape();
		fill(shape, 0xBA6030, 0, 0, 10, 7);
		fill(shape, 0x50A050, 4, 3, 8, 7);
		shape.x = 31;
		shape.y = 9;
		shape.visible = false;
		capture("vector", "199bb254d3ec1bdff520b32ca91dcc8c7c823eb01a0d39e079734182051642e6", shape, new Matrix(1, 0, 0, 1, 2, 3));
		shape.rotation = 90;
		shape.scaleX = 1.5;
		// Stock Cairo resamples the shape cache, while Flight rasterizes at the destination scale.
		final scaledVector = #if harness_capture "f5100fd750acd52a9229468795feab7003528f4182a130b4ab7799d80d5b4205"
			#else "1caff770ca2a65be7d3cea5a67e7b3c82070d2a04101f5c943e083ee9e5696e0" #end;
		capture("scaled vector", scaledVector, shape, new Matrix(2, 0, 0, 1, 2, 3));
		if (shape.visible) throw "BitmapData.draw changed the source's visibility.";

		final clipped = new Sprite();
		clipped.x = -18;
		clipped.y = 13;
		clipped.scrollRect = new Rectangle(1, 2, 17, 10);
		final tile = new Bitmap(new BitmapData(11, 10, false, 0x527AB2));
		tile.bitmapData.fillRect(new Rectangle(0, 0, 6, 5), 0xE08048);
		tile.x = 5;
		tile.y = 1;
		clipped.addChild(tile);
		final mask = new Shape();
		mask.x = 5;
		mask.y = 3;
		fill(mask, 0, 1, 1, 6, 7);
		clipped.addChild(mask);
		tile.mask = mask;
		capture("bitmap clips", "6d8fc8a53d41acd998ee8bdf3635be9c8227c27df46f201ff15f086c78923773", clipped, new Matrix(1, 0, 0, 1, 4, 5));

		final filtered = new Sprite();
		final bitmap = new Bitmap(new BitmapData(10, 9, false, 0x2868A8));
		bitmap.x = 5;
		bitmap.y = 4;
		bitmap.filters = [new ColorMatrixFilter([
			0, 0, 1, 0, 0,
			0, 1, 0, 0, 0,
			1, 0, 0, 0, 0,
			0, 0, 0, 1, 0
		])];
		filtered.addChild(bitmap);
		capture("bitmap filter", "2e551ce406190de21fceac0509469e5282168cda22d86c33354cf3f101106607", filtered, new Matrix(1, 0, 0, 1, 3, 4));

		final mixed = new Sprite();
		mixed.x = 21;
		mixed.y = 18;
		mixed.graphics.beginFill(0x80BA60);
		mixed.graphics.drawRect(0, 0, 18, 14);
		mixed.graphics.endFill();
		clipped.x = 8;
		clipped.y = 6;
		mixed.addChild(clipped);
		filtered.x = 4;
		filtered.y = 2;
		mixed.addChild(filtered);
		capture("mixed color and blend", "12ce7e945a7069716193134a352b96d0700286f6cba1710adda1cdaa53b77466", mixed,
			new Matrix(1, 0, 0, 1, 3, 4), new ColorTransform(0.75, 1, 0.5, 0.75, 8, 0, 10), BlendMode.MULTIPLY, new Rectangle(2, 3, 29, 19));
		tile.bitmapData.dispose();
		bitmap.bitmapData.dispose();
		Sys.println("PASS Cairo BitmapData draws without render listeners");
	}

	private static function fill(shape:Shape, color:Int, x:Int, y:Int, width:Int, height:Int):Void
	{
		shape.graphics.beginFill(color);
		shape.graphics.drawRect(x, y, width, height);
		shape.graphics.endFill();
	}

	private static function capture(name:String, expected:String, source:DisplayObject, matrix:Matrix, ?color:ColorTransform, ?blend:BlendMode,
			?clip:Rectangle):Void
	{
		final image = new BitmapData(36, 28, true, 0xFF132642);
		image.draw(source, matrix, color, blend, clip, false);
		final pixels = new BytesBuffer();
		for (y in 0...image.height)
			for (x in 0...image.width)
				pixels.addInt32(image.getPixel32(x, y));
		final actual = Sha256.make(pixels.getBytes()).toHex();
		image.dispose();
		if (actual != expected) throw 'Unexpected Cairo BitmapData pixels for $name. SHA-256 $actual.';
	}
}
