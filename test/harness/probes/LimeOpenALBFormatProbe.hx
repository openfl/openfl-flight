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
	final layout:Int;
	final scaling:Int;
}

class LimeOpenALBFormatProbe
{
	private static inline final RATE = 44100;
	private static inline final BLOCK_FRAMES = 1024;
	private static final DEFAULT_ORIENTATION = [0, 0, -1, 0, 1, 0];
	private static final YAW = [1, 0, 0, 0, 1, 0];
	private static final PITCH = [0, 1, 0, 0, 0, 1];
	private static var layoutParam:Int;
	private static var scalingParam:Int;

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		final extensions = AL.getString(AL.EXTENSIONS).split(" ");
		for (extension in ["AL_EXT_BFORMAT", "AL_EXT_MULAW_BFORMAT"])
		{
			check(extensions.contains(extension) && AL.isExtensionPresent(extension.toLowerCase()), "discovering " + extension);
		}
		final extended = Sys.args().contains("--extended");
		if (extended)
		{
			layoutParam = AL.getEnumValue("AL_AMBISONIC_LAYOUT_SOFT");
			scalingParam = AL.getEnumValue("AL_AMBISONIC_SCALING_SOFT");
			check(extensions.contains("AL_SOFT_bformat_ex") && AL.isExtensionPresent("al_soft_bformat_ex")
				&& layoutParam == 0x1997 && scalingParam == 0x1998 && AL.getEnumValue("AL_FUMA_SOFT") == 0
				&& AL.getEnumValue("AL_ACN_SOFT") == 1 && AL.getEnumValue("AL_SN3D_SOFT") == 1
				&& AL.getEnumValue("AL_N3D_SOFT") == 2, "discovering configurable B-format");
			checkAmbisonicProperties();
			checkAmbisonicQueues(AL.getEnumValue("AL_FORMAT_BFORMAT3D_FLOAT32"), true);
			checkAmbisonicQueues(AL.FORMAT_STEREO16, false);
		}
		final scenes = extended ? extendedScenes() : defaultScenes();
		final buffers = [for (entry in scenes) upload(entry, extended)];
		if (!extended) checkQueues(buffers[5]);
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

	private static function defaultScenes():Array<Scene>
	{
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
		return scenes;
	}

	private static function extendedScenes():Array<Scene>
	{
		final scenes = [
			for (channels in [3, 4])
			for (layout in [0, 1])
			for (scaling in [0, 1, 2])
			extendedScene(channels, layout, scaling)
		];
		scenes.push(extendedScene(3, 1, 1, "_MULAW", 1));
		scenes.push(extendedScene(4, 1, 2, "_MULAW", 1));
		scenes.push(extendedScene(4, 1, 2, "_FLOAT32", 4, PITCH));
		scenes.push(extendedScene(4, 1, 2, "_FLOAT32", 4, DEFAULT_ORIENTATION, true));
		return scenes;
	}

	private static function scene(channels:Int, suffix:String = "_FLOAT32", width:Int = 4, ?source:Array<Int>, ?listener:Array<Int>,
			relative:Bool = false, live:Bool = false):Scene
	{
		return {
			channels: channels, suffix: suffix, width: width, forwardUp: source ?? DEFAULT_ORIENTATION,
			listenerForwardUp: listener ?? DEFAULT_ORIENTATION, relative: relative, live: live, layout: 0, scaling: 0
		};
	}

	private static function extendedScene(channels:Int, layout:Int, scaling:Int, suffix:String = "_FLOAT32", width:Int = 4,
			?source:Array<Int>, live:Bool = false):Scene
	{
		return {
			channels: channels, suffix: suffix, width: width, forwardUp: source ?? DEFAULT_ORIENTATION,
			listenerForwardUp: DEFAULT_ORIENTATION, relative: false, live: live, layout: layout, scaling: scaling
		};
	}

