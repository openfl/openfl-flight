package lime._internal.flight;

#if (flight >= "0.6.0" && (js || hl || cpp))
import haxe.io.Bytes;
import flight.Compression.decompressDeflate as flightDecompressDeflate;
#if !js
import flight.ByteResult;
import flight.CompressionFraming;
#end

#if openfl_flight_desktop_compression
private typedef ZlibBytes = #if hl hl.Bytes #else cpp.Star<cpp.UInt8> #end;
private typedef ZlibMember = #if hl hl.Bytes #else cpp.Star<cpp.Void> #end;
#end

/** Converts Haxe byte ranges to Flight inputs and consumes owned results. **/
@:noCompletion
class CompressionBuffers
{
	public static function decompressDeflate(bytes:Bytes, raw:Bool):Bytes
	{
		#if (js && flight_esm)
		final data = input(bytes);
		return consume(ZlibMemberDecoder.decompressDeflateMember(data, 0, raw ? "Raw" : "Rfc1950")?.data);
		#elseif js
		return consume(flightDecompressDeflate(input(bytes), 0, raw ? "Raw" : "Rfc1950"));
		#else
		#if openfl_flight_desktop_compression
		if (!raw) return decompressZlibMember(bytes);
		#if openfl_flight_desktop_checked_raw_deflate
		if (bytes.length == 0) return null;
		final data:ZlibBytes = cast input(bytes);
		#if cpp
		// The collector runs meanwhile, as Lime's own binding lets it; this frame keeps the input alive
		cpp.vm.Gc.enterGCFreeZone();
		final member = ZlibMemberAbi.decodeRaw(data, bytes.length);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final member = ZlibMemberAbi.decodeRaw(data, bytes.length);
		#end
		return consumeZlibMember(member);
		#end
		#end
		#if !openfl_flight_desktop_checked_raw_deflate
		return consume(flightDecompressDeflate(input(bytes), bytes.length, 0, raw ? CompressionFraming.Raw : CompressionFraming.Rfc1950));
		#end
		#end
	}

	#if openfl_flight_desktop_compression
	private static function decompressZlibMember(bytes:Bytes):Bytes
	{
		if (bytes.length == 0) return null;
		final data:ZlibBytes = cast input(bytes);
		#if cpp
		// The collector runs meanwhile, as Lime's own binding lets it; this frame keeps the input alive
		cpp.vm.Gc.enterGCFreeZone();
		final member = ZlibMemberAbi.decode(data, bytes.length);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final member = ZlibMemberAbi.decode(data, bytes.length);
		#end
		return consumeZlibMember(member);
	}

	#if openfl_flight_desktop_lime_zlib
	public static function decompressLimeZlib(bytes:Bytes):Bytes
	{
		if (bytes.length == 0) return Bytes.alloc(0);
		final data:ZlibBytes = cast input(bytes);
		#if cpp
		// The collector runs meanwhile, as Lime's own binding lets it; this frame keeps the input alive
		cpp.vm.Gc.enterGCFreeZone();
		final member = ZlibMemberAbi.decodeLime(data, bytes.length);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final member = ZlibMemberAbi.decodeLime(data, bytes.length);
		#end
		return consumeZlibMember(member);
	}
	#end

	private static function consumeZlibMember(member:ZlibMember):Bytes
	{
		if (member == null) return null;
		final length = ZlibMemberAbi.length(member);
		var result:Bytes;
		try
		{
			result = Bytes.alloc(length);
			if (length > 0 && !ZlibMemberAbi.copy(member, cast input(result), length)) result = null;
		}
		catch (error:Dynamic)
		{
			ZlibMemberAbi.free(member);
			throw error;
		}
		ZlibMemberAbi.free(member);
		return result;
	}
	#end

	#if js
	#if flight_esm
	public static function inspectZlibMember(bytes:Bytes):{bytes:js.lib.Uint8Array, status:String}
	{
		final member = ZlibMemberDecoder.decodeDeflateMember(input(bytes), 0, "Rfc1950");
		return {bytes: member.data, status: zlibStatus(bytes, member.reason)};
	}

