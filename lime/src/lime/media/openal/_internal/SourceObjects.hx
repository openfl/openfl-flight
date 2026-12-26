package lime.media.openal._internal;

#if openfl_flight_desktop_audio_samples
import lime._internal.flight.AudioVoice;
import haxe.io.Bytes;
import haxe.io.Float32Array;
import lime.math.Vector4;
import lime.media.openal.AL;
import lime.media.openal._internal.BFormatStereo.BFormatLayout;
import lime.media.openal._internal.BFormatStereo.BFormatScaling;
import lime.media.openal._internal.PCMChannels.DirectChannelMode;
import lime.system.CFFIPointer.ManagedHandle;
#if openfl_flight_desktop_audio_aux_echo
import lime.media.openal._internal.AuxiliaryEffects.AuxiliarySlot;
#end
#if openfl_flight_desktop_audio_filtered_sends
import lime._internal.flight.FlightDesktopAudioSamples.AudioSampleSend;

private typedef AuxiliarySendSnapshot =
{
	final slot:AuxiliarySlot;
	final gain:Float;
	final gainLF:Float;
	final gainHF:Float;
}
#end

@:noCompletion
enum abstract PCMEncoding(Int)
{
	var Unsigned8;
	var Signed16;
	var Float32;
	var Float64;
	var MuLaw;
	var ALaw;
	var Ima4;
	var MsAdpcm;

	public inline function bitDepth():Int
	{
		return switch (cast this : PCMEncoding)
		{
			case Unsigned8, MuLaw, ALaw: 8;
			case Signed16, Ima4, MsAdpcm: 16;
			case Float32: 32;
			case Float64: 64;
		}
	}

	public inline function isBlockCompressed():Bool
	{
		final encoding:PCMEncoding = cast this;
		return encoding == Ima4 || encoding == MsAdpcm;
	}

	public function uploadBlockFrames(alignment:Int):Int
	{
		return switch (cast this : PCMEncoding)
		{
			case Ima4: alignment == 0 ? 65 : (alignment - 1) % 8 == 0 ? alignment : 0;
			case MsAdpcm: alignment == 0 ? 64 : alignment % 2 == 0 ? alignment : 0;
			default: alignment == 0 ? 1 : alignment;
		}
	}

	public function uploadBlockBytes(channels:Int, blockFrames:Int):Float
	{
		final channelBytes:Float = switch (cast this : PCMEncoding)
		{
			case Ima4: 4 + ((blockFrames - 1) >> 1);
			case MsAdpcm: 7 + ((blockFrames - 2) >> 1);
			default: blockFrames * (bitDepth() / 8);
		}
		return channels * channelBytes;
	}
}

@:noCompletion
class PCMBuffer extends ManagedHandle
{
	private static inline final FLOAT32_MAX = 3.4028234663852886e38;

	public final name:Int;
	public var references = 0;
	public var frequency = 0;
	public var channelLayout = PCMChannels.Mono;
	public var channels(get, never):Int;
	public var encoding = PCMEncoding.Unsigned8;
	public var ambisonicLayout = BFormatLayout.FuMa;
	public var ambisonicScaling = BFormatScaling.FuMa;
	public var bits(get, never):Int;
	public var unpackAlignment = 0;
	public var packAlignment = 0;
	public var encodedBlockFrames = 1;
	public var encodedBlockBytes:Float = 1;
	public var loopStart = 0;
	public var loopEnd = 0;
	public var bytes:Bytes;
	public var frames(get, never):Int;
	public var size(get, never):Int;

	public function new(name:Int)
	{
		super();
		this.name = name;
	}

	private function get_size():Int return bytes == null ? 0 : bytes.length;
	private function get_frames():Int return Std.int(size / (channels * (bits >> 3)));
	private inline function get_channels():Int return channelLayout.count();
	private inline function get_bits():Int return encoding.bitDepth();

	public inline function frameOffset(byteOffset:Float):Float return Math.ffloor(byteOffset / encodedBlockBytes) * encodedBlockFrames;

	public inline function byteOffset(frameOffset:Float):Float return Math.ffloor(frameOffset / encodedBlockFrames) * encodedBlockBytes;

	public inline function canQueueWith(other:PCMBuffer):Bool
	{
		return frequency == other.frequency && channelLayout == other.channelLayout && encoding == other.encoding
			&& (!channelLayout.isBFormat() || ambisonicLayout == other.ambisonicLayout && ambisonicScaling == other.ambisonicScaling);
	}

