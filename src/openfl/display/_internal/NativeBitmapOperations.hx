package openfl.display._internal;

#if (flight >= "0.6.0" && (hl || cpp))
import haxe.io.Bytes;
import openfl.display._internal.BitmapStorage.BitmapHandle;
import openfl.geom.Rectangle;

@:unreflective
private class BitmapRegion
{
	public var bitmap(default, null):BitmapHandle;
	public var bounds(default, null):Array<Null<Int>>;

	private function new() {}

	public static function create(bitmap:BitmapHandle, bounds:Array<Null<Int>>):BitmapRegion
	{
		final region = new BitmapRegion();
		region.bitmap = bitmap;
		region.bounds = bounds;
		return region;
	}
}

private typedef ColorScaleBias =
{
	final redScale:Float;
	final greenScale:Float;
	final blueScale:Float;
	final alphaScale:Float;
	final redBias:Float;
	final greenBias:Float;
	final blueBias:Float;
	final alphaBias:Float;
}

/** Calls Flight's CPU bitmap operations with the native shared bitmap handles. **/
@:noCompletion
class NativeBitmapOperations
{
	#if openfl_flight_desktop_bitmap_version
	public static inline function getVersion(bitmap:BitmapHandle):Int
		return BitmapAbi.getVersion(bitmap);
	#end

	public static function createBitmapRegion(bitmap:BitmapHandle, x:Float = 0, y:Float = 0, ?width:Float, ?height:Float):BitmapRegion
	{
		return BitmapRegion.create(bitmap, [Std.int(x), Std.int(y), width == null ? null : Std.int(width), height == null ? null : Std.int(height)]);
	}

	public static function equalBitmaps(source:BitmapHandle, other:BitmapHandle):Bool
	{
		final difference = flight.Bitmap.compareBitmap(source, other);
		if (difference == null) return true;
		BitmapStorage.dispose(difference);
		return false;
	}

	public static function copyBitmapPixels(dest:BitmapRegion, source:BitmapRegion, composite:Bool):Void
		run("copy", source, dest, [composite]);

	public static function copyBitmapChannel(dest:BitmapRegion, destChannel:Int, source:BitmapRegion, sourceChannel:Int):Void
		run("channel", source, dest, [destChannel, sourceChannel]);

	public static function transformBitmap(dest:BitmapRegion, source:BitmapRegion, matrix:Array<Float>, edge:String, sample:String):Void
		run("transform", source, dest, [matrix[0], matrix[1], matrix[2], matrix[3], matrix[4], matrix[5], sample == "bilinear"]);

	public static function applyBitmapColorScaleBias(dest:BitmapRegion, source:BitmapRegion, color:ColorScaleBias):Void
		run("colorTransform", source, dest, [color.redScale, color.greenScale, color.blueScale, color.alphaScale,
			color.redBias, color.greenBias, color.blueBias, color.alphaBias]);

	public static function compositeBitmapRegion(dest:BitmapRegion, source:BitmapRegion, mode:String):Void
		run("composite", source, dest, [mode]);

	public static function mergeBitmap(dest:BitmapRegion, source:BitmapRegion, r:Float, g:Float, b:Float, a:Float):Void
		run("merge", source, dest, [r, g, b, a]);

	public static function applyBitmapThreshold(dest:BitmapRegion, source:BitmapRegion, operation:String, threshold:Int, color:Int, mask:Int,
			copySource:Bool):Int
		return run("threshold", source, dest, [operation, threshold, color, mask, copySource]);

	public static function displaceBitmap(dest:BitmapRegion, source:BitmapRegion, map:BitmapRegion, channelX:Int, channelY:Int, scaleX:Float,
			scaleY:Float, mode:String, fill:Int):Void
		run("displace", source, dest, [channelX, channelY, scaleX, scaleY, mode, fill], map);

