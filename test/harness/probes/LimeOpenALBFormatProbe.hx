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

private typedef Scene =
{
	final channels:Int;
	final suffix:String;
	final width:Int;
	final forwardUp:Array<Int>;
	final listenerForwardUp:Array<Int>;
	final relative:Bool;
	final live:Bool;
}

class LimeOpenALBFormatProbe
{
	private static inline final RATE = 44100;
	private static inline final BLOCK_FRAMES = 1024;
	private static final DEFAULT_ORIENTATION = [0, 0, -1, 0, 1, 0];
	private static final YAW = [1, 0, 0, 0, 1, 0];
	private static final PITCH = [0, 1, 0, 0, 0, 1];

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow({width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		final extensions = AL.getString(AL.EXTENSIONS).split(" ");
		for (extension in ["AL_EXT_BFORMAT", "AL_EXT_MULAW_BFORMAT"])
		{
			check(extensions.contains(extension) && AL.isExtensionPresent(extension.toLowerCase()), "discovering " + extension);
		}
		final scenes:Array<Scene> = [];
		for (channels in [3, 4])
		{
			scenes.push(scene(channels, "_8", 1));
			scenes.push(scene(channels, "_16", 2));
			scenes.push(scene(channels));
			scenes.push(scene(channels, "_MULAW", 1));
		}
		scenes.push(scene(4, "_FLOAT32", 4, YAW));
		scenes.push(scene(4, "_FLOAT32", 4, DEFAULT_ORIENTATION, YAW));
		scenes.push(scene(4, "_FLOAT32", 4, YAW, YAW));
		scenes.push(scene(4, "_FLOAT32", 4, DEFAULT_ORIENTATION, YAW, true));
		scenes.push(scene(4, "_FLOAT32", 4, PITCH));
		scenes.push(scene(4, "_FLOAT32", 4, DEFAULT_ORIENTATION, PITCH));
		scenes.push(scene(4, "_FLOAT32", 4, [2, 0, 0, 1, 4, 0]));
		scenes.push(scene(4, "_FLOAT32", 4, DEFAULT_ORIENTATION, DEFAULT_ORIENTATION, false, true));
		final buffers = [for (entry in scenes) upload(entry)];
		checkQueues(buffers[5]);
		checkOrientationProperties();
		final finish = () -> {
			AL.deleteBuffers(buffers);
			check(AL.getError() == AL.NO_ERROR, "releasing buffers");
			AudioManager.shutdown();
		};
		#if harness_capture
		for (index => entry in scenes)
		{
			final source = startPlayback(entry, buffers[index], index);
			final deadline = Timer.stamp() + 4;
			var rotation = 0;
			while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
			{
				check(Timer.stamp() < deadline, "finishing reference playback");
				if (entry.live) rotation = rotate(source, rotation);
				Sys.sleep(0.005);
			}
			check(!entry.live || rotation == 2, "applying both live rotations");
			AL.deleteSource(source);
			Sys.sleep(0.15);
		}
		finish();
		#else
		playAll(scenes, buffers, () -> {
			finish();
			window.close();
		});
		check(app.exec() == 0, "running the shared host");
		#end
		Sys.println("PASS Lime OpenAL B-format metadata, orientation and queue layout");
	}

	private static function scene(channels:Int, suffix:String = "_FLOAT32", width:Int = 4, ?source:Array<Int>, ?listener:Array<Int>,
			relative:Bool = false, live:Bool = false):Scene
	{
		return {
			channels: channels, suffix: suffix, width: width, forwardUp: source ?? DEFAULT_ORIENTATION,
			listenerForwardUp: listener ?? DEFAULT_ORIENTATION, relative: relative, live: live
		};
	}

	private static function upload(entry:Scene):ALBuffer
	{
		final name = "AL_FORMAT_BFORMAT" + (entry.channels == 3 ? "2D" : "3D") + entry.suffix;
		final token = AL.getEnumValue(name);
		check(token != 0, "discovering " + name);
		final stride = entry.channels * entry.width;
		final frames = entry.live ? 32768 : (entry.channels + 1) * BLOCK_FRAMES;
		// The guarded Lime HashLink binding reads from the start of the backing bytes.
		final offset = #if harness_capture 0 #else 5 #end;
		final pcm = Bytes.alloc(offset + frames * stride);
		for (frame in 0...frames)
		{
			final channel = entry.live ? 1 : Std.int(frame / BLOCK_FRAMES) % entry.channels;
			for (input in 0...entry.channels)
			{
				final position = offset + frame * stride + input * entry.width;
				final active = input == channel;
				switch (entry.suffix)
				{
					case "_8": pcm.set(position, active ? 160 : 128);
					case "_16": pcm.setUInt16(position, active ? 8192 : 0);
					case "_FLOAT32": pcm.setFloat(position, active ? 0.25 : 0);
					case "_MULAW": pcm.set(position, active ? 0x9f : 0xff);
				}
			}
		}
		final buffer = AL.createBuffer();
		final data = UInt8Array.fromBytes(pcm, offset, frames * stride);
		AL.bufferData(buffer, token, data, data.length, RATE);
		check(AL.getBufferi(buffer, AL.CHANNELS) == entry.channels && AL.getBufferi(buffer, AL.SIZE) == data.length
			&& AL.getBufferi(buffer, AL.BITS) == entry.width * 8 && AL.getError() == AL.NO_ERROR, "reading metadata for " + name);
		AL.bufferData(buffer, token, data, data.length - 1, RATE);
		check(AL.getError() == AL.INVALID_VALUE && AL.getBufferi(buffer, AL.SIZE) == data.length, "rejecting incomplete B-format frames");
		return buffer;
	}

	private static function checkQueues(ambisonic:ALBuffer):Void
	{
		final quad = AL.createBuffer();
		AL.bufferData(quad, AL.getEnumValue("AL_FORMAT_QUAD16"), new UInt8Array(32), 32, RATE);
		final source = AL.createSource();
		AL.sourceQueueBuffer(source, ambisonic);
		AL.sourceQueueBuffer(source, quad);
		check(AL.getError() == AL.INVALID_OPERATION && AL.getSourcei(source, AL.BUFFERS_QUEUED) == 1, "rejecting quad in a four-channel B-format queue");
		AL.deleteSource(source);
		AL.deleteBuffer(quad);
	}

	private static function checkOrientationProperties():Void
	{
		final source = AL.createSource();
		check(AL.getSourcefv(source, AL.ORIENTATION, 6).join(",") == DEFAULT_ORIENTATION.join(","), "default source orientation");
		AL.sourceiv(source, AL.ORIENTATION, YAW);
		check(AL.getSourceiv(source, AL.ORIENTATION, 6).join(",") == YAW.join(",") && AL.getError() == AL.NO_ERROR, "integer source orientation");
		#if !harness_capture
		AL.sourcefv(source, AL.ORIENTATION, [0, 0, 1]);
		check(AL.getError() == AL.INVALID_VALUE && AL.getSourceiv(source, AL.ORIENTATION, 6).join(",") == YAW.join(","),
			"rejecting a short orientation without changing it");
		AL.sourcefv(source, AL.ORIENTATION, [1, 0, 0, 0, Math.NaN, 0]);
		check(AL.getError() == AL.INVALID_VALUE && AL.getSourceiv(source, AL.ORIENTATION, 6).join(",") == YAW.join(","),
			"rejecting a non-finite orientation without changing it");
		#end
		AL.deleteSource(source);
	}

	private static function startPlayback(entry:Scene, buffer:ALBuffer, index:Int):ALSource
	{
		final source = AL.createSource();
		if (index % 2 == 0) AL.sourcei(source, AL.BUFFER, buffer);
		else AL.sourceQueueBuffer(source, buffer);
		AL.sourcei(source, AL.SOURCE_RELATIVE, entry.relative ? AL.TRUE : AL.FALSE);
		if (!entry.relative) AL.source3f(source, AL.POSITION, 40, 0, 4);
		AL.sourcefv(source, AL.ORIENTATION, floats(entry.forwardUp));
		AL.listenerfv(AL.ORIENTATION, floats(entry.listenerForwardUp));
		check(AL.getSourcefv(source, AL.ORIENTATION, 6).join(",") == entry.forwardUp.join(","), "preserving source orientation values");
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "starting playback");
		return source;
	}

