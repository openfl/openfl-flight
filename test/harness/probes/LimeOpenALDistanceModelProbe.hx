import haxe.Timer;
import haxe.io.Bytes;
import lime.media.AudioManager;
import lime.media.OpenALAudioContext;
import lime.media.openal.AL;
import lime.media.openal.ALC;
import lime.media.openal.ALBuffer;
import lime.media.openal.ALSource;
import lime.utils.UInt8Array;
#if !harness_capture
import openfl.display.Application;
#end

private typedef Scene =
{
	final enabled:Bool;
	final model:Int;
	final live:Bool;
}

class LimeOpenALDistanceModelProbe
{
	private static inline final RATE = 44100;
	private static inline final LIVE_FRAMES = 32768;
	private static var capability:Int;

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		final alc = AudioManager.context.openal;
		checkProperties(alc);
		final scenes:Array<Scene> = [{enabled: false, model: AL.NONE, live: false}];
		for (model in [
			AL.NONE, AL.INVERSE_DISTANCE, AL.INVERSE_DISTANCE_CLAMPED, AL.LINEAR_DISTANCE, AL.LINEAR_DISTANCE_CLAMPED,
			AL.EXPONENT_DISTANCE, AL.EXPONENT_DISTANCE_CLAMPED
		])
		{
			scenes.push({enabled: true, model: model, live: false});
		}
		scenes.push({enabled: false, model: AL.LINEAR_DISTANCE, live: true});
		final pulse = upload(8192);
		final sustained = upload(LIVE_FRAMES);
		AL.distanceModel(AL.INVERSE_DISTANCE);
		final finish = () -> {
			AL.deleteBuffers([pulse, sustained]);
			check(AL.getError() == AL.NO_ERROR, "releasing the buffers");
			AudioManager.shutdown();
		};
		#if harness_capture
		for (index => scene in scenes)
		{
			final source = play(scene, scene.live ? sustained : pulse, index, alc);
			final deadline = Timer.stamp() + 4;
			var changes = 0;
			while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
			{
				check(Timer.stamp() < deadline, "finishing reference playback");
				if (scene.live) changes = changeModel(source, changes, alc);
				Sys.sleep(0.005);
			}
			check(!scene.live || changes == 3, "applying all live model changes");
			AL.deleteSource(source);
			Sys.sleep(0.14);
		}
		finish();
		#else
		playAll(scenes, pulse, sustained, alc, () -> {
			finish();
			window.close();
		});
		check(app.exec() == 0, "running the shared host");
		#end
		Sys.println("PASS Lime OpenAL source distance model capability, context state and live cursor");
	}

	private static function checkProperties(alc:OpenALAudioContext):Void
	{
		capability = AL.getEnumValue("AL_SOURCE_DISTANCE_MODEL");
		check(capability == 0x0200 && AL.isExtensionPresent("AL_EXT_SOURCE_DISTANCE_MODEL")
			&& AL.getString(AL.EXTENSIONS).split(" ").contains("AL_EXT_source_distance_model"), "discovering the source distance model extension");
		check(!alc.isEnabled(capability) && AL.getError() == AL.NO_ERROR, "default capability state");
		AL.enable(AL.DISTANCE_MODEL);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting an unknown capability on enable");
		alc.disable(AL.DISTANCE_MODEL);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting an unknown capability on disable");
		check(!AL.isEnabled(AL.DISTANCE_MODEL) && AL.getError() == AL.INVALID_VALUE, "rejecting an unknown capability query");
		check(!AL.getBoolean(capability) && AL.getError() == AL.INVALID_VALUE, "querying the capability through isEnabled");

		final first = AL.createSource();
		final second = AL.createSource();
		check(AL.getSourcei(first, AL.DISTANCE_MODEL) == AL.INVERSE_DISTANCE_CLAMPED, "default source distance model");
		alc.sourceiv(first, AL.DISTANCE_MODEL, [AL.LINEAR_DISTANCE]);
		AL.sourcef(second, AL.DISTANCE_MODEL, AL.EXPONENT_DISTANCE + 0.75);
		check(AL.getSourceiv(first, AL.DISTANCE_MODEL)[0] == AL.LINEAR_DISTANCE
			&& AL.getSourcefv(second, AL.DISTANCE_MODEL)[0] == AL.EXPONENT_DISTANCE && AL.getError() == AL.NO_ERROR,
			"keeping separate models and truncating a float enum");
		AL.sourcef(second, AL.DISTANCE_MODEL, -0.9);
		check(AL.getSourcei(second, AL.DISTANCE_MODEL) == AL.NONE && AL.getError() == AL.NO_ERROR, "truncating a float to the none model");
		AL.sourcei(first, AL.DISTANCE_MODEL, AL.EXPONENT_DISTANCE_CLAMPED + 1);
		check(AL.getError() == AL.INVALID_VALUE && AL.getSourcei(first, AL.DISTANCE_MODEL) == AL.LINEAR_DISTANCE,
			"rejecting an unknown source distance model");
		AL.sourcef(first, AL.DISTANCE_MODEL, Math.NaN);
		check(AL.getError() == AL.INVALID_VALUE && AL.getSourcei(first, AL.DISTANCE_MODEL) == AL.LINEAR_DISTANCE, "rejecting a non-finite model");
		AL.deleteSources([first, second]);

		alc.enable(capability);
		check(AL.isEnabled(capability) && AL.getInteger(AL.DISTANCE_MODEL) == AL.INVERSE_DISTANCE_CLAMPED && AL.getError() == AL.NO_ERROR,
			"enabling source models while retaining the global model");
		final current = ALC.getCurrentContext();
		final other = ALC.createContext(ALC.getContextsDevice(current));
		check(other != null && ALC.makeContextCurrent(other) && !AL.isEnabled(capability), "isolating the capability by context");
		check(ALC.makeContextCurrent(current) && alc.isEnabled(capability), "restoring the original context capability");
		ALC.destroyContext(other);
		AL.disable(capability);
		check(!alc.isEnabled(capability) && AL.getError() == AL.NO_ERROR, "disabling the capability");
	}

	private static function upload(frames:Int):ALBuffer
	{
		final bytes = Bytes.alloc(frames * 2);
		for (frame in 0...frames) bytes.setUInt16(frame * 2, 16384);
		final buffer = AL.createBuffer();
		AL.bufferData(buffer, AL.FORMAT_MONO16, UInt8Array.fromBytes(bytes), bytes.length, RATE);
		check(AL.getError() == AL.NO_ERROR, "uploading the test signal");
		return buffer;
	}

	private static function play(scene:Scene, buffer:ALBuffer, index:Int, alc:OpenALAudioContext):ALSource
	{
		if (scene.enabled) alc.enable(capability);
		else alc.disable(capability);
		final source = AL.createSource();
		AL.sourcei(source, AL.DISTANCE_MODEL, scene.model);
		AL.sourcef(source, AL.REFERENCE_DISTANCE, 2);
		AL.sourcef(source, AL.MAX_DISTANCE, 6);
		AL.sourcef(source, AL.ROLLOFF_FACTOR, 0.5);
		AL.source3f(source, AL.POSITION, 0, 0, -8);
		if (index % 2 == 0) AL.sourcei(source, AL.BUFFER, buffer);
		else AL.sourceQueueBuffer(source, buffer);
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "starting playback");
		return source;
	}

	private static function changeModel(source:ALSource, changes:Int, alc:OpenALAudioContext):Int
	{
		if (changes == 3) return changes;
		final before:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
		if (before < (changes == 0 ? 6144 : changes == 1 ? 14336 : 24576)) return changes;
		switch (changes)
		{
			case 0: alc.enable(capability);
			case 1: AL.sourcei(source, AL.DISTANCE_MODEL, AL.EXPONENT_DISTANCE_CLAMPED);
			case 2: alc.disable(capability);
		}
		final after:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING && after >= before - 1,
			"preserving the cursor through a live model change");
		return changes + 1;
	}

	#if !harness_capture
	private static function playAll(scenes:Array<Scene>, pulse:ALBuffer, sustained:ALBuffer, alc:OpenALAudioContext, done:Void->Void):Void
	{
		final deadline = Timer.delay(() -> throw "OpenAL distance model playback did not finish.", 10000);
		var index = 0;
		var source:ALSource = null;
		var next = 0.0;
		var changes = 0;
		final timer = new Timer(10);
		timer.run = () -> {
			if (source != null)
			{
				final live = scenes[index - 1].live;
				if (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
				{
					if (live) changes = changeModel(source, changes, alc);
					return;
				}
				check(!live || changes == 3, "applying all live model changes");
				AL.deleteSource(source);
				source = null;
				next = Timer.stamp() + 0.14;
				return;
			}
			if (Timer.stamp() < next) return;
			if (index == scenes.length)
			{
				timer.stop();
				deadline.stop();
				done();
				return;
			}
			final scene = scenes[index];
			changes = 0;
			source = play(scene, scene.live ? sustained : pulse, index, alc);
			index++;
		};
	}
	#end

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Lime OpenAL source distance model failed while checking $detail.';
	}
}
