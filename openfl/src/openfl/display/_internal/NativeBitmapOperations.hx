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
	#if openfl_flight_native_host
	public static inline function getVersion(bitmap:BitmapHandle):Int
		return BitmapAbi.getVersion(bitmap);

	/** Marks a bitmap filled with premultiplied bytes premultiplied, without converting its pixels. **/
	public static inline function markPremultiplied(bitmap:BitmapHandle):Bool
		return BitmapAbi.markPremultiplied(bitmap);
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
	{
		final width = source.bounds[2];
		final height = source.bounds[3];
		if (!composite && width != null && height != null && width > 0 && height > 0 && width == dest.bounds[2] && height == dest.bounds[3])
		{
			// A raw region copy is one Flight read and one Flight write of the stored bytes.
			BitmapStorage.writeRegion(dest.bitmap, new openfl.geom.Rectangle(dest.bounds[0], dest.bounds[1], width, height),
				BitmapStorage.readRegion(source.bitmap, source.bounds[0], source.bounds[1], width, height));
			return;
		}
		run("copy", source, dest, [composite]);
	}

	public static function tryCompositePremultipliedBitmapPixels(dest:BitmapRegion, source:BitmapRegion, opaqueDestination:Bool):Bool
		return run("compositePremultiplied", source, dest, [opaqueDestination], null, null, true) >= 0;

	public static function tryTransferBitmapPixels(dest:BitmapRegion, source:BitmapRegion, alpha:String):Bool
		return run("transfer", source, dest, [alpha], null, null, true) >= 0;

	public static function trySampleAlphaScaledBitmap(dest:BitmapRegion, source:BitmapRegion, x:Float, y:Float, alpha:Float):Bool
		return run("sampleAlpha", source, dest, [x, y, alpha], null, null, true) >= 0;

	public static function tryDrawAlphaScaledBitmap(dest:BitmapRegion, source:BitmapRegion, x:Float, y:Float, alpha:Float,
			opaqueDestination:Bool):Bool
		return run("drawAlpha", source, dest, [x, y, alpha, opaqueDestination], null, null, true) >= 0;

	/** Nearest-sampled affine draw with Flight's normal composite on straight pixels, as transformBitmap and
		compositeBitmapRegion give through straight copies. `offsetX`/`offsetY` place `dest` in the matrix's raster. **/
	public static function tryDrawAffineBitmap(dest:BitmapRegion, source:BitmapRegion, matrix:Array<Float>, offsetX:Int, offsetY:Int,
			opaqueDestination:Bool):Bool
		return run("drawAffine", source, dest, [matrix[0], matrix[1], matrix[2], matrix[3], matrix[4], matrix[5], offsetX, offsetY,
			opaqueDestination], null, null, true) >= 0;

	/** BitmapData.colorTransform's premultiplied rule in one pass, in place on `dest`: multipliers then offsets, red,
		green, blue, alpha. Each value goes as its exact IEEE bits (high, low), so the tables round as the Haxe loop's do. **/
	public static function tryColorTransform(dest:BitmapRegion, values:Array<Float>):Bool
	{
		final args:Array<Dynamic> = [];
		for (value in values)
		{
			final bits = haxe.io.FPHelper.doubleToI64(value);
			args.push(bits.high);
			args.push(bits.low);
		}
		return run("colorTransform", dest, dest, args, null, null, true) >= 0;
	}

	public static function copyBitmapChannel(dest:BitmapRegion, destChannel:Int, source:BitmapRegion, sourceChannel:Int):Void
		run("channel", source, dest, [destChannel, sourceChannel]);

	public static function transformBitmap(dest:BitmapRegion, source:BitmapRegion, matrix:Array<Float>, edge:String, sample:String):Void
		run("transform", source, dest, [matrix[0], matrix[1], matrix[2], matrix[3], matrix[4], matrix[5], sample == "bilinear"]);

	// Flight's own scale-bias, called directly: the regions carry explicit sizes, as Flight's Haxe facade cannot
	// read a bitmap's size.
	public static function applyBitmapColorScaleBias(dest:BitmapRegion, source:BitmapRegion, color:ColorScaleBias):Void
	{
		final destination = flightRegion(dest);
		final input = flightRegion(source);
		final scaleBias = flight.Materials.createColorScaleBias();
		scaleBias.redScale = color.redScale;
		scaleBias.greenScale = color.greenScale;
		scaleBias.blueScale = color.blueScale;
		scaleBias.alphaScale = color.alphaScale;
		scaleBias.redBias = color.redBias;
		scaleBias.greenBias = color.greenBias;
		scaleBias.blueBias = color.blueBias;
		scaleBias.alphaBias = color.alphaBias;
		flight.Bitmap.applyBitmapColorScaleBias(destination, input, scaleBias);
		flight.Materials.freeColorScaleBias(scaleBias);
		flight.Bitmap.freeBitmapRegion(input);
		flight.Bitmap.freeBitmapRegion(destination);
	}

	private static function flightRegion(region:BitmapRegion)
	{
		final bounds = region.bounds;
		// Flight's Haxe facade cannot read a bitmap's size, so a region for a direct call is created with one
		if (bounds[2] == null || bounds[3] == null) throw new haxe.Exception("A direct Flight bitmap call needs the region's size");
		return flight.Bitmap.createBitmapRegion(region.bitmap, bounds[0], bounds[1], bounds[2], bounds[3]);
	}

	public static function compositeBitmapRegion(dest:BitmapRegion, source:BitmapRegion, mode:String):Void
		run("composite", source, dest, [mode]);

	public static function mergeBitmap(dest:BitmapRegion, source:BitmapRegion, r:Float, g:Float, b:Float, a:Float):Void
		run("merge", source, dest, [r, g, b, a]);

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

	public static inline function encodeBitmap(bitmap:BitmapHandle, format:String, quality:Float):Bytes
		return lime._internal.flight.NativeImageCodecs.encodeBitmap(bitmap, format, quality);

	private static function run(operation:String, source:BitmapRegion, dest:BitmapRegion, args:Array<Dynamic>,
			?map:BitmapRegion, ?output:Bytes, allowUnavailable:Bool = false):Int
	{
		// The JSON haxe.Json writes for these fields, without its reflection: an operation runs per copy, fill and draw
		final buffer = new StringBuf();
		buffer.add('{"operation":"');
		buffer.add(operation);
		buffer.add('","source":');
		writeBounds(buffer, source.bounds);
		buffer.add(',"dest":');
		writeBounds(buffer, dest == null ? null : dest.bounds);
		buffer.add(',"map":');
		writeBounds(buffer, map == null ? null : map.bounds);
		buffer.add(',"args":[');
		for (index in 0...args.length)
		{
			if (index > 0) buffer.add(",");
			writeValue(buffer, args[index]);
		}
		buffer.add("]}");
		final request = Bytes.ofString(buffer.toString());
		final count = BitmapAbi.operation(source.bitmap, dest == null ? null : dest.bitmap, map == null ? null : map.bitmap,
			pointer(request), request.length, output == null ? null : pointer(output), output == null ? 0 : output.length);
		if (count < 0 && !allowUnavailable) throw new haxe.Exception('Flight could not perform bitmap $operation.');
		return count;
	}

	private static function writeBounds(buffer:StringBuf, bounds:Array<Null<Int>>):Void
	{
		if (bounds == null)
		{
			buffer.add("null");
			return;
		}
		buffer.add("[");
		for (index in 0...bounds.length)
		{
			if (index > 0) buffer.add(",");
			final value = bounds[index];
			buffer.add(value == null ? "null" : Std.string(value));
		}
		buffer.add("]");
	}

	private static function writeValue(buffer:StringBuf, value:Dynamic):Void
	{
		if (value == null) buffer.add("null");
		else if (Std.isOfType(value, Bool)) buffer.add(value ? "true" : "false");
		else if (Std.isOfType(value, Int)) buffer.add(Std.string(value));
		else if (Std.isOfType(value, Float))
		{
			final number:Float = value;
			buffer.add(Math.isFinite(number) ? Std.string(number) : "null");
		}
		else buffer.add(haxe.Json.stringify(value));
	}

	#if openfl_flight_native_host
	/** Fills the Cairo surface with the bitmap's pixels in place. False when the surface is not ARGB32 or not its size. **/
	public static function toCairo(bitmap:BitmapHandle, context:lime._internal.flight.CairoImageContext):Bool
	{
		final data = context.surfaceData();
		if (bitmap == null || data == null) return false;
		return BitmapAbi.toCairo(bitmap, cast data, context.surfaceStride(), context.width, context.height);
	}

	/**
		Writes the Cairo surface back into the bitmap in place; the bitmap is marked changed only when a pixel differs. 1
		when it changed, 0 when not, -1 when the surface does not fit it.
	**/
	public static function fromCairo(bitmap:BitmapHandle, context:lime._internal.flight.CairoImageContext):Int
	{
		final data = context.surfaceData();
		if (bitmap == null || data == null) return -1;
		return BitmapAbi.fromCairo(bitmap, cast data, context.surfaceStride(), context.width, context.height);
	}
	#end

	private static inline function pointer(bytes:Bytes):BitmapBytes
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.ofArray(bytes.getData()).raw #end;
	}
}

