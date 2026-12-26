package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

/**
	Deflate with a compression level, through the zlib-ng Lime 8.4 builds (native/zlib), as Lime's native library
	compresses: a zlib stream, or a raw one. On HashLink it stands in for `haxe.zip.Compress`, which binds HashLink's fmt
	library (native/fmt).
**/
@:noCompletion
class ZlibDeflate
{
	/** `bytes` deflated at `level` (-1 for zlib's default, 0 to 9), or null where zlib fails **/
	public static function deflate(bytes:Bytes, level:Int, raw:Bool):Bytes
	{
		final input = bytes.length == 0 ? Bytes.alloc(1) : bytes;
		final output = Bytes.alloc(ZlibAbi.bound(bytes.length));
		#if cpp
		// The collector runs meanwhile, as Lime's own binding lets it; this frame keeps both buffers alive
		cpp.vm.Gc.enterGCFreeZone();
		final length = ZlibAbi.deflate(pointer(input), bytes.length, level, raw, pointer(output), output.length);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final length = ZlibAbi.deflate(pointer(input), bytes.length, level, raw, pointer(output), output.length);
		#end
		return length < 0 ? null : output.sub(0, length);
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/zlib", "flighthost_zlib", null, null, ["zlib"]))
#if cpp
@:include("flighthost_zlib.h")
#end
private extern class ZlibAbi
{
	#if hl @:hlNative("flighthost_zlib", "bound") #else @:native("flighthost_zlib_bound") #end
	static function bound(length:Int):Int;

	#if hl @:hlNative("flighthost_zlib", "deflate") #else @:native("flighthost_zlib_deflate") #end
	static function deflate(input:BytePointer, length:Int, level:Int, raw:Bool, destination:BytePointer, capacity:Int):Int;
}
#end
