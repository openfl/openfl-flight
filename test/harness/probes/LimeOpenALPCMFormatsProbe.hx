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

private typedef Format =
{
	final extension:String;
	final suffix:String;
	final width:Int;
	final leftAnchor:Float;
	final rightAnchor:Float;
	final values:Array<Float>;
}

class LimeOpenALPCMFormatsProbe
{
	private static inline final RATE = 44100;
	private static inline final LEADING_FRAMES = 2048;
	private static inline final PAYLOAD_FRAMES = 8192;

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		final channels = Sys.args().contains("--mono") ? 1 : 2;
		final formats:Array<Format> = [
			{extension: "AL_EXT_FLOAT32", suffix: "_FLOAT32", width: 4, leftAnchor: 0.5, rightAnchor: -0.25,
				values: [0.2, -0.30625, 0.72, -0.5, 0.125, -0.875, 0.25, -0.0625]},
			{extension: "AL_EXT_DOUBLE", suffix: "_DOUBLE_EXT", width: 8, leftAnchor: 0.5, rightAnchor: -0.25,
				values: [0.1456789012345, -0.32165498765, 0.5123456789, -0.75, 0.125, -0.625, 0.21875, -0.03125]},
			{extension: "AL_EXT_MULAW", suffix: "_MULAW_EXT", width: 1, leftAnchor: 0x9a, rightAnchor: 0x1a, values: null},
			{extension: "AL_EXT_ALAW", suffix: "_ALAW_EXT", width: 1, leftAnchor: 0xa0, rightAnchor: 0x20, values: null}
		];
		final buffers = [for (format in formats) upload(format, channels)];
		checkQueueEncoding(buffers[2], buffers[3], channels);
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
		Sys.println("PASS Lime OpenAL PCM formats, encoded offsets and queue validation");
	}

	private static function upload(format:Format, channels:Int):ALBuffer
	{
		final name = "AL_FORMAT_" + (channels == 1 ? "MONO" : "STEREO") + format.suffix;
		final token = AL.getEnumValue(name);
		check(token != 0 && AL.isExtensionPresent(format.extension.toLowerCase())
			&& AL.getString(AL.EXTENSIONS).split(" ").contains(format.extension), 'discovering $name');
		final stride = channels * format.width;
		final length = (LEADING_FRAMES + PAYLOAD_FRAMES) * stride;
		// Lime's HashLink binding reads the reference view from the start of its backing bytes.
		final offset = #if harness_capture 0 #else 5 #end;
		final pcm = Bytes.alloc(offset + length + 3);
		final valueCount = format.values == null ? 256 : format.values.length;
		final blockFrames = Std.int(PAYLOAD_FRAMES / valueCount);
		for (frame in 0...LEADING_FRAMES + PAYLOAD_FRAMES)
		{
			final at = offset + frame * stride;
			if (frame < LEADING_FRAMES)
			{
				write(pcm, at, format.width, format.leftAnchor);
				if (channels == 2) write(pcm, at + format.width, format.width, format.rightAnchor);
			}
			else
			{
				final index = Std.int((frame - LEADING_FRAMES) / blockFrames);
				write(pcm, at, format.width, format.values == null ? index : format.values[index]);
				if (channels == 2)
				{
					final right = valueCount - 1 - index;
					write(pcm, at + format.width, format.width, format.values == null ? right : format.values[right]);
				}
			}
		}
		final buffer = AL.createBuffer();
		final view = UInt8Array.fromBytes(pcm, offset, length);
		AL.bufferData(buffer, token, view, length, RATE);
		check(AL.getError() == AL.NO_ERROR && AL.getBufferi(buffer, AL.CHANNELS) == channels
			&& AL.getBufferi(buffer, AL.BITS) == format.width * 8 && AL.getBufferi(buffer, AL.SIZE) == length
			&& AL.getBufferi(buffer, AL.FREQUENCY) == RATE, 'checking encoded metadata for $name');
		if (stride > 1)
		{
			AL.bufferData(buffer, token, view, length - 1, RATE);
			check(AL.getError() == AL.INVALID_VALUE && AL.getBufferi(buffer, AL.SIZE) == length, 'rejecting an incomplete frame for $name');
		}
		checkOffsets(buffer, stride);
		return buffer;
	}

	private static function write(bytes:Bytes, index:Int, width:Int, value:Float):Void
	{
		switch (width)
		{
			case 1: bytes.set(index, Std.int(value));
			case 4: bytes.setFloat(index, value);
			case 8: bytes.setDouble(index, value);
		}
	}

	private static function checkOffsets(buffer:ALBuffer, stride:Int):Void
	{
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.sourcef(source, AL.GAIN, 0);
		AL.sourcei(source, AL.BYTE_OFFSET, 512 * stride);
		AL.sourcePlay(source);
		AL.sourcePause(source);
		final frame:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
		final offset:Int = AL.getSourcei(source, AL.BYTE_OFFSET);
		check(frame >= 512 && offset == frame * stride && AL.getError() == AL.NO_ERROR, "seeking in encoded bytes");
		AL.deleteSource(source);
	}

	private static function checkQueueEncoding(muLaw:ALBuffer, aLaw:ALBuffer, channels:Int):Void
	{
		final source = AL.createSource();
		final pcm = AL.createBuffer();
		AL.bufferData(pcm, channels == 1 ? AL.FORMAT_MONO8 : AL.FORMAT_STEREO8, new UInt8Array(32), 32, RATE);
		AL.sourceQueueBuffer(source, muLaw);
		AL.sourceQueueBuffer(source, aLaw);
		check(AL.getError() == AL.INVALID_OPERATION, "rejecting A-law in a mu-law queue");
		AL.sourceQueueBuffer(source, pcm);
		check(AL.getError() == AL.INVALID_OPERATION && AL.getSourcei(source, AL.BUFFERS_QUEUED) == 1, "rejecting unsigned PCM in a mu-law queue");
		AL.sourceQueueBuffer(source, muLaw);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.BUFFERS_QUEUED) == 2, "accepting matching encodings");
		AL.deleteSource(source);
		AL.deleteBuffer(pcm);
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
		final deadline = Timer.delay(() -> throw "OpenAL PCM format playback did not finish.", 8000);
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
		if (!condition) throw 'OpenAL PCM formats failed while checking $detail.';
	}
}
