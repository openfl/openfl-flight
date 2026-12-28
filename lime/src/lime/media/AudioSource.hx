package lime.media;

import lime._internal.flight.AudioVoice;
import lime.app.Event;
import lime.math.Vector4;
#if openfl_flight_native_host
import lime.media.openal.AL;
import lime.media.openal._internal.Listener;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
/** Controls the playback of an AudioBuffer. Each source owns an independent voice. **/
class AudioSource
{
	public var onComplete = new Event<Void->Void>();
	public var buffer:AudioBuffer;
	/** Playback position in milliseconds relative to the offset. **/
	public var currentTime(get, set):Int;
	public var gain(get, set):Float;
	public var length(get, set):Int;
	public var loops(get, set):Int;
	public var pitch(get, set):Float;
	public var offset:Int;
	public var position(get, set):Vector4;

	private final voice:AudioVoice;
	private final location = new Vector4();
	private var duration:Null<Int>;
	private var generation = 0;
	private var disposed = false;
	private var activeBuffer:AudioBuffer;
	#if openfl_flight_native_host
	private final spatialPosition = new Vector4();
	private final displacement = new Vector4();
	private var listener:Listener;
	private var detachListenerChange:Void->Void;
	private var detachListenerClose:Void->Void;
	private var playbackChannels:Int = 0;
	private var sourceGain:Float = 1;
	private var sourcePitch:Float = 1;
	#end

	public function new(buffer:AudioBuffer = null, offset:Int = 0, length:Null<Int> = null, loops:Int = 0)
	{
		this.buffer = buffer;
		this.offset = offset;
		duration = length == 0 ? null : length;
		voice = new AudioVoice(offset);
		voice.loops = loops;
		voice.onComplete.subscribe(_ -> {
			#if openfl_flight_native_host
			releaseListener();
			#end
			onComplete.dispatch();
		});
	}

	#if lime_stock_openfl
	@:noCompletion private function init():Void
	{
		if (!disposed && buffer != null) buffer.getClip();
	}
	#end

	public function dispose():Void
	{
		if (disposed) return;
		disposed = true;
		generation++;
		activeBuffer = null;
		voice.dispose();
		#if openfl_flight_native_host
		releaseListener();
		#end
	}

	/**
		Plays or resumes each of `sources`, so they begin at the same moment. On native targets they start in one
		`alSourcePlayv`, in the same mixer update, rather than in whichever one each `play()` happened to reach (a
		period, often 10-20 ms, apart). Use it to start tracks that must stay aligned, such as a song's instrumental
		and vocals. On HTML5 with Web Audio, they start on one `AudioContext` time, a moment ahead, so they begin on
		the same sample. Sounds played through an HTML5 audio element, and sources on Flash, are played in turn.
		Null sources are skipped, and a null array plays nothing.
	**/
	public static function playTogether(sources:Array<AudioSource>):Void
	{
		if (sources == null) return;

		// Flight's audio host has no grouped start, so each source starts in turn in this one call. As Lime, a source
		// listed twice starts once, and one that fails leaves the rest started before its error is thrown.
		final started:Array<AudioSource> = [];
		var error:Dynamic = null;
		var failed = false;
		for (source in sources)
		{
			if (source == null || started.indexOf(source) > -1) continue;
			started.push(source);
			try
			{
				source.play();
			}
			catch (e:Dynamic)
			{
				if (!failed) error = e;
				failed = true;
			}
		}
		if (failed) throw error;
	}

	public function play():Void
	{
		if (disposed || buffer == null || voice.playing) return;
		#if openfl_flight_native_host
		// As stock Lime, whose source has no OpenAL handle where no output device opened (OpenAL Soft leaves out its
		// null output): play does nothing, the time stays where it is and nothing completes. A later play, once an
		// output has opened, plays
		if (!lime._internal.flight.AudioDevice.desktop.isPlayable()) return;
		#end
		final selected = buffer;
		final attempt = ++generation;
		#if openfl_flight_native_host
		final samples = selected.sampleSource;
		if (samples != null)
		{
			if (activeBuffer != null && activeBuffer != selected) voice.stop();
			activeBuffer = selected;
			bindListener(selected.channels);
			voice.playSamples(samples, offset, duration);
			if (!voice.playing) releaseListener();
			return;
		}
		#end
		selected.getClip().onComplete(clip -> {
			if (generation != attempt || selected != buffer) return;
			if (activeBuffer != null && activeBuffer != selected) voice.stop();
			activeBuffer = selected;
			#if openfl_flight_native_host
			bindListener(clip.channels);
			#end
			voice.playClip(clip, offset, duration);
			#if openfl_flight_native_host
			if (!voice.playing) releaseListener();
			#end
		});
	}

