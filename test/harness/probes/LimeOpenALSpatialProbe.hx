import haxe.Timer;
import haxe.io.Bytes;
import lime.media.AudioManager;
import lime.media.openal.AL;
import lime.media.openal.ALC;
import lime.media.openal.ALBuffer;
import lime.media.openal.ALSource;
import lime.utils.UInt8Array;
#if !harness_capture
import openfl.display.Application;
#end

class LimeOpenALSpatialProbe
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
		check(ALC.getCurrentContext() != null, "opening the context");
		checkListenerState();
		Sys.println("PASS Lime OpenAL listener pose, gain, distance models and Doppler controls");
		checkSourceArrays();
		Sys.println("PASS Lime OpenAL source arrays, numeric buffer names and validation");
		AudioManager.shutdown();
		#if !harness_capture
		if (Sys.getEnv("OPENFL_AL_CAPTURE") == "1")
		{
			AudioManager.init();
			capture(() -> {
				AudioManager.shutdown();
				window.close();
			});
			check(app.exec() == 0, "running the shared host");
		}
		else window.close();
		#end
	}

	private static function checkListenerState():Void
	{
		final alc = AudioManager.context.openal;
		check(alc.getListenerf(alc.GAIN) == 1 && alc.getFloat(alc.DOPPLER_FACTOR) == 1 && alc.getFloat(alc.DOPPLER_VELOCITY) == 1
			&& Math.abs(alc.getFloat(alc.SPEED_OF_SOUND) - 343.3) < 0.001
			&& alc.getInteger(alc.DISTANCE_MODEL) == alc.INVERSE_DISTANCE_CLAMPED, "listener and distance defaults");
		checkVector(alc.getListenerfv(alc.ORIENTATION, 6), [0, 0, -1, 0, 1, 0], "default orientation");
		alc.listener3f(alc.POSITION, 1, 2, 3);
		checkVector(alc.getListenerfv(alc.POSITION, 3), [1, 2, 3], "listener position");
		#if !harness_capture
		checkVector(alc.getListener3f(alc.POSITION), [1, 2, 3], "reading a float triplet");
		checkVector([for (value in alc.getListener3i(alc.POSITION)) value * 1.0], [1, 2, 3], "reading an integer triplet");
		#end
		alc.listeneriv(alc.POSITION, [8, 7, 6]);
		checkVector([for (value in alc.getListeneriv(alc.POSITION, 3)) value * 1.0], [8, 7, 6], "integer listener position");
		alc.listener3i(alc.VELOCITY, 9, 8, 7);
		checkVector(alc.getListenerfv(alc.VELOCITY, 3), [9, 8, 7], "listener velocity");
		alc.listenerfv(alc.ORIENTATION, [1, 0, 0, 0, 1, 0]);
		checkVector(alc.getListenerfv(alc.ORIENTATION, 6), [1, 0, 0, 0, 1, 0], "setting orientation");
		alc.listenerf(alc.GAIN, 0.5);
		alc.dopplerFactor(0.5);
		alc.dopplerVelocity(2);
		alc.speedOfSound(300);
		alc.distanceModel(alc.LINEAR_DISTANCE);
		check(alc.getListenerf(alc.GAIN) == 0.5 && alc.getFloatv(alc.DOPPLER_FACTOR)[0] == 0.5 && alc.getDouble(alc.DOPPLER_VELOCITY) == 2
			&& alc.getInteger(alc.SPEED_OF_SOUND) == 300 && alc.getIntegerv(alc.DISTANCE_MODEL)[0] == alc.LINEAR_DISTANCE
			&& alc.getError() == alc.NO_ERROR, "setting the listener and environment");
		check(alc.getBoolean(alc.DOPPLER_FACTOR) && alc.getBooleanv(alc.DOPPLER_FACTOR)[0], "boolean queries on a nonzero control");
		alc.dopplerVelocity(0);
		check(alc.getFloat(alc.DOPPLER_VELOCITY) == 0 && !alc.getBoolean(alc.DOPPLER_VELOCITY) && alc.getError() == alc.NO_ERROR,
			"accepting a zero Doppler velocity");
		alc.listenerf(alc.GAIN, -1);
		check(alc.getError() == alc.INVALID_VALUE && alc.getListenerf(alc.GAIN) == 0.5, "rejecting negative listener gain");
		alc.listeneri(alc.GAIN, 2);
		check(alc.getError() == alc.INVALID_ENUM, "rejecting integer listener gain");
		alc.distanceModel(-1);
		check(alc.getError() == alc.INVALID_VALUE && alc.getInteger(alc.DISTANCE_MODEL) == alc.LINEAR_DISTANCE, "rejecting an unknown distance model");
		alc.speedOfSound(0);
		check(alc.getError() == alc.INVALID_VALUE && alc.getInteger(alc.SPEED_OF_SOUND) == 300, "rejecting a nonpositive speed of sound");

		final first = alc.getCurrentContext();
		final other = alc.createContext(alc.getContextsDevice(first));
		check(other != null && alc.makeContextCurrent(other), "opening a second listener");
		check(alc.getListenerf(alc.GAIN) == 1 && alc.getInteger(alc.DISTANCE_MODEL) == alc.INVERSE_DISTANCE_CLAMPED, "isolating context settings");
		check(alc.makeContextCurrent(first) && alc.getListenerf(alc.GAIN) == 0.5, "restoring the first listener settings");
		alc.destroyContext(other);
	}

	private static function checkSourceArrays():Void
	{
		final alc = AudioManager.context.openal;
		final source = alc.createSource();
		alc.sourcefv(source, AL.POSITION, [1.5, -2.75, 3.125]);
		checkVector(AL.getSourcefv(source, AL.POSITION, 3), [1.5, -2.75, 3.125], "float source position");
		checkVector([for (value in alc.getSourceiv(source, AL.POSITION, 4)) value * 1.0], [1, -2, 3, 0], "integer source position and padding");
		alc.sourceiv(source, AL.VELOCITY, [1, -2, 3]);
		checkVector(AL.getSourcefv(source, AL.VELOCITY, 3), [1, -2, 3], "integer source velocity");
		alc.sourcefv(source, AL.GAIN, [0.75, 0.25]);
		checkVector(AL.getSourcefv(source, AL.GAIN, 2), [0.75, 0], "scalar gain and padding");
		#if !harness_capture
		checkVector(alc.getSourcefv(source, AL.VELOCITY, 3), [1, -2, 3], "context float getter count");
		alc.sourceiv(source, AL.VELOCITY, [5, 6]);
		check(alc.getError() == AL.INVALID_VALUE, "rejecting a short input array");
		checkVector(AL.getSourcefv(source, AL.VELOCITY, 3), [1, -2, 3], "retaining the vector after a rejected update");
		#end
		alc.sourceiv(source, AL.LOOPING, [AL.TRUE]);
		check(alc.getSourcefv(source, AL.LOOPING)[0] == AL.TRUE, "reading a boolean property as float");
		alc.sourcefv(source, AL.LOOPING, [0.5]);
		check(alc.getSourceiv(source, AL.LOOPING)[0] == AL.FALSE, "truncating float loop control");
		alc.sourcefv(source, AL.LOOPING, [2]);
		check(alc.getError() == AL.INVALID_VALUE, "rejecting an out-of-range loop control");
		alc.sourceiv(source, AL.SOURCE_STATE, [AL.PLAYING]);
		check(alc.getError() == AL.INVALID_OPERATION && alc.getSourcefv(source, AL.SOURCE_STATE)[0] == AL.INITIAL,
			"protecting the source transport state");

		final buffer = alc.createBuffer();
		alc.sourcei(source, AL.BUFFER, buffer);
		final name = alc.getSourceiv(source, AL.BUFFER)[0];
		check(name > 0 && alc.getError() == AL.NO_ERROR, "reading a buffer name");
		alc.sourceiv(source, AL.BUFFER, [0]);
		check(alc.getSourceiv(source, AL.BUFFER)[0] == 0, "clearing the static attachment by name");
		alc.sourceiv(source, AL.BUFFER, [name]);
		check(alc.getSourcei(source, AL.BUFFER) == buffer && alc.getError() == AL.NO_ERROR, "restoring the static attachment by name");
		checkVector(AL.getSourcefv(source, AL.BUFFER, 2), [0, 0], "float query for a buffer name");
		check(alc.getError() == AL.INVALID_ENUM, "rejecting a floating-point buffer name query");
		alc.deleteSource(source);
		alc.deleteBuffer(buffer);
		check(alc.getError() == AL.NO_ERROR, "deleting buffer and source after name attachment");
	}

	#if !harness_capture
	private static function capture(done:Void->Void):Void
	{
		final deadline = Timer.delay(() -> throw "OpenAL spatial playback timed out.", 8000);
		final buffer = mono(32768, 16384);
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.sourceiv(source, AL.POSITION, [4, 0, 0]);
		AL.sourcefv(source, AL.GAIN, [0.8]);
		AL.listenerf(AL.GAIN, 0.5);
		AL.sourcePlay(source);
		final context = ALC.getCurrentContext();
		var phase = 0;
		final timer = new Timer(10);
		timer.run = () -> {
			final frame:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
			if (phase == 0 && frame >= 4096)
			{
				ALC.suspendContext(context);
				AL.listenerfv(AL.ORIENTATION, [0, 0, 1, 0, 1, 0]);
				phase++;
			}
			else if (phase == 1 && frame >= 8192)
			{
				ALC.processContext(context);
				phase++;
			}
			else if (phase == 2 && frame >= 16384)
			{
				AL.listener3f(AL.POSITION, 3, 0, 0);
				phase++;
			}
			else if (phase == 3 && frame >= 24576)
			{
				AL.listenerf(AL.GAIN, 0.25);
				phase++;
			}
			if (AL.getSourcei(source, AL.SOURCE_STATE) != AL.STOPPED) return;
			timer.stop();
			check(phase == 4, "applying all live mixer changes");
			release(source, buffer);
			captureCone(() -> captureRelative(() -> captureDoppler(() -> {
				deadline.stop();
				done();
			})));
		};
	}

	private static function captureCone(done:Void->Void):Void
	{
		AL.listenerfv(AL.ORIENTATION, [0, 0, -1, 0, 1, 0]);
		AL.listener3f(AL.POSITION, 0, 0, 0);
		AL.listenerf(AL.GAIN, 1);
		AL.distanceModel(AL.LINEAR_DISTANCE_CLAMPED);
		final buffer = mono(4096, 16384);
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.source3f(source, AL.POSITION, 0, 0, -3);
		AL.source3f(source, AL.DIRECTION, 0, 0, -1);
		AL.sourcef(source, AL.MAX_DISTANCE, 5);
		AL.sourcef(source, AL.CONE_INNER_ANGLE, 30);
		AL.sourcef(source, AL.CONE_OUTER_ANGLE, 60);
		AL.sourcef(source, AL.CONE_OUTER_GAIN, 0.25);
		playToEnd(source, buffer, done);
	}

	private static function captureRelative(done:Void->Void):Void
	{
		AL.listenerfv(AL.ORIENTATION, [0, 0, 1, 0, 1, 0]);
		AL.listener3f(AL.POSITION, 20, 0, 0);
		AL.distanceModel(AL.EXPONENT_DISTANCE_CLAMPED);
		final buffer = mono(4096, 16384);
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.sourceiv(source, AL.SOURCE_RELATIVE, [AL.TRUE]);
		AL.sourcefv(source, AL.POSITION, [2, 0, 0]);
		playToEnd(source, buffer, done);
	}

	private static function captureDoppler(done:Void->Void):Void
	{
		AL.listenerfv(AL.ORIENTATION, [0, 0, -1, 0, 1, 0]);
		AL.listener3f(AL.POSITION, 0, 0, 0);
		AL.distanceModel(AL.NONE);
		AL.speedOfSound(100);
		final buffer = mono(4096, 12288);
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.source3f(source, AL.POSITION, -1, 0, 0);
		AL.source3f(source, AL.VELOCITY, -100, 0, 0);
		check(AL.getSourcef(source, AL.PITCH) == 1, "retaining the source's requested pitch");
		playToEnd(source, buffer, done);
	}

	private static function playToEnd(source:ALSource, buffer:ALBuffer, done:Void->Void):Void
	{
		AL.sourcePlay(source);
		check(AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "starting a spatial source");
		final timer = new Timer(10);
		timer.run = () -> {
			if (AL.getSourcei(source, AL.SOURCE_STATE) != AL.STOPPED) return;
			timer.stop();
			release(source, buffer);
			done();
		};
	}

	private static function release(source:ALSource, buffer:ALBuffer):Void
	{
		AL.deleteSource(source);
		AL.deleteBuffer(buffer);
		check(AL.getError() == AL.NO_ERROR, "releasing the spatial source");
	}

	private static function mono(frames:Int, sample:Int):ALBuffer
	{
		final bytes = Bytes.alloc(frames * 2);
		for (frame in 0...frames) bytes.setUInt16(frame * 2, sample);
		final buffer = AL.createBuffer();
		AL.bufferData(buffer, AL.FORMAT_MONO16, UInt8Array.fromBytes(bytes), bytes.length, 44100);
		return buffer;
	}
	#end

	private static function checkVector(actual:Array<Float>, expected:Array<Float>, detail:String):Void
	{
		check(actual.length == expected.length, detail);
		for (i in 0...expected.length) check(actual[i] == expected[i], detail);
	}

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'OpenAL spatial audio failed while checking $detail.';
	}
}
