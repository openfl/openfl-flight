import haxe.Timer;
import lime.media.AudioBuffer;
import lime.media.AudioSource;
import lime.media.vorbis.VorbisFile;
import openfl.display.Application;
import sys.io.File;

/** Streams the two-rate fixture into the live desktop mixer. **/
class LimeVorbisPlaybackProbe
{
	static function main():Void
	{
		final file = VorbisFile.fromFile(Sys.args()[0]);
		if (file == null) throw "Couldn't open the Vorbis stream.";
		final info = file.info();
		final buffer = AudioBuffer.fromVorbisFile(file);
		if (buffer == null || buffer.src != file || buffer.data != null || buffer.bitsPerSample != 16
			|| buffer.channels != info.channels || buffer.sampleRate != info.rate) throw "Incorrect streamed buffer metadata.";
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		final stream = new AudioSource(buffer);
		final duration = Std.int(file.timeTotal() * 1000);
		if (stream.length != duration) throw "The duration missed a logical stream.";
		final timeout = Timer.delay(() -> throw "The Vorbis playback did not finish.", 4000);
		stream.onComplete.add(() -> {
			if (stream.currentTime != duration) throw "The stream completed at the wrong position.";
			if (file.bitstream != 1) throw "The stream did not report the final logical link.";
			stream.dispose();
			buffer.dispose();
			if (file.info() == null) throw "Disposing the buffer closed the supplied file.";
			file.clear();
			final memory = VorbisFile.fromBytes(File.getBytes(Sys.args()[0]));
			final memoryBuffer = AudioBuffer.fromVorbisFile(memory);
			if (memoryBuffer == null) throw "Couldn't open the in-memory Vorbis stream.";
			// The second playback starts inside the right-channel-only link.
			final slice = new AudioSource(memoryBuffer, 46, 9, 1);
			slice.currentTime = 2;
			slice.onComplete.add(() -> {
				if (slice.currentTime != 9 || slice.loops != 0) throw "The seek or repeat completed incorrectly.";
				slice.dispose();
				memoryBuffer.dispose();
				memory.clear();
				timeout.stop();
				Sys.println("PASS VorbisFile audio playback, cross-link duration, seeking and repeat");
				window.close();
			});
			slice.play();
		});
		stream.play();
		if (app.exec() != 0) throw "The Vorbis playback check exited early.";
	}
}
