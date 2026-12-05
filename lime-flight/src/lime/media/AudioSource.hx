package lime.media;

import flighthost.AudioVoice;
import lime.app.Event;
import lime.math.Vector4;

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

	public function new(buffer:AudioBuffer = null, offset:Int = 0, length:Null<Int> = null, loops:Int = 0)
	{
		this.buffer = buffer;
		this.offset = offset;
		duration = length == 0 ? null : length;
		voice = new AudioVoice(offset);
		voice.loops = loops;
		voice.onComplete.subscribe(_ -> onComplete.dispatch());
	}

	public function dispose():Void
	{
		if (disposed) return;
		disposed = true;
		generation++;
		activeBuffer = null;
		voice.dispose();
	}

	public function play():Void
	{
		if (disposed || buffer == null || voice.playing) return;
		final selected = buffer;
		final attempt = ++generation;
		#if openfl_flight_desktop_audio_samples
		final samples = selected.sampleSource;
		if (samples != null)
		{
			if (activeBuffer != null && activeBuffer != selected) voice.stop();
			activeBuffer = selected;
			voice.playSamples(samples, offset, duration);
			return;
		}
		#end
		selected.getClip().onComplete(clip -> {
			if (generation != attempt || selected != buffer) return;
			if (activeBuffer != null && activeBuffer != selected) voice.stop();
			activeBuffer = selected;
			voice.playClip(clip, offset, duration);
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
	}

	@:noCompletion private function get_currentTime():Int return Std.int(Math.max(0, voice.currentTime - offset));
	@:noCompletion private function set_currentTime(value:Int):Int
	{
		voice.currentTime = value + offset;
		return value;
	}

	@:noCompletion private function get_gain():Float return voice.gain;
	@:noCompletion private function set_gain(value:Float):Float return voice.gain = value;
	@:noCompletion private function get_pitch():Float return voice.pitch;
	@:noCompletion private function set_pitch(value:Float):Float return voice.pitch = value;
	@:noCompletion private function get_loops():Int return voice.loops;
	@:noCompletion private function set_loops(value:Int):Int return voice.loops = value;

	@:noCompletion private function get_length():Int
	{
		if (duration != null) return duration;
		if (buffer == null) return 0;
		#if openfl_flight_desktop_audio_samples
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
		return location;
	}

	@:noCompletion private function set_position(value:Vector4):Vector4
	{
		voice.position = {x: value.x, y: value.y, z: value.z, w: value.w};
		location.x = value.x;
		location.y = value.y;
		location.z = value.z;
		location.w = value.w;
		return location;
	}
}
