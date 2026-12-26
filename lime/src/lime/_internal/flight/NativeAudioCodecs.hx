package lime._internal.flight;

#if (flight >= "0.6.0" && (hl || cpp))
import flight.AudioResource;
import lime._internal.flight.NativeAudioPCM.DecodedPCM;
import haxe.io.Bytes;

#if hl
import flight._hl._fn.Audio as AudioAbi;
private typedef BytePointer = hl.Bytes;
private typedef ResourcePointer = hl.Bytes;
#else
import flight._cpp._fn.Audio as AudioAbi;
private typedef BytePointer = cpp.Star<cpp.UInt8>;
private typedef ResourcePointer = cpp.Star<cpp.Void>;
#end

@:noCompletion
class NativeAudioCodecs
{
	public static function decode(bytes:Bytes, offset:Int, length:Int):AudioResource
	{
		if (bytes == null || offset < 0 || length <= 0 || length > bytes.length - offset) return null;
		final data = bytes.getData();
		final pointer = #if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).ptr #end;
		return cast AudioCodecsAbi.decode(pointer, offset, length);
	}

	/** The decoded samples as 16-bit ones, rounded, or with `floor` taken down as a shift would take them **/
	public static function readPCM16(resource:AudioResource, floor:Bool = false):DecodedPCM
	{
		final length = AudioAbi.getAudioResourceByteSize(cast resource) >> 1;
		if (length <= 0) return null;
		final bytes = Bytes.alloc(length);
		final data = bytes.getData();
		final pointer = #if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).ptr #end;
		return AudioCodecsAbi.readPCM16(cast resource, pointer, length, floor) ? {bitsPerSample: 16, bytes: bytes} : null;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/audio", "openfl_audio_codecs", "FLIGHT_HOST_AUDIO_CODECS"))
#if cpp
@:include("openfl_audio_codecs.h")
#end
private extern class AudioCodecsAbi
{
	#if hl @:hlNative("openfl_audio_codecs", "decode") #else @:native("openfl_audio_decode") #end
	static function decode(bytes:BytePointer, offset:Int, length:Int):ResourcePointer;
	#if hl @:hlNative("openfl_audio_codecs", "read_pcm16") #else @:native("openfl_audio_read_pcm16") #end
	static function readPCM16(resource:ResourcePointer, bytes:BytePointer, length:Int, floor:Bool):Bool;
}
#end
