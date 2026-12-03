import haxe.Timer;
import openfl.events.Event;
import openfl.events.ProgressEvent;
import openfl.events.SampleDataEvent;
import openfl.media.Sound;
import openfl.utils.ByteArray;
import openfl.utils.Endian;

class WebSoundSamplesProbe
{
	static inline final FRAMES = 2048;

	static function main():Void
	{
		#if harness_reference_audio
		lime.media.AudioManager.init();
		#end
		checkPcmSlice();
		final output:Dynamic = js.Syntax.code("globalThis.openflAudioProbe");
		final sound = new Sound();
		var requests = 0;
		var completions = 0;
		sound.addEventListener(SampleDataEvent.SAMPLE_DATA, event -> {
			if (event.position != 0) throw "The browser changed the portable sample event position.";
			if (++requests <= 2) fill(event);
		});
		final channel = sound.play();
		channel.addEventListener(Event.SOUND_COMPLETE, _ -> completions++);
		if (requests != 1 || completions != 0) throw "The first sample request did not run during play().";

		for (pass in 0...2)
		{
			final stereo:Array<Float> = output.advance(FRAMES);
			if (stereo[0] != 0.25 || stereo[1] != -0.125 || stereo[2] != 0.25 || stereo[3] != -0.125)
				throw "The browser sample block lost stereo frames.";
			if (requests != pass + 1 || completions != 0) throw "The sample stream completed before its input ended.";
		}
		output.advance(FRAMES);
		if (requests != 3 || completions != 1 || output.connected()) throw "The exhausted sample stream did not disconnect and complete.";
		sound.close();

		final stoppedSound = new Sound();
		stoppedSound.addEventListener(SampleDataEvent.SAMPLE_DATA, fill);
		final stopped = stoppedSound.play();
		stopped.addEventListener(Event.SOUND_COMPLETE, _ -> throw "Stopping generated sound dispatched completion.");
		stopped.stop();
		if (output.connected()) throw "Stopping generated sound left its audio node connected.";
		stoppedSound.close();

		var emptyCompleted = false;
		new Sound().play().addEventListener(Event.SOUND_COMPLETE, _ -> emptyCompleted = true);
		Timer.delay(() -> {
			if (!emptyCompleted || output.connected()) throw "An empty sound did not complete asynchronously.";
			trace("PASS browser SampleData stereo, exhaustion, and stop");
		}, 20);
	}

	static function fill(event:SampleDataEvent):Void
	{
		for (_ in 0...FRAMES)
		{
			event.data.writeFloat(0.25);
			event.data.writeFloat(-0.125);
		}
	}

	static function checkPcmSlice():Void
	{
		final bytes = new ByteArray(8);
		bytes.endian = Endian.LITTLE_ENDIAN;
		for (sample in [1, 8192, -4096, 2]) bytes.writeShort(sample);
		bytes.endian = Endian.BIG_ENDIAN;
		bytes.position = 2;
		final sound = new Sound();
		var countsMatch = false;
		sound.addEventListener(ProgressEvent.PROGRESS, event -> {
			countsMatch = event.bytesLoaded == 4 && event.bytesTotal == 4;
		});
		sound.loadPCMFromByteArray(bytes, 2, "short", false, 1000);
		if (!countsMatch || bytes.position != 2 || sound.length != 2)
			throw "Browser PCM slicing changed the source offset, progress counts, or duration.";
		sound.close();
	}
}
