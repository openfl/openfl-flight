package lime.media.openal._internal;

#if openfl_flight_desktop_audio_samples
import haxe.Int64;
import haxe.io.Bytes;
import lime.media.openal._internal.SourceObjects.PCMEncoding;

@:noCompletion
class ADPCM
{
	private static final IMA_STEPS = [
		7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66,
		73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449,
		494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499,
		2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487,
		12635, 13899, 15289, 16818, 18500, 20350, 22358, 24633, 27086, 29794, 32767
	];
	private static final IMA_INDEX_CHANGE = [-1, -1, -1, -1, 2, 4, 6, 8];
	private static final MS_COEFFICIENT_1 = [256, 512, 0, 192, 240, 460, 392];
	private static final MS_COEFFICIENT_2 = [0, -256, 0, 64, 0, -208, -232];
	private static final MS_ADAPTATION = [230, 230, 230, 230, 307, 409, 512, 614, 768, 614, 512, 409, 307, 230, 230, 230];

	public static function decode(encoding:PCMEncoding, data:Bytes, offset:Int, blocks:Int, frames:Int, channels:Int):Bytes
	{
		final frameBytes = channels * 2;
		final blockBytes = Std.int(encoding.uploadBlockBytes(channels, frames));
		final pcm = Bytes.alloc(blocks * frames * frameBytes);
		for (block in 0...blocks)
		{
			final begin = offset + block * blockBytes;
			for (channel in 0...channels)
			{
				final output = block * frames * frameBytes + channel * 2;
				if (encoding == Ima4) decodeIma(data, begin, pcm, output, frames, channels, channel);
				else decodeMs(data, begin, pcm, output, frames, channels, channel);
			}
		}
		return pcm;
	}

	private static function decodeIma(data:Bytes, begin:Int, pcm:Bytes, output:Int, frames:Int, channels:Int, channel:Int):Void
	{
		final header = begin + channel * 4;
		var sample = signedShort(data, header);
		var index = Std.int(Math.max(0, Math.min(88, signedShort(data, header + 2))));
		pcm.setUInt16(output, sample);
		for (nibble in 0...frames - 1)
		{
			// Each group holds four bytes per channel, with the low nibble first.
			final address = begin + channels * 4 + ((nibble >> 3) * channels + channel) * 4 + ((nibble & 7) >> 1);
			final code = (data.get(address) >> ((nibble & 1) * 4)) & 15;
			final magnitude = code & 7;
			final difference = ((2 * magnitude + 1) * IMA_STEPS[index]) >> 3;
			sample = clampSample(sample + ((code & 8) == 0 ? difference : -difference));
			index = Std.int(Math.max(0, Math.min(88, index + IMA_INDEX_CHANGE[magnitude])));
			pcm.setUInt16(output + (nibble + 1) * channels * 2, sample);
		}
	}

	private static function decodeMs(data:Bytes, begin:Int, pcm:Bytes, output:Int, frames:Int, channels:Int, channel:Int):Void
	{
		final predictor = Std.int(Math.min(data.get(begin + channel), MS_COEFFICIENT_1.length - 1));
		final coefficient1 = MS_COEFFICIENT_1[predictor];
		final coefficient2 = MS_COEFFICIENT_2[predictor];
		var delta = signedShort(data, begin + channels + channel * 2);
		var previous = signedShort(data, begin + channels * 3 + channel * 2);
		var older = signedShort(data, begin + channels * 5 + channel * 2);
		pcm.setUInt16(output, older);
		pcm.setUInt16(output + channels * 2, previous);
		for (frame in 2...frames)
		{
			// The sample nibbles are interleaved by channel, with the high nibble first.
			final nibble = (frame - 2) * channels + channel;
			final code = (data.get(begin + channels * 7 + (nibble >> 1)) >> ((1 - (nibble & 1)) * 4)) & 15;
			final value = code < 8 ? code : code - 16;
			final predicted = Std.int((previous * coefficient1 + older * coefficient2) / 256);
			final sample = clampSample(predicted + delta * value);
			older = previous;
			previous = sample;
			// Lime's decoder truncates the adaptation product to signed 32 bits.
			final adapted = (Int64.ofInt(delta) * MS_ADAPTATION[code]).low;
			delta = Std.int(Math.max(16, Std.int(adapted / 256)));
			pcm.setUInt16(output + frame * channels * 2, sample);
		}
	}

	private static inline function signedShort(data:Bytes, offset:Int):Int
	{
		final sample = data.getUInt16(offset);
		return sample >= 0x8000 ? sample - 0x10000 : sample;
	}

	private static inline function clampSample(value:Int):Int return Std.int(Math.max(-32768, Math.min(32767, value)));
}
#end
