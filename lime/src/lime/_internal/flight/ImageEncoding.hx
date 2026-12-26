package lime._internal.flight;

import haxe.io.Bytes;

/** Exposes the Flight PNG and JPEG encoders to facades backed by straight RGBA bytes. **/
@:noCompletion
class ImageEncoding
{
	public static function encodeRGBA(width:Int, height:Int, pixels:Bytes, format:String, quality:Float):Bytes
	{
		if (width <= 0 || height <= 0 || width > Std.int(0x1FFFFFFF / height) || pixels == null || pixels.length != width * height * 4)
			return null;
		#if (js && flight_esm && flight >= "0.6.0")
		final bitmap = flight.esm.Bitmap.createBitmap(width, height, 0);
		flight.esm.Bitmap.writeBitmapPixels(flight.esm.Bitmap.createBitmapRegion(bitmap), new js.lib.Uint8Array(pixels.getData(), 0, pixels.length));
		return WebImageCodecs.encodeBitmap(bitmap, format, quality);
		#elseif (flight >= "0.6.0" && (hl || cpp))
		final bitmap = flight.Bitmap.createBitmap(width, height, haxe.Int64.ofInt(0));
		var encoded:Bytes;
		try
		{
			for (y in 0...height)
				for (x in 0...width)
				{
					final offset = (y * width + x) * 4;
					final rgba = (pixels.get(offset) << 24) | (pixels.get(offset + 1) << 16) | (pixels.get(offset + 2) << 8) | pixels.get(offset + 3);
					flight.Bitmap.setBitmapPixel(bitmap, x, y, rgba);
				}
			encoded = NativeImageCodecs.encodeBitmap(bitmap, format, quality);
		}
		catch (error:Dynamic)
		{
			flight.Bitmap.freeBitmapRef(bitmap);
			throw error;
		}
		flight.Bitmap.freeBitmapRef(bitmap);
		return encoded;
		#else
		return null;
		#end
	}
}
