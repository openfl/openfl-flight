package openfl.display._internal;

#if (flight >= "0.6.0" && (hl || cpp) && !lime)
import haxe.io.Bytes;
import openfl.display._internal.BitmapStorage.BitmapHandle;
import openfl.utils.ByteArray;

typedef NativeDecodedImage =
{
	final width:Int;
	final height:Int;
	final pixels:Bytes;
}

/** Calls Flight's native PNG/JPEG decoder and takes an owned straight-RGBA snapshot. **/
@:noCompletion
@:build(openfl.utils._internal.NativeBindingBuild.link("bitmap", "openfl_image_codecs", "FLIGHT_HOST_IMAGE_CODECS"))
class NativeImageCodecs
{
	public static function decode(bytes:Bytes, ?mimeType:String):NativeDecodedImage
	{
		if (bytes == null || bytes.length == 0) return null;
		final mime = mimeType == null ? null : Bytes.ofString(mimeType + "\x00");
		final image = NativeImageAbi.decode(pointer(bytes), bytes.length, mime == null ? null : pointer(mime));
		if (image == null) return null;

		var decoded:NativeDecodedImage = null;
		try
		{
			final width = NativeImageAbi.width(image);
			final height = NativeImageAbi.height(image);
			if (width > 0 && height > 0 && width <= Std.int(0x1FFFFFFF / height))
			{
				final pixels = Bytes.alloc(width * height * 4);
				if (NativeImageAbi.read(image, pointer(pixels), pixels.length)) decoded = {width: width, height: height, pixels: pixels};
			}
		}
		catch (error:Dynamic)
		{
			NativeImageAbi.free(image);
			throw error;
		}
		NativeImageAbi.free(image);
		return decoded;
	}

	public static function decodeBase64(base64:String, ?mimeType:String):NativeDecodedImage
	{
		if (base64 == null) return null;
		var bytes:Bytes;
		try
		{
			bytes = haxe.crypto.Base64.decode(base64);
		}
		catch (_:Dynamic)
		{
			return null;
		}
		return decode(bytes, mimeType);
	}

	public static function decodeFile(path:String):NativeDecodedImage
	{
		if (path == null) return null;
		var bytes:Bytes;
		try
		{
			bytes = sys.io.File.getBytes(path);
		}
		catch (_:Dynamic)
		{
			return null;
		}
		return decode(bytes);
	}

	public static function writeBitmap(image:NativeDecodedImage, bitmap:BitmapHandle, ?rawAlpha:ByteArray):Void
	{
		for (row in 0...image.height)
		{
			for (column in 0...image.width)
			{
				final offset = (row * image.width + column) * 4;
				final alpha = rawAlpha != null && rawAlpha.bytesAvailable > 0 ? rawAlpha.readUnsignedByte() : image.pixels.get(offset + 3);
				final red = Math.round(image.pixels.get(offset) * alpha / 255);
				final green = Math.round(image.pixels.get(offset + 1) * alpha / 255);
				final blue = Math.round(image.pixels.get(offset + 2) * alpha / 255);
				BitmapStorage.write(bitmap, column, row, (red << 24) | (green << 16) | (blue << 8) | alpha);
			}
		}
	}

	private static inline function pointer(bytes:Bytes):ImageBytes
	{
		#if hl
		return bytes.getData().bytes;
		#else
		return cpp.Pointer.ofArray(bytes.getData()).raw;
		#end
	}
}

private typedef ImageBytes = #if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end;
private typedef DecodedImageHandle = #if hl hl.Abstract<"openfl_decoded_image"> #else cpp.Star<cpp.Void> #end;

#if cpp
@:include("openfl_image_codecs.h")
#end
@:unreflective
private extern class NativeImageAbi
{
	#if hl @:hlNative("openfl_image_codecs", "decode") #else @:native("openfl_image_decode") #end
	static function decode(bytes:ImageBytes, length:Int, mime:ImageBytes):DecodedImageHandle;

	#if hl @:hlNative("openfl_image_codecs", "width") #else @:native("openfl_image_width") #end
	static function width(image:DecodedImageHandle):Int;

	#if hl @:hlNative("openfl_image_codecs", "height") #else @:native("openfl_image_height") #end
	static function height(image:DecodedImageHandle):Int;

	#if hl @:hlNative("openfl_image_codecs", "read") #else @:native("openfl_image_read") #end
	static function read(image:DecodedImageHandle, out:ImageBytes, length:Int):Bool;

	#if hl @:hlNative("openfl_image_codecs", "free") #else @:native("openfl_image_free") #end
	static function free(image:DecodedImageHandle):Void;
}
#end
