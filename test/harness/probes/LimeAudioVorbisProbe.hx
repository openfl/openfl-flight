import haxe.crypto.Base64;
import haxe.crypto.Sha256;
import lime.media.AudioBuffer;
import sys.io.File;

/** Compares the native decoded fields with a guarded Lime 8.3.2 capture. **/
class LimeAudioVorbisProbe
{
	// 1,024 stereo frames at 22,050 Hz, with a left-channel tone and a silent right channel.
	private static inline final PCM_SHA256 = "a12d3a1bb5161850fdb00d93f2b802ec58349f5d208646aa8c2f24d3890fd5ac";

	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final path = Sys.args()[0];
		final bytes = File.getBytes(path);
		final paths = [path + ".missing", path];
		check(AudioBuffer.fromBytes(bytes), "fromBytes");
		check(AudioBuffer.fromBase64("data:audio/ogg;base64," + Base64.encode(bytes)), "fromBase64");
		check(AudioBuffer.fromFile(path), "fromFile");
		check(AudioBuffer.fromFiles(paths), "fromFiles");
		#if !harness_capture
		check(AudioBuffer.loadFromFile(path).result(2000), "loadFromFile");
		check(AudioBuffer.loadFromFiles(paths).result(2000), "loadFromFiles");
		#end
		Sys.println("PASS native Lime AudioBuffer exposes interleaved signed 16-bit Vorbis samples");
	}

	private static function check(buffer:AudioBuffer, loader:String):Void
	{
		if (buffer == null || buffer.data == null || buffer.data.length != 4096 || buffer.bitsPerSample != 16
			|| buffer.channels != 2 || buffer.sampleRate != 22050 || Sha256.make(buffer.data.toBytes()).toHex() != PCM_SHA256)
			throw '$loader did not expose the reference Vorbis PCM.';
		buffer.dispose();
		if (buffer.data == null || Sha256.make(buffer.data.toBytes()).toHex() != PCM_SHA256)
			throw "Disposing an AudioBuffer cleared its public PCM.";
	}
}
