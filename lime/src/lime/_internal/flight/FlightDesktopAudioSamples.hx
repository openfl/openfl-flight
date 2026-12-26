package lime._internal.flight;

#if openfl_flight_desktop_audio_samples
import flight.SdlServiceHost;
import haxe.io.Float32Array;

#if hl
private typedef SamplePointer = hl.Bytes;
#else
private typedef SamplePointer = cpp.Star<cpp.UInt8>;
#end

#if openfl_flight_desktop_audio_filtered_sends
@:noCompletion
typedef AudioSampleSend =
{
	final slot:Int;
	final gain:Float;
	final gainLF:Float;
	final gainHF:Float;
}
#end

@:noCompletion
class FlightDesktopAudioSamples
{
	public static inline var COMPLETE = -1;

	var host:SdlServiceHost;
	var stream:Int;

	private function new() {}

	public static function open(host:SdlServiceHost, device:Int):FlightDesktopAudioSamples
	{
		final stream = SampleStreamAbi.open(host, device);
		if (stream == 0) return null;
		final result = new FlightDesktopAudioSamples();
		result.host = host;
		result.stream = stream;
		return result;
	}

	public function queue(samples:Float32Array, frames:Int):Bool
	{
		final data = samples.getData().bytes.getData();
		final pointer = #if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).ptr #end;
		return SampleStreamAbi.queue(host, stream, pointer, frames);
	}

	public inline function finish():Void SampleStreamAbi.finish(host, stream);

	public function close():Void
	{
		if (stream == 0) return;
		SampleStreamAbi.close(host, stream);
		stream = 0;
	}

	public inline function pending():Int return SampleStreamAbi.pending(host, stream);

	public inline function position():Float return SampleStreamAbi.position(host, stream);

	public inline function transform(gain:Float, pan:Float):Void SampleStreamAbi.transform(host, stream, gain, pan);

	#if openfl_flight_desktop_audio_direct_filter
	public inline function setDirectFilter(gain:Float, gainLF:Float, gainHF:Float):Void
		SampleStreamAbi.setDirectFilter(host, stream, gain, gainLF, gainHF);
	#end
	#if openfl_flight_desktop_audio_filtered_sends
	public inline function setAuxiliaryGain(gain:Float):Void
		SampleStreamAbi.setAuxiliaryGain(host, stream, gain);

	public function setAuxiliarySend(index:Int, send:AudioSampleSend):Void
	{
		if (send == null) SampleStreamAbi.setAuxiliarySend(host, stream, index, 0, 1, 1, 1);
		else SampleStreamAbi.setAuxiliarySend(host, stream, index, send.slot, send.gain, send.gainLF, send.gainHF);
	}
	#elseif openfl_flight_desktop_audio_aux_echo
	public inline function setAuxiliarySends(first:Int, second:Int, gain:Float):Void
		SampleStreamAbi.setAuxiliarySends(host, stream, first, second, gain);
	#end
}

#if cpp
@:include("openfl_desktop_audio_samples.h")
#end
private extern class SampleStreamAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_open") #else @:native("openfl_desktop_audio_samples_open") #end
	static function open(host:SdlServiceHost, device:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_queue") #else @:native("openfl_desktop_audio_samples_queue") #end
	static function queue(host:SdlServiceHost, stream:Int, samples:SamplePointer, frames:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_finish") #else @:native("openfl_desktop_audio_samples_finish") #end
	static function finish(host:SdlServiceHost, stream:Int):Void;

	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_close") #else @:native("openfl_desktop_audio_samples_close") #end
	static function close(host:SdlServiceHost, stream:Int):Void;

	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_pending") #else @:native("openfl_desktop_audio_samples_pending") #end
	static function pending(host:SdlServiceHost, stream:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_position") #else @:native("openfl_desktop_audio_samples_position") #end
	static function position(host:SdlServiceHost, stream:Int):Float;

	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_transform") #else @:native("openfl_desktop_audio_samples_transform") #end
	static function transform(host:SdlServiceHost, stream:Int, gain:Single, pan:Single):Void;
	#if openfl_flight_desktop_audio_direct_filter
	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_set_direct_filter") #else @:native("openfl_desktop_audio_samples_set_direct_filter") #end
	static function setDirectFilter(host:SdlServiceHost, stream:Int, gain:Single, gainLF:Single, gainHF:Single):Void;
	#end
	#if openfl_flight_desktop_audio_filtered_sends
	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_set_auxiliary_gain") #else @:native("openfl_desktop_audio_samples_set_auxiliary_gain") #end
	static function setAuxiliaryGain(host:SdlServiceHost, stream:Int, gain:Single):Void;

	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_set_auxiliary_send") #else @:native("openfl_desktop_audio_samples_set_auxiliary_send") #end
	static function setAuxiliarySend(host:SdlServiceHost, stream:Int, index:Int, slot:Int, gain:Single, gainLF:Single, gainHF:Single):Void;
	#elseif openfl_flight_desktop_audio_aux_echo
	#if hl @:hlNative("flight", "openfl_desktop_audio_samples_set_sends") #else @:native("openfl_desktop_audio_samples_set_sends") #end
	static function setAuxiliarySends(host:SdlServiceHost, stream:Int, first:Int, second:Int, gain:Single):Void;
	#end
}
#end
