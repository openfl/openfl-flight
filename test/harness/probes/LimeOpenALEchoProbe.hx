import haxe.Timer;
import haxe.io.Bytes;
import lime.media.AudioManager;
import lime.media.openal.AL;
import lime.media.openal.ALC;
import lime.media.openal.ALBuffer;
import lime.media.openal.ALAuxiliaryEffectSlot;
import lime.media.openal.ALSource;
import lime.utils.UInt8Array;
#if !harness_capture
import openfl.display.Application;
#end

class LimeOpenALEchoProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		final context = ALC.getCurrentContext();
		check(context != null, "opening the context");
		final device = ALC.getContextsDevice(context);
		check(ALC.getIntegerv(device, 0x20003, 1)[0] == 2, "querying the auxiliary send count");
		final stereo = Sys.args().contains("--stereo");
		// Setting the same echo again during the tail must keep the slot's delay line, so the capture is unchanged.
		final reconfigure = Sys.args().contains("--reconfigure");
		final firstSettings = stereo ? [0.020017, 0.030018, 0, 0.5, 1, 0.6] : [0.02, 0.03, 0.5, 0.5, 0.5, 0.6];
		final first = createEcho(firstSettings);
		final second = stereo ? null : createEcho([0.01, 0.03, 0, 0, -1, 0.25]);
		final buffer = impulse(stereo);
		final wetSource = createSource(buffer, first, second);
		AL.source3i(wetSource, AL.AUXILIARY_SEND_FILTER, first, 2, AL.FILTER_NULL);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting a send index outside the device limit");
		#if harness_capture
		playReference(wetSource);
		if (reconfigure)
		{
			Sys.sleep(0.015);
			configureEcho(first, firstSettings);
		}
		Sys.sleep(0.75);
		playReference(drySource(buffer, first, second));
		Sys.sleep(0.25);
		AL.deleteBuffer(buffer);
		AudioManager.shutdown();
		#else
		final deadline = Timer.delay(() -> throw "OpenAL echo playback timed out.", 8000);
		play(wetSource, () -> {
			if (reconfigure) Timer.delay(() -> configureEcho(first, firstSettings), 15);
			Timer.delay(() -> {
				play(drySource(buffer, first, second), () -> Timer.delay(() -> {
					deadline.stop();
					AL.deleteBuffer(buffer);
					AudioManager.shutdown();
					window.close();
				}, 250));
			}, 750);
		});
		check(app.exec() == 0, "running the audio host");
		#end
		Sys.println("PASS Lime OpenAL echo effect, slot snapshots and send routing");
	}

	private static function createEcho(settings:Array<Float>):ALAuxiliaryEffectSlot
	{
		final slot = AL.createAux();
		check(AL.isAux(slot), "creating the slot");
		configureEcho(slot, settings);
		return slot;
	}

	private static function configureEcho(slot:ALAuxiliaryEffectSlot, settings:Array<Float>):Void
	{
		final delay = settings[0], lrDelay = settings[1], damping = settings[2], feedback = settings[3], spread = settings[4], gain = settings[5];
		final effect = AL.createEffect();
		check(AL.isEffect(effect), "creating the effect");
		AL.effectf(effect, AL.ECHO_DELAY, delay);
		check(AL.getError() == AL.INVALID_ENUM, "rejecting an echo parameter on a null effect");
		AL.effectiv(effect, AL.EFFECT_TYPE, [AL.EFFECT_ECHO]);
		check(AL.getError() == AL.NO_ERROR, "selecting the echo effect");
		AL.effectf(effect, AL.ECHO_DELAY, -1);
		check(AL.getError() == AL.INVALID_VALUE, "validating the echo delay range");
		AL.effectfv(effect, AL.ECHO_DELAY, [delay]);
		AL.effectf(effect, AL.ECHO_LRDELAY, lrDelay);
		AL.effectf(effect, AL.ECHO_DAMPING, damping);
		AL.effectf(effect, AL.ECHO_FEEDBACK, feedback);
		AL.effectf(effect, AL.ECHO_SPREAD, spread);
		AL.auxi(slot, AL.EFFECTSLOT_EFFECT, effect);
		AL.auxfv(slot, AL.EFFECTSLOT_GAIN, [gain]);
		AL.auxiv(slot, AL.EFFECTSLOT_AUXILIARY_SEND_AUTO, [AL.FALSE]);
		check(AL.getError() == AL.NO_ERROR, "configuring the auxiliary slot");
		AL.effecti(effect, AL.EFFECT_TYPE, AL.EFFECT_NULL);
		check(AL.getError() == AL.NO_ERROR, "changing the effect after copying its settings");
	}

	private static function impulse(stereo:Bool):ALBuffer
	{
		final stride = stereo ? 4 : 2;
		final bytes = Bytes.alloc(2048 * stride);
		bytes.setUInt16(1024 * stride, 16384);
		final buffer = AL.createBuffer();
		AL.bufferData(buffer, stereo ? AL.FORMAT_STEREO16 : AL.FORMAT_MONO16, UInt8Array.fromBytes(bytes), bytes.length, 44100);
		return buffer;
	}

	private static function createSource(buffer:ALBuffer, first:ALAuxiliaryEffectSlot, second:ALAuxiliaryEffectSlot):ALSource
	{
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.source3i(source, AL.AUXILIARY_SEND_FILTER, first, 0, AL.FILTER_NULL);
		if (second != null) AL.source3i(source, AL.AUXILIARY_SEND_FILTER, second, 1, AL.FILTER_NULL);
		check(AL.getError() == AL.NO_ERROR, "attaching both sends");
		return source;
	}

	private static function drySource(buffer:ALBuffer, first:ALAuxiliaryEffectSlot, second:ALAuxiliaryEffectSlot):ALSource
	{
		final source = createSource(buffer, first, second);
		AL.removeSend(source, 0);
		AL.removeSend(source, 1);
		check(AL.getError() == AL.NO_ERROR, "detaching both sends");
		return source;
	}

	#if harness_capture
	private static function playReference(source:ALSource):Void
	{
		AL.sourcePlay(source);
		final deadline = Timer.stamp() + 4;
		while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
		{
			check(Timer.stamp() < deadline, "finishing reference playback");
			Sys.sleep(0.005);
		}
		AL.deleteSource(source);
	}
	#else
	private static function play(source:ALSource, done:Void->Void):Void
	{
		AL.sourcePlay(source);
		check(AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "starting playback");
		final timer = new Timer(5);
		timer.run = () -> {
			if (AL.getSourcei(source, AL.SOURCE_STATE) != AL.STOPPED) return;
			timer.stop();
			AL.deleteSource(source);
			done();
		};
	}
	#end

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'OpenAL echo failed while checking $detail.';
	}
}
