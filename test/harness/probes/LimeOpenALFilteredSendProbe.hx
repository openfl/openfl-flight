import haxe.Timer;
import lime.media.AudioManager;
import lime.media.openal.AL;
import lime.media.openal.ALC;
import lime.media.openal.ALAuxiliaryEffectSlot;
import lime.media.openal.ALFilter;
import lime.media.openal.ALSource;
#if !harness_capture
import openfl.display.Application;
#end

@:access(LimeOpenALFilterProbe)
class LimeOpenALFilteredSendProbe
{
	private static inline final MAX_AUXILIARY_SENDS = 0x20003;
	// The probe creates the first filter and the first slot in their respective namespaces.
	private static inline final FILTER_NAME = 1;
	private static inline final SLOT_NAME = 1;

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		final first = ALC.getCurrentContext();
		final device = ALC.getContextsDevice(first);
		check(ALC.getIntegerv(device, MAX_AUXILIARY_SENDS, 1)[0] == 2, "querying the default send count");
		final reduced = ALC.createContext(device, [MAX_AUXILIARY_SENDS, 1, 0]);
		check(reduced != null && ALC.getIntegerv(device, MAX_AUXILIARY_SENDS, 1)[0] == 1, "requesting a lower send count");
		ALC.destroyContext(reduced);
		final context = ALC.createContext(device, [MAX_AUXILIARY_SENDS, 100, 0]);
		check(context != null && ALC.makeContextCurrent(context) && ALC.getIntegerv(device, MAX_AUXILIARY_SENDS, 1)[0] == 16,
			"requesting more than the 16-send capacity");
		final filter = AL.createFilter();
		final direct = AL.createFilter();
		AL.filteri(direct, AL.FILTER_TYPE, AL.FILTER_LOWPASS);
		AL.filterf(direct, AL.LOWPASS_GAIN, 0);
		final slot = createSlot();
		final source = AL.createSource();
		final buffer = LimeOpenALFilterProbe.tone();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.sourcei(source, AL.DIRECT_FILTER, direct);
		check(AL.getError() == AL.NO_ERROR, "configuring the source");
		checkSendState(source, slot);

