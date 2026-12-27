import haxe.Timer;
import haxe.io.Bytes;
import lime.media.AudioManager;
import lime.media.openal.AL;
import lime.media.openal.ALC;
import lime.media.openal.ALBuffer;
import lime.media.openal.ALFilter;
import lime.media.openal.ALSource;
import lime.utils.UInt8Array;
#if !harness_capture
import openfl.display.Application;
#end

class LimeOpenALFilterProbe
{
	private static inline final RATE = 44100;
	private static inline final TONE_FRAMES = 22050;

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
		final filter = AL.createFilter();
		final source = AL.createSource();
		checkFilterState(filter, source);
		final buffer = tone();
		AL.sourcei(source, AL.BUFFER, buffer);
		#if harness_capture
		for (type in AL.FILTER_NULL...AL.FILTER_BANDPASS + 1)
		{
			configure(filter, type);
			AL.sourcei(source, AL.DIRECT_FILTER, filter);
			AL.sourcePlay(source);
			final deadline = Timer.stamp() + 4;
			while (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING)
			{
				check(Timer.stamp() < deadline, "finishing reference playback");
				Sys.sleep(0.01);
			}
			Sys.sleep(0.14);
		}
		AL.deleteSource(source);
		AL.deleteBuffer(buffer);
		AudioManager.shutdown();
		#else
		playTones(filter, source, buffer, () -> {
			AudioManager.shutdown();
			window.close();
		});
		check(app.exec() == 0, "running the shared host");
		#end
		Sys.println("PASS Lime OpenAL filter state and device ownership");
	}

	private static function checkFilterState(filter:ALFilter, source:ALSource):Void
	{
		check(filter != null && AL.isFilter(filter) && AL.getFilteri(filter, AL.FILTER_TYPE) == AL.FILTER_NULL, "creating an empty filter");
		AL.filterf(filter, AL.LOWPASS_GAIN, 0.5);
		check(AL.getError() == AL.INVALID_ENUM, "checking the parameter against the filter type");
		AL.filteri(filter, AL.FILTER_TYPE, -1);
		check(AL.getError() == AL.INVALID_VALUE && AL.getFilteri(filter, AL.FILTER_TYPE) == AL.FILTER_NULL, "rejecting an invalid filter type");
		AL.filteri(filter, AL.FILTER_TYPE, AL.FILTER_LOWPASS);
		AL.filterf(filter, AL.LOWPASS_GAINHF, -0.1);
		check(AL.getError() == AL.INVALID_VALUE, "rejecting an out-of-range shelf gain");
		AL.getFilteri(filter, AL.LOWPASS_GAIN);
		check(AL.getError() == AL.INVALID_ENUM, "querying a floating-point property as an integer");
		final context = ALC.getCurrentContext();
		final other = ALC.createContext(ALC.getContextsDevice(context));
		check(other != null, "opening a second context");
		check(ALC.makeContextCurrent(other), "selecting the second context");
		check(AL.getFilteri(filter, AL.FILTER_TYPE) == AL.FILTER_LOWPASS && AL.getError() == AL.NO_ERROR, "sharing a filter between contexts on a device");
		#if !harness_capture
		check(AL.isFilter(filter), "recognizing the device's filter in another context");
		#end
		check(ALC.makeContextCurrent(context), "restoring the first context");
		ALC.destroyContext(other);
		AL.sourcei(source, AL.DIRECT_FILTER, filter);
		check(AL.getError() == AL.NO_ERROR, "attaching a filter");
		AL.getSourcei(source, AL.DIRECT_FILTER);
		check(AL.getError() == AL.INVALID_ENUM, "querying the source's direct filter");
		AL.removeDirectFilter(source);
		check(AL.getError() == AL.NO_ERROR, "removing a direct filter");
	}

	private static function configure(filter:ALFilter, type:Int):Void
	{
		AL.filteri(filter, AL.FILTER_TYPE, type);
		switch (type)
		{
			case AL.FILTER_LOWPASS:
				AL.filterf(filter, AL.LOWPASS_GAIN, 0.6);
				AL.filterf(filter, AL.LOWPASS_GAINHF, 0.25);
			case AL.FILTER_HIGHPASS:
				AL.filterf(filter, AL.HIGHPASS_GAIN, 0.75);
				AL.filterf(filter, AL.HIGHPASS_GAINLF, 0.2);
			case AL.FILTER_BANDPASS:
				AL.filterf(filter, AL.BANDPASS_GAIN, 0.5);
				AL.filterf(filter, AL.BANDPASS_GAINLF, 0.25);
				AL.filterf(filter, AL.BANDPASS_GAINHF, 0.4);
			default:
		}
		check(AL.getError() == AL.NO_ERROR && AL.getFilteri(filter, AL.FILTER_TYPE) == type, "configuring the filter");
	}

	#if !harness_capture
	private static function playTones(filter:ALFilter, source:ALSource, buffer:ALBuffer, done:Void->Void):Void
	{
		final deadline = Timer.delay(() -> throw "OpenAL filters did not finish.", 8000);
		var type = AL.FILTER_NULL;
		var waiting = false;
		var next = 0.0;
		final timer = new Timer(10);
		timer.run = () -> {
			if (waiting)
			{
				if (AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING) return;
				waiting = false;
				next = Timer.stamp() + 0.14;
				return;
			}
			if (Timer.stamp() < next) return;
			if (type > AL.FILTER_BANDPASS)
			{
				timer.stop();
				AL.deleteSource(source);
				AL.deleteBuffer(buffer);
				playLive(filter, () -> {
					deadline.stop();
					done();
				});
				return;
			}
			configure(filter, type++);
			AL.sourcei(source, AL.DIRECT_FILTER, filter);
			AL.sourcePlay(source);
			check(AL.getSourcei(source, AL.SOURCE_STATE) == AL.PLAYING && AL.getError() == AL.NO_ERROR, "starting a filtered tone");
			waiting = true;
		};
	}

	private static function playLive(filter:ALFilter, done:Void->Void):Void
	{
		final buffer = stereo(32768, _ -> 16384, _ -> 8192);
		final source = AL.createSource();
		AL.filteri(filter, AL.FILTER_TYPE, AL.FILTER_LOWPASS);
		AL.filterf(filter, AL.LOWPASS_GAIN, 0.5);
		AL.sourcei(source, AL.BUFFER, buffer);
		AL.sourcei(source, AL.DIRECT_FILTER, filter);
		AL.sourcePlay(source);
		var phase = 0;
		final timer = new Timer(10);
		timer.run = () -> {
			final frame:Int = AL.getSourcei(source, AL.SAMPLE_OFFSET);
			if (phase == 0 && frame >= 4096)
			{
				AL.filterf(filter, AL.LOWPASS_GAIN, 0.25);
				phase++;
			}
			else if (phase == 1 && frame >= 12288)
			{
				AL.sourcei(source, AL.DIRECT_FILTER, filter);
				phase++;
			}
			else if (phase == 2 && frame >= 20480)
			{
				AL.removeDirectFilter(source);
				phase++;
			}
			if (AL.getSourcei(source, AL.SOURCE_STATE) != AL.STOPPED) return;
			timer.stop();
			check(phase == 3 && AL.getError() == AL.NO_ERROR, "updating the live source without a restart");
			AL.deleteSource(source);
			AL.deleteBuffer(buffer);
			done();
		};
	}
	#end

	private static function stereo(frames:Int, left:Int->Int, right:Int->Int):ALBuffer
	{
		final bytes = Bytes.alloc(frames * 4);
		for (frame in 0...frames)
		{
			bytes.setUInt16(frame * 4, left(frame));
			bytes.setUInt16(frame * 4 + 2, right(frame));
		}
		final buffer = AL.createBuffer();
		AL.bufferData(buffer, AL.FORMAT_STEREO16, UInt8Array.fromBytes(bytes), bytes.length, RATE);
		return buffer;
	}

	private static function tone():ALBuffer
	{
		return stereo(TONE_FRAMES, frame -> Std.int(4096 * Math.sin(frame * 2 * Math.PI * 100 / RATE)),
			frame -> Std.int(4096 * Math.sin(frame * 2 * Math.PI * 10000 / RATE)));
	}

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'OpenAL direct filter failed while checking $detail.';
	}
}
