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

private typedef Layout =
{
	final name:String;
	final channels:Int;
}

private typedef Encoding =
{
	final suffix:String;
	final width:Int;
}

class LimeOpenALMultichannelProbe
{
	private static inline final RATE = 44100;
	private static inline final BLOCK_FRAMES = 512;

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		final advertised = AL.getString(AL.EXTENSIONS).split(" ");
		for (extension in ["AL_EXT_MCFORMATS", "AL_EXT_MULAW_MCFORMATS", "AL_LOKI_quadriphonic"])
		{
			check(advertised.contains(extension) && AL.isExtensionPresent(extension.toLowerCase()), "discovering " + extension);
		}
		check(AL.getEnumValue("AL_FORMAT_MONO_MULAW") == 0x10014 && AL.getEnumValue("AL_FORMAT_STEREO_MULAW") == 0x10015,
			"discovering the multichannel mu-law aliases");
		final layouts:Array<Layout> = [
			{name: "REAR", channels: 2}, {name: "QUAD", channels: 4}, {name: "51CHN", channels: 6},
			{name: "61CHN", channels: 7}, {name: "71CHN", channels: 8}
		];
		final encodings:Array<Encoding> = [
			{suffix: "8", width: 1}, {suffix: "16", width: 2}, {suffix: "32", width: 4}, {suffix: "_MULAW", width: 1}
		];
		final buffers = [for (layout in layouts) for (encoding in encodings) upload(layout, encoding)];
		checkQueues(buffers[1], buffers[4], buffers[5], layouts[1]);
		final finish = () -> {
			AL.deleteBuffers(buffers);
			check(AL.getError() == AL.NO_ERROR, "releasing buffers");
			AudioManager.shutdown();
		};
		#if harness_capture
		for (index => buffer in buffers)
		{
			final source = play(buffer, index);
			final deadline = Timer.stamp() + 4;
			while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
			{
				check(Timer.stamp() < deadline, "finishing reference playback");
				Sys.sleep(0.005);
			}
			AL.deleteSource(source);
			Sys.sleep(0.14);
		}
		finish();
		#else
		playAll(buffers, () -> {
			finish();
			window.close();
		});
		check(app.exec() == 0, "running the shared host");
		#end
		Sys.println("PASS Lime OpenAL multichannel formats, layout queues and encoded offsets");
	}

	private static function upload(layout:Layout, encoding:Encoding, legacy:Bool = false):ALBuffer
	{
		final name = "AL_FORMAT_" + layout.name + encoding.suffix + (legacy ? "_LOKI" : "");
		final token = AL.getEnumValue(name);
		check(token != 0, "discovering " + name);
		final stride = layout.channels * encoding.width;
		final length = (layout.channels + 2) * BLOCK_FRAMES * stride;
		// The guarded Lime HashLink binding reads from the start of the backing bytes.
		final offset = #if harness_capture 0 #else 5 #end;
		final pcm = Bytes.alloc(offset + length);
		for (block in 0...layout.channels + 2)
		{
			final anchor = block == 0 || block == layout.channels + 1;
			for (frame in 0...BLOCK_FRAMES)
			for (channel in 0...layout.channels)
			{
				final position = offset + (block * BLOCK_FRAMES + frame) * stride + channel * encoding.width;
				final level = anchor ? 1 : block == channel + 1 ? 2 : 0;
				writeSample(pcm, position, encoding, level);
			}
		}
		final buffer = AL.createBuffer();
		final view = UInt8Array.fromBytes(pcm, offset, length);
		AL.bufferData(buffer, token, view, view.length, RATE);
		check(AL.getError() == AL.NO_ERROR && AL.getBufferi(buffer, AL.CHANNELS) == layout.channels
			&& AL.getBufferi(buffer, AL.SIZE) == length && AL.getBufferi(buffer, AL.BITS) == encoding.width * 8
			&& AL.getBufferi(buffer, AL.FREQUENCY) == RATE, "reading metadata for " + name);
		AL.bufferData(buffer, token, view, view.length - 1, RATE);
		check(AL.getError() == AL.INVALID_VALUE && AL.getBufferi(buffer, AL.SIZE) == length, "rejecting incomplete multichannel frames");
		checkOffsets(buffer, stride);
		return buffer;
	}

	private static function writeSample(pcm:Bytes, position:Int, encoding:Encoding, level:Int):Void
	{
		switch (encoding.suffix)
		{
			case "8": pcm.set(position, 128 + level * 16);
			case "16": pcm.setUInt16(position, level * 4096);
			case "32": pcm.setFloat(position, level / 8);
			case "_MULAW": pcm.set(position, level == 0 ? 0xff : level == 1 ? 0xaf : 0x9f);
		}
	}

	private static function checkOffsets(buffer:ALBuffer, stride:Int):Void
	{
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.sourcef(source, AL.GAIN, 0);
		AL.sourcePlay(source);
		AL.sourcePause(source);
		AL.sourcei(source, AL.BYTE_OFFSET, stride * 13);
		check(AL.getSourcei(source, AL.SAMPLE_OFFSET) == 13 && AL.getSourcei(source, AL.BYTE_OFFSET) == stride * 13
			&& AL.getError() == AL.NO_ERROR, "seeking in encoded multichannel frames");
		AL.deleteSource(source);
	}

	private static function checkQueues(rear:ALBuffer, quad8:ALBuffer, quad16:ALBuffer, quad:Layout):Void
	{
		final stereo = AL.createBuffer();
		AL.bufferData(stereo, AL.FORMAT_STEREO16, new UInt8Array(16), 16, RATE);
		var source = AL.createSource();
		AL.sourceQueueBuffer(source, rear);
		AL.sourceQueueBuffer(source, stereo);
		check(AL.getError() == AL.INVALID_OPERATION && AL.getSourcei(source, AL.BUFFERS_QUEUED) == 1,
			"rejecting front stereo in a two-channel rear queue");
		AL.deleteSource(source);
		AL.deleteBuffer(stereo);

		final alias8 = upload(quad, {suffix: "8", width: 1}, true);
		final alias16 = upload(quad, {suffix: "16", width: 2}, true);
		for (pair in [[quad8, alias8], [quad16, alias16]])
		{
			source = AL.createSource();
			AL.sourceQueueBuffers(source, 2, pair);
			check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.BUFFERS_QUEUED) == 2, "queuing canonical and legacy quad aliases");
			AL.deleteSource(source);
		}
		AL.deleteBuffers([alias8, alias16]);
	}

	private static function play(buffer:ALBuffer, index:Int):ALSource
	{
		final source = AL.createSource();
		if (index % 2 == 0) AL.sourcei(source, AL.BUFFER, buffer);
		else AL.sourceQueueBuffer(source, buffer);
		AL.source3f(source, AL.POSITION, 40, 0, 4);
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "starting playback");
		return source;
	}

	#if !harness_capture
	private static function playAll(buffers:Array<ALBuffer>, done:Void->Void):Void
	{
		final deadline = Timer.delay(() -> throw "OpenAL multichannel playback did not finish.", 12000);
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
				next = Timer.stamp() + 0.14;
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
			source = play(buffers[index], index);
			index++;
		};
	}
	#end

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Lime OpenAL multichannel playback failed while checking $detail.';
	}
}