	public static function getBitmapColorBoundsRectangle(source:BitmapRegion, mask:Int, color:Int, findColor:Bool):Rectangle
	{
		final output = Bytes.alloc(16);
		if (run("bounds", source, null, [mask, color, findColor], null, output) != 1) return null;
		return new Rectangle(output.getInt32(0), output.getInt32(4), output.getInt32(8), output.getInt32(12));
	}

	public static function getBitmapHistogram(source:BitmapRegion):{red:Array<Int>, green:Array<Int>, blue:Array<Int>, alpha:Array<Int>}
	{
		final output = Bytes.alloc(4 * 256 * 4);
		run("histogram", source, null, [], null, output);
		return {
			red: [for (i in 0...256) output.getInt32(i * 4)],
			green: [for (i in 0...256) output.getInt32((256 + i) * 4)],
			blue: [for (i in 0...256) output.getInt32((512 + i) * 4)],
			alpha: [for (i in 0...256) output.getInt32((768 + i) * 4)]
		};
	}

	public static function encodeBitmap(bitmap:BitmapHandle, format:String, quality:Float):Bytes
	{
		final encoded = BitmapAbi.encode(bitmap, format == "jpeg", quality);
		if (encoded == null) return null;
		var result:Bytes = null;
		try
		{
			final length = BitmapAbi.encodedLength(encoded);
			if (length > 0)
			{
				final output = Bytes.alloc(length);
				if (BitmapAbi.readEncoded(encoded, pointer(output), length)) result = output;
			}
		}
		catch (error:Dynamic)
		{
			BitmapAbi.freeEncoded(encoded);
			throw error;
		}
		BitmapAbi.freeEncoded(encoded);
		return result;
	}

	private static function run(operation:String, source:BitmapRegion, dest:BitmapRegion, args:Array<Dynamic>,
			?map:BitmapRegion, ?output:Bytes):Int
	{
		final request = Bytes.ofString(haxe.Json.stringify({
			operation: operation,
			source: source.bounds,
			dest: dest == null ? null : dest.bounds,
			map: map == null ? null : map.bounds,
			args: args
		}));
		final count = BitmapAbi.operation(source.bitmap, dest == null ? null : dest.bitmap, map == null ? null : map.bitmap,
			pointer(request), request.length, output == null ? null : pointer(output), output == null ? 0 : output.length);
		if (count < 0) throw new haxe.Exception('Flight could not perform bitmap $operation.');
		return count;
	}

	private static inline function pointer(bytes:Bytes):BitmapBytes
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.ofArray(bytes.getData()).raw #end;
	}
}

private typedef BitmapBytes = #if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end;
private typedef EncodedBitmap = #if hl hl.Bytes #else cpp.Star<cpp.Void> #end;

#if cpp
@:include("openfl_desktop_bitmap.h")
#end
@:unreflective
private extern class BitmapAbi
{
	#if openfl_flight_desktop_bitmap_version
	#if hl @:hlNative("flight", "openfl_desktop_bitmap_version") #else @:native("openfl_desktop_bitmap_version") #end
	static function getVersion(bitmap:BitmapHandle):Int;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_operation") #else @:native("openfl_desktop_bitmap_operation") #end
	static function operation(source:BitmapHandle, dest:BitmapHandle, map:BitmapHandle, data:BitmapBytes, length:Int,
		output:BitmapBytes, outputLength:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_encode") #else @:native("openfl_desktop_bitmap_encode") #end
	static function encode(bitmap:BitmapHandle, jpeg:Bool, quality:Single):EncodedBitmap;

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_encoded_length") #else @:native("openfl_desktop_bitmap_encoded_length") #end
	static function encodedLength(bytes:EncodedBitmap):Int;

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_read_encoded") #else @:native("openfl_desktop_bitmap_read_encoded") #end
	static function readEncoded(bytes:EncodedBitmap, output:BitmapBytes, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_free_encoded") #else @:native("openfl_desktop_bitmap_free_encoded") #end
	static function freeEncoded(bytes:EncodedBitmap):Void;
}
#end