	private static function rotate(source:ALSource, rotation:Int):Int
	{
		if (rotation == 2) return rotation;
		final before:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
		if (before < (rotation == 0 ? 8192 : 20480)) return rotation;
		if (rotation == 0) AL.sourceiv(source, AL.ORIENTATION, YAW);
		else AL.listenerfv(AL.ORIENTATION, floats(YAW));
		final after:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING && after >= before - 1,
			"keeping the playback cursor during live rotation");
		return rotation + 1;
	}

	private static function floats(values:Array<Int>):Array<Float> return [for (value in values) value * 1.0];

	#if !harness_capture
	private static function playAll(scenes:Array<Scene>, buffers:Array<ALBuffer>, done:Void->Void):Void
	{
		final deadline = Timer.delay(() -> throw "OpenAL B-format playback did not finish.", 12000);
		var index = 0;
		var source:ALSource = null;
		var next = 0.0;
		var rotation = 0;
		final timer = new Timer(10);
		timer.run = () -> {
			if (source != null)
			{
				final live = scenes[index - 1].live;
				if (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
				{
					if (live) rotation = rotate(source, rotation);
					return;
				}
				check(!live || rotation == 2, "applying both live rotations");
				AL.deleteSource(source);
				source = null;
				next = Timer.stamp() + 0.15;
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
			source = startPlayback(scenes[index], buffers[index], index);
			index++;
		};
	}
	#end

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Lime OpenAL B-format failed while checking $detail.';
	}
}
