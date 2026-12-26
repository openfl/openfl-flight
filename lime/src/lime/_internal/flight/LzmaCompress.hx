package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

/**
	LZMA compression at a preset, through the LZMA SDK Lime 8.4 builds (native/lzma), as Lime's native library
	compresses: an .lzma stream, with Lime's properties and dictionary size for each preset.
**/
@:noCompletion
class LzmaCompress
{
	/** `bytes` as an .lzma stream at preset `level` (-1 for Lime's default, 0 to 9), or null where it can't be made **/
	public static function compress(bytes:Bytes, level:Int):Bytes
	{
		final bound = LzmaAbi.bound(bytes.length);
		if (bound < 0) return null;
		final input = bytes.length == 0 ? Bytes.alloc(1) : bytes;
		final output = Bytes.alloc(bound);
		#if cpp
		// The collector runs meanwhile, as Lime's own binding lets it; this frame keeps both buffers alive
		cpp.vm.Gc.enterGCFreeZone();
		final length = LzmaAbi.compress(pointer(input), bytes.length, level, pointer(output), output.length);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final length = LzmaAbi.compress(pointer(input), bytes.length, level, pointer(output), output.length);
		#end
		return length < 0 ? null : output.sub(0, length);
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/lzma", "flighthost_lzma", null, null, ["lzma"]))
#if cpp
@:include("flighthost_lzma.h")
#end
private extern class LzmaAbi
{
	#if hl @:hlNative("flighthost_lzma", "bound") #else @:native("flighthost_lzma_bound") #end
	static function bound(length:Int):Int;

	#if hl @:hlNative("flighthost_lzma", "compress") #else @:native("flighthost_lzma_compress") #end
	static function compress(input:BytePointer, length:Int, level:Int, destination:BytePointer, capacity:Int):Int;
}
#end
