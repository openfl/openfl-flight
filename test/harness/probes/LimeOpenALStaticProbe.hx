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

class LimeOpenALStaticProbe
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
		checkStaticState();
		Sys.println("PASS Lime OpenAL static source state, buffers, offsets and handle ownership");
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

	private static function checkStaticState():Void
	{
		final alc = AudioManager.context.openal;
		final source = alc.createSource();
		final buffers = alc.genBuffers(2);
		final buffer = buffers[0];
		check(AL.isSource(source) && AL.isBuffer(buffer), "creating source and buffer objects");
		check(AL.getBufferi(buffer, AL.BITS) == 8 && AL.getBufferi(buffer, AL.CHANNELS) == 1
			&& AL.getBufferi(buffer, AL.SIZE) == 0 && AL.getBufferi(buffer, AL.FREQUENCY) == 0, "new buffer metadata");
		alc.sourceStop(source);
		alc.sourcePause(source);
		check(state(source) == AL.INITIAL && AL.getSourcei(source, AL.SOURCE_TYPE) == AL.UNDETERMINED, "initial source state");
		alc.sourcePlay(source);
		check(state(source) == AL.STOPPED, "playing without a buffer");

		final pcm = new UInt8Array(88200);
		alc.bufferData(buffer, alc.FORMAT_MONO16, pcm, pcm.length, 44100);
		check(AL.getBufferi(buffer, AL.FREQUENCY) == 44100 && AL.getBufferi(buffer, AL.CHANNELS) == 1
			&& AL.getBufferi(buffer, AL.BITS) == 16 && AL.getBufferi(buffer, AL.SIZE) == 88200, "uploaded PCM metadata");
		final current = ALC.getCurrentContext();
		final device = ALC.getContextsDevice(current);
		final other = ALC.createContext(device);
		check(ALC.makeContextCurrent(other) && AL.isBuffer(buffer) && !AL.isSource(source), "sharing buffers between contexts on a device");
		check(ALC.makeContextCurrent(current), "restoring the current context");
		ALC.destroyContext(other);

		alc.sourcei(source, alc.BUFFER, buffer);
		final attached:ALBuffer = alc.getSourcei(source, alc.BUFFER);
		check(attached == buffer && alc.getSourcei(source, alc.SOURCE_TYPE) == alc.STATIC, "attaching a static buffer");
		check(alc.getSourcei(source, alc.BUFFERS_QUEUED) == 1 && alc.getSourcei(source, alc.BUFFERS_PROCESSED) == 0, "static buffer counts");
		alc.source3f(source, alc.POSITION, -0.5, 0, 0);
		final position = alc.getSource3f(source, alc.POSITION);
		check(position.length == 3 && position[0] == -0.5 && position[1] == 0 && position[2] == 0, "position controls");
		#if !harness_capture
		alc.source3f(source, alc.POSITION, -0.5, 0.25, -1);
		final spatial = alc.getSource3f(source, alc.POSITION);
		check(spatial.length == 3 && spatial[0] == -0.5 && spatial[1] == 0.25 && spatial[2] == -1, "all position components");
		#end
		alc.sourcef(source, alc.GAIN, 0.5);
		alc.sourcef(source, alc.PITCH, 2);
		check(alc.getSourcef(source, alc.GAIN) == 0.5 && alc.getSourcef(source, alc.PITCH) == 2, "gain and pitch");
		alc.sourcef(source, alc.SEC_OFFSET, 0.25);
		check(alc.getSourcef(source, alc.SEC_OFFSET) == 0, "pending seek on a stopped source");
		alc.sourcePlay(source);
		alc.sourcePause(source);
		final offset:Int = alc.getSourcei(source, alc.SAMPLE_OFFSET);
		check(state(source) == AL.PAUSED && offset >= 11025 && offset < 13500, "pausing after a seek");
		check(alc.getSourcei(source, alc.BYTE_OFFSET) == offset * 2, "sample and byte offsets agree");
		alc.sourcei(source, alc.BUFFER, null);
		check(alc.getError() == alc.INVALID_OPERATION, "rejecting detachment while paused");
		alc.bufferData(buffer, alc.FORMAT_MONO16, pcm, pcm.length, 44100);
		check(alc.getError() == alc.INVALID_OPERATION, "rejecting an upload into an attached buffer");
		alc.deleteBuffers(buffers);
		check(alc.getError() == alc.INVALID_OPERATION && AL.isBuffer(buffers[1]), "validating the complete deletion before mutating");
		alc.sourceStop(source);
		check(state(source) == AL.STOPPED && alc.getSourcei(source, alc.SAMPLE_OFFSET) == 0, "stopping resets the offset");
		alc.sourcei(source, alc.BUFFER, null);
		alc.sourceRewind(source);
		check(state(source) == AL.INITIAL && alc.getSourcei(source, alc.SOURCE_TYPE) == alc.UNDETERMINED, "detachment and rewind");
		alc.deleteSource(source);
		alc.deleteBuffers(buffers);
		check(!AL.isSource(source) && !AL.isBuffer(buffer) && alc.getError() == alc.NO_ERROR, "disposing source and buffer objects");
	}

	#if !harness_capture
	private static function capture(done:Void->Void):Void
	{
		final byteCount = 32768 * 4;
		final pcm = Bytes.alloc(byteCount + 8);
		for (frame in 0...32768)
		{
			pcm.setUInt16(frame * 4 + 4, 8192);
			pcm.setUInt16(frame * 4 + 6, -4096);
		}
		final view = UInt8Array.fromBytes(pcm, 4, byteCount);
		final stereo = AL.createBuffer();
		AL.bufferData(stereo, AL.FORMAT_STEREO16, view, byteCount, 44100);
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, stereo);
		AL.sourcef(source, AL.GAIN, 0.5);
		AL.sourcef(source, AL.PITCH, 2);
		AL.source3f(source, AL.POSITION, 1, 0, 0);
		AL.sourcePlay(source);
		check(state(source) == AL.PLAYING, "starting stereo playback");
		final deadline = Timer.delay(() -> throw "OpenAL playback timed out.", 5000);
		final timer = new Timer(12);
		var suspended = false;
		timer.run = () -> {
			if (!suspended && AL.getSourcei(source, AL.SAMPLE_OFFSET) >= 2048)
			{
				suspended = true;
				AudioManager.suspend();
				final frozen = AL.getSourcei(source, AL.SAMPLE_OFFSET);
				Timer.delay(() -> {
					check(state(source) == AL.PLAYING && AL.getSourcei(source, AL.SAMPLE_OFFSET) == frozen, "freezing the shared mixer");
					AudioManager.resume();
				}, 140);
				return;
			}
			if (state(source) != AL.STOPPED) return;
			check(suspended, "suspending a live static source");
			timer.stop();
			AL.deleteSource(source);
			AL.deleteBuffer(stereo);
			captureLoop(() -> {
				deadline.stop();
				done();
			});
		};
	}

	private static function captureLoop(done:Void->Void):Void
	{
		final pcm = new UInt8Array(256);
		for (frame in 0...pcm.length) pcm[frame] = frame < 128 ? 192 : 96;
		final buffer = AL.createBuffer();
		AL.bufferData(buffer, AL.FORMAT_MONO8, pcm, pcm.length, 44100);
		final source = AL.createSource();
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.sourcei(source, AL.LOOPING, AL.TRUE);
		AL.source3f(source, AL.POSITION, -1, 0, 0);
		AL.sourcePlay(source);
		Timer.delay(() -> {
			check(state(source) == AL.PLAYING && AL.getSourcei(source, AL.SAMPLE_OFFSET) < 256, "playing a looping mono source");
			AL.sourceStop(source);
			AL.deleteSource(source);
			AL.deleteBuffer(buffer);
			done();
		}, 220);
	}
	#end

	private static function state(source:ALSource):Int return AL.getSourcei(source, AL.SOURCE_STATE);

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'OpenAL static audio failed while checking $detail.';
	}
}
