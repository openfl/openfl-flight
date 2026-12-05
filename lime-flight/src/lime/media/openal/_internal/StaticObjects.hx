package lime.media.openal._internal;

#if openfl_flight_desktop_audio_samples
import flighthost.AudioVoice;
import haxe.io.Bytes;
import haxe.io.Float32Array;
import lime.media.openal.AL;
import lime.system.CFFIPointer.ManagedHandle;

@:noCompletion
class PCMBuffer extends ManagedHandle
{
	public var references = 0;
	public var frequency = 0;
	public var channels = 1;
	public var bits = 8;
	public var bytes:Bytes;
	public var frames(get, never):Int;
	public var size(get, never):Int;
	public var duration(get, never):Float;

	private function get_size():Int return bytes == null ? 0 : bytes.length;
	private function get_frames():Int return Std.int(size / (channels * (bits >> 3)));
	private function get_duration():Float return frequency == 0 ? 0 : frames * 1000.0 / frequency;

	public function render(samples:Float32Array, count:Int, start:Float, step:Float, looping:Bool):Int
	{
		final stride = bits >> 3;
		final end = frames;
		final frameStep = step * frequency / 1000;
		final firstFrame = start * frequency / 1000;
		// The mixer reports milliseconds. A resumed frame boundary can round just below the PCM endpoint.
		final endpoint = end - end * 1e-15;
		for (output in 0...count)
		{
			var cursor = firstFrame + output * frameStep;
			if (looping) cursor %= end;
			else if (cursor >= endpoint) return output;
			final index = Std.int(cursor);
			final next = index + 1 < end ? index + 1 : (looping ? 0 : index);
			final amount = cursor - index;
			final first = index * channels * stride;
			final second = next * channels * stride;
			final left = sample(first);
			samples[2 * output] = left + (sample(second) - left) * amount;
			if (channels == 1) samples[2 * output + 1] = samples[2 * output];
			else
			{
				final right = sample(first + stride);
				samples[2 * output + 1] = right + (sample(second + stride) - right) * amount;
			}
		}
		return count;
	}

	private inline function sample(index:Int):Float
	{
		if (bits == 8) return (bytes.get(index) - 128) / 128;
		final value = bytes.getUInt16(index);
		return (value >= 0x8000 ? value - 0x10000 : value) / 32768;
	}
}

@:noCompletion
class StaticSource extends ManagedHandle
{
	public var buffer(default, null):PCMBuffer;
	public var state(default, null) = AL.INITIAL;
	public var currentTime(get, never):Float;
	public var looping(default, set) = false;
	public var gain(default, set):Float = 1;
	public var minGain(default, set):Float = 0;
	public var maxGain(default, set):Float = 1;
	public var pitch(default, null):Float = 1;
	public var position(default, set):Array<Float> = [0.0, 0.0, 0.0];
	public var direction:Array<Float> = [0.0, 0.0, 0.0];
	public var velocity:Array<Float> = [0.0, 0.0, 0.0];
	public var relative = false;
	public var referenceDistance:Float = 1;
	public var maxDistance:Float = 3.4028234663852886e38;
	public var rolloff:Float = 1;
	public var innerCone:Float = 360;
	public var outerCone:Float = 360;
	public var outerGain:Float = 0;
	private final voice = new AudioVoice();
	private var nextOffset:Float = 0;
	private var activeOffset:Float = 0;
	private var devicePaused = false;

	public function new()
	{
		super();
		voice.onComplete.subscribe(_ -> stop());
	}

	public function attach(buffer:PCMBuffer):Void
	{
		if (this.buffer == buffer) return;
		detach();
		this.buffer = buffer;
		if (buffer != null) buffer.references++;
		nextOffset = 0;
		updatePan();
	}

	public function play():Void
	{
		final offset = state == AL.PAUSED ? currentTime : nextOffset;
		nextOffset = 0;
		stopVoice(offset);
		if (buffer == null || buffer.frames == 0)
		{
			state = AL.STOPPED;
			return;
		}
		state = AL.PLAYING;
		if (!devicePaused) startVoice(offset);
	}

	public function pause():Void
	{
		if (state != AL.PLAYING) return;
		stopVoice(currentTime);
		state = AL.PAUSED;
	}

	public function stop():Void
	{
		if (state != AL.INITIAL) state = AL.STOPPED;
		nextOffset = 0;
		stopVoice(0);
	}

	public function rewind():Void
	{
		stop();
		state = AL.INITIAL;
	}

	public function seek(time:Float):Bool
	{
		if (buffer == null || time < 0 || time >= buffer.duration || !Math.isFinite(time)) return false;
		if (state == AL.PLAYING || state == AL.PAUSED)
		{
			stopVoice(time);
			if (state == AL.PLAYING && !devicePaused) startVoice(time);
		}
		else nextOffset = time;
		return true;
	}

	public function setDevicePaused(value:Bool):Void
	{
		if (value == devicePaused) return;
		devicePaused = value;
		if (state != AL.PLAYING) return;
		if (value) stopVoice(currentTime);
		else startVoice(activeOffset);
	}

	public function dispose():Void
	{
		voice.dispose();
		detach();
	}

	private function detach():Void
	{
		if (buffer == null) return;
		buffer.references--;
		buffer = null;
	}

	private function startVoice(offset:Float):Void
	{
		final selected = buffer;
		voice.currentTime = offset;
		voice.playSamples({
			duration: looping ? Math.POSITIVE_INFINITY : selected.duration,
			render: (samples, count, time, step) -> selected.render(samples, count, time, step, looping)
		}, 0, null);
		if (!voice.playing) state = AL.STOPPED;
	}

	private function stopVoice(offset:Float):Void
	{
		voice.stop();
		activeOffset = offset;
	}

	private function get_currentTime():Float
	{
		if (state != AL.PLAYING && state != AL.PAUSED) return 0;
		final time = voice.playing ? voice.currentTime : activeOffset;
		return looping ? time % buffer.duration : time;
	}

	private function set_looping(value:Bool):Bool
	{
		if (value == looping) return value;
		final offset = currentTime;
		looping = value;
		if (state == AL.PLAYING && !devicePaused)
		{
			stopVoice(offset);
			startVoice(offset);
		}
		return value;
	}

	private function set_gain(value:Float):Float
	{
		gain = value;
		updateGain();
		return value;
	}

	private function set_minGain(value:Float):Float
	{
		minGain = value;
		updateGain();
		return value;
	}

	private function set_maxGain(value:Float):Float
	{
		maxGain = value;
		updateGain();
		return value;
	}

	public function setPitch(value:Float):Void
	{
		pitch = value;
		voice.pitch = value;
	}

	private function set_position(value:Array<Float>):Array<Float>
	{
		position = value;
		updatePan();
		return value;
	}

	private function updateGain():Void
	{
		voice.gain = Math.min(maxGain, Math.max(minGain, gain));
	}

	private function updatePan():Void
	{
		voice.pan = buffer != null && buffer.channels == 1 ? position[0] : 0;
	}
}
#end