	public function writeFrame(samples:Float32Array, output:Int, index:Int, next:PCMBuffer, nextIndex:Int, fraction:Float, gains:Array<Float>):Void
	{
		final stride = bits >> 3;
		final count = channels;
		final first = index * count * stride;
		final second = nextIndex * count * stride;
		if (gains == null)
		{
			final left = interpolatedSample(first, next, second, fraction);
			samples[2 * output] = left;
			samples[2 * output + 1] = count == 1 ? left : interpolatedSample(first + stride, next, second + stride, fraction);
			return;
		}
		var left = 0.0;
		var right = 0.0;
		for (channel in 0...count)
		{
			final offset = channel * stride;
			final value = interpolatedSample(first + offset, next, second + offset, fraction);
			left += value * gains[2 * channel];
			right += value * gains[2 * channel + 1];
		}
		samples[2 * output] = Math.max(-FLOAT32_MAX, Math.min(FLOAT32_MAX, left));
		samples[2 * output + 1] = Math.max(-FLOAT32_MAX, Math.min(FLOAT32_MAX, right));
	}

	private inline function interpolatedSample(index:Int, next:PCMBuffer, nextIndex:Int, fraction:Float):Float
	{
		final value = sample(index);
		return value + (next.sample(nextIndex) - value) * fraction;
	}

	private inline function sample(index:Int):Float
	{
		return switch (encoding)
		{
			case Unsigned8: (bytes.get(index) - 128) / 128;
			case Signed16, Ima4, MsAdpcm:
				final value = bytes.getUInt16(index);
				(value >= 0x8000 ? value - 0x10000 : value) / 32768;
			case Float32, Float64:
				final value = encoding == Float32 ? bytes.getFloat(index) : bytes.getDouble(index);
				Math.isFinite(value) ? Math.max(-FLOAT32_MAX, Math.min(FLOAT32_MAX, value)) : 0;
			case MuLaw: decodeMuLaw(bytes.get(index)) / 32768;
			case ALaw: decodeALaw(bytes.get(index)) / 32768;
		}
	}

	private static inline function decodeMuLaw(code:Int):Int
	{
		final value = code ^ 0xff;
		final exponent = (value >> 4) & 7;
		final magnitude = (((value & 0xf) << 3) + 0x84) << exponent;
		return (value & 0x80) != 0 ? 0x84 - magnitude : magnitude - 0x84;
	}

	private static inline function decodeALaw(code:Int):Int
	{
		final value = code ^ 0x55;
		final exponent = (value >> 4) & 7;
		final fraction = (value & 0xf) << 4;
		final magnitude = exponent == 0 ? fraction + 8 : (fraction + 0x108) << (exponent - 1);
		return (value & 0x80) != 0 ? magnitude : -magnitude;
	}
}

@:noCompletion
class Source extends ManagedHandle
{
	public static inline final GAIN_LIMIT = 1000.0;
	private static inline final DEFAULT_STEREO_ANGLE = 0.5235987901687622;

