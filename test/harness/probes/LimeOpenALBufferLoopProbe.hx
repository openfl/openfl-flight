import haxe.Timer;
import haxe.io.Bytes;
import lime.media.AudioManager;
import lime.media.OpenALAudioContext;
import lime.media.openal.AL;
import lime.media.openal.ALBuffer;
import lime.media.openal.ALSource;
import lime.utils.UInt8Array;
#if !harness_capture
import openfl.display.Application;
#end

class LimeOpenALBufferLoopProbe
{
	private static inline final RATE = 44100;
	private static inline final BLOCK = 512;
	private static inline final LOOP_END = 3 * BLOCK;
	private static inline final TAIL_SEEK = 7 * BLOCK >> 1;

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
		final points = alc.getEnumValue("AL_LOOP_POINTS_SOFT");
		check(points == 0x2015 && AL.getEnumValue("AL_BITS") == AL.BITS
			&& AL.getEnumValue("al_loop_points_soft") == 0 && AL.getEnumValue("AL_UNKNOWN") == 0, "looking up enum names");
		check(alc.isExtensionPresent("al_soft_loop_points") && !alc.isExtensionPresent("AL_UNKNOWN")
			&& alc.getString(AL.EXTENSIONS).split(" ").contains("AL_SOFT_loop_points"), "discovering loop point support");
		final buffer = alc.createBuffer();
		checkValues(alc.getBufferiv(buffer, points, 2), [0, 0], "new buffer loop points");
		alc.bufferiv(buffer, points, [0, 1]);
		check(alc.getError() == AL.INVALID_VALUE, "rejecting loop points on an empty buffer");
		final samples = makeSamples();
		alc.bufferData(buffer, AL.FORMAT_MONO16, samples, samples.length, RATE);
		checkBufferProperties(alc, buffer, points);
		alc.bufferData(buffer, AL.FORMAT_MONO16, samples, samples.length, RATE);
		checkValues(alc.getBufferiv(buffer, points, 2), [0, 4 * BLOCK], "resetting loop points on upload");
		alc.bufferiv(buffer, points, [BLOCK, LOOP_END]);
		final source = AL.createSource();
		alc.sourcei(source, AL.BUFFER, buffer);
		alc.bufferiv(buffer, points, [0, 4 * BLOCK]);
		check(alc.getError() == AL.INVALID_OPERATION, "rejecting a loop change on an attached buffer");
		checkValues(alc.getBufferiv(buffer, points, 2), [BLOCK, LOOP_END], "preserving the attached loop points");
		AL.sourcei(source, AL.LOOPING, AL.TRUE);
		AL.sourcePlay(source);
		#if harness_capture
		Sys.sleep(0.17);
		finishLoop(source);
		waitReference(source);
		Sys.sleep(0.16);
		playTail(source);
		waitReference(source);
		Sys.sleep(0.16);
		playStream(source, buffer);
		Sys.sleep(0.17);
		check(AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "looping the streaming queue");
		cleanup(source, buffer);
		#else
		final deadline = Timer.delay(() -> throw "OpenAL buffer loops did not finish.", 8000);
		Timer.delay(() -> {
			finishLoop(source);
			whenStopped(source, () -> {
				playTail(source);
				whenStopped(source, () -> {
					playStream(source, buffer);
					Timer.delay(() -> {
						check(AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "looping the streaming queue");
						AL.sourceStop(source);
						Timer.delay(() -> playSlowLoop(source, buffer, () -> {
							deadline.stop();
							cleanup(source, buffer);
							window.close();
						}), 160);
					}, 170);
				});
			});
		}, 170);
		check(app.exec() == 0, "running the shared host");
		#end
		Sys.println("PASS Lime OpenAL buffer properties, loop points and playback modes");
	}

	private static function checkBufferProperties(alc:OpenALAudioContext, buffer:ALBuffer, points:Int):Void
	{
		checkValues(alc.getBufferiv(buffer, points, 3), [0, 4 * BLOCK, 0], "default loop points after upload");
		checkValues(alc.getBufferiv(buffer, AL.FREQUENCY, 2), [RATE, 0], "sampling rate vector");
		checkValues(alc.getBufferiv(buffer, AL.CHANNELS, 2), [1, 0], "channel metadata vector");
		checkValues(alc.getBufferiv(buffer, AL.SIZE, 2), [8 * BLOCK, 0], "byte size vector");
		check(alc.getBufferf(buffer, AL.FREQUENCY) == 0 && alc.getError() == AL.INVALID_ENUM, "rejecting a float metadata query");
		checkValues(alc.getBuffer3i(buffer, points), [0, 0, 0], "rejecting an integer triplet query");
		check(alc.getError() == AL.INVALID_ENUM, "reporting an unsupported triplet query");
		checkValues(alc.getBufferfv(buffer, AL.BITS, 2), [0, 0], "rejecting a float vector query");
		check(alc.getError() == AL.INVALID_ENUM, "reporting an unsupported float vector query");
		alc.bufferi(buffer, AL.FREQUENCY, 22050);
		check(alc.getError() == AL.INVALID_ENUM, "rejecting changes to PCM metadata");
		alc.buffer3f(buffer, points, 0, 1, 0);
		check(alc.getError() == AL.INVALID_ENUM, "rejecting float loop points");
		alc.bufferiv(buffer, points, [BLOCK, LOOP_END]);
		for (invalid in [[-1, LOOP_END], [BLOCK, BLOCK], [BLOCK, 4 * BLOCK + 1]])
		{
			alc.bufferiv(buffer, points, invalid);
			check(alc.getError() == AL.INVALID_VALUE, "rejecting an invalid loop range");
			checkValues(alc.getBufferiv(buffer, points, 2), [BLOCK, LOOP_END], "retaining the previous loop range");
		}
	}

	private static function makeSamples():UInt8Array
	{
		final bytes = Bytes.alloc(8 * BLOCK);
		for (frame in 0...4 * BLOCK) bytes.setUInt16(frame * 2, (Std.int(frame / BLOCK) + 1) * 4096);
		return UInt8Array.fromBytes(bytes);
	}

	private static function finishLoop(source:ALSource):Void
	{
		final offset:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
		check(AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING && offset >= BLOCK && offset < LOOP_END,
			"reporting a cursor inside the repeated range");
		AL.sourcei(source, AL.LOOPING, AL.FALSE);
	}

	private static function playTail(source:ALSource):Void
	{
		AL.sourcei(source, AL.SAMPLE_OFFSET, TAIL_SEEK);
		AL.sourcei(source, AL.LOOPING, AL.TRUE);
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR, "seeking beyond the loop end");
	}

	private static function playStream(source:ALSource, buffer:ALBuffer):Void
	{
		AL.sourcei(source, AL.BUFFER, null);
		AL.sourceQueueBuffers(source, 2, [buffer, buffer]);
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR && AL.getSourcei(source, AL.SOURCE_TYPE) == AL.STREAMING, "starting queued playback");
	}

	private static function cleanup(source:ALSource, buffer:ALBuffer):Void
	{
		AL.deleteSource(source);
		AL.deleteBuffer(buffer);
		AudioManager.shutdown();
	}

	#if harness_capture
	private static function waitReference(source:ALSource):Void
	{
		final deadline = Timer.stamp() + 2;
		while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
		{
			check(Timer.stamp() < deadline, "finishing the one-shot tail");
			Sys.sleep(0.005);
		}
	}
	#else
	private static function whenStopped(source:ALSource, done:Void->Void):Void
	{
		final timer = new Timer(5);
		timer.run = () -> {
			if (AL.getSourcei(source, AL.SOURCE_STATE) != AL.STOPPED) return;
			timer.stop();
			Timer.delay(done, 160);
		};
	}

	private static function playSlowLoop(source:ALSource, buffer:ALBuffer, done:Void->Void):Void
	{
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.sourcef(source, AL.PITCH, 0.5);
		AL.sourcePlay(source);
		check(AL.getError() == AL.NO_ERROR, "starting the half-speed loop");
		Timer.delay(() -> {
			check(AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING, "retaining the half-speed loop");
			done();
		}, 170);
	}
	#end

	private static function checkValues<T>(actual:Array<T>, expected:Array<T>, detail:String):Void
	{
		check(actual.length == expected.length, detail);
		for (i in 0...expected.length) check(actual[i] == expected[i], detail);
	}

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'OpenAL buffer loops failed while checking $detail.';
	}
}