	private static function upload(entry:Scene, extended:Bool):ALBuffer
	{
		final name = "AL_FORMAT_BFORMAT" + (entry.channels == 3 ? "2D" : "3D") + entry.suffix;
		final token = AL.getEnumValue(name);
		check(token != 0, "discovering " + name);
		final stride = entry.channels * entry.width;
		final frames = entry.live ? 32768 : (entry.channels + 1) * BLOCK_FRAMES;
		// The guarded Lime HashLink binding reads from the start of the backing bytes.
		final offset = #if harness_capture 0 #else 5 #end;
		final pcm = Bytes.alloc(offset + frames * stride);
		final forwardChannel = entry.layout == 1 ? entry.channels - 1 : 1;
		for (frame in 0...frames)
		{
			final channel = entry.live ? forwardChannel : Std.int(frame / BLOCK_FRAMES) % entry.channels;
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
		if (extended) AL.bufferiv(buffer, layoutParam, [entry.layout]);
		AL.bufferData(buffer, token, data, data.length, RATE);
		if (extended)
		{
			AL.bufferi(buffer, scalingParam, entry.scaling);
			check(AL.getBufferi(buffer, layoutParam) == entry.layout && AL.getBufferiv(buffer, scalingParam)[0] == entry.scaling,
				"retaining layout through upload and applying scaling to uploaded samples");
		}
		check(AL.getBufferi(buffer, AL.CHANNELS) == entry.channels && AL.getBufferi(buffer, AL.SIZE) == data.length
			&& AL.getBufferi(buffer, AL.BITS) == entry.width * 8 && AL.getError() == AL.NO_ERROR, "reading metadata for " + name);
		AL.bufferData(buffer, token, data, data.length - 1, RATE);
		check(AL.getError() == AL.INVALID_VALUE && AL.getBufferi(buffer, AL.SIZE) == data.length, "rejecting incomplete B-format frames");
		return buffer;
	}

	private static function checkAmbisonicProperties():Void
	{
		final buffer = AL.createBuffer();
		check(AL.getBufferi(buffer, layoutParam) == 0 && AL.getBufferi(buffer, scalingParam) == 0, "default ambisonic properties");
		AL.bufferi(buffer, layoutParam, 1);
		AL.bufferiv(buffer, scalingParam, [2]);
		check(AL.getError() == AL.NO_ERROR, "setting ambisonic properties before upload");
		AL.bufferi(buffer, layoutParam, 2);
		check(AL.getError() == AL.INVALID_VALUE && AL.getBufferi(buffer, layoutParam) == 1, "rejecting an unknown ordering");
		AL.bufferiv(buffer, scalingParam, [3]);
		check(AL.getError() == AL.INVALID_VALUE && AL.getBufferiv(buffer, scalingParam)[0] == 2, "rejecting an unknown scaling");
		AL.bufferf(buffer, layoutParam, 0);
		check(AL.getError() == AL.INVALID_ENUM && AL.getBufferi(buffer, layoutParam) == 1, "requiring integer ambisonic properties");
		AL.deleteBuffer(buffer);
	}

	private static function checkAmbisonicQueues(format:Int, bformat:Bool):Void
	{
		final buffers = AL.genBuffers(3);
		AL.bufferi(buffers[1], layoutParam, 1);
		AL.bufferi(buffers[2], scalingParam, 1);
		for (buffer in buffers) AL.bufferData(buffer, format, new UInt8Array(64), 64, RATE);
		check(AL.getError() == AL.NO_ERROR, "uploading buffers with different settings");
		final source = AL.createSource();
		AL.sourceQueueBuffer(source, buffers[0]);
		for (index in 1...buffers.length)
		{
			AL.sourceQueueBuffer(source, buffers[index]);
			check(AL.getError() == (bformat ? AL.INVALID_OPERATION : AL.NO_ERROR)
				&& AL.getSourcei(source, AL.BUFFERS_QUEUED) == (bformat ? 1 : index + 1), "checking queue ambisonic compatibility");
		}
		AL.bufferi(buffers[0], layoutParam, 0);
		check(AL.getError() == AL.INVALID_OPERATION, "rejecting a layout write while referenced");
		AL.bufferi(buffers[0], scalingParam, 3);
		check(AL.getError() == AL.INVALID_OPERATION && AL.getBufferi(buffers[0], scalingParam) == 0, "rejecting a scaling write while referenced");
		AL.deleteSource(source);
		AL.bufferi(buffers[0], layoutParam, 1);
		AL.bufferi(buffers[0], scalingParam, 2);
		check(AL.getError() == AL.NO_ERROR && AL.getBufferi(buffers[0], layoutParam) == 1 && AL.getBufferi(buffers[0], scalingParam) == 2,
			"updating detached buffer properties");
		AL.deleteBuffers(buffers);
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
