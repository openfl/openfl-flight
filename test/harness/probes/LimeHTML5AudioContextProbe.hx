import js.Browser;
import js.html.Audio;
import lime.media.AudioBuffer;
import lime.media.AudioContext;
import lime.media.AudioManager;
import lime.media.HTML5AudioContext;

class LimeHTML5AudioContextProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final body = Browser.document.body;
		Browser.window.addEventListener("error", (event:js.html.ErrorEvent) -> body.setAttribute("data-error", event.message));
		final defaultContext = new AudioContext();
		check(defaultContext.type == WEB && defaultContext.web.sampleRate > 0 && defaultContext.html5 == null, "default Web Audio context");
		defaultContext.web.close();
		final preferred = new AudioContext(HTML5);
		check(preferred.type == HTML5 && preferred.web == null, "explicit HTML5 context");
		AudioManager.init(preferred);
		AudioManager.init(new AudioContext(CUSTOM));
		AudioManager.suspend();
		AudioManager.resume();
		check(AudioManager.context == preferred, "retaining the supplied context");
		AudioManager.shutdown();
		check(AudioManager.context == null, "shutting down the audio manager");
		AudioManager.init();
		check(AudioManager.context.type == WEB && AudioManager.context.web.sampleRate > 0, "initializing the default context");
		final web = AudioManager.context.web;
		#if (flight_esm && !harness_capture)
		check(web == lime._internal.flight.AudioDevice.getWebContext(), "sharing Flight’s Web Audio output");
		#end
		AudioManager.shutdown();
		check(web.state != CLOSED && AudioManager.context == null, "releasing the manager's reference");
		final context = preferred.html5;
		final empty = new AudioBuffer();
		check(context.getSrc(empty) == null && context.getVolume(empty) == 1 && context.getStartTime(empty) == 0, "uninitialized buffer");
		#if !lime_howlerjs
		final supplied = new Audio();
		empty.src = supplied;
		context.setVolume(empty, 0.6);
		check(supplied.volume == 0.6, "caller-supplied media element");
		#end

		final buffer = context.createBuffer("assets/pitch.wav");
		check(StringTools.endsWith(context.getSrc(buffer), "/assets/pitch.wav"), "buffer URL");
		check(context.canPlayType(buffer, "audio/wav") != "", "WAVE support");
		Browser.window.fetch("assets/pitch.wav").then(response -> response.blob()).then(blob -> {
			final url = js.html.URL.createObjectURL(blob);
			checkPlayback(context, buffer, url, body);
		});
	}

	private static function checkPlayback(context:HTML5AudioContext, buffer:AudioBuffer, url:String, body:js.html.Element):Void
	{
		context.setSrc(buffer, url);
		check(context.getSrc(buffer) == url, "replacing media");
		context.setPreload(buffer, "auto");
		context.setAutoplay(buffer, true);
		context.setLoop(buffer, true);
		context.setMuted(buffer, true);
		context.setVolume(buffer, 0.4);
		context.setDefaultPlaybackRate(buffer, 1.25);
		check(context.getPreload(buffer) == "auto" && context.getAutoplay(buffer) && context.getLoop(buffer), "media flags");
		check(context.getMuted(buffer) && context.getVolume(buffer) == 0.4 && context.getDefaultPlaybackRate(buffer) == 1.25, "media controls");
		context.setAutoplay(buffer, false);
		context.setLoop(buffer, false);
		context.load(buffer);
		waitFor(() -> context.getReadyState(buffer) >= context.HAVE_CURRENT_DATA, () -> {
			check(context.getPaused(buffer) && context.getDuration(buffer) > 1 && context.getError(buffer) == null, "loading media");
			check(context.getBuffered(buffer).length > 0 && context.getSeekable(buffer).length > 0
				&& context.getCurrentSrc(buffer) == context.getSrc(buffer), "media ranges and resolved URL");
			context.setPlaybackRate(buffer, 1.5);
			check(context.getPlaybackRate(buffer) == 1.5 && context.getStartTime(buffer) == 1.5, "Lime playback rate and start-time getter");
			context.setCurrentTime(buffer, 0.25);
			waitFor(() -> !context.getSeeking(buffer), () -> {
				check(Math.abs(context.getCurrentTime(buffer) - 0.25) < 0.02, "seeking");
				context.play(buffer);
				waitFor(() -> context.getCurrentTime(buffer) > 0.4, () -> {
					check(!context.getPaused(buffer) && !context.getEnded(buffer) && context.getPlayed(buffer).length > 0, "playback");
					context.pause(buffer);
					check(context.getPaused(buffer), "pausing");
					js.html.URL.revokeObjectURL(url);
					body.setAttribute("data-flight-app", "pass");
					body.textContent = "PASS Lime HTML5 audio context loading, seek, playback and media controls";
				});
			});
		});
	}

	private static function waitFor(ready:Void->Bool, done:Void->Void):Void
	{
		final timer = new haxe.Timer(10);
		timer.run = () -> {
			if (ready())
			{
				timer.stop();
				done();
			}
		};
	}

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'HTML5 audio context failed while checking $detail.';
	}
}
