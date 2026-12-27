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

private typedef Phase =
{
	@:optional final angle:Float;
	@:optional final distance:Float;
	@:optional final meters:Float;
	@:optional final absorption:Float;
	@:optional final model:Int;
	@:optional final rolloff:Float;
	@:optional final maxDistance:Float;
	@:optional final directAuto:Bool;
	@:optional final wet:Bool;
	@:optional final wetGainAuto:Bool;
	@:optional final wetHFAuto:Bool;
	@:optional final slotAuto:Bool;
}

class LimeOpenALModulationProbe
{
	private static inline final RATE = 44100;

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		AudioManager.init();
		final stereo = Sys.args().contains("--stereo");
		final phases:Array<Phase> = stereo ? [
			{},
			{angle: 180},
			{distance: 41, absorption: 10, model: AL.INVERSE_DISTANCE_CLAMPED},
			{wet: true},
			{wet: true, distance: 41, absorption: 10, model: AL.INVERSE_DISTANCE_CLAMPED}
		] : [
			{},
			{angle: 180},
			{angle: 180, directAuto: false},
			{angle: 45},
			{distance: 41, absorption: 10},
			{distance: 41, absorption: 10, model: AL.INVERSE_DISTANCE_CLAMPED},
			{distance: 41, absorption: 10, model: AL.INVERSE_DISTANCE_CLAMPED, directAuto: false},
			{distance: 41, meters: 2, absorption: 10, model: AL.INVERSE_DISTANCE_CLAMPED},
			{distance: 41, maxDistance: 21, absorption: 10, model: AL.INVERSE_DISTANCE_CLAMPED},
			{distance: 41, rolloff: 0.5, absorption: 10, model: AL.INVERSE_DISTANCE_CLAMPED},
			{wet: true},
			{wet: true, angle: 180},
			{wet: true, angle: 180, wetGainAuto: false},
			{wet: true, angle: 180, wetHFAuto: false},
			{wet: true, distance: 41, absorption: 10, model: AL.INVERSE_DISTANCE_CLAMPED},
			{wet: true, distance: 41, absorption: 10, model: AL.INVERSE_DISTANCE_CLAMPED, slotAuto: false}
		];
		final source = AL.createSource();
		checkState(source);
		AL.sourcef(source, AL.CONE_INNER_ANGLE, 30);
		AL.sourcef(source, AL.CONE_OUTER_ANGLE, 150);
		AL.sourcef(source, AL.CONE_OUTER_GAIN, 0.5);
		AL.sourcef(source, AL.CONE_OUTER_GAINHF, 0.25);
		final slot = createSlot();
		final mute = AL.createFilter();
		AL.filteri(mute, AL.FILTER_TYPE, AL.FILTER_LOWPASS);
		AL.filterf(mute, AL.LOWPASS_GAIN, 0);
		final buffer = tones(stereo);
		AL.sourcei(source, AL.BUFFER, buffer);
		check(AL.getError() == AL.NO_ERROR, "configuring playback");

