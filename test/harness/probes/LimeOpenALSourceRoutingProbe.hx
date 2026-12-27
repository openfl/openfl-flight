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

private typedef RoutingScene =
{
	final format:String;
	final channels:Int;
	final direct:Int;
	final angles:Array<Float>;
	final live:Bool;
}

class LimeOpenALSourceRoutingProbe
{
	private static inline final RATE = 44100;
	private static inline final BLOCK_FRAMES = 768;
	private static inline final LIVE_FRAMES = 32768;
	private static var anglesParam:Int;
	private static var directParam:Int;
	private static var drop:Int;
	private static var remix:Int;

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		checkProperties();
		final scenes = routingScenes();
		final buffers = [for (entry in scenes) upload(entry)];
		final finish = () -> {
			AL.deleteBuffers(buffers);
			check(AL.getError() == AL.NO_ERROR, "releasing sources and buffers");
			AudioManager.shutdown();
		};
		#if harness_capture
		for (index => entry in scenes)
		{
			final source = play(entry, buffers[index], index);
			final deadline = Timer.stamp() + 4;
			var changes = 0;
			while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
			{
				check(Timer.stamp() < deadline, "finishing reference playback");
				if (entry.live) changes = changeRouting(source, entry.direct, changes);
				Sys.sleep(0.005);
			}
			check(!entry.live || changes == 2, "applying both live routing changes");
			AL.deleteSource(source);
			Sys.sleep(0.14);
		}
		finish();
		#else
		playAll(scenes, buffers, () -> {
			finish();
			window.close();
		});
		check(app.exec() == 0, "running the shared host");
		#end
		Sys.println("PASS Lime OpenAL stereo angles, direct-channel modes and live cursor");
	}

	private static function checkProperties():Void
	{
		final extensions = AL.getString(AL.EXTENSIONS).split(" ");
		for (name in ["AL_EXT_STEREO_ANGLES", "AL_SOFT_direct_channels", "AL_SOFT_direct_channels_remix"])
		{
			check(extensions.contains(name) && AL.isExtensionPresent(name.toLowerCase()), "discovering " + name);
		}
		anglesParam = AL.getEnumValue("AL_STEREO_ANGLES");
		directParam = AL.getEnumValue("AL_DIRECT_CHANNELS_SOFT");
		drop = AL.getEnumValue("AL_DROP_UNMATCHED_SOFT");
		remix = AL.getEnumValue("AL_REMIX_UNMATCHED_SOFT");
		check(anglesParam == 0x1030 && directParam == 0x1033 && drop == 1 && remix == 2, "discovering source property enums");
		final source = AL.createSource();
		final angles = AL.getSourcefv(source, anglesParam, 2);
		check(close(angles[0], Math.PI / 6) && close(angles[1], -Math.PI / 6) && AL.getSourcei(source, directParam) == AL.FALSE,
			"default source routing");
		AL.sourceiv(source, directParam, [drop]);
		check(AL.getSourceiv(source, directParam)[0] == drop && AL.getError() == AL.NO_ERROR, "integer direct-channel mode");
		AL.sourcef(source, directParam, 2.9);
		check(AL.getSourcef(source, directParam) == remix && AL.getError() == AL.NO_ERROR, "direct-channel numeric coercion");
		AL.sourcei(source, directParam, 3);
		check(AL.getError() == AL.INVALID_VALUE && AL.getSourcei(source, directParam) == remix, "rejecting an unknown direct-channel mode");
		AL.sourcefv(source, anglesParam, [2 * Math.PI + 0.23, -0.72]);
		var updated = AL.getSourcefv(source, anglesParam, 2);
		check(close(updated[0], 2 * Math.PI + 0.23) && close(updated[1], -0.72) && AL.getError() == AL.NO_ERROR, "preserving unwrapped stereo angles");
		AL.sourcefv(source, anglesParam, [Math.NaN, 0]);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting a non-finite angle");
		updated = AL.getSourcefv(source, anglesParam, 2);
		check(close(updated[0], 2 * Math.PI + 0.23) && close(updated[1], -0.72), "preserving angles after an invalid write");
		AL.sourceiv(source, anglesParam, [0, 0]);
		check(AL.getError() == AL.INVALID_ENUM, "requiring a float vector for stereo angles");
		AL.getSourceiv(source, anglesParam, 2);
		check(AL.getError() == AL.INVALID_ENUM, "reading stereo angles through float vectors");
		AL.deleteSource(source);
	}

	private static function routingScenes():Array<RoutingScene>
	{
		final layouts = [
			{format: "STEREO_FLOAT32", channels: 2}, {format: "REAR32", channels: 2}, {format: "QUAD32", channels: 4},
			{format: "51CHN32", channels: 6}, {format: "61CHN32", channels: 7}, {format: "71CHN32", channels: 8},
			{format: "BFORMAT3D_FLOAT32", channels: 4}
		];
		final scenes = [
			for (layout in layouts)
			for (mode in [drop, remix])
			if (layout.format != "REAR32" || mode == remix) scene(layout.format, layout.channels, mode)
		];
		final defaultAngle = Math.PI / 6;
		final cases = [
			[defaultAngle, -defaultAngle], [-defaultAngle, defaultAngle], [0.0, 0.0], [Math.PI / 9, -11 * Math.PI / 180],
			[Math.PI / 3, -Math.PI / 2], [5 * Math.PI / 6, -Math.PI], [2 * Math.PI + 0.23, -0.72], [11 * Math.PI / 6, -Math.PI / 9]
		];
		for (angles in cases) scenes.push(scene("STEREO_FLOAT32", 2, 0, angles));
		scenes.push(scene("STEREO_FLOAT32", 2, remix, [-defaultAngle, defaultAngle]));
		scenes.push(scene("REAR32", 2, remix, null, true));
		scenes.push(scene("STEREO_FLOAT32", 2, 0, null, true));
		return scenes;
	}

	private static function scene(format:String, channels:Int, mode:Int, ?angles:Array<Float>, live:Bool = false):RoutingScene
	{
		return {format: format, channels: channels, direct: mode, angles: angles, live: live};
	}

	private static function upload(entry:RoutingScene):ALBuffer
	{
		final token = AL.getEnumValue("AL_FORMAT_" + entry.format);
		final frames = entry.live ? LIVE_FRAMES : (entry.channels + 2) * BLOCK_FRAMES;
		final stride = entry.channels * 4;
		// The guarded Lime HashLink binding reads from the start of the backing bytes.
		final offset = #if harness_capture 0 #else 5 #end;
		final pcm = Bytes.alloc(offset + stride * frames);
		final allRear = entry.live && entry.direct == remix;
		for (frame in 0...frames)
		{
			final block = entry.live ? 1 : Std.int(frame / BLOCK_FRAMES);
			final anchor = !entry.live && (block == 0 || block == entry.channels + 1 || frame % BLOCK_FRAMES >= BLOCK_FRAMES - 128);
			for (channel in 0...entry.channels)
			{
				final level = anchor ? 0.125 : allRear || block == channel + 1 ? 0.25 : 0.0;
				pcm.setFloat(offset + frame * stride + channel * 4, level);
			}
		}
		final buffer = AL.createBuffer();
		AL.bufferData(buffer, token, UInt8Array.fromBytes(pcm, offset, stride * frames), stride * frames, RATE);
		check(AL.getError() == AL.NO_ERROR, "uploading " + entry.format);
		return buffer;
	}

	private static function play(entry:RoutingScene, buffer:ALBuffer, index:Int):ALSource
	{
		final source = AL.createSource();
		if (index % 2 == 0) AL.sourcei(source, AL.BUFFER, buffer);
		else AL.sourceQueueBuffer(source, buffer);
		AL.sourcei(source, directParam, entry.direct);
		AL.source3f(source, AL.POSITION, 40, 0, 4);
		if (entry.angles != null) AL.sourcefv(source, anglesParam, entry.angles);
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "starting playback");
		return source;
	}

	private static function changeRouting(source:ALSource, initialMode:Int, changes:Int):Int
	{
		if (changes == 2) return changes;
		final before:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
		if (before < (changes == 0 ? 8192 : 20480)) return changes;
		if (initialMode == remix) AL.sourcei(source, directParam, changes == 0 ? drop : AL.FALSE);
		else AL.sourcefv(source, anglesParam, changes == 0 ? [-Math.PI / 6, Math.PI / 6] : [0.0, 0.0]);
		final after:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING && after >= before - 1,
			"preserving the cursor across live source routing changes");
		return changes + 1;
	}

	#if !harness_capture
	private static function playAll(scenes:Array<RoutingScene>, buffers:Array<ALBuffer>, done:Void->Void):Void
	{
		final deadline = Timer.delay(() -> throw "OpenAL source routing playback did not finish.", 14000);
		var index = 0;
		var active:ALSource = null;
		var next = 0.0;
		var changes = 0;
		final timer = new Timer(10);
		timer.run = () -> {
			if (active != null)
			{
				final entry = scenes[index - 1];
				if (AL.getSourcei(active, AL.SOURCE_STATE) == AL.PLAYING)
				{
					if (entry.live) changes = changeRouting(active, entry.direct, changes);
					return;
				}
				check(!entry.live || changes == 2, "applying both live routing changes");
				AL.deleteSource(active);
				active = null;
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
			changes = 0;
			active = play(scenes[index], buffers[index], index);
			index++;
		};
	}
	#end

	private static function close(a:Float, b:Float):Bool return Math.abs(a - b) < 0.000001;

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Lime OpenAL source routing failed while checking $detail.';
	}
}
