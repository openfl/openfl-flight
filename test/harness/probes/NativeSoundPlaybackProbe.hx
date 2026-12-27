import haxe.io.Path;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Window;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.events.SampleDataEvent;
import openfl.media.Sound;
import openfl.media.SoundMixer;
import openfl.media.SoundTransform;
import openfl.net.URLRequest;
import openfl.utils.ByteArray;
import openfl.utils.Endian;

class NativeSoundPlaybackProbe
{
	static function main():Void
	{
		final path = Sys.args()[0];
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, storageRoot: Path.directory(path), flightBackend: backend});
		final started = Sys.time();
		Lib.current.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() - started > 8) throw "The native audio playback probe timed out.";
		});
		checkMix(() -> checkPending(path, () -> checkSamples(window)));
		if (app.exec() != 0) throw "The native audio playback probe failed.";
		Sys.println('PASS native Sound playback, loops, mixing, completion, and close on $backend');
	}

	static function checkMix(done:Void->Void):Void
	{
		SoundMixer.soundTransform = new SoundTransform(0.75, -0.5);
		final a = makeTone(7938, 0.25);
		final b = makeShortTone(1764);
		final started = Sys.time();
		final first = a.play(20.75, 2, new SoundTransform(0.5, 0.25));
		final second = b.play(0, 1, new SoundTransform());
		if (first == null || second == null) throw "Sound did not create both playback channels.";
		second.soundTransform = new SoundTransform(0.5, 1.25);
		SoundMixer.soundTransform = new SoundTransform(0.5, -0.25);

		var advanced = false;
		var secondCompleted = false;
		final watch = (_:Event) -> {
			if (first.position > 22) advanced = true;
		};
		Lib.current.addEventListener(Event.ENTER_FRAME, watch);
		second.addEventListener(Event.SOUND_COMPLETE, _ -> {
			secondCompleted = true;
			b.close();
		});
		first.addEventListener(Event.SOUND_COMPLETE, _ -> {
			Lib.current.removeEventListener(Event.ENTER_FRAME, watch);
			if (!advanced || !secondCompleted || Sys.time() - started < 0.28 || first.position != 0)
				throw "The channels did not advance, overlap, repeat, and complete in playback order.";

			final stopped = a.play(100, 10);
			stopped.addEventListener(Event.SOUND_COMPLETE, _ -> throw "Explicit stop dispatched a natural completion.");
			stopped.position = 80;
			if (Math.abs(stopped.position - 80) > 5) throw "The native channel did not seek before its repeat offset.";
			SoundMixer.stopAll();
			if (stopped.position != 0) throw "SoundMixer.stopAll retained the playback channel.";
			final closed = a.play(20);
			closed.addEventListener(Event.SOUND_COMPLETE, _ -> throw "Sound.close dispatched a natural completion.");
			a.close();
			if (closed.position != 0) throw "Sound.close retained the playback channel.";
			done();
		});
	}

	static function checkPending(path:String, done:Void->Void):Void
	{
		SoundMixer.soundTransform = new SoundTransform();
		final sound = new Sound();
		sound.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		sound.load(new URLRequest(path));
		final earlier = sound.play(0, 1, new SoundTransform(0.5, -1));
		final latest = sound.play(0, 1, new SoundTransform(0.5, 1));
		earlier.addEventListener(Event.SOUND_COMPLETE, _ -> throw "The earlier pending SoundChannel started.");
		latest.addEventListener(Event.SOUND_COMPLETE, _ -> {
			if (earlier.position != 0) throw "The earlier pending SoundChannel advanced.";
			sound.close();
			done();
		});
	}

	static function checkSamples(window:Window):Void
	{
		#if openfl_flight_desktop_audio_samples
		SoundMixer.soundTransform = new SoundTransform(0.5, 0);
		final sound = new Sound();
		var blocks = 0;
		sound.addEventListener(SampleDataEvent.SAMPLE_DATA, event -> {
			if (event.position != blocks * 4096) throw "The SampleDataEvent position did not follow its queued frames.";
			if (blocks == 3) return;
			for (_ in 0...4096)
			{
				event.data.writeFloat(0.25);
				event.data.writeFloat(-0.125);
			}
			blocks++;
		});
		final channel = sound.play();
		channel.addEventListener(Event.SOUND_COMPLETE, _ -> {
			if (blocks != 3 || channel.position != 0) throw "The sample stream did not drain and complete.";
			sound.close();
			final empty = new Sound();
			final emptyChannel = empty.play();
			emptyChannel.addEventListener(Event.SOUND_COMPLETE, _ -> {
				empty.close();
				closeAfterDrain(window);
			});
		});
		#else
		closeAfterDrain(window);
		#end
	}

	static function closeAfterDrain(window:Window):Void
	{
		final end = Sys.time() + 0.1;
		Lib.current.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() >= end) window.close();
		});
	}

	static function makeTone(frames:Int, value:Float):Sound
	{
		final bytes = new ByteArray();
		bytes.endian = Endian.LITTLE_ENDIAN;
		for (_ in 0...frames) bytes.writeFloat(value);
		bytes.position = 0;
		final sound = new Sound();
		sound.loadPCMFromByteArray(bytes, frames, "float", false, 44100);
		return sound;
	}

	static function makeShortTone(frames:Int):Sound
	{
		final padding = 512;
		final bytes = new ByteArray((frames + 2 * padding) * 2);
		bytes.endian = Endian.LITTLE_ENDIAN;
		for (_ in 0...padding) bytes.writeShort(-16384);
		for (_ in 0...frames) bytes.writeShort(16384);
		for (_ in 0...padding) bytes.writeShort(-16384);
		bytes.endian = Endian.BIG_ENDIAN;
		bytes.position = padding * 2;

		final sound = new Sound();
		var countsMatch = false;
		sound.addEventListener(ProgressEvent.PROGRESS, event -> {
			countsMatch = event.bytesLoaded == frames * 2 && event.bytesTotal == frames * 2;
		});
		sound.loadPCMFromByteArray(bytes, frames, "short", false, 44100);
		if (!countsMatch || bytes.position != padding * 2 || Math.abs(sound.length - frames / 44.1) > 0.01)
			throw "Loading a PCM slice changed its offset, progress counts, or duration.";
		return sound;
	}
}
