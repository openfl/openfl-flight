import haxe.crypto.Base64;
import haxe.io.Bytes;
import lime.media.AudioBuffer;
import sys.io.File;

/** Verifies the public PCM fields populated by native Lime audio loaders. **/
class LimeAudioWaveProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final directory = Sys.args()[0];
		final missing = haxe.io.Path.join([directory, "missing.wav"]);
		for (bits in [8, 16, 24, 32])
		{
			final pcm = Bytes.alloc(6 * (bits >> 3));
			final values = [255, 128, 0, 64, 1, 127];
			for (index in 0...values.length)
			{
				final offset = index * (bits >> 3);
				pcm.set(offset, values[index]);
				if (bits > 8) pcm.set(offset + 1, values[index]);
			}
			final wave = makeWave(bits, pcm);
			final path = haxe.io.Path.join([directory, 'pcm-$bits.wav']);
			File.saveBytes(path, wave);
			check(AudioBuffer.fromBytes(wave), pcm, bits, "fromBytes");
			check(AudioBuffer.fromBase64("data:audio/wav;base64," + Base64.encode(wave)), pcm, bits, "fromBase64");
			check(AudioBuffer.fromFile(path), pcm, bits, "fromFile");
			check(AudioBuffer.fromFiles([missing, path]), pcm, bits, "fromFiles");
			#if !harness_capture
			check(AudioBuffer.loadFromFile(path).result(2000), pcm, bits, "loadFromFile");
			check(AudioBuffer.loadFromFiles([missing, path]).result(2000), pcm, bits, "loadFromFiles");
			#end
		}
		Sys.println("PASS native Lime AudioBuffer exposes original 8-, 16-, 24-, and 32-bit PCM WAVE data");
	}

	private static function check(buffer:AudioBuffer, pcm:Bytes, bits:Int, loader:String):Void
	{
		if (buffer == null || buffer.data == null || buffer.channels != 2 || buffer.sampleRate != 22050
			|| buffer.bitsPerSample != bits || buffer.data.toBytes().compare(pcm) != 0)
			throw '$loader did not expose the original $bits-bit stereo PCM.';
		buffer.dispose();
		if (buffer.data == null || buffer.data.toBytes().compare(pcm) != 0) throw "Disposing an AudioBuffer cleared its public PCM.";
	}

	private static function makeWave(bits:Int, pcm:Bytes):Bytes
	{
		final dataOffset = 36;
		final bytes = Bytes.alloc(dataOffset + 8 + pcm.length);
		writeString(bytes, 0, "RIFF");
		bytes.setInt32(4, bytes.length - 8);
		writeString(bytes, 8, "WAVEfmt ");
		bytes.setInt32(16, 16);
		bytes.setUInt16(20, 1);
		bytes.setUInt16(22, 2);
		bytes.setInt32(24, 22050);
		final alignment = 2 * (bits >> 3);
		bytes.setInt32(28, 22050 * alignment);
		bytes.setUInt16(32, alignment);
		bytes.setUInt16(34, bits);
		writeString(bytes, dataOffset, "data");
		bytes.setInt32(dataOffset + 4, pcm.length);
		bytes.blit(dataOffset + 8, pcm, 0, pcm.length);
		return bytes;
	}

	private static function writeString(bytes:Bytes, offset:Int, value:String):Void
	{
		final text = Bytes.ofString(value);
		bytes.blit(offset, text, 0, text.length);
	}
}