	public var buffer(get, never):PCMBuffer;
	public var format(get, never):PCMBuffer;
	public var type(default, null) = AL.UNDETERMINED;
	public var queued(get, never):Int;
	public var processed(get, never):Int;
	public var state(default, null) = AL.INITIAL;
	public var currentTime(get, never):Float;
	public var looping(default, set) = false;
	public var gain:Float = 1;
	public var minGain:Float = 0;
	public var maxGain:Float = 1;
	public var pitch:Float = 1;
	public final position = new Vector4();
	public final direction = new Vector4();
	public final velocity = new Vector4();
	public final forward = new Vector4(0, 0, -1);
	public final up = new Vector4(0, 1, 0);
	public var directChannels = DirectChannelMode.Disabled;
	public var stereoLeft(default, null) = DEFAULT_STEREO_ANGLE;
	public var stereoRight(default, null) = -DEFAULT_STEREO_ANGLE;
	public var relative = false;
	public var distanceModel = AL.INVERSE_DISTANCE_CLAMPED;
	public var referenceDistance:Float = 1;
	public var maxDistance:Float = 3.4028234663852886e38;
	public var rolloff:Float = 1;
	public var innerCone:Float = 360;
	public var outerCone:Float = 360;
	public var outerGain:Float = 0;
	#if openfl_flight_desktop_audio_direct_filter
	public var outerGainHF:Float = 1;
	public var airAbsorption:Float = 0;
	public var directGainHFAuto = true;
	#end
	#if openfl_flight_desktop_audio_filtered_sends
	public var auxiliaryGainAuto = true;
	public var auxiliaryGainHFAuto = true;
	#end
	private final voice = new AudioVoice();
	private final listener:Listener;
	private final displacement = new Vector4();
	private var ambisonic:BFormatStereo;
	private var stereoGains:Array<Float>;
	private var playbackGains:Array<Float>;
	private final spans:Array<{buffer:PCMBuffer, end:Float}> = [];
	private var endFrame:Float = 0;
	private var nextOffset:Null<Float>;
	private var activeOffset:Float = 0;
	private var devicePaused = false;
	private var loopingRun = false;
	#if openfl_flight_desktop_audio_direct_filter
	private var directFilter:{gain:Float, gainLF:Float, gainHF:Float};
	#end
	#if openfl_flight_desktop_audio_filtered_sends
	private final auxiliarySends:Array<AuxiliarySendSnapshot> = [];
	private final effectiveSends:Array<AudioSampleSend> = [];
	#elseif openfl_flight_desktop_audio_aux_echo
	private final auxiliarySends:Array<AuxiliarySlot> = [null, null];
	#end

	public function new(listener:Listener)
	{
		super();
		this.listener = listener;
		voice.onComplete.subscribe(_ -> stop());
	}

	public function attach(buffer:PCMBuffer):Void
	{
		if (type != AL.STREAMING && this.buffer == buffer) return;
		clearBuffers();
		type = buffer == null ? AL.UNDETERMINED : AL.STATIC;
		if (buffer != null) append(buffer);
		nextOffset = null;
		updateSpatial();
	}

	public function enqueue(buffers:Array<PCMBuffer>):Void
	{
		if (buffers.length == 0) return;
		final restart = looping && state == AL.PLAYING && !devicePaused;
		final offset = restart ? cursor() : 0;
		if (restart) stopVoice(offset);
		type = AL.STREAMING;
		for (buffer in buffers) append(buffer);
		updateSpatial();
		if (restart) startVoice(offset);
		else refresh();
	}

	public function dequeue(count:Int):Array<PCMBuffer>
	{
		final removed = spans.splice(0, count);
		if (spans.length == 0)
		{
			endFrame = 0;
			nextOffset = null;
		}
		else if (nextOffset != null && nextOffset < frameTime(startFrame())) nextOffset = null;
		return [for (span in removed) {
			span.buffer.references--;
			span.buffer;
		}];
	}

	public function refresh():Void
	{
		if (state != AL.PLAYING || devicePaused) return;
		voice.refreshSamples();
		if (!voice.playing && state == AL.PLAYING) stop();
	}

	private function append(buffer:PCMBuffer):Void
	{
		endFrame += buffer.frames;
		spans.push({buffer: buffer, end: endFrame});
		buffer.references++;
	}

	public function play():Void
	{
		final start = frameTime(startFrame());
		final offset = state == AL.PAUSED ? cursor() : nextOffset ?? start;
		nextOffset = null;
		stopVoice(offset);
		if (spans.length == 0 || endFrame <= startFrame())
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
		stopVoice(cursor());
		state = AL.PAUSED;
	}

	public function stop():Void
	{
		if (state != AL.INITIAL) state = AL.STOPPED;
		nextOffset = null;
		stopVoice(0);
	}

	public function rewind():Void
	{
		stop();
		state = AL.INITIAL;
	}

	public function seek(time:Float):Bool
	{
		final start = frameTime(startFrame());
		if (time < 0 || start + time >= frameTime(endFrame) || !Math.isFinite(time)) return false;
		time += start;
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
		if (value) stopVoice(cursor());
		else startVoice(activeOffset);
	}

	public function dispose():Void
	{
		voice.dispose();
		clearBuffers();
	}

	private function clearBuffers():Void
	{
		for (span in spans) span.buffer.references--;
		spans.resize(0);
		endFrame = 0;
	}

