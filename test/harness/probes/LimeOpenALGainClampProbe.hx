import haxe.Timer;
import haxe.io.Bytes;
import lime.media.AudioManager;
import lime.media.openal.AL;
import lime.media.openal.ALAuxiliaryEffectSlot;
import lime.media.openal.ALBuffer;
import lime.media.openal.ALFilter;
import lime.media.openal.ALSource;
import lime.utils.UInt8Array;
#if !harness_capture
import openfl.display.Application;
#end

class LimeOpenALGainClampProbe
{
	private static inline final RATE = 44100;
	// This probe creates the send filter first in a fresh device.
	private static inline final SEND_FILTER_NAME = 1;
	private static final scenes:Array<{gain:Float, min:Float, max:Float, listener:Float, mode:String}> = [
		{gain: 200, min: 0, max: 1, listener: 1, mode: "dry"},
		{gain: 20, min: 200, max: 600, listener: 1, mode: "dry"},
		{gain: 200, min: 500, max: 100, listener: 1, mode: "dry"},
		{gain: 2000, min: 0, max: 3000, listener: 0.25, mode: "dry"},
		{gain: 400, min: 0, max: 3000, listener: 4, mode: "dry"},
		{gain: 2000, min: 0, max: 3000, listener: 1, mode: "filtered"},
		{gain: 2000, min: 0, max: 3000, listener: 4, mode: "filtered"},
		{gain: Math.POSITIVE_INFINITY, min: 0, max: Math.POSITIVE_INFINITY, listener: 1, mode: "dry"},
		{gain: 200, min: 0, max: 3000, listener: 1, mode: "mono"},
		{gain: 2000, min: 0, max: 3000, listener: 1, mode: "mono"},
		{gain: 200, min: 0, max: 3000, listener: 1, mode: "wet"},
		{gain: 2000, min: 0, max: 3000, listener: 1, mode: "wet"},
		{gain: 2000, min: 0, max: 3000, listener: 4, mode: "wet-filtered"},
		{gain: 2000, min: 0, max: 3000, listener: 1, mode: "wet-filtered"}
	];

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
		final mono = tone(1);
		final stereo = tone(2);
		final soft = lowPass(0.2);
		final mute = lowPass(0);
		final effect = AL.createEffect();
		AL.effecti(effect, AL.EFFECT_TYPE, AL.EFFECT_ECHO);
		AL.effectf(effect, AL.ECHO_DELAY, 0.02);
		AL.effectf(effect, AL.ECHO_LRDELAY, 0);
		AL.effectf(effect, AL.ECHO_FEEDBACK, 0);
		AL.effectf(effect, AL.ECHO_DAMPING, 0);
		final slot = AL.createAux();
		AL.auxi(slot, AL.EFFECTSLOT_EFFECT, effect);
		check(AL.getError() == AL.NO_ERROR, "creating the echo slot");

