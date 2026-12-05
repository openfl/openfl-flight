import js.Browser;
import lime.media.howlerjs.Howl;
import lime.media.howlerjs.Howler;

class LimeHowlerWebProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final output = Browser.document.body;
		Browser.window.addEventListener("error", (event:js.html.ErrorEvent) -> output.setAttribute("data-error", event.message));
		check(Howler.codecs("wav"), "WAVE support");
		final sound = new Howl({
			src: ["assets/pitch.wav"], preload: false,
			sprite: {slice: [200, 320]}
		});
		check(sound.state() == "unloaded", "deferred load");
		sound.on("loaderror", (_, reason) -> throw reason);
		sound.on("playerror", (_, reason) -> throw reason);
		sound.once("load", () -> {
			check(sound.state() == "loaded" && sound.duration() > 1, "load and duration");
			check(Howler.usingWebAudio && Howler.ctx != null && Howler.ctx.sampleRate > 0, "Web Audio context");
			sound.once("play", id -> {
				check(sound.playing(id), "play");
				sound.volume(0.4, id);
				sound.rate(2.0, id);
				sound.stereo(-0.5);
				check(near(sound.volume(id), 0.4) && near(sound.rate(id), 2.0) && near(sound.stereo(), -0.5), "voice controls");
				sound.seek(0.25, id);
				sound.once("pause", paused -> {
					check(paused == id && !sound.playing(id) && near(sound.seek(id), 0.25), "pause and seek");
					sound.once("end", ended -> {
						check(ended == id, "sprite completion");
						sound.unload();
						check(sound.state() == "unloaded", "unload");
						checkHtml5(() -> {
							Howler.unload();
							output.setAttribute("data-flight-app", "pass");
							output.textContent = "PASS Lime Howler Web Audio and HTML5 playback, controls and events";
						});
					}, id);
					check(sound.play(id) == id, "resume the same voice");
				}, id);
				sound.pause(id);
			});
			check(sound.play("slice") > 0, "sprite id");
		});
		sound.load();
	}

	private static function checkHtml5(done:Void->Void):Void
	{
		final sound = new Howl({src: ["assets/pitch.wav"], html5: true, preload: false});
		sound.on("loaderror", (_, reason) -> throw reason);
		sound.on("playerror", (_, reason) -> throw reason);
		sound.once("play", id -> {
			check(sound.playing(id), "HTML5 playback");
			sound.once("stop", stopped -> {
				check(stopped == id && !sound.playing(id), "HTML5 stop");
				sound.unload();
				done();
			}, id);
			sound.stop(id);
		});
		sound.play();
	}

	private static function near(actual:Float, expected:Float):Bool
	{
		return Math.abs(actual - expected) < 0.03;
	}

	private static function check(condition:Bool, field:String):Void
	{
		if (!condition) throw 'Howler failed $field.';
	}
}
