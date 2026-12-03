package openfl.media._internal;

#if openfl_flight_desktop_audio_samples
import flight.SdlServiceHost;
import haxe.io.Float32Array;

#if hl
private typedef SamplePointer = hl.Bytes;
#else
private typedef SamplePointer = cpp.Star<cpp.UInt8>;
#end

@:noCompletion
class FlightDesktopAudioSamples
{
	public static inline var COMPLETE = -1;

	final host:SdlServiceHost;
	var stream:Int;

	private function new(host:SdlServiceHost, stream:Int)
	{
		this.host = host;
		this.stream = stream;
	}

	public static function open(host:SdlServiceHost, device:Int):FlightDesktopAudioSamples
	{
		final stream = SampleStreamAbi.open(host, device);
		return stream == 0 ? null : new FlightDesktopAudioSamples(host, stream);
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
}
#end
