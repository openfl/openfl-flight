package lime._internal.flight;

#if openfl_flight_desktop_audio_samples
import haxe.io.Float32Array;
#end
#if openfl_flight_desktop_audio_filtered_sends
import lime._internal.flight.FlightDesktopAudioSamples.AudioSampleSend;
#end
#if (js && flight_esm)
import flight.esm.Media as Media;
import flight.esm.signals.Contract as Signals;
import flight.esm.types.media.Types.AudioChannel;
#elseif openfl_flight_desktop_audio
import flight.AudioChannel;
#if hl
import flight._hl._fn.Media as Media;
#else
import flight._cpp._fn.Media as Media;
#end
#end

typedef AudioVoicePosition = {x:Float, y:Float, z:Float, w:Float};

#if openfl_flight_desktop_audio_samples
typedef AudioSampleSource =
{
	final duration:Float;
	final render:(samples:Float32Array, frames:Int, start:Float, step:Float)->Int;
	/** Accepts further input after a short render while submitted samples remain. **/
	@:optional final appendable:Bool;
}
#end

/** Transport and live controls for one playback instance. Times are in milliseconds. **/
@:noCompletion
class AudioVoice
{
	public final onComplete = new HostSignal<AudioVoice>();
	public var currentTime(get, set):Float;
	public var gain(default, set):Float = 1;
	public var pan(default, set):Float = 0;
	public var pitch(default, set):Float = 1;
	public var loops(get, set):Int;
	public var position(default, set):AudioVoicePosition = {x: 0, y: 0, z: 0, w: 0};
	public var playing(default, null) = false;

	private var time:Float;
	private var remainingLoops = 0;
	private final repeatFrom:Float;
	private var disposed = false;
	private var managed = false;
	private var regionStart:Float = 0;
	private var regionEnd:Float = 0;
	private var timeAnchor:Float;
	private var clockAnchor:Float;
	#if (openfl_flight_desktop_audio || (js && flight_esm))
	private var channel:AudioChannel;
	#end
	#if openfl_flight_desktop_audio
	private var disconnectPoll:Void->Void;
	private var disconnectClosing:Void->Void;
	#end
	#if (js && flight_esm)
	private var disconnectComplete:Void->Void;
	#end
	#if openfl_flight_desktop_audio_samples
	private static inline final SAMPLE_BLOCK = 4096;
	private var sampleSource:AudioSampleSource;
	private var sampleQueue:FlightDesktopAudioSamples;
	private var sampleBuffer:Float32Array;
	private var sampleRenderStart:Float;
	private var samplePlaybackStart:Float;
	private var samplePlaybackOffset:Float;
	private var sampleOutputFrames:Float;
	private final sampleRepeatOffsets:Array<Float> = [];
	private var samplesProvided:Float;
	private var samplesEnded:Bool;
	private var disconnectSampleUpdate:Void->Void;
	private var disconnectSampleClosing:Void->Void;
	#if openfl_flight_desktop_audio_direct_filter
	private var filterGain:Float = 1;
	private var filterGainLF:Float = 1;
	private var filterGainHF:Float = 1;
	#end
	#if openfl_flight_desktop_audio_filtered_sends
	private var auxiliarySends:Array<AudioSampleSend>;
	private var sendGain = 1.0;
	#elseif openfl_flight_desktop_audio_aux_echo
	private var firstSend = 0;
	private var secondSend = 0;
	private var sendGain = 1.0;
	#end
	#end

	public function new(currentTime:Float = 0, repeatFrom:Float = 0)
	{
		time = currentTime;
		this.repeatFrom = repeatFrom;
	}

	#if (openfl_flight_desktop_audio || (js && flight_esm))
	/** Takes ownership of a channel that Flight has already started. **/
	public function bind(channel:AudioChannel):Void
	{
		if (channel == null || channel == this.channel) return;
		if (disposed)
		{
			destroy(channel);
			return;
		}
		releaseChannel();
		this.channel = channel;
		playing = true;
		#if (js && flight_esm)
		final signals = Media.enableAudioChannelSignals(channel);
		final connection = Signals.connectSignalTracked(signals.onComplete, _ -> complete());
		disconnectComplete = connection.disconnect;
		#else
		if (repeatFrom > 0) applyRepeatRegion();
		#end
		set_gain(gain);
		set_pan(pan);
		set_pitch(pitch);
	}

