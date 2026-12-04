package flighthost;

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

/** Transport and live controls for one decoded Flight audio channel. Times are in milliseconds. **/
@:noCompletion
class AudioVoice
{
	public final onComplete = new HostSignal<AudioVoice>();
	public var currentTime(get, set):Float;
	public var gain(default, set):Float = 1;
	public var pan(default, set):Float = 0;
	public var pitch(default, set):Float = 1;

	private var time:Float;
	private final repeatFrom:Float;
	private var playing = false;
	private var disposed = false;
	#if (openfl_flight_desktop_audio || (js && flight_esm))
	private var channel:AudioChannel;
	#end
	#if (js && flight_esm)
	private var disconnectComplete:Void->Void;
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

	public function play():Void
	{
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel == null || playing) return;
		Media.resumeAudioChannel(cast channel);
		playing = Media.isAudioChannelPlaying(cast channel);
		#end
	}

	public function pause():Void
	{
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel == null || !playing) return;
		playing = false;
		Media.pauseAudioChannel(cast channel);
		#end
	}

	public function stop():Void
	{
		playing = false;
		time = 0;
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel != null) Media.stopAudioChannel(cast channel);
		#end
	}

	public function dispose():Void
	{
		if (disposed) return;
		disposed = true;
		playing = false;
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		releaseChannel();
		#end
		onComplete.clear();
	}

	public function poll():Void
	{
		#if openfl_flight_desktop_audio
		if (playing && !Media.isAudioChannelPlaying(cast channel)) complete();
		#end
	}

	private function complete():Void
	{
		if (!playing) return;
		playing = false;
		onComplete.dispatch(this);
	}

	private function get_currentTime():Float
	{
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel != null) return Media.getAudioChannelCurrentTime(cast channel);
		#end
		return time;
	}

	private function set_currentTime(value:Float):Float
	{
		time = value;
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel != null)
		{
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

	#if openfl_flight_desktop_audio
	private function applyRepeatRegion():Void
	{
		Media.setAudioChannelLoopRegion(cast channel, repeatFrom, Media.getAudioChannelDuration(cast channel));
	}
	#end

	private function set_gain(value:Float):Float
	{
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel != null) Media.setAudioChannelGain(cast channel, value);
		#end
		return gain = value;
	}

	private function set_pan(value:Float):Float
	{
		value = Math.max(-1, Math.min(1, value));
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel != null) Media.setAudioChannelPan(cast channel, value);
		#end
		return pan = value;
	}

	private function set_pitch(value:Float):Float
	{
		if (!Math.isFinite(value) || value <= 0) return pitch;
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (channel != null) Media.setAudioChannelPlaybackRate(cast channel, value);
		#end
		return pitch = value;
	}
}
