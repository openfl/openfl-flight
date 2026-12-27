import haxe.Timer;
import haxe.io.Path;
#if lime_flight
import lime.media.AudioBuffer;
#end
import openfl.display.Application;
import openfl.display.Window;
import openfl.events.Event;
import openfl.media.Sound;
import openfl.media.SoundTransform;
import openfl.utils.AssetLibrary;
import openfl.utils.AssetManifest;
import openfl.utils.Assets;

@:access(openfl.media.Sound)
class SoundAudioBufferProbe
{
	static function main():Void
	{
		final path = Sys.args()[0];
		final app = new Application();
		final window = app.createWindow(cast {
			width: 32,
			height: 32,
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
		});
		final timeout = Timer.delay(() -> throw "The OpenFL audio buffer check timed out.", 8000);
		final manifest = new AssetManifest();
		manifest.rootPath = Path.directory(path);
		manifest.addSound([Path.withoutDirectory(path)], "tone");
		Assets.registerLibrary("buffer-probe", AssetLibrary.fromManifest(manifest));
		final sound = Assets.getMusic("buffer-probe:tone", false);
		if (sound == null || sound.length <= 0 || sound.__musicStream == null)
			throw "Assets.getMusic did not open a seekable Vorbis stream.";

		final playback = sound.play(0, 2, new SoundTransform(0.75, 0));
		playback.addEventListener(Event.SOUND_COMPLETE, _ -> {
			if (@:privateAccess playback.__audioSource.loops != 0)
				throw "Music completed before the second loop.";
			if (playback.position != 0) throw "The streamed channel retained a position after completion.";
			sound.close();
			if (sound.length != 0) throw "Closing the streamed music retained its duration.";
			Sys.println("PASS streamed Assets.getMusic");
			#if lime_flight
			verifyBuffer(path, window, timeout);
			#else
			timeout.stop();
			window.close();
			#end
		});
		if (Sys.getEnv("OPENFL_FLIGHT_AUDIO_STALL") == "1") Sys.sleep(0.1);
		if (app.exec() != 0) throw "The audio buffer probe failed.";
	}

	#if lime_flight
	private static function verifyBuffer(path:String, window:Window, timeout:Timer):Void
	{
		final buffer = new AudioBuffer();
		buffer.src = sys.io.File.getBytes(path);
		final sound = Sound.fromAudioBuffer(buffer);
		if (sound.__buffer != buffer || sound.length != 0)
			throw "Sound did not retain the buffer without decoding.";
		final playback = sound.play();
		playback.addEventListener(Event.SOUND_COMPLETE, _ -> {
			final other = Sound.fromAudioBuffer(buffer).play(10);
			other.addEventListener(Event.SOUND_COMPLETE, _ -> throw "Closing a shared buffer completed playback.");
			sound.close();
			if (other.position != 0) throw "Closing the shared buffer retained another Sound's channel.";
			Sys.println("PASS OpenFL lazy AudioBuffer and shared close");
			timeout.stop();
			window.close();
		});
	}
	#end
}
