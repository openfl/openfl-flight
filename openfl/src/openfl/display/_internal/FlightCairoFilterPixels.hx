package openfl.display._internal;

#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;

/**
	Pixel access and compositing shared by the CPU filter passes: the native display-list caches and
	`BitmapData.applyFilter` on every Flight target. Passes see premultiplied packed RGBA. Straight browser
	storage is converted on read and restored on write.
**/
@:noCompletion
@:access(openfl.display.BitmapData)
class FlightCairoFilterPixels
{
	public static function read(bitmap:BitmapData):Bytes
	{
		final pixels = BitmapStorage.readRegion(bitmap.__bitmap, 0, 0, bitmap.width, bitmap.height);
		if (!BitmapStorage.isPremultiplied(bitmap.__bitmap)) convertAlpha(pixels, true);
		return pixels;
	}

	public static function write(bitmap:BitmapData, pixels:Bytes):Void
	{
		final target = bitmap.__bitmap;
		if (target == null || pixels.length == 0) return;
		var stored = pixels;
		if (!BitmapStorage.isPremultiplied(target))
		{
			stored = Bytes.alloc(pixels.length);
			stored.blit(0, pixels, 0, pixels.length);
			convertAlpha(stored, false);
		}
		if (stored.compare(BitmapStorage.readRegion(target, 0, 0, bitmap.width, bitmap.height)) == 0) return;
		BitmapStorage.writeRegion(target, new Rectangle(0, 0, bitmap.width, bitmap.height), stored);
	}

	private static function convertAlpha(pixels:Bytes, premultiply:Bool):Void
	{
		var offset = 0;
		while (offset < pixels.length)
		{
			final alpha = pixels.get(offset + 3);
			for (channel in 0...3)
			{
				final value = pixels.get(offset + channel);
				pixels.set(offset + channel, premultiply ? byte(value * alpha / 255) : alpha == 0 ? 0 : byte(value * 255 / alpha));
			}
			offset += 4;
		}
	}

	public static inline function alphaAt(mask:Array<Int>, width:Int, height:Int, x:Int, y:Int):Int
		return x < 0 || x >= width || y < 0 || y >= height ? 0 : mask[y * width + x] & 255;

	public static inline function writeOver(result:Bytes, artwork:Bytes, offset:Int, color:Int, alpha:Int, drawSource:Bool):Void
	{
		final remainder = drawSource ? (255 - alpha) / 255 : 0;
		result.set(offset, byte((color >>> 16 & 255) * alpha / 255 + artwork.get(offset) * remainder));
		result.set(offset + 1, byte((color >>> 8 & 255) * alpha / 255 + artwork.get(offset + 1) * remainder));
		result.set(offset + 2, byte((color & 255) * alpha / 255 + artwork.get(offset + 2) * remainder));
		result.set(offset + 3, byte(alpha + artwork.get(offset + 3) * remainder));
	}

	public static inline function byte(value:Float):Int return Math.round(Math.max(0, Math.min(255, value)));
}
#end
