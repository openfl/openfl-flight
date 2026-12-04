import openfl.events.IOErrorEvent;
import openfl.events.Event;
import openfl.media.Sound;
import openfl.media.SoundChannel;
import openfl.net.URLRequest;
import openfl.utils.ByteArray;
import openfl.utils.Endian;

@:access(openfl.media.SoundChannel)
class SoundChannelPitchProbe
{
	static function main():Void
	{
		#if html5
		final sound = new Sound();
		sound.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		sound.addEventListener(Event.COMPLETE, _ -> checkPitch(sound, () -> {
			js.Browser.document.body.setAttribute("data-flight-app", "pass");
		}));
		sound.load(new URLRequest("assets/pitch.wav"));
		#else
		#if pitch_reference
		lime.media.AudioManager.init();
		#else
		final app = new openfl.display.Application();
		final window = app.createWindow({width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		final tone = new ByteArray();
		tone.endian = Endian.LITTLE_ENDIAN;
		final frames = 88200;
		for (i in 0...frames) tone.writeShort(Std.int(8000 * Math.sin(i * 2 * Math.PI / 100)));
		tone.position = 0;
		final sound = new Sound();
		sound.loadPCMFromByteArray(tone, frames, "short", false);
		checkPitch(sound, () -> {
			#if pitch_reference
			lime.media.AudioManager.shutdown();
			#else
			window.close();
			#end
		});
		#if !pitch_reference
		if (app.exec() != 0) throw "Pitch playback failed.";
		#end
		#end
	}

	static function checkPitch(sound:Sound, done:Void->Void):Void
	{
		final slow = sound.play();
		final fast = sound.play();
		if (slow == null || fast == null) throw "Could not create both sound channels.";
		slow.__audioSource.pitch = 0.5;
		fast.__audioSource.pitch = 2.0;
		if (Math.abs(slow.__audioSource.pitch - 0.5) > 0.01 || Math.abs(fast.__audioSource.pitch - 2) > 0.01)
			throw "Pitch did not retain independent playback rates.";

		afterPlayback(() -> {
			final slowPosition = slow.position;
			final fastPosition = fast.position;
			slow.stop();
			fast.stop();
			sound.close();
			if (slowPosition < 25 || fastPosition < slowPosition * 2.5 || fastPosition > slowPosition * 5.5)
				throw 'Playback rates did not change sample advancement ($slowPosition ms and $fastPosition ms).';
			#if sys
			Sys.println('PASS independent live pitch ($slowPosition ms and $fastPosition ms)');
			#else
			trace('PASS independent live pitch ($slowPosition ms and $fastPosition ms)');
			#end
			done();
		});
	}

	static function afterPlayback(callback:Void->Void):Void
	{
		#if html5
		haxe.Timer.delay(callback, 250);
		#elseif pitch_reference
		Sys.sleep(0.25);
		callback();
		#else
		final stage = openfl.Lib.current;
		final end = haxe.Timer.stamp() + 0.25;
		function watch(_:Event):Void
		{
			if (haxe.Timer.stamp() < end) return;
			stage.removeEventListener(Event.ENTER_FRAME, watch);
			callback();
		}
		stage.addEventListener(Event.ENTER_FRAME, watch);
		#end
	}
}