	private function startVoice(offset:Float):Void
	{
		final data = format;
		if (data != null) updatePlaybackGains(data);
		// A static source started at or beyond its loop end plays its remaining tail once.
		loopingRun = looping && (type != AL.STATIC || offset < frameTime(buffer.loopEnd));
		voice.currentTime = offset;
		voice.playSamples({
			duration: loopingRun || type == AL.STREAMING ? Math.POSITIVE_INFINITY : frameTime(endFrame),
			render: (samples, count, time, step) -> render(samples, count, time, step),
			appendable: type == AL.STREAMING && !loopingRun
		}, 0, null);
		if (!voice.playing) state = AL.STOPPED;
	}

	private function stopVoice(offset:Float):Void
	{
		voice.stop();
		activeOffset = offset;
		loopingRun = false;
	}

	private function get_buffer():PCMBuffer return type == AL.STATIC ? spans[0].buffer : null;

	private function get_format():PCMBuffer
	{
		for (span in spans)
			if (span.buffer.frequency > 0) return span.buffer;
		return null;
	}

	private function get_queued():Int return spans.length;

	private function get_processed():Int
	{
		if (type != AL.STREAMING || state == AL.INITIAL || looping) return 0;
		if (state == AL.STOPPED) return spans.length;
		final data = format;
		if (data == null) return spans.length;
		return spanAt(cursor() * data.frequency / 1000 + endFrame * 1e-15, 0);
	}

	private function get_currentTime():Float
	{
		if (state != AL.PLAYING && state != AL.PAUSED) return 0;
		return Math.max(0, cursor() - frameTime(startFrame()));
	}

	private function cursor():Float
	{
		final time = voice.playing ? voice.currentTime : activeOffset;
		if (!loopingRun) return time;
		final data = format;
		if (data == null) return 0;
		final staticLoop = type == AL.STATIC;
		final beginning = staticLoop ? data.loopStart : startFrame();
		final end = staticLoop ? data.loopEnd : endFrame;
		return end <= beginning ? 0 : frameTime(loopFrame(time * data.frequency / 1000, beginning, end, staticLoop));
	}

	private function frameTime(frame:Float):Float
	{
		final data = format;
		return data == null ? 0 : frame * 1000.0 / data.frequency;
	}

	private function startFrame():Float return spans.length == 0 ? endFrame : spans[0].end - spans[0].buffer.frames;

	private function spanAt(frame:Float, first:Int):Int
	{
		var last = spans.length;
		while (first < last)
		{
			final middle = first + ((last - first) >> 1);
			if (frame < spans[middle].end) last = middle;
			else first = middle + 1;
		}
		return first;
	}

	private static function wrapFrame(frame:Float, beginning:Float, length:Float):Float
	{
		final wrapped = Math.max(0, frame - beginning) % length;
		return beginning + (length - wrapped <= Math.max(frame, length) * 1e-15 ? 0 : wrapped);
	}

	private static function loopFrame(frame:Float, beginning:Float, end:Float, hasIntro:Bool):Float
	{
		if (hasIntro && frame + end * 1e-15 < end) return frame;
		return wrapFrame(frame, beginning, end - beginning);
	}

	private function render(samples:Float32Array, count:Int, start:Float, step:Float):Int
	{
		final data = format;
		final beginning = startFrame();
		if (data == null || endFrame <= beginning) return 0;
		final gains = playbackGains;
		final staticLoop = loopingRun && type == AL.STATIC;
		final loopStart = staticLoop ? data.loopStart : beginning;
		final loopEnd = staticLoop ? data.loopEnd : endFrame;
		final frameStep = step * data.frequency / 1000;
		final first = start * data.frequency / 1000;
		// Convert the mixer clock back to frames without replaying an endpoint rounded just below its boundary.
		final tolerance = endFrame * 1e-15;
		var selected = -1;
		var lower = 0.0;
		for (i in 0...count)
		{
			var frame = first + i * frameStep;
			if (loopingRun) frame = loopFrame(frame, loopStart, loopEnd, staticLoop);
			if (frame < beginning) frame = beginning;
			if (frame + tolerance >= endFrame)
			{
				if (!loopingRun) return i;
				frame = loopStart;
			}
			if (selected < 0 || frame < lower || frame >= spans[selected].end)
			{
				selected = spanAt(frame, 0);
				lower = spans[selected].end - spans[selected].buffer.frames;
			}
			final buffer = spans[selected].buffer;
			final local = frame - lower;
			final index = Std.int(local);
			var following = buffer;
			var followingIndex = index + 1;
			if (staticLoop && followingIndex == loopEnd) followingIndex = data.loopStart;
			else if (followingIndex == buffer.frames)
			{
				var next = spanAt(spans[selected].end, selected + 1);
				if (loopingRun && next == spans.length) next = spanAt(beginning, 0);
				if (next < spans.length)
				{
					following = spans[next].buffer;
					followingIndex = 0;
				}
				else followingIndex = index;
			}
			buffer.writeFrame(samples, i, index, following, followingIndex, local - index, gains);
		}
		return count;
	}