		final finish = () -> {
			AL.deleteSource(source);
			AL.deleteBuffer(buffer);
			check(ALC.makeContextCurrent(first), "restoring the default context");
			ALC.destroyContext(context);
			AudioManager.shutdown();
		};
		#if harness_capture
		for (type in AL.FILTER_NULL...AL.FILTER_BANDPASS + 1)
		{
			configureSend(source, slot, filter, type);
			final deadline = Timer.stamp() + 4;
			while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
			{
				check(Timer.stamp() < deadline, "finishing reference playback");
				Sys.sleep(0.01);
			}
			Sys.sleep(0.22);
		}
		finish();
		#else
		playTones(source, slot, filter, () -> {
			playLive(slot, filter, () -> {
				finish();
				window.close();
			});
		});
		check(app.exec() == 0, "running the shared host");
		#end
		Sys.println("PASS Lime OpenAL send count, filter snapshots and numeric names");
	}

	private static function createSlot():ALAuxiliaryEffectSlot
	{
		final effect = AL.createEffect();
		AL.effecti(effect, AL.EFFECT_TYPE, AL.EFFECT_ECHO);
		AL.effectf(effect, AL.ECHO_DELAY, 0.07);
		AL.effectf(effect, AL.ECHO_LRDELAY, 0);
		AL.effectf(effect, AL.ECHO_DAMPING, 0);
		AL.effectf(effect, AL.ECHO_FEEDBACK, 0);
		AL.effectf(effect, AL.ECHO_SPREAD, 1);
		final slot = AL.createAux();
		AL.auxi(slot, AL.EFFECTSLOT_EFFECT, effect);
		check(AL.isAux(slot) && AL.getError() == AL.NO_ERROR, "configuring the echo slot");
		return slot;
	}

	private static function checkSendState(source:ALSource, slot:ALAuxiliaryEffectSlot):Void
	{
		AL.source3i(source, AL.AUXILIARY_SEND_FILTER, slot, 16, FILTER_NAME);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting a send index above 15");
		AL.source3i(source, AL.AUXILIARY_SEND_FILTER, slot, 15, 123456);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting an unknown filter name");
		AL.sourceiv(source, AL.AUXILIARY_SEND_FILTER, [123456, 15, FILTER_NAME]);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting an unknown slot name");
		AL.getSourceiv(source, AL.AUXILIARY_SEND_FILTER, 3);
		check(AL.getError() == AL.INVALID_ENUM, "rejecting a send getter");
	}

	private static function configureSend(source:ALSource, slot:ALAuxiliaryEffectSlot, filter:ALFilter, type:Int):Void
	{
		LimeOpenALFilterProbe.configure(filter, type);
		switch (type)
		{
			case AL.FILTER_NULL: AL.source3i(source, AL.AUXILIARY_SEND_FILTER, slot, 15, AL.FILTER_NULL);
			case AL.FILTER_LOWPASS: AL.source3i(source, AL.AUXILIARY_SEND_FILTER, slot, 15, FILTER_NAME);
			case AL.FILTER_HIGHPASS: AL.sourceiv(source, AL.AUXILIARY_SEND_FILTER, [SLOT_NAME, 15, FILTER_NAME]);
			case AL.FILTER_BANDPASS: AudioManager.context.openal.source3i(source, AL.AUXILIARY_SEND_FILTER, SLOT_NAME, 15, FILTER_NAME);
		}
		AL.filteri(filter, AL.FILTER_TYPE, AL.FILTER_NULL);
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "playing a filtered send");
	}

	#if !harness_capture
	private static function playTones(source:ALSource, slot:ALAuxiliaryEffectSlot, filter:ALFilter, done:Void->Void):Void
	{
		final deadline = Timer.delay(() -> throw "OpenAL filtered sends did not finish.", 8000);
		var type = AL.FILTER_NULL;
		var waiting = false;
		var next = 0.0;
		final timer = new Timer(10);
		timer.run = () -> {
			if (waiting)
			{
				if (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING) return;
				waiting = false;
				next = Timer.stamp() + 0.22;
				return;
			}
			if (Timer.stamp() < next) return;
			if (type > AL.FILTER_BANDPASS)
			{
				timer.stop();
				deadline.stop();
				done();
				return;
			}
			configureSend(source, slot, filter, type++);
			waiting = true;
		};
	}

	private static function playLive(slot:ALAuxiliaryEffectSlot, filter:ALFilter, done:Void->Void):Void
	{
		final buffer = LimeOpenALFilterProbe.stereo(32768, _ -> 8192, _ -> 4096);
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.filteri(filter, AL.FILTER_TYPE, AL.FILTER_LOWPASS);
		AL.filterf(filter, AL.LOWPASS_GAIN, 0.5);
		AL.source3i(source, AL.AUXILIARY_SEND_FILTER, slot, 15, FILTER_NAME);
		AL.sourcePlay(source);
		final deadline = Timer.delay(() -> throw "Live OpenAL send did not finish.", 6000);
		var step = 0;
		final timer = new Timer(10);
		timer.run = () -> {
			final frame:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
			if (step == 0 && frame >= 8192)
			{
				AL.filterf(filter, AL.LOWPASS_GAIN, 0.25);
				step++;
			}
			else if (step == 1 && frame >= 12288)
			{
				AL.source3i(source, AL.AUXILIARY_SEND_FILTER, slot, 15, FILTER_NAME);
				step++;
			}
			else if (step == 2 && frame >= 20480)
			{
				AL.removeSend(source, 15);
				step++;
			}
			if (AL.getSourcei(source, AL.SOURCE_STATE) != AL.STOPPED) return;
			check(step == 3 && AL.getError() == AL.NO_ERROR, "updating the live filtered send");
			timer.stop();
			deadline.stop();
			AL.deleteSource(source);
			AL.deleteBuffer(buffer);
			done();
		};
	}
	#end

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'OpenAL filtered send failed while checking $detail.';
	}
}