	private function releaseChannel():Void
	{
		if (channel == null) return;
		#if (js && flight_esm)
		disconnectComplete();
		disconnectComplete = null;
		#end
		#if openfl_flight_desktop_audio
		if (disconnectPoll != null)
		{
			disconnectPoll();
			disconnectPoll = null;
			disconnectClosing();
			disconnectClosing = null;
		}
		#end
		destroy(channel);
		channel = null;
	}

	private static function destroy(channel:AudioChannel):Void
	{
		Media.destroyAudioChannel(cast channel);
		#if openfl_flight_desktop_audio
		Media.freeAudioChannelRef(channel);
		#end
	}
	#end

	/** Starts a clip or resumes its existing paused source. **/
	public function playClip(clip:AudioClip, offset:Float, length:Null<Float>):Void
	{
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (disposed || playing || clip == null || clip.resource == null) return;
		#if openfl_flight_desktop_audio_samples
		sampleSource = null;
		#end
		if (channel != null)
		{
			play();
			return;
		}
		regionStart = Math.max(0, offset);
		regionEnd = length == null ? clip.duration : Math.min(clip.duration, regionStart + length);
		if (regionEnd <= regionStart) return;
		final start = time >= regionEnd ? regionStart : Math.max(regionStart, time);
		final next = AudioDevice.play(clip.resource, start, gain, pan);
		if (next == null) return;
		bind(next);
		managed = true;
		if (regionEnd < clip.duration)
		{
			applyRegion();
			currentTime = start;
		}
		else
		{
			time = start;
			anchorTime(start);
		}
		#if openfl_flight_desktop_audio
		final output = AudioDevice.desktop;
		disconnectPoll = output.update.subscribe(_ -> poll());
		disconnectClosing = output.closing.subscribe(_ -> stop());
		#end
		#end
	}

