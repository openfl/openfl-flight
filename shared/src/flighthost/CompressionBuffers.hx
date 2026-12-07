package flighthost;

#if (flight >= "0.6.0" && (js || hl || cpp))
import haxe.io.Bytes;
#if !js
import flight.ByteResult;
#end

/** Converts Haxe byte ranges to Flight inputs and consumes owned results. **/
@:noCompletion
class CompressionBuffers
{
	#if js
	public static extern inline function input(bytes:Bytes):js.lib.Uint8Array
	{
		return new js.lib.Uint8Array(bytes.getData(), 0, bytes.length);
	}

	public static extern inline function consume(buffer:js.lib.Uint8Array):Bytes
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
#end
