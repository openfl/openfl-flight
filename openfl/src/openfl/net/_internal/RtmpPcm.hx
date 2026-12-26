package openfl.net._internal;

#if openfl_flight_desktop_audio_samples
import lime._internal.flight.AudioVoice;
import lime._internal.flight.AudioVoice.AudioSampleSource;
import haxe.io.Float32Array;
import openfl.utils.ByteArray;

private typedef PcmPacket =
{
	final data:ByteArray;
	final frames:Int;
	final channels:Int;
	final bits:Int;
	final rate:Float;
}

/** Queues FLV linear PCM packets for the desktop sample mixer. **/
@:noCompletion
class RtmpPcm
{
	private static inline final MAX_BUFFER_MS = 2000.0;
	private final voice = new AudioVoice();
	private final packets:Array<PcmPacket> = [];
	private final source:AudioSampleSource;
	private var position = 0.0;
	private var queuedMilliseconds = 0.0;

	public function new()
	{
		source = {duration: Math.POSITIVE_INFINITY, render: render, appendable: true};
	}

	public function append(data:ByteArray):Void
	{
		if (data.length <= 1) return;
		final header = data[0];
		final codec = header >> 4;
		if (codec != 3 && codec != 0) return;
		final channels = (header & 1) + 1;
		final bits = (header & 2) == 0 ? 8 : 16;
		final rate = 5512.5 * (1 << ((header >> 2) & 3));
		final frames = Std.int((data.length - 1) / (channels * (bits >> 3)));
		final duration = frames * 1000.0 / rate;
		if (frames == 0 || duration > MAX_BUFFER_MS - queuedMilliseconds) return;
		packets.push({data: data, frames: frames, channels: channels, bits: bits, rate: rate});
		queuedMilliseconds += duration;
		if (!voice.playing) voice.playSamples(source, 0, null);
		else voice.refreshSamples();
	}

	public function transform(volume:Float, pan:Float):Void
	{
		voice.gain = volume;
		voice.pan = pan;
	}

	public function close():Void
	{
		voice.dispose();
		packets.resize(0);
		queuedMilliseconds = 0;
	}

	private function render(output:Float32Array, frames:Int, start:Float, step:Float):Int
	{
		var written = 0;
		while (written < frames && packets.length > 0)
		{
			final packet = packets[0];
			final frame = Std.int(position);
			if (frame >= packet.frames)
			{
				packets.shift();
				queuedMilliseconds -= packet.frames * 1000.0 / packet.rate;
				position = packets.length == 0 ? 0 : (position - packet.frames) * packets[0].rate / packet.rate;
				continue;
			}
			final left = frame * packet.channels;
			output[written * 2] = sample(packet, left);
			output[written * 2 + 1] = sample(packet, left + packet.channels - 1);
			written++;
			position += step * packet.rate / 1000.0;
		}
		return written;
	}

	private static inline function sample(packet:PcmPacket, index:Int):Float
	{
		if (packet.bits == 8) return (packet.data[index + 1] - 128) / 128.0;
		final offset = 1 + index * 2;
		final bits = packet.data[offset] | (packet.data[offset + 1] << 8);
		return ((bits << 16) >> 16) / 32768.0;
	}
}
#end