		final finish = () -> {
			AL.deleteSource(source);
			AL.deleteBuffer(buffer);
			AudioManager.shutdown();
		};
		#if harness_capture
		for (phase in phases)
		{
			play(source, slot, mute, phase);
			final deadline = Timer.stamp() + 4;
			while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
			{
				check(Timer.stamp() < deadline, "finishing reference playback");
				Sys.sleep(0.01);
			}
			Sys.sleep(0.16);
		}
		finish();
		#else
		playAll(source, slot, mute, phases, () -> {
			finish();
			window.close();
		});
		check(app.exec() == 0, "running the shared host");
		#end
		Sys.println("PASS Lime OpenAL air absorption, cone and automatic gain state");
	}

	private static function checkState(source:ALSource):Void
	{
		check(AL.getListenerf(AL.METERS_PER_UNIT) == 1 && AL.getSourcef(source, AL.AIR_ABSORPTION_FACTOR) == 0
			&& AL.getSourcef(source, AL.CONE_OUTER_GAINHF) == 1 && AL.getSourcei(source, AL.DIRECT_FILTER_GAINHF_AUTO) == AL.TRUE
			&& AL.getSourcei(source, AL.AUXILIARY_SEND_FILTER_GAIN_AUTO) == AL.TRUE
			&& AL.getSourcei(source, AL.AUXILIARY_SEND_FILTER_GAINHF_AUTO) == AL.TRUE && AL.getError() == AL.NO_ERROR, "reading the defaults");
		AL.listenerfv(AL.METERS_PER_UNIT, [2]);
		check(AL.getListenerfv(AL.METERS_PER_UNIT)[0] == 2, "reading the metre scale through an array");
		AL.listenerf(AL.METERS_PER_UNIT, 0);
		check(AL.getError() == AL.INVALID_VALUE && AL.getListenerf(AL.METERS_PER_UNIT) == 2, "rejecting a nonpositive metre scale");
		AL.listeneri(AL.METERS_PER_UNIT, 1);
		check(AL.getError() == AL.INVALID_ENUM, "rejecting an integer metre scale");
		AL.sourcef(source, AL.AIR_ABSORPTION_FACTOR, 11);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting an excessive air absorption factor");
		AL.sourcef(source, AL.CONE_OUTER_GAINHF, 2);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting an excessive cone gain");
		AL.sourceiv(source, AL.DIRECT_FILTER_GAINHF_AUTO, [2]);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting a non-boolean automatic flag");
	}

	private static function createSlot():ALAuxiliaryEffectSlot
	{
		final effect = AL.createEffect();
		AL.effecti(effect, AL.EFFECT_TYPE, AL.EFFECT_ECHO);
		AL.effectf(effect, AL.ECHO_DELAY, 0.02);
		AL.effectf(effect, AL.ECHO_LRDELAY, 0);
		AL.effectf(effect, AL.ECHO_FEEDBACK, 0);
		AL.effectf(effect, AL.ECHO_SPREAD, 1);
		final slot = AL.createAux();
		AL.auxi(slot, AL.EFFECTSLOT_EFFECT, effect);
		return slot;
	}

	private static function play(source:ALSource, slot:ALAuxiliaryEffectSlot, mute:ALFilter, phase:Phase):Void
	{
		AL.distanceModel(phase.model ?? AL.NONE);
		AL.listenerf(AL.METERS_PER_UNIT, phase.meters ?? 1);
		AL.source3f(source, AL.POSITION, 0, 0, -(phase.distance ?? 1));
		final angle = (phase.angle ?? 0) * Math.PI / 180;
		AL.source3f(source, AL.DIRECTION, Math.sin(angle), 0, Math.cos(angle));
		AL.sourcef(source, AL.AIR_ABSORPTION_FACTOR, phase.absorption ?? 0);
		AL.sourcef(source, AL.ROLLOFF_FACTOR, phase.rolloff ?? 1);
		AL.sourcef(source, AL.MAX_DISTANCE, phase.maxDistance ?? 1000);
		AL.sourcei(source, AL.DIRECT_FILTER_GAINHF_AUTO, (phase.directAuto ?? true) ? AL.TRUE : AL.FALSE);
		AL.sourcei(source, AL.AUXILIARY_SEND_FILTER_GAIN_AUTO, (phase.wetGainAuto ?? true) ? AL.TRUE : AL.FALSE);
		AL.sourcei(source, AL.AUXILIARY_SEND_FILTER_GAINHF_AUTO, (phase.wetHFAuto ?? true) ? AL.TRUE : AL.FALSE);
		if (phase.wet == true)
		{
			AL.auxi(slot, AL.EFFECTSLOT_AUXILIARY_SEND_AUTO, (phase.slotAuto ?? true) ? AL.TRUE : AL.FALSE);
			AL.source3i(source, AL.AUXILIARY_SEND_FILTER, slot, 0, AL.FILTER_NULL);
			AL.sourcei(source, AL.DIRECT_FILTER, mute);
		}
		else
		{
			AL.removeDirectFilter(source);
			AL.removeSend(source, 0);
		}
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "starting a modulation phase");
	}

	private static function tones(stereo:Bool):ALBuffer
	{
		final frames = 17640;
		final stride = stereo ? 4 : 2;
		final bytes = Bytes.alloc(frames * stride);
		for (frame in 0...frames)
		{
			final sample = Std.int(4096 * (Math.sin(frame * 2 * Math.PI * 100 / RATE) + Math.sin(frame * 2 * Math.PI * 10000 / RATE)));
			bytes.setUInt16(frame * stride, sample);
			if (stereo) bytes.setUInt16(frame * stride + 2, sample);
		}
		final buffer = AL.createBuffer();
		AL.bufferData(buffer, stereo ? AL.FORMAT_STEREO16 : AL.FORMAT_MONO16, UInt8Array.fromBytes(bytes), bytes.length, RATE);
		return buffer;
	}

	#if !harness_capture
	private static function playAll(source:ALSource, slot:ALAuxiliaryEffectSlot, mute:ALFilter, phases:Array<Phase>, done:Void->Void):Void
	{
		final deadline = Timer.delay(() -> throw "OpenAL modulation did not finish.", 13000);
		var index = 0;
		var waiting = false;
		var next = 0.0;
		final timer = new Timer(10);
		timer.run = () -> {
			if (waiting)
			{
				if (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING) return;
				waiting = false;
				next = Timer.stamp() + 0.16;
				return;
			}
			if (Timer.stamp() < next) return;
			if (index == phases.length)
			{
				timer.stop();
				deadline.stop();
				done();
				return;
			}
			play(source, slot, mute, phases[index++]);
			waiting = true;
		};
	}
	#end

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'OpenAL modulation failed while checking $detail.';
	}
}