	public function setClipLength(offset:Float, length:Float):Void
	{
		#if openfl_flight_desktop_audio_samples
		if (sampleSource != null)
		{
			final resumeAt = currentTime;
			regionStart = Math.max(0, offset);
			regionEnd = Math.min(sampleSource.duration, regionStart + length);
			if (playing)
			{
				if (resumeAt >= regionEnd) completeSamples();
				else startSamples(Math.max(regionStart, resumeAt));
			}
			return;
		}
		#end
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel == null || !managed) return;
		final resumeAt = currentTime;
		regionStart = Math.max(0, offset);
		regionEnd = Math.min(Media.getAudioChannelDuration(cast channel), regionStart + length);
		if (playing && resumeAt >= regionEnd)
		{
			Media.stopAudioChannel(cast channel);
			complete();
		}
		else
		{
			applyRegion();
			currentTime = resumeAt;
		}
		#end
	}

	#if (openfl_flight_desktop_audio || (js && flight_esm))
	private function applyRegion():Void
	{
		Media.clearAudioChannelLoopRegion(cast channel);
		if (regionEnd > regionStart) Media.setAudioChannelLoopRegion(cast channel, regionStart, regionEnd);
	}

	private function anchorTime(value:Float):Void
	{
		timeAnchor = value;
		clockAnchor = AudioDevice.clock();
	}
	#end

	public function play():Void
	{
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel == null || playing) return;
		if (managed) anchorTime(time);
		Media.resumeAudioChannel(cast channel);
		playing = Media.isAudioChannelPlaying(cast channel);
		#end
	}

	public function pause():Void
	{
		#if openfl_flight_desktop_audio_samples
		if (sampleQueue != null)
		{
			time = currentTime;
			playing = false;
			closeSamples();
			return;
		}
		#end
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel == null || !playing) return;
		time = currentTime;
		playing = false;
		Media.pauseAudioChannel(cast channel);
		if (managed) Media.setAudioChannelCurrentTime(cast channel, time);
		#end
	}

	public function stop():Void
	{
		playing = false;
		time = 0;
		#if openfl_flight_desktop_audio_samples
		closeSamples();
		sampleSource = null;
		#end
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (managed)
			releaseChannel();
		else if (channel != null)
			Media.stopAudioChannel(cast channel);
		#end
	}

	public function dispose():Void
	{
		if (disposed) return;
		disposed = true;
		playing = false;
		#if openfl_flight_desktop_audio_samples
		closeSamples();
		sampleSource = null;
		sampleBuffer = null;
		#end
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		releaseChannel();
		#end
		onComplete.clear();
	}

	public function poll():Void
	{
		#if openfl_flight_desktop_audio
		if (playing && channel != null && !Media.isAudioChannelPlaying(cast channel)) complete();
		#end
	}

	private function complete():Void
	{
		if (!playing) return;
		playing = false;
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (managed)
		{
			if (remainingLoops > 0 && regionEnd > regionStart)
			{
				remainingLoops--;
				currentTime = regionStart;
				play();
				if (playing) return;
			}
			time = regionEnd;
			releaseChannel();
		}
		#end
		onComplete.dispatch(this);
	}

	private function get_currentTime():Float
	{
		#if openfl_flight_desktop_audio_samples
		if (sampleQueue != null) return samplePosition();
		if (sampleSource != null) return time;
		#end
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (managed) return playing ? Math.min(regionEnd, timeAnchor + (AudioDevice.clock() - clockAnchor) * pitch) : time;
		if (channel != null) return Media.getAudioChannelCurrentTime(cast channel);
		#end
		return time;
	}

	private function set_currentTime(value:Float):Float
	{
		#if openfl_flight_desktop_audio_samples
		if (sampleSource != null)
		{
			time = Math.max(regionStart, Math.min(regionEnd, value));
			if (sampleQueue != null)
			{
				samplePosition();
				startSamples(time);
			}
			return time;
		}
		#end
		time = value;
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel != null)
		{
			if (managed)
			{
				time = Math.max(regionStart, Math.min(regionEnd, value));
				anchorTime(time);
				Media.setAudioChannelCurrentTime(cast channel, time);
				return time;
			}
			#if openfl_flight_desktop_audio
			// An explicit seek can precede the region used for the next repeat.
			if (repeatFrom > 0) Media.clearAudioChannelLoopRegion(cast channel);
			#end
			time = Media.setAudioChannelCurrentTime(cast channel, value);
			#if openfl_flight_desktop_audio
			if (repeatFrom > 0) applyRepeatRegion();
			#end
		}
		#end
		return time;
	}

	private function get_loops():Int
	{
		#if openfl_flight_desktop_audio_samples
		if (sampleQueue != null) samplePosition();
		#end
		return remainingLoops;
	}

	private function set_loops(value:Int):Int
	{
		#if openfl_flight_desktop_audio_samples
		if (sampleQueue != null)
		{
			final resumeAt = samplePosition();
			if (sampleRepeatOffsets.length > 0 && value < sampleRepeatOffsets.length)
			{
				remainingLoops = value;
				startSamples(resumeAt);
				return value;
			}
		}
		#end
		return remainingLoops = value;
	}

	#if openfl_flight_desktop_audio
	private function applyRepeatRegion():Void
	{
		Media.setAudioChannelLoopRegion(cast channel, repeatFrom, Media.getAudioChannelDuration(cast channel));
	}
	#end

	private function set_gain(value:Float):Float
	{
		#if openfl_flight_desktop_audio_samples
		sampleQueue?.transform(value, pan);
		#end
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel != null) Media.setAudioChannelGain(cast channel, value);
		#end
		return gain = value;
	}

	private function set_pan(value:Float):Float
	{
		value = Math.max(-1, Math.min(1, value));
		#if openfl_flight_desktop_audio_samples
		sampleQueue?.transform(gain, value);
		#end
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel != null) Media.setAudioChannelPan(cast channel, value);
		#end
		return pan = value;
	}

	#if openfl_flight_desktop_audio
	public function setGainAndPan(gain:Float, pan:Float):Void
	{
		if (this.gain == gain && this.pan == pan) return;
		#if openfl_flight_desktop_audio_samples
		if (sampleQueue != null)
		{
			pan = Math.max(-1, Math.min(1, pan));
			@:bypassAccessor this.gain = gain;
			@:bypassAccessor this.pan = pan;
			sampleQueue.transform(gain, pan);
			return;
		}
		#end
		this.gain = gain;
		this.pan = pan;
	}
	#end

	private function set_pitch(value:Float):Float
	{
		if (!Math.isFinite(value) || value <= 0) return pitch;
		#if openfl_flight_desktop_audio_samples
		if (sampleQueue != null && pitch != value)
		{
			final resumeAt = currentTime;
			pitch = value;
			startSamples(resumeAt);
			return pitch;
		}
		#end
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (managed && playing) anchorTime(currentTime);
		if (channel != null) Media.setAudioChannelPlaybackRate(cast channel, value);
		#end
		return pitch = value;
	}

	private function set_position(value:AudioVoicePosition):AudioVoicePosition
	{
		pan = value.x;
		return position = value;
	}

	#if openfl_flight_desktop_audio_samples
	public function playSamples(source:AudioSampleSource, offset:Float, length:Null<Float>):Void
	{
		if (disposed || playing) return;
		releaseChannel();
		sampleSource = source;
		regionStart = Math.max(0, offset);
		regionEnd = length == null ? source.duration : Math.min(source.duration, regionStart + length);
		if (regionEnd <= regionStart) return;
		startSamples(time >= regionEnd ? regionStart : Math.max(regionStart, time));
	}

	public function refreshSamples():Void
	{
		if (sampleQueue != null && sampleSource.appendable == true) pumpSamples();
	}

	#if openfl_flight_desktop_audio_direct_filter
	public function setDirectFilter(gain:Float, gainLF:Float, gainHF:Float):Void
	{
		if (filterGain == gain && filterGainLF == gainLF && filterGainHF == gainHF) return;
		filterGain = gain;
		filterGainLF = gainLF;
		filterGainHF = gainHF;
		sampleQueue?.setDirectFilter(gain, gainLF, gainHF);
	}
	#end

	#if openfl_flight_desktop_audio_filtered_sends
	public function setAuxiliarySends(sends:Array<AudioSampleSend>, gain:Float):Void
	{
		if (auxiliarySends == null)
		{
			if (sends.length == 0) return;
			auxiliarySends = [];
		}
		if (gain != sendGain)
		{
			sendGain = gain;
			sampleQueue?.setAuxiliaryGain(gain);
		}
		final count = sends.length > auxiliarySends.length ? sends.length : auxiliarySends.length;
		for (index in 0...count)
		{
			final send = sends[index];
			if (send == auxiliarySends[index]) continue;
			auxiliarySends[index] = send;
			sampleQueue?.setAuxiliarySend(index, send);
		}
		auxiliarySends.resize(sends.length);
	}

	#elseif openfl_flight_desktop_audio_aux_echo
	public function setAuxiliarySends(first:Int, second:Int, gain:Float):Void
	{
		if (first == firstSend && second == secondSend && (gain == sendGain || first == 0 && second == 0)) return;
		firstSend = first;
		secondSend = second;
		sendGain = gain;
		sampleQueue?.setAuxiliarySends(first, second, gain);
	}
	#end

	private function startSamples(start:Float):Void
	{
		closeSamples();
		playing = false;
		time = start;
		final output = AudioDevice.desktop;
		sampleQueue = output?.openSamples();
		if (sampleQueue == null) return;
		if (sampleBuffer == null) sampleBuffer = new Float32Array(2 * SAMPLE_BLOCK);
		sampleQueue.transform(gain, pan);
		#if openfl_flight_desktop_audio_direct_filter
		if (filterGain != 1 || filterGainLF != 1 || filterGainHF != 1)
			sampleQueue.setDirectFilter(filterGain, filterGainLF, filterGainHF);
		#end
		#if openfl_flight_desktop_audio_filtered_sends
		if (sendGain != 1) sampleQueue.setAuxiliaryGain(sendGain);
		if (auxiliarySends != null)
		{
			for (index => send in auxiliarySends)
				if (send != null) sampleQueue.setAuxiliarySend(index, send);
		}
		#elseif openfl_flight_desktop_audio_aux_echo
		if (firstSend != 0 || secondSend != 0) sampleQueue.setAuxiliarySends(firstSend, secondSend, sendGain);
		#end
		sampleRenderStart = samplePlaybackStart = start;
		samplePlaybackOffset = 0;
		sampleOutputFrames = 0;
		samplesProvided = 0;
		samplesEnded = false;
		playing = true;
		disconnectSampleUpdate = output.update.subscribe(_ -> pumpSamples());
		disconnectSampleClosing = output.closing.subscribe(_ -> stop());
		pumpSamples();
	}

	private function pumpSamples():Void
	{
		var pending = sampleQueue.pending();
		if (pending == FlightDesktopAudioSamples.COMPLETE)
		{
			completeSamples();
			return;
		}
		if (pending < 0)
		{
			stop();
			return;
		}
		if (samplesEnded) return;
		final step = pitch * (1000.0 / AudioDevice.SAMPLE_RATE);
		while (pending <= SAMPLE_BLOCK)
		{
			final start = sampleRenderStart + samplesProvided * step;
			final frames = Math.ceil(Math.min(SAMPLE_BLOCK, Math.max(0, (regionEnd - start) / step)));
			final provided = frames == 0 ? 0 : sampleSource.render(sampleBuffer, frames, start, step);
			if (provided > 0 && !sampleQueue.queue(sampleBuffer, provided))
			{
				stop();
				return;
			}
			samplesProvided += provided;
			sampleOutputFrames += provided;
			pending += provided;
			if (provided < SAMPLE_BLOCK)
			{
				if (sampleSource.appendable == true)
				{
					if (pending == 0) completeSamples(currentTime);
				}
				else if (samplesProvided > 0 && get_loops() > sampleRepeatOffsets.length)
				{
					// Queue the repeat before the audio device reaches the boundary.
					sampleRepeatOffsets.push(sampleOutputFrames * 1000.0 / AudioDevice.SAMPLE_RATE);
					sampleRenderStart = regionStart;
					samplesProvided = 0;
					continue;
				}
				else
				{
					samplesEnded = true;
					sampleQueue.finish();
				}
				return;
			}
		}
	}

	private function samplePosition():Float
	{
		final played = sampleQueue.position();
		while (sampleRepeatOffsets.length > 0 && played >= sampleRepeatOffsets[0])
		{
			samplePlaybackOffset = sampleRepeatOffsets.shift();
			samplePlaybackStart = regionStart;
			if (remainingLoops > 0) remainingLoops--;
		}
		return Math.min(regionEnd, samplePlaybackStart + Math.max(0, played - samplePlaybackOffset) * pitch);
	}

	private function completeSamples(?completedAt:Float):Void
	{
		remainingLoops = Std.int(Math.max(0, remainingLoops - sampleRepeatOffsets.length));
		closeSamples();
		playing = false;
		time = completedAt ?? regionEnd;
		if (remainingLoops > 0 && regionEnd > regionStart)
		{
			remainingLoops--;
			startSamples(regionStart);
			if (playing) return;
		}
		onComplete.dispatch(this);
	}

	private function closeSamples():Void
	{
		if (sampleQueue == null) return;
		disconnectSampleUpdate();
		disconnectSampleClosing();
		disconnectSampleUpdate = null;
		disconnectSampleClosing = null;
		sampleQueue.close();
		sampleQueue = null;
		sampleRepeatOffsets.resize(0);
	}
	#end
}
