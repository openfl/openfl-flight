import haxe.Timer;
import lime.media.AudioBuffer;
import lime.media.AudioSource;
import lime.math.Vector4;

/** Compare live audio pitch and sample advancement with the original Lime backend. **/
class LimeAudioSourceProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		#if html5
		js.Browser.window.addEventListener("error", (event:js.html.ErrorEvent) -> {
			js.Browser.document.body.setAttribute("data-error", event.message);
		});
		installOutputCapture();
		AudioBuffer.loadFromFile("assets/pitch.wav").onComplete(left -> {
			AudioBuffer.loadFromFile("assets/pitch.wav").onComplete(right -> {
				check(left, right, report -> {
					final output = js.Browser.document.body;
					output.setAttribute("data-flight-app", "pass");
					output.textContent = report;
				});
			}).onError(error -> throw error);
		}).onError(error -> throw error);
		#else
		#if harness_capture
		final app = new lime.app.Application();
		final window = app.createWindow(cast {width: 32, height: 32});
		lime.media.AudioManager.init();
		#else
		final app = new openfl.display.Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		#end
		var left:AudioBuffer;
		var right:AudioBuffer;
		#if openfl_flight_desktop_audio_samples
		final vorbis = Sys.getEnv("OPENFL_LIME_VORBIS_STREAM") == "1" ? lime.media.vorbis.VorbisFile.fromFile(Sys.args()[0]) : null;
		if (vorbis != null)
		{
			left = AudioBuffer.fromVorbisFile(vorbis);
			right = new AudioBuffer();
			right.src = vorbis;
		}
		else
		#end
		{
			left = AudioBuffer.fromFile(Sys.args()[0]);
			right = AudioBuffer.fromFile(Sys.args()[0]);
		}
		check(left, right, report -> {
			Sys.println(report);
			#if openfl_flight_desktop_audio_samples
			vorbis?.clear();
			#end
			#if harness_capture
			lime.media.AudioManager.shutdown();
			#end
			window.close();
		});
		if (app.exec() != 0) throw "The audio probe did not finish.";
		#end
	}

	static function check(left:AudioBuffer, right:AudioBuffer, done:String->Void):Void
	{
		if (left == null || right == null) throw "Could not decode the test tone.";
		final slow = new AudioSource(left);
		final fast = new AudioSource(right);
		slow.position = new Vector4(-1);
		fast.position = new Vector4(1);
		slow.play();
		fast.play();
		Timer.delay(() -> {
			slow.pitch = 0.5;
			fast.pitch = 2;
			final slowStart = slow.currentTime;
			final fastStart = fast.currentTime;
			Timer.delay(() -> {
				final slowAdvance = slow.currentTime - slowStart;
				final fastAdvance = fast.currentTime - fastStart;
				if (slowAdvance < 60 || fastAdvance < slowAdvance * 3 || fastAdvance > slowAdvance * 5)
					throw 'Source cursors advanced by ${slowAdvance} ms and ${fastAdvance} ms.';
				#if html5
				final low = peakFrequency(0);
				final high = peakFrequency(1);
				if (Math.abs(low - 220.5) > 18 || Math.abs(high - 882) > 18)
					throw 'Browser output peaked at ${low} Hz and ${high} Hz.';
				final output = ' and emitted ${low} Hz and ${high} Hz';
				#else
				final output = "";
				#end
				slow.pause();
				final pausedAt = slow.currentTime;
				Timer.delay(() -> {
					if (Math.abs(slow.currentTime - pausedAt) > 20) throw "The paused cursor advanced.";
					slow.stop();
					fast.stop();
					if (slow.currentTime > 20 || fast.currentTime > 20) throw "Stop did not rewind the source.";
					slow.dispose();
					fast.dispose();
					verifyCompletion(left, () -> {
						left.dispose();
						right.dispose();
						done('PASS Lime cursors advanced by ${slowAdvance} ms and ${fastAdvance} ms$output. One completion after a repeat.');
					});
				}, 70);
			}, 300);
		}, #if html5 100 #else 32 #end);
	}

	static function verifyCompletion(buffer:AudioBuffer, done:Void->Void):Void
	{
		final source = new AudioSource(buffer, 0, null, 1);
		source.gain = 0;
		source.pitch = 2;
		var completions = 0;
		final timeout = Timer.delay(() -> throw "No audio completion after a repeat.", 4000);
		source.onComplete.add(() -> {
			if (++completions != 1 || source.loops != 0) throw "The source completed before finishing its repeat.";
			timeout.stop();
			source.dispose();
			done();
		});
		source.play();
	}

	#if html5
	static final analysers:Array<js.html.audio.AnalyserNode> = [];

	static function installOutputCapture():Void
	{
		js.Syntax.code("(() => {
			const originalConnect = AudioNode.prototype.connect;
			let splitter;
			AudioNode.prototype.connect = function (destination, ...args) {
				if (destination === this.context.destination) {
					if (!splitter) {
						splitter = this.context.createChannelSplitter(2);
						for (let i = 0; i < 2; i++) {
							const analyser = this.context.createAnalyser();
							analyser.fftSize = 4096;
							analyser.smoothingTimeConstant = 0;
							originalConnect.call(splitter, analyser, i);
							{0}.push(analyser);
						}
					}
					originalConnect.call(this, splitter);
				}
				return originalConnect.call(this, destination, ...args);
			};
		})()", analysers);
	}

	static function peakFrequency(channel:Int):Float
	{
		final analyser = analysers[channel];
		if (analyser == null) throw "No Web Audio output reached the destination.";
		final bins = new js.lib.Float32Array(analyser.frequencyBinCount);
		analyser.getFloatFrequencyData(bins);
		var peak = 0;
		for (index in 1...bins.length)
		{
			if (bins[index] > bins[peak]) peak = index;
		}
		return peak * analyser.context.sampleRate / analyser.fftSize;
	}
	#end
}