		final finish = () -> {
			AL.deleteBuffers([mono, stereo]);
			check(AL.getError() == AL.NO_ERROR, "releasing the playback objects");
			AudioManager.shutdown();
		};
		#if harness_capture
		for (index in 0...scenes.length)
		{
			final source = play(index, mono, stereo, soft, mute, slot);
			final deadline = Timer.stamp() + 4;
			while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
			{
				check(Timer.stamp() < deadline, "finishing reference playback");
				Sys.sleep(0.005);
			}
			AL.deleteSource(source);
			Sys.sleep(0.15);
		}
		finish();
		#else
		final deadline = Timer.delay(() -> throw "OpenAL gain clamp playback did not finish.", 12000);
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
				next = Timer.stamp() + 0.15;
			}
			if (Timer.stamp() < next) return;
			if (index < scenes.length) source = play(index++, mono, stereo, soft, mute, slot);
			else
			{
				timer.stop();
				deadline.stop();
				finish();
				window.close();
			}
		};
		check(app.exec() == 0, "running the audio host");
		#end
		Sys.println("PASS Lime OpenAL gain limit and source gain properties");
	}

	private static function checkProperties():Void
	{
		final openal = AudioManager.context.openal;
		final limit = AL.getEnumValue("AL_GAIN_LIMIT_SOFT");
		check(limit == 0x200E && AL.isExtensionPresent("AL_SOFT_GAIN_CLAMP_EX")
			&& AL.getString(AL.EXTENSIONS).split(" ").contains("AL_SOFT_gain_clamp_ex"), "discovering the extension");
		check(openal.getFloat(limit) == 1000 && AL.getDouble(limit) == 1000 && AL.getInteger(limit) == 1000 && AL.getBoolean(limit)
			&& AL.getFloatv(limit)[0] == 1000 && AL.getIntegerv(limit)[0] == 1000 && AL.getError() == AL.NO_ERROR, "querying the mixer limit");
		final source = AL.createSource();
		check(AL.getSourcef(source, AL.MIN_GAIN) == 0 && AL.getSourcef(source, AL.MAX_GAIN) == 1, "retaining the default gain bounds");
		for (param in [AL.GAIN, AL.MIN_GAIN, AL.MAX_GAIN])
		{
			AL.sourceiv(source, param, [2400]);
			check(AL.getSourcei(source, param) == 2400 && AL.getError() == AL.NO_ERROR, "storing integer gains above the mixer limit");
			AL.sourcefv(source, param, [1500.25]);
			check(AL.getSourcefv(source, param)[0] == 1500.25 && AL.getError() == AL.NO_ERROR, "storing fractional gains above the mixer limit");
			for (invalid in [-1.0, Math.NaN, Math.NEGATIVE_INFINITY])
			{
				AL.sourcef(source, param, invalid);
				check(AL.getError() == AL.INVALID_VALUE && AL.getSourcef(source, param) == 1500.25, "rejecting an invalid gain");
			}
			AL.sourcef(source, param, Math.POSITIVE_INFINITY);
			check(AL.getSourcef(source, param) == Math.POSITIVE_INFINITY && AL.getError() == AL.NO_ERROR, "storing positive infinity");
		}
		AL.sourcef(source, limit, 12);
		check(AL.getError() == AL.INVALID_ENUM, "rejecting the mixer limit as a source property");
		AL.deleteSource(source);
	}

	private static function tone(channels:Int):ALBuffer
	{
		final samples = 8192 * channels;
		final pcm = Bytes.alloc(samples * 4);
		for (sample in 0...samples) pcm.setFloat(sample * 4, 0.0001);
		final buffer = AL.createBuffer();
		final format = AL.getEnumValue(channels == 1 ? "AL_FORMAT_MONO_FLOAT32" : "AL_FORMAT_STEREO_FLOAT32");
		AL.bufferData(buffer, format, UInt8Array.fromBytes(pcm), pcm.length, RATE);
		check(AL.getError() == AL.NO_ERROR, "uploading the gain test signal");
		return buffer;
	}

	private static function lowPass(gain:Float):ALFilter
	{
		final filter = AL.createFilter();
		AL.filteri(filter, AL.FILTER_TYPE, AL.FILTER_LOWPASS);
		AL.filterf(filter, AL.LOWPASS_GAIN, gain);
		check(AL.getError() == AL.NO_ERROR, "creating a flat direct or send filter");
		return filter;
	}

	private static function play(index:Int, mono:ALBuffer, stereo:ALBuffer, soft:ALFilter, mute:ALFilter, slot:ALAuxiliaryEffectSlot):ALSource
	{
		final scene = scenes[index];
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, scene.mode == "mono" ? mono : stereo);
		AL.listenerf(AL.GAIN, scene.listener);
		AL.sourcef(source, AL.GAIN, scene.gain);
		AL.sourcef(source, AL.MIN_GAIN, scene.min);
		AL.sourcef(source, AL.MAX_GAIN, scene.max);
		switch (scene.mode)
		{
			case "filtered": AL.sourcei(source, AL.DIRECT_FILTER, soft);
			case "wet", "wet-filtered":
				AL.sourcei(source, AL.DIRECT_FILTER, mute);
				AL.source3i(source, AL.AUXILIARY_SEND_FILTER, slot, 0, scene.mode == "wet" ? AL.FILTER_NULL : SEND_FILTER_NAME);
			default:
		}
		AL.sourcePlay(source);
		check(AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING && AL.getError() == AL.NO_ERROR, 'starting scene $index');
		return source;
	}

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Lime OpenAL gain clamp failed while checking $detail.';
	}
}
