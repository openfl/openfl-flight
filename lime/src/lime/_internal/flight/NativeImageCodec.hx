package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef ResultHandle = hl.Abstract<"flighthost_image_codec_result">;
private typedef BytePointer = hl.Bytes;
#else
@:include("flighthost_image_codec.h")
@:native("FlighthostImageCodecResult")
private extern class ResultPointer {}
private typedef ResultHandle = cpp.Star<ResultPointer>;
private typedef BytePointer = cpp.RawPointer<cpp.UInt8>;
#end

/**
	PNG and JPEG with the vendored libpng and libjpeg-turbo, at the commits Lime 8.4 pins, decoded and encoded with
	Lime's settings, and GIF's first frame decoded as Lime 8.4's own decoder does (native/imagecodec). Decoded pixels
	are 32-bit RGBA, unpremultiplied, with rows packed.
**/
@:noCompletion
class NativeImageCodec
{
	/** The image `bytes` hold, or null where they don't decode; with `decodeData` false, only its size and transparency **/
	public static function decode(bytes:Bytes, jpeg:Bool, decodeData:Bool):{width:Int, height:Int, transparent:Bool, pixels:Bytes}
	{
		return decodeFormat(bytes, jpeg ? 1 : 0, decodeData);
	}

	/** The first frame of the GIF `bytes` hold, as `decode` gives PNG and JPEG **/
	public static function decodeGIF(bytes:Bytes, decodeData:Bool):{width:Int, height:Int, transparent:Bool, pixels:Bytes}
	{
		return decodeFormat(bytes, 2, decodeData);
	}

	private static function decodeFormat(bytes:Bytes, format:Int, decodeData:Bool):{width:Int, height:Int, transparent:Bool, pixels:Bytes}
	{
		if (bytes == null || bytes.length == 0) return null;
		// The header first, then the pixels straight into their buffer, so a decode holds one copy of them, as Lime's
		// Every argument is made before the collector is left free: nothing may be allocated inside a GC-free zone
		final source = pointer(bytes);
		final length = bytes.length;
		enterNative();
		final result = ImageCodecAbi.decode(source, length, format, 0);
		exitNative();
		if (result == null) return null;
		final width = ImageCodecAbi.info(result, 0);
		final height = ImageCodecAbi.info(result, 1);
		final transparent = ImageCodecAbi.info(result, 2) != 0;
		ImageCodecAbi.free(result);
		var pixels:Bytes = null;
		if (decodeData)
		{
			if (width <= 0 || height <= 0 || width > Std.int(0x7fffffff / 4 / height)) return null;
			pixels = Bytes.alloc(width * height * 4);
			final target = pointer(pixels);
			final size = pixels.length;
			enterNative();
			final decoded = ImageCodecAbi.decodeInto(source, length, format, target, size);
			exitNative();
			if (decoded == 0) return null;
		}
		return {width: width, height: height, transparent: transparent, pixels: pixels};
	}

	/** PNG, or JPEG at `quality`, of the RGBA pixels from `offset`, `stride` bytes a row; null where it can't be made **/
	public static function encode(pixels:Bytes, offset:Int, width:Int, height:Int, stride:Int, jpeg:Bool, quality:Int):Bytes
	{
		if (pixels == null || width <= 0 || height <= 0 || stride < width * 4 || offset < 0) return null;
		final needed = stride * (height - 1) + width * 4;
		if (offset + needed > pixels.length) return null;
		final source = offset == 0 ? pixels : pixels.sub(offset, needed);
		final data = pointer(source);
		final lossy = jpeg ? 1 : 0;
		enterNative();
		final result = ImageCodecAbi.encode(data, width, height, stride, lossy, quality);
		exitNative();
		return result == null ? null : take(result);
	}

	private static function take(result:ResultHandle):Bytes
	{
		final length = ImageCodecAbi.info(result, 3);
		if (length < 0)
		{
			ImageCodecAbi.free(result);
			return null;
		}
		final bytes = Bytes.alloc(length);
		final copied = length == 0 ? 0 : ImageCodecAbi.copy(result, pointer(bytes), length);
		ImageCodecAbi.free(result);
		return copied == length ? bytes : null;
	}

	// As Lime's image codecs leave the collector free while they work (gc_enter_blocking): a decode or encode on a worker
	// thread does not hold a collection on another thread until it ends. The buffers it reads and writes are passed as
	// raw pointers, which neither hxcpp's collector nor HashLink's moves
	private static inline function enterNative():Void
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		#elseif hl
		hl.Gc.blocking(true);
		#end
	}

	private static inline function exitNative():Void
	{
		#if cpp
		cpp.vm.Gc.exitGCFreeZone();
		#elseif hl
		hl.Gc.blocking(false);
		#end
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.ofArray(bytes.getData()).raw #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/imagecodec", "flighthost_image_codec", null, null, ["png", "jpeg", "zlib"]))
#if cpp
@:include("flighthost_image_codec.h")
#end
private extern class ImageCodecAbi
{
	#if hl @:hlNative("flighthost_image_codec", "decode") #else @:native("flighthost_image_codec_decode") #end
	static function decode(bytes:BytePointer, length:Int, jpeg:Int, decodeData:Int):ResultHandle;

	#if hl @:hlNative("flighthost_image_codec", "decode_into") #else @:native("flighthost_image_codec_decode_into") #end
	static function decodeInto(bytes:BytePointer, length:Int, jpeg:Int, target:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flighthost_image_codec", "encode") #else @:native("flighthost_image_codec_encode") #end
	static function encode(pixels:BytePointer, width:Int, height:Int, stride:Int, jpeg:Int, quality:Int):ResultHandle;

	#if hl @:hlNative("flighthost_image_codec", "info") #else @:native("flighthost_image_codec_info") #end
	static function info(result:ResultHandle, index:Int):Int;

	#if hl @:hlNative("flighthost_image_codec", "copy") #else @:native("flighthost_image_codec_copy") #end
	static function copy(result:ResultHandle, target:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flighthost_image_codec", "free") #else @:native("flighthost_image_codec_free") #end
	static function free(result:ResultHandle):Void;
}
#end
