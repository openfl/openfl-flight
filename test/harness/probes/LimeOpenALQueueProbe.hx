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

class LimeOpenALQueueProbe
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
		checkQueueState();
		Sys.println("PASS Lime OpenAL queue state, format validation, offsets and processed buffers");
		#if harness_capture
		AudioManager.shutdown();
		#else
		if (Sys.getEnv("OPENFL_AL_CAPTURE") == "1")
		{
			capture(() -> {
				AudioManager.shutdown();
				window.close();
			});
			check(app.exec() == 0, "running the shared host");
		}
		else
		{
			AudioManager.shutdown();
			window.close();
		}
		#end
	}

	private static function checkQueueState():Void
	{
		final alc = AudioManager.context.openal;
		final source = alc.createSource();
		final buffers = alc.genBuffers(4);
		final pcm = new UInt8Array(88200);
		for (i in 0...3) alc.bufferData(buffers[i], alc.FORMAT_MONO16, pcm, pcm.length, 44100);
		alc.bufferData(buffers[3], alc.FORMAT_MONO16, pcm, pcm.length, 22050);
		alc.sourceQueueBuffers(source, 0, []);
		check(alc.getSourcei(source, alc.SOURCE_TYPE) == alc.UNDETERMINED && alc.getError() == alc.NO_ERROR, "empty enqueue");
		alc.sourceQueueBuffers(source, 2, [buffers[0], buffers[3]]);
		check(alc.getError() == alc.INVALID_OPERATION && queued(source) == 0, "rejecting incompatible formats before attaching any buffer");
		alc.sourceQueueBuffers(source, 2, [buffers[0], buffers[1], buffers[3]]);
		check(alc.getSourcei(source, alc.SOURCE_TYPE) == alc.STREAMING && queued(source) == 2 && processed(source) == 0, "streaming count and type");
		alc.sourceUnqueueBuffers(source, 1);
		check(alc.getError() == alc.INVALID_VALUE && queued(source) == 2, "rejecting an unprocessed dequeue");
		alc.sourceStop(source);
		check(state(source) == alc.INITIAL && processed(source) == 0, "stopping an unused queue");

		alc.sourcePlay(source);
		alc.sourcePause(source);
		alc.sourcei(source, alc.SAMPLE_OFFSET, 46305);
		check(state(source) == alc.PAUSED && processed(source) == 1 && alc.getSourcei(source, alc.SAMPLE_OFFSET) == 46305, "seeking across a buffer boundary");
		final first = alc.sourceUnqueueBuffers(source, 1);
		check(first.length == 1 && queued(source) == 1 && processed(source) == 0 && alc.getSourcei(source, alc.SAMPLE_OFFSET) == 2205,
			"rebasing the public offset after dequeuing");
		#if !harness_capture
		check(first[0] == buffers[0], "returning the oldest buffer handle");
		#end
		alc.sourceQueueBuffer(source, buffers[2]);
		check(queued(source) == 2 && state(source) == alc.PAUSED && alc.getSourcei(source, alc.SAMPLE_OFFSET) == 2205, "appending while paused");
		alc.sourcePlay(source);
		alc.sourceStop(source);
		alc.sourceQueueBuffer(source, buffers[0]);
		check(state(source) == alc.STOPPED && queued(source) == 3 && processed(source) == 3, "appending to a stopped source");
		alc.sourcei(source, alc.LOOPING, alc.TRUE);
		check(processed(source) == 0, "retaining buffers on looping sources");
		alc.sourcei(source, alc.LOOPING, alc.FALSE);
		check(processed(source) == 3, "reporting processed buffers after disabling looping");
		alc.sourceRewind(source);
		check(state(source) == alc.INITIAL && processed(source) == 0 && queued(source) == 3, "rewinding the whole queue");
		alc.sourcei(source, alc.BUFFER, buffers[0]);
		check(alc.getSourcei(source, alc.SOURCE_TYPE) == alc.STATIC && queued(source) == 1, "replacing the queue with a static buffer");
		alc.sourceQueueBuffer(source, buffers[1]);
		check(alc.getError() == alc.INVALID_OPERATION && queued(source) == 1, "rejecting enqueue on a static source");
		alc.sourcei(source, alc.BUFFER, null);
		check(alc.getSourcei(source, alc.SOURCE_TYPE) == alc.UNDETERMINED && queued(source) == 0, "detaching the buffer");
		alc.deleteSource(source);
		alc.deleteBuffers(buffers);
		check(alc.getError() == alc.NO_ERROR, "releasing every retained buffer");
	}

	#if !harness_capture
	private static function capture(done:Void->Void):Void
	{
		final first = stereo(8192, 8192, -4096);
		final second = stereo(6144, -16384, 4096);
		final third = stereo(4096, 12288, -8192);
		final source = AL.createSource();
		AL.sourceQueueBuffers(source, 2, [first, second]);
		AL.sourcePlay(source);
		check(state(source) == AL.PLAYING, "starting queued playback");
		final deadline = Timer.delay(() -> throw "OpenAL queue playback timed out.", 5000);
		var appended = false;
		final timer = new Timer(10);
		timer.run = () -> {
			if (!appended && processed(source) == 1)
			{
				check(state(source) == AL.PLAYING, "processing a buffer before the stream ends");
				check(AL.sourceUnqueueBuffer(source) == first, "returning the completed buffer during playback");
				AL.deleteBuffer(first);
				AL.sourceQueueBuffer(source, third);
				check(AL.getError() == AL.NO_ERROR && queued(source) == 2, "extending the live queue");
				appended = true;
			}
			if (state(source) != AL.STOPPED) return;
			timer.stop();
			check(appended && processed(source) == 2, "playing through the appended buffer");
			final rest = AL.sourceUnqueueBuffers(source, 2);
			check(rest.length == 2 && rest[0] == second && rest[1] == third && queued(source) == 0, "returning the remaining handles in order");
			AL.deleteSource(source);
			AL.deleteBuffers(rest);
			captureLoop(() -> {
				deadline.stop();
				done();
			});
		};
	}

	private static function captureLoop(done:Void->Void):Void
	{
		final first = stereo(128, -4096, -12288, 22050);
		final second = stereo(256, 4096, 16384, 22050);
		final source = AL.createSource();
		AL.sourceQueueBuffers(source, 2, [first, second]);
		AL.sourcei(source, AL.LOOPING, AL.TRUE);
		AL.sourcePlay(source);
		Timer.delay(() -> {
			check(state(source) == AL.PLAYING && processed(source) == 0 && AL.getSourcei(source, AL.SAMPLE_OFFSET) < 384, "looping the entire queue");
			AL.sourceStop(source);
			AL.sourcei(source, AL.LOOPING, AL.FALSE);
			check(processed(source) == 2, "stopping a looping queue");
			final rest = AL.sourceUnqueueBuffers(source, 2);
			check(rest.length == 2 && rest[0] == first && rest[1] == second, "preserving the loop's queue order");
			AL.deleteSource(source);
			AL.deleteBuffers(rest);
			done();
		}, 220);
	}

	private static function stereo(frames:Int, left:Int, right:Int, frequency:Int = 44100):ALBuffer
	{
		final bytes = Bytes.alloc(frames * 4);
		for (frame in 0...frames)
		{
			bytes.setUInt16(frame * 4, left);
			bytes.setUInt16(frame * 4 + 2, right);
		}
		final buffer = AL.createBuffer();
		AL.bufferData(buffer, AL.FORMAT_STEREO16, UInt8Array.fromBytes(bytes), bytes.length, frequency);
		return buffer;
	}
	#end

	private static function state(source:ALSource):Int return AL.getSourcei(source, AL.SOURCE_STATE);
	private static function queued(source:ALSource):Int return AL.getSourcei(source, AL.BUFFERS_QUEUED);
	private static function processed(source:ALSource):Int return AL.getSourcei(source, AL.BUFFERS_PROCESSED);

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'OpenAL audio queue failed while checking $detail.';
	}
}