	private function set_looping(value:Bool):Bool
	{
		if (value == looping) return value;
		final offset = cursor();
		looping = value;
		if (state == AL.PLAYING && !devicePaused)
		{
			stopVoice(offset);
			startVoice(offset);
		}
		return value;
	}

	public function setStereoAngles(left:Float, right:Float):Void
	{
		if (stereoLeft == left && stereoRight == right) return;
		stereoLeft = left;
		stereoRight = right;
		stereoGains = left == DEFAULT_STEREO_ANGLE && right == -DEFAULT_STEREO_ANGLE ? null : PCMChannels.stereoAngleGains(left, right);
		updateSpatial();
	}

	public function updateSpatial():Void
	{
		if (listener.suspended) return;
		final data = format;
		final layout = data?.channelLayout;
		if (layout != PCMChannels.Mono)
		{
			final restart = data != null && updatePlaybackGains(data) && voice.playing;
			final sourceGain = volume(1);
			voice.setGainAndPan(dryGain(sourceGain), 0);
			#if openfl_flight_desktop_audio_direct_filter
			updateDirectFilter(1);
			#end
			#if openfl_flight_desktop_audio_filtered_sends
			updateAuxiliarySends(2, 1, 1, 1);
			#elseif openfl_flight_desktop_audio_aux_echo
			// The mixer averages channels. A stereo send contributes both channels at unity.
			updateAuxiliarySends(mixGain(sourceGain) * 2);
			#end
			voice.pitch = pitch;
			if (restart)
			{
				// Replace the queued samples with the new routing at the current cursor.
				final offset = cursor();
				stopVoice(offset);
				startVoice(offset);
			}
			return;
		}
		final distance = listener.directionTo(position, relative, displacement);
		final model = listener.sourceDistanceModelEnabled ? distanceModel : listener.distanceModel;
		final distanceGain = listener.attenuation(distance, referenceDistance, maxDistance, rolloff, model);
		final cone = coneAmount(distance);
		final coneGain = 1 + (outerGain - 1) * cone;
		final sourceGain = volume(distanceGain * coneGain);
		listener.mixMono(voice, dryGain(sourceGain), displacement, relative);
		#if openfl_flight_desktop_audio_direct_filter
		final coneGainHF = 1 + (outerGainHF - 1) * cone;
		final airGain = listener.airGain(distance, referenceDistance, maxDistance, rolloff, airAbsorption, model);
		updateDirectFilter(airGain * (directGainHFAuto ? coneGainHF : 1));
		#end
		#if openfl_flight_desktop_audio_filtered_sends
		updateAuxiliarySends(1, distanceGain, coneGain, airGain * (auxiliaryGainHFAuto ? coneGainHF : 1));
		#elseif openfl_flight_desktop_audio_aux_echo
		updateAuxiliarySends(mixGain(sourceGain));
		#end
		voice.pitch = pitch * listener.pitchScale(displacement, velocity, relative);
	}

	private function updatePlaybackGains(data:PCMBuffer):Bool
	{
		final layout = data.channelLayout;
		final previous = playbackGains;
		if (layout.isBFormat())
		{
			if (ambisonic == null) ambisonic = new BFormatStereo();
			playbackGains = ambisonic.gains;
			final changed = ambisonic.orient(forward, up, listener, relative, data);
			return changed || previous != playbackGains;
		}
		playbackGains = layout == PCMChannels.Stereo && directChannels == DirectChannelMode.Disabled
			? stereoGains : layout.stereoGains(directChannels);
		return previous != playbackGains;
	}

	#if openfl_flight_desktop_audio_aux_echo
	public function limitAuxiliarySends(count:Int):Void
	{
		if (auxiliarySends.length <= count) return;
		auxiliarySends.resize(count);
		updateSpatial();
	}