private typedef BitmapBytes = #if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end;

#if cpp
@:include("openfl_desktop_bitmap.h")
#end
@:unreflective
private extern class BitmapAbi
{
	#if openfl_flight_native_host
	#if hl @:hlNative("flight", "openfl_desktop_bitmap_version") #else @:native("openfl_desktop_bitmap_version") #end
	static function getVersion(bitmap:BitmapHandle):Int;

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_mark_premultiplied") #else @:native("openfl_desktop_bitmap_mark_premultiplied") #end
	static function markPremultiplied(bitmap:BitmapHandle):Bool;
	#end

	#if openfl_flight_native_host
	#if hl @:hlNative("flight", "openfl_desktop_bitmap_to_cairo") #else @:native("openfl_desktop_bitmap_to_cairo") #end
	static function toCairo(bitmap:BitmapHandle, target:BitmapBytes, stride:Int, width:Int, height:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_from_cairo") #else @:native("openfl_desktop_bitmap_from_cairo") #end
	static function fromCairo(bitmap:BitmapHandle, source:BitmapBytes, stride:Int, width:Int, height:Int):Int;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_bitmap_operation") #else @:native("openfl_desktop_bitmap_operation") #end
	static function operation(source:BitmapHandle, dest:BitmapHandle, map:BitmapHandle, data:BitmapBytes, length:Int,
		output:BitmapBytes, outputLength:Int):Int;

}
#end
