package openfl.media._internal;

#if openfl_flight_desktop_audio
import flight.AudioChannel;
import flight.AudioResource;
import flight.SdlServiceHost;

private typedef ChannelPointer = #if hl hl.Bytes #else cpp.Star<cpp.Void> #end;

@:noCompletion
class FlightDesktopAudio
{
	public static inline function open(host:SdlServiceHost):Int
	{
		return DeviceAbi.open(host, 44100);
	}

	public static inline function close(host:SdlServiceHost, device:Int):Void
	{
		DeviceAbi.close(host, device);
	}

	public static inline function play(host:SdlServiceHost, device:Int, resource:AudioResource, position:Float, gain:Float, pan:Float,
			loops:Int):AudioChannel
	{
		return cast DeviceAbi.play(host, device, resource, position, gain, pan, loops);
	}
}

#if cpp
@:include("openfl_desktop_audio.h")
#end
private extern class DeviceAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_audio_open") #else @:native("openfl_desktop_audio_open") #end
	static function open(host:SdlServiceHost, sampleRate:Single):Int;

	#if hl @:hlNative("flight", "openfl_desktop_audio_close") #else @:native("openfl_desktop_audio_close") #end
	static function close(host:SdlServiceHost, device:Int):Void;

	#if hl @:hlNative("flight", "openfl_desktop_audio_play") #else @:native("openfl_desktop_audio_play") #end
	static function play(host:SdlServiceHost, device:Int, resource:AudioResource, position:Single, gain:Single, pan:Single,
		loops:Int):ChannelPointer;
}
#end
