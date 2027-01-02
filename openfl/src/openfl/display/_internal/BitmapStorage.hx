package openfl.display._internal;

import openfl.geom.Rectangle;

#if (lime_cairo && lime_cffi && !js)
import lime.graphics.cairo.Cairo;
import lime.graphics.cairo.CairoFormat;
import lime.graphics.cairo.CairoImageSurface;
import lime.system.System as LimeSystem;
#end

#if (flight >= "0.6.0" && js && flight_esm)
import flight.esm.Bitmap as BitmapApi;
typedef BitmapHandle = flight.esm.types.bitmap.Types.Bitmap;
#elseif (flight >= "0.6.0" && (hl || cpp))
typedef BitmapHandle = flight.Bitmap;
#end

/** Owns the backend-specific calls for packed RGBA pixel storage. **/
@:noCompletion
class BitmapStorage
{
	public static inline function isPremultiplied(bitmap:BitmapHandle):Bool
	{
		#if (js && html5)
		return bitmap.alphaType == cast "premultiplied";
		#else
		return true;
		#end
	}

	public static inline function create(width:Int, height:Int, rgba:Int):BitmapHandle
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		return flight.Bitmap.createBitmap(width, height, haxe.Int64.make(0, rgba));
		#else
		return BitmapApi.createBitmap(width, height, rgba);
		#end
	}

	public static function createPremultiplied(width:Int, height:Int, rgba:Int):BitmapHandle
	{
		#if (openfl_flight_native_host && flight >= "0.6.0" && (hl || cpp))
		// Filled with the premultiplied bytes themselves and marked premultiplied, with no conversion pass
		var bitmap = create(width, height, rgba);
		if (!NativeBitmapOperations.markPremultiplied(bitmap))
			flight.Bitmap.convertBitmapAlphaType(bitmap, flight.AlphaType.Premultiplied);
		#elseif (flight >= "0.6.0" && (hl || cpp))
		// The native binding sets alpha metadata by converting pixels. Pick a
		// straight color that converts back to the exact premultiplied bytes.
		var alpha = rgba & 0xFF;
		var straight = rgba;
		if (alpha > 0 && alpha < 0xFF)
		{
			var red = Math.round((rgba >>> 24) * 255 / alpha);
			var green = Math.round(((rgba >>> 16) & 0xFF) * 255 / alpha);
			var blue = Math.round(((rgba >>> 8) & 0xFF) * 255 / alpha);
			straight = (red << 24) | (green << 16) | (blue << 8) | alpha;
		}
		var bitmap = create(width, height, straight);
		flight.Bitmap.convertBitmapAlphaType(bitmap, flight.AlphaType.Premultiplied);
		#else
		var bitmap = create(width, height, rgba);
		bitmap.alphaType = cast "premultiplied";
		#end
		return bitmap;
	}

	public static inline function clone(bitmap:BitmapHandle):BitmapHandle
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		return flight.Bitmap.cloneBitmap(bitmap);
		#else
		return BitmapApi.cloneBitmap(bitmap);
		#end
	}

	public static inline function read(bitmap:BitmapHandle, x:Int, y:Int):Int
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		return flight.Bitmap.getBitmapPixel(bitmap, x, y);
		#else
		return Std.int(BitmapApi.getBitmapPixel(bitmap, x, y));
		#end
	}

	public static inline function write(bitmap:BitmapHandle, x:Int, y:Int, rgba:Int):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		flight.Bitmap.setBitmapPixel(bitmap, x, y, rgba);
		#else
		BitmapApi.setBitmapPixel(bitmap, x, y, rgba);
		#end
	}

	public static function fill(bitmap:BitmapHandle, region:Rectangle, rgba:Int):Void
	{
		var x = Std.int(region.x);
		var y = Std.int(region.y);
		var width = Std.int(region.width);
		var height = Std.int(region.height);
		#if (flight >= "0.6.0" && (hl || cpp))
		final bounds = flight.Bitmap.createBitmapRegion(bitmap, x, y, width, height);
		flight.Bitmap.fillBitmapRectangle(bounds, rgba);
		flight.Bitmap.freeBitmapRegion(bounds);
		#else
		BitmapApi.fillBitmapRectangle(BitmapApi.createBitmapRegion(bitmap, x, y, width, height), rgba);
		#end
	}

	#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
	/**
		Multiplies the alpha of `target`'s top-left `width` by `height` pixels by the mask's alpha at (`maskX`, `maskY`),
		rounded to the nearest byte, in one Flight call. The region must lie inside both bitmaps.
	**/
	public static inline function combineAlphaMask(target:BitmapHandle, mask:BitmapHandle, maskX:Int, maskY:Int, width:Int, height:Int):Void
	{
		#if js
		final bounds = BitmapApi.createBitmapRegion(target, 0, 0, width, height);
		BitmapApi.combineBitmapAlphaMask(bounds, bounds, BitmapApi.createBitmapRegion(mask, maskX, maskY, width, height));
		#else
		final bounds = flight.Bitmap.createBitmapRegion(target, 0, 0, width, height);
		final maskBounds = flight.Bitmap.createBitmapRegion(mask, maskX, maskY, width, height);
		flight.Bitmap.combineBitmapAlphaMask(bounds, bounds, maskBounds);
		flight.Bitmap.freeBitmapRegion(maskBounds);
		flight.Bitmap.freeBitmapRegion(bounds);
		#end
	}
	#end

	#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
	public static function readRegion(bitmap:BitmapHandle, x:Int, y:Int, width:Int, height:Int):haxe.io.Bytes
	{
		final pixels = haxe.io.Bytes.alloc(width * height * 4);
		if (pixels.length == 0) return pixels;
		#if js
		final bounds = BitmapApi.createBitmapRegion(bitmap, x, y, width, height);
		BitmapApi.extractBitmapPixels(new js.lib.Uint8Array(pixels.getData()), bounds);
		#else
		final bounds = flight.Bitmap.createBitmapRegion(bitmap, x, y, width, height);
		final data = pixels.getData();
		#if hl
		flight.Bitmap.extractBitmapPixels(data.bytes, pixels.length, bounds);
		#else
		final pointer:cpp.Star<cpp.Void> = cast cpp.Pointer.arrayElem(data, 0).ptr;
		flight._cpp._fn.Bitmap.extractBitmapPixels(pointer, pixels.length, bounds);
		#end
		flight.Bitmap.freeBitmapRegion(bounds);
		#end
		return pixels;
	}

	public static function writeRegion(bitmap:BitmapHandle, region:Rectangle, pixels:haxe.io.Bytes):Void
	{
		if (pixels.length == 0) return;
		final x = Std.int(region.x);
		final y = Std.int(region.y);
		final width = Std.int(region.width);
		final height = Std.int(region.height);
		#if js
		final bounds = BitmapApi.createBitmapRegion(bitmap, x, y, width, height);
		BitmapApi.writeBitmapPixels(bounds, new js.lib.Uint8Array(pixels.getData()));
		#else
		final bounds = flight.Bitmap.createBitmapRegion(bitmap, x, y, width, height);
		final data = pixels.getData();
		#if hl
		flight.Bitmap.writeBitmapPixels(bounds, data.bytes, pixels.length);
		#else
		final pointer:cpp.Star<cpp.UInt8> = cast cpp.Pointer.arrayElem(data, 0).ptr;
		flight._cpp._fn.Bitmap.writeBitmapPixels(bounds, pointer, pixels.length);
		#end
		flight.Bitmap.freeBitmapRegion(bounds);
		#end
	}
	#end

	public static inline function floodFill(bitmap:BitmapHandle, x:Int, y:Int, rgba:Int):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		flight.Bitmap.floodFillBitmap(bitmap, x, y, rgba);
		#else
		BitmapApi.floodFillBitmap(bitmap, x, y, rgba);
		#end
	}

	#if (lime_cairo && lime_cffi && !js)
	public static function toCairoSurface(bitmap:BitmapHandle, width:Int, height:Int):CairoImageSurface
	{
		// Cairo ARGB32 stores premultiplied pixels as native-endian 32-bit words.
		final bigEndian = LimeSystem.endianness == lime.system.Endian.BIG_ENDIAN;
		final stride = width * 4;
		final pixels = haxe.io.Bytes.alloc(height * stride);
		for (y in 0...height)
		{
			for (x in 0...width)
			{
				final rgba = read(bitmap, x, y);
				final offset = y * stride + x * 4;
				if (bigEndian)
				{
					pixels.set(offset, rgba & 0xFF);
					pixels.set(offset + 1, rgba >>> 24);
					pixels.set(offset + 2, rgba >>> 16 & 0xFF);
					pixels.set(offset + 3, rgba >>> 8 & 0xFF);
				}
				else
				{
					pixels.set(offset, rgba >>> 8 & 0xFF);
					pixels.set(offset + 1, rgba >>> 16 & 0xFF);
					pixels.set(offset + 2, rgba >>> 24);
					pixels.set(offset + 3, rgba & 0xFF);
				}
			}
		}

		final source = CairoImageSurface.create(pixels, CairoFormat.ARGB32, width, height, stride);
		// Draw into a surface that owns its storage and can outlive this BitmapData.
		final surface = new CairoImageSurface(CairoFormat.ARGB32, width, height);
		final cairo = new Cairo(surface);
		cairo.setSourceSurface(source, 0, 0);
		cairo.paint();
		// The Cairo source only borrows pixels. Keep them live through paint.
		cairo.setSourceRGBA(0, 0, 0, pixels.get(0) / 255);
		surface.flush();
		return cast surface;
	}
	#end

	public static inline function invalidate(bitmap:BitmapHandle):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		flight.Bitmap.invalidateBitmap(bitmap);
		#else
		BitmapApi.invalidateBitmap(bitmap);
		#end
	}

	public static inline function dispose(bitmap:BitmapHandle):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		if (bitmap != null) flight.Bitmap.freeBitmapRef(bitmap);
		#end
	}
}