	// zlib names a refused header by the first field it checks; Flight reports the header as one reason.
	private static function zlibStatus(bytes:Bytes, reason:String):String
	{
		return switch (reason)
		{
			case "none": "complete";
			case "header":
				final cmf = bytes.get(0);
				if (((cmf << 8) | bytes.get(1)) % 31 != 0) "headerCheck"; else if ((cmf & 0x0f) != 8) "method"; else "windowSize";
			// The preset dictionary identifier follows the header, so a shorter member is incomplete.
			case "dictionary": bytes.length < 6 ? "incomplete" : "dictionary";
			default: reason;
		};
	}
	#end

	public static extern inline function input(bytes:Bytes):js.lib.Uint8Array
	{
		return new js.lib.Uint8Array(bytes.getData(), 0, bytes.length);
	}

	public static function consume(buffer:js.lib.Uint8Array):Bytes
	{
		return if (buffer == null) null else
		{
			final result = Bytes.alloc(buffer.length);
			new js.lib.Uint8Array(result.getData()).set(buffer);
			result;
		};
	}
	#else
	#if hl
	public static extern inline function input(bytes:Bytes):hl.Bytes
	{
		return bytes.getData().bytes;
	}
	#else
	public static extern inline function input(bytes:Bytes):cpp.Star<cpp.Void>
	{
		return cast cpp.Pointer.ofArray(bytes.getData()).raw;
	}
	#end

	public static extern inline function consume(buffer:ByteResult):Bytes
	{
		return if (buffer == null) null else
		{
			var result:Bytes;
			try
			{
				result = buffer.toBytes();
			}
			catch (error:Dynamic)
			{
				buffer.free();
				throw error;
			}
			buffer.free();
			result;
		};
	}
	#end
}

#if (js && flight_esm)
@:jsRequire("@flighthq/compression")
private extern class ZlibMemberDecoder
{
	static function decompressDeflateMember(input:js.lib.Uint8Array, uncompressedLength:Float,
		framing:String):Null<{data:js.lib.Uint8Array, consumedLength:Float}>;
	static function decodeDeflateMember(input:js.lib.Uint8Array, uncompressedLength:Float,
		framing:String):{data:js.lib.Uint8Array, consumedLength:Float, reason:String};
}
#elseif openfl_flight_desktop_compression
#if cpp
@:include("openfl_compression.h")
#end
private extern class ZlibMemberAbi
{
	#if openfl_flight_desktop_checked_raw_deflate
	#if hl @:hlNative("flight", "openfl_compression_decode_raw_deflate") #else @:native("openfl_compression_decode_raw_deflate") #end
	static function decodeRaw(bytes:ZlibBytes, length:Int):ZlibMember;
	#end
	#if hl @:hlNative("flight", "openfl_compression_decode_zlib_member") #else @:native("openfl_compression_decode_zlib_member") #end
	static function decode(bytes:ZlibBytes, length:Int):ZlibMember;
	#if openfl_flight_desktop_lime_zlib
	#if hl @:hlNative("flight", "openfl_compression_decode_lime_zlib") #else @:native("openfl_compression_decode_lime_zlib") #end
	static function decodeLime(bytes:ZlibBytes, length:Int):ZlibMember;
	#end
	#if hl @:hlNative("flight", "openfl_compression_member_length") #else @:native("openfl_compression_member_length") #end
	static function length(member:ZlibMember):Int;
	#if hl @:hlNative("flight", "openfl_compression_copy_member") #else @:native("openfl_compression_copy_member") #end
	static function copy(member:ZlibMember, bytes:ZlibBytes, length:Int):Bool;
	#if hl @:hlNative("flight", "openfl_compression_free_member") #else @:native("openfl_compression_free_member") #end
	static function free(member:ZlibMember):Void;
}
#end
#end
