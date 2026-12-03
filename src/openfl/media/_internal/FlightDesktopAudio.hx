package openfl.media._internal;

#if openfl_flight_desktop_audio
import flight.AudioChannel;
import flight.AudioResource;
import flight.SdlServiceHost;

#if hl
import flight._hl._fn.Media as MediaAbi;
private typedef ChannelPointer = hl.Bytes;
#else
import flight._cpp._fn.Media as MediaAbi;
private typedef ChannelPointer = cpp.Star<cpp.Void>;
#end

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

	public static inline function dispose(channel:AudioChannel):Void
	{
		MediaAbi.destroyAudioChannel(cast channel);
		MediaAbi.freeAudioChannelRef(channel);
	}

	public static inline function isPlaying(channel:AudioChannel):Bool
	{
		return MediaAbi.isAudioChannelPlaying(cast channel);
	}

	public static inline function position(channel:AudioChannel):Float
	{
		return MediaAbi.getAudioChannelCurrentTime(cast channel);
	}

	public static inline function repeatFrom(channel:AudioChannel, start:Float):Void
	{
		MediaAbi.setAudioChannelLoopRegion(cast channel, start, MediaAbi.getAudioChannelDuration(cast channel));
	}

	public static function seek(channel:AudioChannel, position:Float, repeatStart:Float):Void
	{
		// A seek can precede the offset used for subsequent repeats.
		if (repeatStart > 0) MediaAbi.clearAudioChannelLoopRegion(cast channel);
		MediaAbi.setAudioChannelCurrentTime(cast channel, position);
		if (repeatStart > 0) repeatFrom(channel, repeatStart);
	}

	public static inline function transform(channel:AudioChannel, gain:Float, pan:Float):Void
	{
		MediaAbi.setAudioChannelGain(cast channel, gain);
		MediaAbi.setAudioChannelPan(cast channel, pan);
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
