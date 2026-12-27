import haxe.Timer;
import haxe.io.Bytes;
import lime.math.Vector4;
import lime.media.AudioBuffer;
import lime.media.AudioManager;
import lime.media.AudioSource;
import lime.media.openal.AL;
import lime.media.openal.ALC;
import lime.utils.UInt8Array;
#if !harness_capture
import lime.media.vorbis.VorbisFile;
import openfl.display.Application;
#end

class LimeAudioSourceListenerProbe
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
		checkSourceProperties();
		Sys.println("PASS Lime AudioSource listener integration and requested source properties");
		AudioManager.shutdown();
		#if !harness_capture
		if (Sys.getEnv("OPENFL_AL_CAPTURE") == "1")
		{
			capture(() -> {
				AudioManager.shutdown();
				window.close();
			});
			check(app.exec() == 0, "running the shared host");
		}
		else window.close();
		#end
	}

	private static function checkSourceProperties():Void
	{
		final buffer = pcm(4096, 16384);
		final source = new AudioSource(buffer);
		AL.distanceModel(AL.LINEAR_DISTANCE_CLAMPED);
		source.position = new Vector4(-1, 0, 0, 1);
		check(source.position.x == -1 && AL.getInteger(AL.DISTANCE_MODEL) == AL.NONE, "position selecting the unattenuated model");
		#if !harness_capture
		source.position = new Vector4(1, 2, 3, 4);
		check(source.position.x == 1 && source.position.y == 2 && source.position.z == 3 && source.position.w == 4, "retaining all source coordinates");
		#end
		source.gain = 0.5;
		source.pitch = 1.5;
		AL.listenerf(AL.GAIN, 0.25);
		check(source.gain == 0.5 && source.pitch == 1.5 && AL.getListenerf(AL.GAIN) == 0.25 && AL.getError() == AL.NO_ERROR,
			"keeping the requested source gain and pitch");
		source.dispose();
		buffer.dispose();
	}

	#if !harness_capture
	private static function capture(done:Void->Void):Void
	{
		final buffer = pcm(32768, 16384);
		final source = new AudioSource(buffer);
		source.position = new Vector4(4, 0, 0);
		final primary = ALC.getCurrentContext();
		check(AudioManager.context != null && primary != null, "lazily opening the listener for native playback");
		final other = ALC.createContext(ALC.getContextsDevice(primary));
		check(other != null, "creating another context");
		source.gain = 0.8;
		AL.distanceModel(AL.INVERSE_DISTANCE_CLAMPED);
		AL.listenerf(AL.GAIN, 0.5);
		final timeout = Timer.delay(() -> throw "Lime AudioSource listener playback timed out.", 8000);
		var phase = 0;
		final timer = new Timer(10);
		timer.run = () -> {
			if (phase == 0 && source.currentTime >= 90)
			{
				check(ALC.makeContextCurrent(other), "selecting the other context");
				AL.listenerf(AL.GAIN, 0);
				phase++;
			}
			else if (phase == 1 && source.currentTime >= 220)
			{
				check(ALC.makeContextCurrent(primary), "restoring the playback context");
				AL.listenerfv(AL.ORIENTATION, [0, 0, 1, 0, 1, 0]);
				phase++;
			}
			else if (phase == 2 && source.currentTime >= 340)
			{
				AL.listener3f(AL.POSITION, 3, 0, 0);
				phase++;
			}
			else if (phase == 3 && source.currentTime >= 500)
			{
				AL.listenerf(AL.GAIN, 0.25);
				phase++;
			}
		};
		source.onComplete.add(() -> {
			timer.stop();
			check(phase == 4 && source.gain == 0.8, "completing all live listener changes");
			source.dispose();
			buffer.dispose();
			ALC.destroyContext(other);
			captureStereo(() -> captureDoppler(() -> checkContextClose(primary, () -> captureMutedStream(() -> {
				timeout.stop();
				done();
			}))));
		}, true);
		source.play();
	}

	private static function captureStereo(done:Void->Void):Void
	{
		final buffer = pcm(4096, 16384, -8192);
		final source = new AudioSource(buffer);
		source.position = new Vector4(4, 0, 0);
		source.gain = 0.8;
		source.onComplete.add(() -> {
			source.dispose();
			buffer.dispose();
			done();
		}, true);
		source.play();
	}

	private static function captureDoppler(done:Void->Void):Void
	{
		AL.listenerfv(AL.ORIENTATION, [0, 0, -1, 0, 1, 0]);
		AL.listener3f(AL.POSITION, 0, 0, 0);
		AL.listenerf(AL.GAIN, 1);
		AL.speedOfSound(100);
		AL.listener3f(AL.VELOCITY, 50, 0, 0);
		final buffer = pcm(4096, 12288);
		final source = new AudioSource(buffer);
		source.position = new Vector4(-1, 0, 0);
		source.onComplete.add(() -> {
			check(source.pitch == 1, "leaving the requested pitch at one during Doppler playback");
			source.dispose();
			buffer.dispose();
			done();
		}, true);
		source.play();
	}

	private static function checkContextClose(primary:lime.media.openal.ALContext, done:Void->Void):Void
	{
		final context = ALC.createContext(ALC.getContextsDevice(primary));
		check(ALC.makeContextCurrent(context), "selecting the last playback context");
		final buffer = pcm(32768, 14336, -12288);
		final source = new AudioSource(buffer);
		source.onComplete.add(() -> throw "Destroying a context completed its source.");
		source.play();
		final timer = new Timer(10);
		timer.run = () -> {
			if (source.currentTime < 135) return;
			timer.stop();
			check(ALC.makeContextCurrent(primary), "leaving the context before destroying it");
			ALC.destroyContext(context);
			check(source.currentTime == 0 && AL.getError() == AL.NO_ERROR, "stopping the source when its context closes");
			Timer.delay(() -> {
				source.dispose();
				buffer.dispose();
				done();
			}, 120);
		};
	}

	private static function captureMutedStream(done:Void->Void):Void
	{
		final file = VorbisFile.fromFile(Sys.args()[0]);
		check(file != null, "opening the Vorbis test stream");
		final buffer = AudioBuffer.fromVorbisFile(file);
		final source = new AudioSource(buffer);
		AL.listenerf(AL.GAIN, 0);
		source.onComplete.add(() -> {
			check(source.currentTime == source.length && source.currentTime > 0 && source.gain == 1, "advancing a listener-muted stream");
			source.dispose();
			buffer.dispose();
			file.clear();
			done();
		}, true);
		source.play();
	}
	#end

	private static function pcm(frames:Int, left:Int, ?right:Int):AudioBuffer
	{
		final buffer = new AudioBuffer();
		buffer.channels = right == null ? 1 : 2;
		buffer.sampleRate = 44100;
		buffer.bitsPerSample = 16;
		final bytes = Bytes.alloc(frames * buffer.channels * 2);
		for (frame in 0...frames)
		{
			final offset = frame * buffer.channels * 2;
			bytes.setUInt16(offset, left);
			if (right != null) bytes.setUInt16(offset + 2, right);
		}
		buffer.data = UInt8Array.fromBytes(bytes);
		return buffer;
	}

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Lime AudioSource listener failed while checking $detail.';
	}
}