	#if openfl_flight_desktop_audio_filtered_sends
	public function setAuxiliarySend(index:Int, slot:AuxiliarySlot, filter:Filter):Void
	{
		if (slot != null)
		{
			auxiliarySends[index] = {
				slot: slot,
				gain: filter?.gain ?? 1,
				gainLF: filter?.gainLF ?? 1,
				gainHF: filter?.gainHF ?? 1
			};
		}
		else if (index < auxiliarySends.length)
		{
			auxiliarySends[index] = null;
			var count = auxiliarySends.length;
			while (count > 0 && auxiliarySends[count - 1] == null) count--;
			auxiliarySends.resize(count);
		}
		updateSpatial();
	}

	private function updateAuxiliarySends(channelScale:Float, distanceGain:Float, coneGain:Float, gainHF:Float):Void
	{
		var gainScale = 1.0;
		if (auxiliarySends.length > 0)
		{
			final cone = auxiliaryGainAuto ? coneGain : 1;
			final automaticGain = volume(cone);
			final manualGain = volume(distanceGain * cone);
			// Flight accepts send filter gains up to unity and a separate stream-wide multiplier.
			gainScale = Math.max(1, Math.max(mixGain(automaticGain), mixGain(manualGain)));
			for (index => send in auxiliarySends)
			{
				if (send == null)
				{
					effectiveSends[index] = null;
					continue;
				}
				final slot = send.slot.nativeSlot.handle;
				final gain = mixGain(send.slot.automatic ? automaticGain : manualGain, send.gain) / gainScale;
				final high = send.gainHF * gainHF;
				final current = effectiveSends[index];
				if (current == null || current.slot != slot || current.gain != gain || current.gainLF != send.gainLF || current.gainHF != high)
					effectiveSends[index] = {slot: slot, gain: gain, gainLF: send.gainLF, gainHF: high};
			}
		}
		effectiveSends.resize(auxiliarySends.length);
		voice.setAuxiliarySends(effectiveSends, channelScale * gainScale);
	}

	#else
	public function setAuxiliarySend(index:Int, slot:AuxiliarySlot):Void
	{
		auxiliarySends[index] = slot;
		updateSpatial();
	}

	private function updateAuxiliarySends(gain:Float):Void
	{
		final first = auxiliarySends[0]?.nativeSlot.handle ?? 0;
		final second = auxiliarySends[1]?.nativeSlot.handle ?? 0;
		voice.setAuxiliarySends(first, second, gain);
	}
	#end
	#end

	#if openfl_flight_desktop_audio_direct_filter
	public function setDirectFilter(filter:Filter):Void
	{
		directFilter = filter == null ? null : {gain: filter.gain, gainLF: filter.gainLF, gainHF: filter.gainHF};
		updateSpatial();
	}

	private function updateDirectFilter(gainHF:Float):Void
	{
		voice.setDirectFilter(1, directFilter?.gainLF ?? 1, (directFilter?.gainHF ?? 1) * gainHF);
	}
	#end

	private function coneAmount(distance:Float):Float
	{
		final facing = direction.length;
		if (distance == 0 || facing == 0 || (innerCone >= 360 && outerCone >= 360)) return 0;
		final cosine = Math.max(-1, Math.min(1, -direction.dotProduct(displacement) / facing));
		final angle = Math.acos(cosine) * 180 / Math.PI;
		final inner = innerCone * 0.5;
		final outer = outerCone * 0.5;
		if (angle <= inner) return 0;
		if (angle >= outer) return 1;
		return (angle - inner) / (outer - inner);
	}

	private function volume(attenuation:Float):Float
	{
		return Math.min(maxGain, Math.max(minGain, attenuation == 0 ? 0 : gain * attenuation));
	}

	private inline function dryGain(sourceGain:Float):Float
	{
		return mixGain(sourceGain #if openfl_flight_desktop_audio_direct_filter, directFilter?.gain ?? 1 #end);
	}

	private inline function mixGain(sourceGain:Float, filterGain:Float = 1):Float
	{
		// Apply the limit after listener and filter gain, before speaker routing.
		return sourceGain == 0 || listener.gain == 0 || filterGain == 0 ? 0 : Math.min(GAIN_LIMIT, sourceGain * listener.gain * filterGain);
	}
}
#end
