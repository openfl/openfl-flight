package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import haxe.io.Bytes;

@:noCompletion
class FlightCairoFilterPixels
{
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
