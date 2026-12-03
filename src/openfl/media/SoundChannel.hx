package openfl.media;

#if !flash
#if (js && flight_esm)
import flight.esm.Media as FlightMedia;
import flight.esm.signals.Contract as FlightSignals;
import flight.esm.types.media.Types.AudioChannel as FlightAudioChannel;
#elseif openfl_flight_desktop_audio
import flight.AudioChannel as FlightAudioChannel;
import openfl.media._internal.FlightDesktopAudio;
#elseif !(flight >= "0.6.0" && (hl || cpp))
import flight.Media as FlightMedia;
import flight.Signals as FlightSignals;
import flight.types.AudioChannel as FlightAudioChannel;
#end
import openfl.events.Event;
import openfl.events.EventDispatcher;
#if (js && html5 && flight_esm)
import js.html.audio.ScriptProcessorNode;
import openfl.events.SampleDataEvent;
#end
#if openfl_flight_desktop_audio_samples
import haxe.io.Float32Array;
import openfl.display._internal.FlightDesktopHost;
import openfl.errors.Error;
import openfl.events.SampleDataEvent;
import openfl.media._internal.FlightDesktopAudioSamples;
#end

/** Controls one sound playback instance. **/
#if (js && html5 && flight_esm)
@:access(openfl.events.SampleDataEvent)
#end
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
	#if (openfl_flight_desktop_audio || !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private var __flightChannel:FlightAudioChannel;
	#end
	@:noCompletion private var __position:Float;
	@:noCompletion private var __sound:Sound;
	@:noCompletion private var __soundTransform:SoundTransform;
	#if openfl_flight_desktop_audio
	private final __repeatFrom:Int;
	#end
	#if openfl_flight_desktop_audio_samples
	private var __sampleStream:FlightDesktopAudioSamples;
	private var __providedFrames:Float = 0;
	private var __samplesEnded:Bool = false;
	#elseif (js && html5 && flight_esm)
	private var __sampleProcessor:ScriptProcessorNode;
	#end

	#if (js && html5 && openfljs)
	@:noCompletion private static function __init__():Void
	{
		untyped js.lib.Object.defineProperties(SoundChannel.prototype, {
			position: {get: SoundChannel.prototype.get_position, set: SoundChannel.prototype.set_position},
			soundTransform: {get: SoundChannel.prototype.get_soundTransform, set: SoundChannel.prototype.set_soundTransform}
		});
	}
	#end

	@:noCompletion private function new(sound:Sound, soundTransform:SoundTransform = null, position:Float = 0
			#if openfl_flight_desktop_audio , repeatFrom:Int = 0 #end):Void
	{
		super(this);
		__sound = sound;
		__position = position;
		#if openfl_flight_desktop_audio
		__repeatFrom = repeatFrom;
		#end
		__isValid = true;
		leftPeak = 1;
		rightPeak = 1;
		__soundTransform = soundTransform == null ? new SoundTransform() : soundTransform.clone();
		SoundMixer.__registerSoundChannel(this);
	}

	public function stop():Void
	{
		if (!__isValid) return;
		__isValid = false;
		SoundMixer.__unregisterSoundChannel(this);
		#if openfl_flight_desktop_audio_samples
		if (__sampleStream != null)
		{
			__sampleStream.close();
			__sampleStream = null;
		}
		#elseif (js && html5 && flight_esm)
		__disconnectSampleProcessor();
		#end
		#if openfl_flight_desktop_audio
		if (__flightChannel != null) FlightDesktopAudio.dispose(__flightChannel);
		__flightChannel = null;
		#elseif !(flight >= "0.6.0" && (hl || cpp))
		if (__flightChannel != null) FlightMedia.stopAudioChannel(__flightChannel);
		__flightChannel = null;
		#end
	}

	@:noCompletion private function __startSampleData():Void
	{
		#if openfl_flight_desktop_audio_samples
		final host = FlightDesktopHost.current;
		if (host == null) return;
		__sampleStream = host.openAudioSamples();
		if (__sampleStream == null) return;
		__updateTransform();
		__requestDesktopSamples();
		#elseif (js && html5 && flight_esm)
		final context = SoundMixer.__getWebAudioContext();
		if (context == null) return;
		final samples = new SampleDataEvent(SampleDataEvent.SAMPLE_DATA);
		try
		{
			__sound.dispatchEvent(samples);
			if (!__isValid) return;
			final frames = samples.getBufferSize();
			if (frames == 0)
			{
				haxe.Timer.delay(__flight_onComplete, 1);
				return;
			}
			var initial = true;
			__sampleProcessor = context.createScriptProcessor(frames, 0, 2);
			__sampleProcessor.onaudioprocess = output -> {
				try
				{
					if (initial)
						initial = false;
					else
					{
						samples.data.length = 0;
						__sound.dispatchEvent(samples);
					}
					if (!__isValid) return;
					if (samples.data.length > 0)
						samples.getSamples(output);
					else
						__flight_onComplete();
				}
				catch (error:Dynamic)
				{
					stop();
					throw error;
				}
			};
			__sampleProcessor.connect(context.destination);
			context.resume();
		}
		catch (error:Dynamic)
		{
			stop();
			throw error;
		}
		#end
	}

	#if (js && html5 && flight_esm)
	private function __disconnectSampleProcessor():Void
	{
		if (__sampleProcessor == null) return;
		__sampleProcessor.onaudioprocess = null;
		__sampleProcessor.disconnect();
		__sampleProcessor = null;
	}
	#end

	#if openfl_flight_desktop_audio_samples
	private function __requestDesktopSamples():Void
	{
		final stream = __sampleStream;
		final event = new SampleDataEvent(SampleDataEvent.SAMPLE_DATA);
		event.position = __providedFrames;
		try
		{
			__sound.dispatchEvent(event);
			if (stream != __sampleStream) return;
			final data = event.data;
			if (data == null || data.length == 0)
			{
				__samplesEnded = true;
				stream.finish();
				return;
			}

			final frames = Std.int(data.length / 8);
			if (frames < 2048 || frames > 8192 || data.length != frames * 8)
				throw new Error("SampleDataEvent requires 2048 to 8192 stereo sample frames.");
			final samples = new Float32Array(frames * 2);
			data.position = 0;
			for (index in 0...samples.length) samples[index] = data.readFloat();
			data.position = 0;
			if (!stream.queue(samples, frames)) throw new Error("The desktop audio stream could not queue samples.");
			__providedFrames += frames;
		}
		catch (error:Dynamic)
		{
			stop();
			throw error;
		}
	}
	#end

	#if (openfl_flight_desktop_audio || !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private function __bindFlightChannel(channel:FlightAudioChannel):Void
	{
		if (channel == null) return;
		if (!__isValid)
		{
			#if openfl_flight_desktop_audio
			FlightDesktopAudio.dispose(channel);
			#else
			FlightMedia.stopAudioChannel(channel);
			#end
			return;
		}
		__flightChannel = channel;
		#if openfl_flight_desktop_audio
		if (__repeatFrom > 0) FlightDesktopAudio.repeatFrom(channel, __repeatFrom);
		#elseif (js && flight_esm)
		var signals = FlightMedia.enableAudioChannelSignals(channel);
		FlightSignals.connectSignal(signals.onComplete, function(_) __flight_onComplete());
		#elseif !openfl_flight_desktop_audio
		FlightSignals.connectSignal(channel.onComplete, __flight_onComplete);
		#end
		__updateTransform();
	}
	#end

	@:noCompletion private function __updateTransform():Void
	{
		#if (openfl_flight_desktop_audio || !(flight >= "0.6.0" && (hl || cpp)))
		final gain = SoundMixer.__soundTransform.volume * __soundTransform.volume;
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		final pan = Math.max(-1, Math.min(1, SoundMixer.__soundTransform.pan + __soundTransform.pan));
		#end
		#if openfl_flight_desktop_audio_samples
		if (__sampleStream != null) __sampleStream.transform(gain, pan);
		#end
		if (__flightChannel != null)
		{
			#if openfl_flight_desktop_audio
			FlightDesktopAudio.transform(__flightChannel, gain, pan);
			#else
			FlightMedia.setAudioChannelGain(__flightChannel, gain);
			#if (js && flight_esm)
			FlightMedia.setAudioChannelPan(__flightChannel, pan);
			#end
			#end
		}
		#end
	}

	@:noCompletion private function get_position():Float
	{
		if (!__isValid) return 0;
		#if openfl_flight_desktop_audio_samples
		if (__sampleStream != null) return __sampleStream.position();
		#end
		#if openfl_flight_desktop_audio
		if (__flightChannel != null) return Std.int(FlightDesktopAudio.position(__flightChannel));
		#elseif !(flight >= "0.6.0" && (hl || cpp))
		if (__flightChannel != null) return FlightMedia.getAudioChannelCurrentTime(__flightChannel);
		#end
		return __position;
	}

	@:noCompletion private function set_position(value:Float):Float
	{
		if (!__isValid) return 0;
		__position = value;
		#if openfl_flight_desktop_audio
		if (__flightChannel != null) FlightDesktopAudio.seek(__flightChannel, Std.int(value), __repeatFrom);
		#elseif !(flight >= "0.6.0" && (hl || cpp))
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

	#if openfl_flight_desktop_audio
	@:noCompletion private function __pollDesktopAudio():Void
	{
		#if openfl_flight_desktop_audio_samples
		if (__sampleStream != null)
		{
			final pending = __sampleStream.pending();
			if (pending == FlightDesktopAudioSamples.COMPLETE)
				__flight_onComplete();
			else if (pending < 0)
				stop();
			else if (pending < 4096 && !__samplesEnded)
				__requestDesktopSamples();
			return;
		}
		#end
		if (__flightChannel != null && !FlightDesktopAudio.isPlaying(__flightChannel)) __flight_onComplete();
	}
	#end

	#if (openfl_flight_desktop_audio || !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private function __flight_onComplete():Void
	{
		if (!__isValid) return;
		#if openfl_flight_desktop_audio
		stop();
		#else
		#if (js && html5 && flight_esm)
		__disconnectSampleProcessor();
		#end
		__isValid = false;
		__flightChannel = null;
		SoundMixer.__unregisterSoundChannel(this);
		#end
		dispatchEvent(new Event(Event.SOUND_COMPLETE));
	}
	#end
}
#else
typedef SoundChannel = flash.media.SoundChannel;
#end