	public function pause():Void
	{
		generation++;
		voice.pause();
	}

	public function stop():Void
	{
		generation++;
		voice.stop();
		#if openfl_flight_native_host
		releaseListener();
		#end
	}

	@:noCompletion private function get_currentTime():Int return Std.int(Math.max(0, voice.currentTime - offset));
	@:noCompletion private function set_currentTime(value:Int):Int
	{
		voice.currentTime = value + offset;
		return value;
	}

	@:noCompletion private function get_gain():Float return #if openfl_flight_native_host sourceGain #else voice.gain #end;

	@:noCompletion private function set_gain(value:Float):Float
	{
		#if openfl_flight_native_host
		if (Math.isFinite(value) && value >= 0)
		{
			sourceGain = value;
			updateSpatial();
		}
		return value;
		#else
		return voice.gain = value;
		#end
	}

	@:noCompletion private function get_pitch():Float return #if openfl_flight_native_host sourcePitch #else voice.pitch #end;

	@:noCompletion private function set_pitch(value:Float):Float
	{
		#if openfl_flight_native_host
		if (Math.isFinite(value) && value > 0)
		{
			sourcePitch = value;
			updateSpatial();
		}
		return value;
		#else
		return voice.pitch = value;
		#end
	}

	@:noCompletion private function get_loops():Int return voice.loops;
	@:noCompletion private function set_loops(value:Int):Int return voice.loops = value;

	@:noCompletion private function get_length():Int
	{
		if (duration != null) return duration;
		if (buffer == null) return 0;
		#if openfl_flight_native_host
		if (buffer.sampleSource != null) return Std.int(Math.max(0, buffer.sampleSource.duration - offset));
		#end
		final clip = buffer.getClip().value;
		return clip == null ? 0 : Std.int(Math.max(0, clip.duration - offset));
	}

	@:noCompletion private function set_length(value:Int):Int
	{
		duration = value;
		voice.setClipLength(offset, value);
		return value;
	}

	@:noCompletion private function get_position():Vector4
	{
		#if openfl_flight_native_host
		location.copyFrom(spatialPosition);
		#end
		return location;
	}

	@:noCompletion private function set_position(value:Vector4):Vector4
	{
		location.copyFrom(value);
		location.w = value.w;
		#if openfl_flight_native_host
		spatialPosition.copyFrom(value);
		final contextListener = listener ?? (disposed || buffer == null ? null : AudioManager.playbackListener());
		if (contextListener != null && contextListener.distanceModel != AL.NONE)
		{
			// Lime's native AudioSource.position setter selects unattenuated positioning.
			contextListener.distanceModel = AL.NONE;
			contextListener.updateSpatial();
		}
		updateSpatial();
		#else
		voice.position = {x: value.x, y: value.y, z: value.z, w: value.w};
		#end
		return location;
	}

	#if openfl_flight_native_host
	private function bindListener(channels:Int):Void
	{
		playbackChannels = channels;
		if (listener == null)
		{
			listener = AudioManager.playbackListener();
			if (listener != null)
			{
				detachListenerChange = listener.changed.subscribe(_ -> updateSpatial());
				detachListenerClose = listener.closing.subscribe(_ -> {
					stop();
					activeBuffer = null;
				});
			}
		}
		updateSpatial();
	}

	private function releaseListener():Void
	{
		if (detachListenerChange != null) detachListenerChange();
		if (detachListenerClose != null) detachListenerClose();
		detachListenerChange = null;
		detachListenerClose = null;
		listener = null;
		playbackChannels = 0;
	}

	private function updateSpatial():Void
	{
		if (listener == null)
		{
			voice.setGainAndPan(sourceGain, spatialPosition.x);
			if (voice.pitch != sourcePitch) voice.pitch = sourcePitch;
			return;
		}
		if (listener.suspended) return;
		var effectivePitch = sourcePitch;
		if (playbackChannels == 1)
		{
			final distance = listener.directionTo(spatialPosition, false, displacement);
			final gain = Math.min(1, sourceGain * listener.attenuation(distance, 1, 3.4028234663852886e38, 1));
			listener.mixMono(voice, listener.gain * gain, displacement, false);
			effectivePitch *= listener.pitchScale(displacement, null, false);
		}
		else voice.setGainAndPan(listener.gain * Math.min(1, sourceGain), 0);
		if (voice.pitch != effectivePitch) voice.pitch = effectivePitch;
	}
	#end
}
