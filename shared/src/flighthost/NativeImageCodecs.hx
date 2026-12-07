package flighthost;

#if (flight >= "0.6.0" && (hl || cpp))
import haxe.io.Bytes;

/** Calls Flight's native PNG/JPEG decoder and takes an owned straight-RGBA snapshot. **/
@:noCompletion
@:build(flighthost.NativeBindingBuild.link("native/bitmap", "openfl_image_codecs", "FLIGHT_HOST_IMAGE_CODECS"))
class NativeImageCodecs
{
	public static function decode(bytes:Bytes, ?mimeType:String):DecodedImagePixels
	{
		if (bytes == null || bytes.length == 0) return null;
		final mime = mimeType == null ? null : Bytes.ofString(mimeType + "\x00");
		final image = NativeImageAbi.decode(pointer(bytes), bytes.length, mime == null ? null : pointer(mime));
		if (image == null) return null;

		var decoded:DecodedImagePixels = null;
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

	public static function decodeBase64(base64:String, ?mimeType:String):DecodedImagePixels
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

	public static function decodeFile(path:String):DecodedImagePixels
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

	public static function encodeBitmap(bitmap:flight.Bitmap, format:String, quality:Float):Bytes
	{
		final encoded = ImageEncodeAbi.encode(bitmap, format == "jpeg", quality);
		if (encoded == null) return null;
		var result:Bytes = null;
		try
		{
			final length = ImageEncodeAbi.encodedLength(encoded);
			if (length > 0)
			{
				final output = Bytes.alloc(length);
				if (ImageEncodeAbi.readEncoded(encoded, pointer(output), length)) result = output;
			}
		}
		catch (error:Dynamic)
		{
			ImageEncodeAbi.freeEncoded(encoded);
			throw error;
		}
		ImageEncodeAbi.freeEncoded(encoded);
		return result;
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
private typedef EncodedBitmap = #if hl hl.Bytes #else cpp.Star<cpp.Void> #end;

#if cpp
@:include("openfl_desktop_bitmap.h")
#end
@:unreflective
private extern class ImageEncodeAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_bitmap_encode") #else @:native("openfl_desktop_bitmap_encode") #end
	static function encode(bitmap:flight.Bitmap, jpeg:Bool, quality:Single):EncodedBitmap;

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_encoded_length") #else @:native("openfl_desktop_bitmap_encoded_length") #end
	static function encodedLength(bytes:EncodedBitmap):Int;

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_read_encoded") #else @:native("openfl_desktop_bitmap_read_encoded") #end
	static function readEncoded(bytes:EncodedBitmap, output:ImageBytes, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_free_encoded") #else @:native("openfl_desktop_bitmap_free_encoded") #end
	static function freeEncoded(bytes:EncodedBitmap):Void;
}
#end
