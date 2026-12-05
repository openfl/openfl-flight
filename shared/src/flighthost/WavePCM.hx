package flighthost;

#if openfl_flight_desktop_audio
import haxe.io.Bytes;

typedef WavePCMData =
{
	final bitsPerSample:Int;
	final bytes:Bytes;
}

/** Reads the original interleaved samples from an integer PCM WAVE file. **/
@:noCompletion
class WavePCM
{
	public static function read(bytes:Bytes, channels:Int, sampleRate:Int):WavePCMData
	{
		if (channels <= 0 || sampleRate <= 0 || bytes.length < 12 || bytes.getString(0, 4) != "RIFF"
			|| bytes.getString(8, 4) != "WAVE") return null;
		final size = bytes.getInt32(4);
		if (size < 4 || size > bytes.length - 8) return null;
		final end = size + 8;
		var offset = 12;
		var bits = 0;
		var frameSize = 0;
		var dataStart = -1;
		var dataLength = 0;
		while (offset <= end - 8)
		{
			final kind = bytes.getString(offset, 4);
			final length = bytes.getInt32(offset + 4);
			final start = offset + 8;
			if (length < 0 || length > end - start) return null;
			if (kind == "fmt " && bits == 0)
			{
				if (length < 16 || bytes.getUInt16(start) != 1 || bytes.getUInt16(start + 2) != channels
					|| bytes.getInt32(start + 4) != sampleRate) return null;
				bits = bytes.getUInt16(start + 14);
				frameSize = bytes.getUInt16(start + 12);
				if ((bits != 8 && bits != 16 && bits != 24 && bits != 32) || frameSize != channels * (bits >> 3)) return null;
			}
			else if (kind == "data" && dataStart < 0)
			{
				dataStart = start;
				dataLength = length;
			}
			if (bits != 0 && dataStart >= 0)
			{
				if (dataLength % frameSize != 0) return null;
				return {bitsPerSample: bits, bytes: bytes.sub(dataStart, dataLength)};
			}
			offset = start + length;
			if (offset == end) break;
			offset += length & 1;
		}
		return null;
	}
}
#end
