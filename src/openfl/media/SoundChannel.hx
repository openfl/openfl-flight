package openfl.media;

#if !flash
#if (js && flight_esm)
import flight.esm.Media as FlightMedia;
import flight.esm.signals.Contract as FlightSignals;
import flight.esm.types.media.Types.AudioChannel as FlightAudioChannel;
#elseif !(flight >= "0.6.0" && (hl || cpp))
import flight.Media as FlightMedia;
import flight.Signals as FlightSignals;
import flight.types.AudioChannel as FlightAudioChannel;
#end
import openfl.events.Event;
import openfl.events.EventDispatcher;

/** Controls one sound playback instance. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.media.Sound)
@:access(openfl.media.SoundMixer)
@:final @:keep class SoundChannel extends EventDispatcher
{
	public var leftPeak(default, null):Float;
	public var position(get, set):Float;
	public var rightPeak(default, null):Float;
	public var soundTransform(get, set):SoundTransform;

	@:noCompletion private var __isValid:Bool;
	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private var __flightChannel:FlightAudioChannel;
	#end
	@:noCompletion private var __position:Float;
	@:noCompletion private var __sound:Sound;
	@:noCompletion private var __soundTransform:SoundTransform;

	#if (js && html5 && openfljs)
	@:noCompletion private static function __init__():Void
	{
		untyped js.lib.Object.defineProperties(SoundChannel.prototype, {
			position: {get: SoundChannel.prototype.get_position, set: SoundChannel.prototype.set_position},
			soundTransform: {get: SoundChannel.prototype.get_soundTransform, set: SoundChannel.prototype.set_soundTransform}
		});
	}
	#end

	@:noCompletion private function new(sound:Sound, #if !(flight >= "0.6.0" && (hl || cpp)) audioSource:FlightAudioChannel = null, #end
			soundTransform:SoundTransform = null, position:Float = 0):Void
	{
		super(this);
		__sound = sound;
		__position = position;
		__isValid = true;
		leftPeak = 1;
		rightPeak = 1;
		__soundTransform = soundTransform == null ? new SoundTransform() : soundTransform.clone();
		SoundMixer.__registerSoundChannel(this);
		#if !(flight >= "0.6.0" && (hl || cpp))
		__bindFlightChannel(audioSource);
		#end
	}

	public function stop():Void
	{
		if (!__isValid) return;
		__isValid = false;
		SoundMixer.__unregisterSoundChannel(this);
		#if !(flight >= "0.6.0" && (hl || cpp))
		if (__flightChannel != null) FlightMedia.stopAudioChannel(__flightChannel);
		__flightChannel = null;
		#end
	}

	@:noCompletion private function __startSampleData():Void
	{
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private function __bindFlightChannel(channel:FlightAudioChannel):Void
	{
		if (channel == null) return;
		if (!__isValid)
		{
			FlightMedia.stopAudioChannel(channel);
			return;
		}
		__flightChannel = channel;
		#if (js && flight_esm)
		var signals = FlightMedia.enableAudioChannelSignals(channel);
		FlightSignals.connectSignal(signals.onComplete, function(_) __flight_onComplete());
		#else
		FlightSignals.connectSignal(channel.onComplete, __flight_onComplete);
		#end
		__updateTransform();
	}
	#end

	@:noCompletion private function __updateTransform():Void
	{
		#if !(flight >= "0.6.0" && (hl || cpp))
		if (__flightChannel != null)
		{
			FlightMedia.setAudioChannelGain(__flightChannel, SoundMixer.__soundTransform.volume * __soundTransform.volume);
		}
		#end
	}

	@:noCompletion private function get_position():Float
	{
		if (!__isValid) return 0;
		#if !(flight >= "0.6.0" && (hl || cpp))
		if (__flightChannel != null) return FlightMedia.getAudioChannelCurrentTime(__flightChannel);
		#end
		return __position;
	}

	@:noCompletion private function set_position(value:Float):Float
	{
		if (!__isValid) return 0;
		__position = value;
		#if !(flight >= "0.6.0" && (hl || cpp))
		if (__flightChannel != null) FlightMedia.setAudioChannelCurrentTime(__flightChannel, value);
		#end
		return value;
	}

	@:noCompletion private function get_soundTransform():SoundTransform
	{
		return __soundTransform.clone();
	}

	@:noCompletion private function set_soundTransform(value:SoundTransform):SoundTransform
	{
		if (value != null) __soundTransform = value.clone();
		__updateTransform();
		return value;
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private function __flight_onComplete():Void
	{
		if (!__isValid) return;
		__isValid = false;
		__flightChannel = null;
		SoundMixer.__unregisterSoundChannel(this);
		dispatchEvent(new Event(Event.SOUND_COMPLETE));
	}
	#end
}
#else
typedef SoundChannel = flash.media.SoundChannel;
#end
