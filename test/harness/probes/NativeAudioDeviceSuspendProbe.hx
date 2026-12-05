import flighthost.AudioClip;
import flighthost.AudioDevice;
import flighthost.AudioVoice;
import haxe.Timer;
import haxe.io.Bytes;
import haxe.io.Float32Array;
import openfl.display.Application;

/** Exercises one decoded clip and one queued stream on the shared desktop output. **/
class NativeAudioDeviceSuspendProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		final device = AudioDevice.desktop;
		check(device != null && device.setSuspended(true), "suspending before the first playback");

		final clipFrames = 16384;
		final pcm = Bytes.alloc(clipFrames * 2);
		for (frame in 0...clipFrames) pcm.setUInt16(frame * 2, 4096);
		final clip = AudioClip.fromPCM(pcm, 16, 1, AudioDevice.SAMPLE_RATE);
		final voice = new AudioVoice();
		voice.pan = -1;
		voice.playClip(clip, 0, null);
		check(voice.playing, "opening a decoded voice while suspended");

		final queuedFrames = 8192;
		final queue = device.openSamples();
		check(queue != null, "opening a sample stream while suspended");
		final samples = new Float32Array(queuedFrames * 2);
		for (frame in 0...queuedFrames) samples[frame * 2 + 1] = 0.25;
		check(queue.queue(samples, queuedFrames), "queuing samples while suspended");
		queue.finish();

		final timeout = Timer.delay(() -> throw "The shared audio suspension probe timed out.", 5000);
		Timer.delay(() -> {
			check(voice.currentTime == 0 && queue.position() == 0 && queue.pending() == queuedFrames, "preserving pending playback before resume");
			check(device.setSuspended(false), "resuming the device");
			var unsubscribe:Void->Void = null;
			unsubscribe = device.update.subscribe(_ -> {
				if (queue.position() == 0) return;
				unsubscribe();
				check(device.setSuspended(true), "suspending during playback");
				final frozenVoice = voice.currentTime;
				final frozenSamples = queue.position();
				final pending = queue.pending();
				check(pending > 0 && pending < queuedFrames, "partially played sample queue");
				Timer.delay(() -> {
					check(device.setSuspended(true), "repeating suspension");
					check(voice.currentTime == frozenVoice && queue.position() == frozenSamples && queue.pending() == pending,
						"preserving both cursors and queued frames while suspended");
					voice.onComplete.subscribe(_ -> {
						check(queue.pending() == -1, "draining the queued stream");
						check(Math.abs(queue.position() - queuedFrames * 1000.0 / AudioDevice.SAMPLE_RATE) < 0.01, "playing all queued frames");
						queue.close();
						voice.dispose();
						clip.dispose();
						timeout.stop();
						Sys.println("PASS desktop audio suspend, resume and queue retention");
						window.close();
					});
					check(device.setSuspended(false) && device.setSuspended(false), "resuming without recreating output");
				}, 130);
			});
		}, 130);

		check(app.exec() == 0, "running the desktop host");
		check(!device.setSuspended(true), "rejecting a stale output");
	}

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Audio suspension failed while $detail.';
	}
}
