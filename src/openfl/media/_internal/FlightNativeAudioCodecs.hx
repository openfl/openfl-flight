package openfl.media._internal;

#if (flight >= "0.6.0" && (hl || cpp))
import flight.AudioResource;
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
private typedef ResourcePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
private typedef ResourcePointer = cpp.Star<cpp.Void>;
#end

@:noCompletion
class FlightNativeAudioCodecs
{
	public static function decode(bytes:Bytes, offset:Int, length:Int):AudioResource
	{
		if (bytes == null || offset < 0 || length <= 0 || length > bytes.length - offset) return null;
		final data = bytes.getData();
		final pointer = #if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).ptr #end;
		return cast AudioCodecsAbi.decode(pointer, offset, length);
	}
}

@:build(openfl.utils._internal.NativeBindingBuild.link("audio", "openfl_audio_codecs", "FLIGHT_HOST_AUDIO_CODECS"))
#if cpp
@:include("openfl_audio_codecs.h")
#end
private extern class AudioCodecsAbi
{
	#if hl @:hlNative("openfl_audio_codecs", "decode") #else @:native("openfl_audio_decode") #end
	static function decode(bytes:BytePointer, offset:Int, length:Int):ResourcePointer;
}
#end
