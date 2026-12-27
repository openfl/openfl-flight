import haxe.Timer;
import haxe.io.Bytes;
import lime.media.AudioManager;
import lime.media.openal.AL;
import lime.media.openal.ALBuffer;
import lime.media.openal.ALSource;
import lime.utils.UInt8Array;
#if !harness_capture
import openfl.display.Application;
#end

private typedef BlockFormat =
{
	final name:String;
	final extension:String;
	final ima:Bool;
	final frames:Int;
	final alignment:Int;
}

class LimeOpenALADPCMProbe
{
	private static inline final RATE = 44100;
	private static final NIBBLES = [0, 9, 2, 11, 4, 13, 6, 7, 8, 1, 10, 3, 12, 5, 14, 15];
	private static var unpack:Int;
	private static var pack:Int;

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		unpack = AL.getEnumValue("AL_UNPACK_BLOCK_ALIGNMENT_SOFT");
		pack = AL.getEnumValue("AL_PACK_BLOCK_ALIGNMENT_SOFT");
		check(unpack == 0x200c && pack == 0x200d && AL.isExtensionPresent("AL_SOFT_block_alignment"), "discovering block alignment");
		final channels = Sys.args().contains("--mono") ? 1 : 2;
		final formats:Array<BlockFormat> = [
			{name: "IMA4", extension: "AL_EXT_IMA4", ima: true, frames: 65, alignment: 0},
			{name: "IMA4", extension: "AL_EXT_IMA4", ima: true, frames: 17, alignment: 17},
			{name: "MSADPCM_SOFT", extension: "AL_SOFT_MSADPCM", ima: false, frames: 64, alignment: 0},
			{name: "MSADPCM_SOFT", extension: "AL_SOFT_MSADPCM", ima: false, frames: 16, alignment: 16}
		];
		final buffers = [for (format in formats) upload(format, channels)];
		checkQueue(buffers[0], buffers[1], buffers[2], formats[0], formats[1], channels);
		checkQueue(buffers[2], buffers[3], buffers[0], formats[2], formats[3], channels);
		checkPCMAlignment(channels);
		final finish = () -> {
			AL.deleteBuffers(buffers);
			check(AL.getError() == AL.NO_ERROR, "releasing buffers");
			AudioManager.shutdown();
		};
		#if harness_capture
		for (index => buffer in buffers)
		{
			final source = startPlayback(buffer, index);
			final deadline = Timer.stamp() + 4;
			while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
			{
				check(Timer.stamp() < deadline, "finishing reference playback");
				Sys.sleep(0.01);
			}
			AL.deleteSource(source);
			Sys.sleep(0.17);
		}
		finish();
		#else
		playFormats(buffers, () -> {
			finish();
			window.close();
		});
		check(app.exec() == 0, "running the shared host");
		#end
		Sys.println("PASS Lime OpenAL ADPCM formats, block alignment and offsets");
	}

	private static function upload(format:BlockFormat, channels:Int):ALBuffer
	{
		final token = AL.getEnumValue("AL_FORMAT_" + (channels == 1 ? "MONO_" : "STEREO_") + format.name);
		check(token != 0 && AL.isExtensionPresent(format.extension)
			&& AL.getString(AL.EXTENSIONS).split(" ").contains(format.extension), "discovering " + format.name);
		final stride = blockBytes(format, channels);
		final leadingBlocks = Math.ceil(4096 / format.frames);
		final blocks = leadingBlocks + Math.ceil(8192 / format.frames);
		// The guarded Lime HashLink binding reads from the start of the backing bytes.
		final offset = #if harness_capture 0 #else 5 #end;
		final pcm = Bytes.alloc(offset + stride * blocks);
		for (block in 0...blocks)
		{
			final start = offset + block * stride;
			final leading = block < leadingBlocks;
			final variant = (block - leadingBlocks) & 1;
			for (channel in 0...channels)
			{
				final sample = leading ? (channel == 0 ? 8192 : -6144) : (variant == channel ? 1600 : -2700);
				if (format.ima)
				{
					pcm.setUInt16(start + channel * 4, sample);
					pcm.setUInt16(start + channel * 4 + 2, leading ? 0 : 16 + variant * 12 + channel * 5);
				}
				else
				{
					pcm.set(start + channel, leading ? 0 : 1 + variant * 2 + channel * 3);
					pcm.setUInt16(start + channels + channel * 2, leading ? 32 : 64 + variant * 8 + channel * 18);
					pcm.setUInt16(start + channels * 3 + channel * 2, sample);
					pcm.setUInt16(start + channels * 5 + channel * 2, leading ? sample : sample - 17);
				}
			}
			if (!leading) writeCodes(pcm, start, format, channels, variant);
		}
		final buffer = AL.createBuffer();
		AL.bufferiv(buffer, unpack, [format.alignment]);
		AL.bufferi(buffer, pack, 5);
		check(AL.getBufferi(buffer, unpack) == format.alignment && AL.getBufferiv(buffer, pack)[0] == 5
			&& AL.getError() == AL.NO_ERROR, "reading pack and unpack alignment");
		final data = UInt8Array.fromBytes(pcm, offset, stride * blocks);
		AL.bufferData(buffer, token, data, data.length, RATE);
		final bytes = blocks * format.frames * channels * 2;
		check(AL.getError() == AL.NO_ERROR && AL.getBufferi(buffer, AL.SIZE) == bytes && AL.getBufferi(buffer, AL.BITS) == 16
			&& AL.getBufferi(buffer, AL.CHANNELS) == channels && AL.getBufferi(buffer, AL.FREQUENCY) == RATE, "reading decoded buffer metadata");
		final loopPoints = AL.getBufferiv(buffer, AL.getEnumValue("AL_LOOP_POINTS_SOFT"), 2);
		check(loopPoints[0] == 0 && loopPoints[1] == blocks * format.frames && AL.getError() == AL.NO_ERROR, "loop points count decoded frames");
		AL.bufferData(buffer, token, data, data.length - 1, RATE);
		check(AL.getError() == AL.INVALID_VALUE && AL.getBufferi(buffer, AL.SIZE) == bytes, "rejecting an incomplete compressed block");
		AL.bufferi(buffer, unpack, format.frames + 1);
		AL.bufferData(buffer, token, data, data.length, RATE);
		check(AL.getError() == AL.INVALID_VALUE && AL.getBufferi(buffer, AL.SIZE) == bytes, "rejecting an incompatible block size");
		AL.bufferi(buffer, unpack, -1);
		check(AL.getError() == AL.INVALID_VALUE && AL.getBufferi(buffer, unpack) == format.frames + 1, "preserving alignment after an invalid setter");
		AL.bufferi(buffer, unpack, format.alignment);
		checkOffsets(buffer, format.frames, stride);
		return buffer;
	}

	private static function blockBytes(format:BlockFormat, channels:Int):Int
	{
		return channels * (format.ima ? 4 + ((format.frames - 1) >> 1) : 7 + ((format.frames - 2) >> 1));
	}

	private static function writeCodes(bytes:Bytes, start:Int, format:BlockFormat, channels:Int, variant:Int):Void
	{
		if (format.ima)
		{
			for (group in 0...((format.frames - 1) >> 3))
			for (channel in 0...channels)
			for (index in 0...4)
			{
				final shift = (group * 4 + index) * 2 + variant + channel * 3;
				final packed = NIBBLES[shift & 15] | (NIBBLES[(shift + 1) & 15] << 4);
				bytes.set(start + (channels + group * channels + channel) * 4 + index, packed);
			}
		}
		else
		{
			final byteCount = (format.frames - 2) * channels >> 1;
			for (index in 0...byteCount)
			{
				final high = msCode(index * 2, channels, variant);
				final low = msCode(index * 2 + 1, channels, variant);
				bytes.set(start + channels * 7 + index, (high << 4) | low);
			}
		}
	}

	private static function msCode(nibble:Int, channels:Int, variant:Int):Int
	{
		final frame = Std.int(nibble / channels);
		final channel = nibble % channels;
		return NIBBLES[(frame + variant * 3 + channel * 5) & 15];
	}

	private static function checkOffsets(buffer:ALBuffer, frames:Int, stride:Int):Void
	{
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.sourcef(source, AL.GAIN, 0);
		AL.sourcePlay(source);
		AL.sourcePause(source);
		AL.sourcei(source, AL.SAMPLE_OFFSET, frames * 2 - 1);
		check(AL.getSourcei(source, AL.BYTE_OFFSET) == stride, "rounding a frame down to its compressed block");
		AL.sourcei(source, AL.BYTE_OFFSET, stride * 2 + 1);
		check(AL.getSourcei(source, AL.SAMPLE_OFFSET) == frames * 2 && AL.getError() == AL.NO_ERROR, "seeking to a compressed block");
		AL.deleteSource(source);
	}

	private static function checkQueue(first:ALBuffer, second:ALBuffer, other:ALBuffer, defaultFormat:BlockFormat, customFormat:BlockFormat,
			channels:Int):Void
	{
		final source = AL.createSource();
		AL.sourceQueueBuffers(source, 2, [first, second]);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.BUFFERS_QUEUED) == 2, "queuing different alignments of one codec");
		AL.sourceQueueBuffer(source, other);
		check(AL.getError() == AL.INVALID_OPERATION && AL.getSourcei(source, AL.BUFFERS_QUEUED) == 2, "rejecting another codec in the queue");
		final frames = Std.int(AL.getBufferi(first, AL.SIZE) / (channels * 2));
		AL.sourcef(source, AL.GAIN, 0);
		AL.sourcePlay(source);
		AL.sourcePause(source);
		AL.sourcei(source, AL.SAMPLE_OFFSET, frames + customFormat.frames);
		final expected = Std.int(frames / defaultFormat.frames) * blockBytes(defaultFormat, channels);
		check(AL.getSourcei(source, AL.BYTE_OFFSET) == expected && AL.getError() == AL.NO_ERROR, "reading queue offsets in the first buffer alignment");
		AL.deleteSource(source);
	}

	private static function checkPCMAlignment(channels:Int):Void
	{
		final buffer = AL.createBuffer();
		final format = channels == 1 ? AL.FORMAT_MONO8 : AL.FORMAT_STEREO8;
		final data = new UInt8Array(24);
		AL.bufferi(buffer, unpack, 3);
		AL.bufferData(buffer, format, data, 12, RATE);
		check(AL.getError() == AL.NO_ERROR && AL.getBufferi(buffer, AL.SIZE) == 12, "accepting whole blocks of uncompressed data");
		AL.bufferData(buffer, format, data, 16, RATE);
		check(AL.getError() == AL.INVALID_VALUE && AL.getBufferi(buffer, AL.SIZE) == 12, "enforcing unpack alignment for uncompressed data");
		AL.deleteBuffer(buffer);
	}

	private static function startPlayback(buffer:ALBuffer, index:Int):ALSource
	{
		final source = AL.createSource();
		if (index % 2 == 0) AL.sourcei(source, AL.BUFFER, buffer);
		else AL.sourceQueueBuffer(source, buffer);
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "starting playback");
		return source;
	}

	#if !harness_capture
	private static function playFormats(buffers:Array<ALBuffer>, done:Void->Void):Void
	{
		final deadline = Timer.delay(() -> throw "OpenAL ADPCM playback did not finish.", 8000);
		var index = 0;
		var source:ALSource = null;
		var next = 0.0;
		final timer = new Timer(10);
		timer.run = () -> {
			if (source != null)
			{
				if (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING) return;
				AL.deleteSource(source);
				source = null;
				next = Timer.stamp() + 0.17;
				return;
			}
			if (Timer.stamp() < next) return;
			if (index == buffers.length)
			{
				timer.stop();
				deadline.stop();
				done();
				return;
			}
			source = startPlayback(buffers[index], index);
			index++;
		};
	}
	#end

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Lime OpenAL ADPCM failed while checking $detail.';
	}
}
