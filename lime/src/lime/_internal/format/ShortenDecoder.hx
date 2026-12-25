package lime._internal.format;

#if (openfl_flight_desktop_audio_samples && !(js && flight_esm))
import haxe.io.Bytes;

/**
	A Shorten stream decoded as SDL_sound 2 decodes it for Lime 8.4 (`SDL_sound_shn.c` at `502409fb`), carried into
	lime-flight because Flight reads no Shorten. SDL_sound's quirks are kept where they decide what Lime gives:
	big-endian 16-bit data comes out in the machine's order but is read as big-endian, so its bytes are swapped; mu-law,
	A-law and the AU types come out as their 8-bit codes, which Lime reads as unsigned 8-bit samples; the channel count
	and rate come from the WAVE header the stream carries; a stream that ends without its QUIT command is an error.
	Where SDL_sound would write past its buffers (a block size above the first one, more LPC coefficients than the
	header allows, a bit shift past its mu-law table), lime-flight refuses the sound instead.
**/
@:noCompletion
class ShortenDecoder
{
	/** "ajkg", the magic number a Shorten stream starts with **/
	public static inline final MAGIC = "ajkg";

	/**
		Decodes the stream whose version byte is at `start - 1`, to 16-bit samples in the machine's order. Returns null
		where Lime 8.4 gives no sound.
	**/
	public static function decode(bytes:Bytes, start:Int):{channels:Int, rate:Int, samples:Bytes}
	{
		if (start < 1 || start > bytes.length) return null;
		final decoder = new ShortenDecoder(bytes, start, bytes.get(start - 1));
		return try decoder.run() catch (_:ShortenFailure) null;
	}

	/** Where the version byte after the first magic number is, as SDL_sound searches a file named .shn; -1 if none **/
	public static function search(bytes:Bytes):Int
	{
		for (position in 0...bytes.length - 4)
		{
			if (bytes.getString(position, 4) == MAGIC) return position + 5;
		}
		return -1;
	}

	/** Whether the stream starts with the magic number and a version SDL_sound reads (at most 3), as bytes need **/
	public static function isShorten(bytes:Bytes):Bool
	{
		return bytes.length >= 5 && bytes.getString(0, 4) == MAGIC && bytes.get(4) <= 3;
	}

	private static inline final FN_DIFF0 = 0;
	private static inline final FN_DIFF1 = 1;
	private static inline final FN_DIFF2 = 2;
	private static inline final FN_DIFF3 = 3;
	private static inline final FN_QUIT = 4;
	private static inline final FN_BLOCKSIZE = 5;
	private static inline final FN_BITSHIFT = 6;
	private static inline final FN_QLPC = 7;
	private static inline final FN_ZERO = 8;
	private static inline final FN_VERBATIM = 9;

	private static inline final TYPE_AU1 = 0;
	private static inline final TYPE_S8 = 1;
	private static inline final TYPE_U8 = 2;
	private static inline final TYPE_S16HL = 3;
	private static inline final TYPE_U16HL = 4;
	private static inline final TYPE_S16LH = 5;
	private static inline final TYPE_U16LH = 6;
	private static inline final TYPE_ULAW = 7;
	private static inline final TYPE_AU2 = 8;
	private static inline final TYPE_AU3 = 9;
	private static inline final TYPE_ALAW = 10;

	private static inline final LPCQUANT = 5;
	private static inline final LN2 = 0.69314718055994530942;

	private var bytes:Bytes;
	private var position:Int;
	private var version:Int;
	private var bitsLeft = 0;
	private var word = 0;

	private function new(bytes:Bytes, start:Int, version:Int)
	{
		this.bytes = bytes;
		this.position = start;
		this.version = version;
	}

	private function run():{channels:Int, rate:Int, samples:Bytes}
	{
		final datatype = uint(4);
		final nchan = uint(0);
		final sampleSize = switch (datatype)
		{
			case TYPE_S16HL | TYPE_S16LH | TYPE_U16HL | TYPE_U16LH: 2;
			case TYPE_S8 | TYPE_U8 | TYPE_ULAW | TYPE_ALAW | TYPE_AU1 | TYPE_AU2 | TYPE_AU3: 1;
			default: throw ShortenFailure.Refused;
		}
		var blocksize = 256;
		var maxnlpc = 0;
		var nmean = -1;
		if (version > 0)
		{
			blocksize = uint(Std.int(Math.log(256) / LN2));
			maxnlpc = uint(2);
			nmean = uint(0);
			final skip = uint(1);
			for (_ in 0...skip) uint(7);
		}
		// SDL_sound allocates for these and would crash or overrun past them
		if (nchan < 1 || nchan > 64 || blocksize < 1 || blocksize > 1 << 20 || maxnlpc < 0 || maxnlpc > 1 << 10 || nmean > 1 << 10)
			throw ShortenFailure.Refused;
		final nwrap = maxnlpc > 3 ? maxnlpc : 3;
		final capacity = blocksize;
		final buffers = [for (_ in 0...nchan) new haxe.ds.Vector<Int>(nwrap + capacity, 0)];
		final mean = switch (datatype)
		{
			case TYPE_U8: 0x80;
			case TYPE_U16HL | TYPE_U16LH: 0x8000;
			default: 0;
		}
		final means = nmean > 1 ? nmean : 1;
		final offsets = [for (_ in 0...nchan) [for (_ in 0...means) mean]];
		final qlpc = [for (_ in 0...maxnlpc) 0];
		final lpcqoffset = version > 1 ? 1 << LPCQUANT : 0;
		var bitshift = 0;

		// The stream starts with the WAVE header, verbatim
		if (uvar(2) != FN_VERBATIM) throw ShortenFailure.Refused;
		uvar(5);
		if (verbatim32() != 0x46464952) throw ShortenFailure.Refused; // RIFF
		verbatim32();
		if (verbatim32() != 0x45564157) throw ShortenFailure.Refused; // WAVE
		if (verbatim32() != 0x20746D66) throw ShortenFailure.Refused; // fmt
		verbatim32();
		verbatim16();
		final channels = verbatim16();
		final rate = verbatim32();
		final bytesPerSecond = verbatim32();
		verbatim16();
		verbatim16();
		if (verbatim32() != 0x61746164) throw ShortenFailure.Refused; // data
		verbatim32();
		// SDL_sound divides the data length by the byte rate
		if (bytesPerSecond == 0) throw ShortenFailure.Refused;

		// From here a failure is an error in the decode, which Lime gives as no sound
		final output = new haxe.io.BytesBuffer();
		var chan = 0;
		while (true)
		{
			final command = uvar(2);
			if (command == FN_QUIT) break;
			switch (command)
			{
				case FN_ZERO | FN_DIFF0 | FN_DIFF1 | FN_DIFF2 | FN_DIFF3 | FN_QLPC:
					final buffer = buffers[chan];
					var resn = 0;
					if (command != FN_ZERO)
					{
						resn = uvar(3);
						// Version 0 wrote the residual size one higher
						if (version == 0) resn--;
					}
					final offset = offsets[chan];
					final coffset = if (nmean == 0) offset[0] else
					{
						var sum = version < 2 ? 0 : Std.int(nmean / 2);
						for (i in 0...nmean) sum += offset[i];
						if (version < 2) divide(sum, nmean) else roundedShiftDown(divide(sum, nmean), bitshift);
					}
					switch (command)
					{
						case FN_ZERO:
							for (i in 0...blocksize) buffer[nwrap + i] = 0;
						case FN_DIFF0:
							for (i in 0...blocksize) buffer[nwrap + i] = signed(resn) + coffset;
						case FN_DIFF1:
							for (i in 0...blocksize) buffer[nwrap + i] = signed(resn) + buffer[nwrap + i - 1];
						case FN_DIFF2:
							for (i in 0...blocksize)
								buffer[nwrap + i] = signed(resn) + (2 * buffer[nwrap + i - 1] - buffer[nwrap + i - 2]);
						case FN_DIFF3:
							for (i in 0...blocksize)
								buffer[nwrap + i] = signed(resn) + 3 * (buffer[nwrap + i - 1] - buffer[nwrap + i - 2]) + buffer[nwrap + i - 3];
						default:
							final nlpc = uvar(2);
							if (nlpc > maxnlpc) throw ShortenFailure.Broken;
							for (i in 0...nlpc) qlpc[i] = signed(LPCQUANT);
							for (i in 0...nlpc) buffer[nwrap + i - nlpc] -= coffset;
							for (i in 0...blocksize)
							{
								var sum = lpcqoffset;
								for (j in 0...nlpc) sum += qlpc[j] * buffer[nwrap + i - j - 1];
								buffer[nwrap + i] = signed(resn) + (sum >> LPCQUANT);
							}
							if (coffset != 0) for (i in 0...blocksize) buffer[nwrap + i] += coffset;
					}
					// The running mean
					if (nmean > 0)
					{
						var sum = version < 2 ? 0 : Std.int(blocksize / 2);
						for (i in 0...blocksize) sum += buffer[nwrap + i];
						for (i in 1...nmean) offset[i - 1] = offset[i];
						offset[nmean - 1] = version < 2 ? divide(sum, blocksize) : divide(sum, blocksize) << bitshift;
					}
					// The last values become the history for the next block, before the bit shift
					for (i in 0...nwrap) buffer[i] = buffer[i + blocksize];
					fixBitshift(buffer, nwrap, blocksize, bitshift, datatype);
					if (chan == nchan - 1) write(output, buffers, nwrap, blocksize, datatype);
					chan = (chan + 1) % nchan;
				case FN_BLOCKSIZE:
					blocksize = uint(Std.int(Math.log(blocksize) / LN2));
					if (blocksize < 1 || blocksize > capacity) throw ShortenFailure.Broken;
				case FN_BITSHIFT:
					bitshift = uvar(2);
				default:
					throw ShortenFailure.Broken;
			}
		}

		// Lime takes one or two channels at a rate above 0 (PrepareSample)
		if (channels < 1 || channels > 2 || rate <= 0) return null;
		final converted = output.getBytes();
		final whole = converted.length - converted.length % (channels * 2);
		if (whole <= 0) return null;
		return {channels: channels, rate: rate, samples: whole == converted.length ? converted : converted.sub(0, whole)};
	}

	/** One block of every channel, as SDL_sound writes it and Lime then makes it 16-bit **/
	private static function write(output:haxe.io.BytesBuffer, buffers:Array<haxe.ds.Vector<Int>>, nwrap:Int, blocksize:Int, datatype:Int):Void
	{
		for (i in 0...blocksize)
		{
			for (buffer in buffers)
			{
				final value = buffer[nwrap + i];
				final sample = switch (datatype)
				{
					case TYPE_AU1 | TYPE_AU2: unsigned8(value);
					case TYPE_U8: unsigned8(value > 255 ? 255 : value);
					case TYPE_S8: (((value > 127 ? 127 : value) & 0xFF) << 24 >> 24) * 256;
					case TYPE_S16LH: (value > 32767 ? 32767 : value) << 16 >> 16;
					// Written in the machine's order, read as big-endian
					case TYPE_S16HL: swap(value > 32767 ? 32767 : value) << 16 >> 16;
					case TYPE_U16LH: ((value > 65535 ? 65535 : value) ^ 0x8000) << 16 >> 16;
					case TYPE_U16HL: (swap(value > 65535 ? 65535 : value) ^ 0x8000) << 16 >> 16;
					case TYPE_ULAW: unsigned8(linearToULaw(capShort(value << 3)));
					case TYPE_ALAW: unsigned8(linearToALaw(capShort(value << 3)));
					default: unsigned8(value < 0 ? (127 - value) ^ 0xD5 : (value + 128) ^ 0x55); // AU3
				}
				output.addByte(sample & 0xFF);
				output.addByte((sample >> 8) & 0xFF);
			}
		}
	}

	private static function fixBitshift(buffer:haxe.ds.Vector<Int>, nwrap:Int, blocksize:Int, bitshift:Int, datatype:Int):Void
	{
		if (datatype == TYPE_AU1 || datatype == TYPE_AU2)
		{
			if (bitshift < 0 || bitshift > 12) throw ShortenFailure.Broken;
			final table = ulawOutward();
			for (i in nwrap...nwrap + blocksize)
			{
				final value = buffer[i];
				final index = datatype == TYPE_AU1 || value >= 0 ? value + 128 : value + 129;
				if (datatype == TYPE_AU2 && value == -1) buffer[i] = 0x7F;
				else
				{
					if (index < 0 || index > 255) throw ShortenFailure.Broken;
					buffer[i] = table.get(bitshift * 256 + index);
				}
			}
		}
		else if (bitshift != 0)
		{
			for (i in nwrap...nwrap + blocksize) buffer[i] = buffer[i] << bitshift;
		}
	}

	// The bit reader: SDL_sound reads the stream as big-endian 32-bit words

	private function nextWord():Void
	{
		if (position + 4 > bytes.length) throw ShortenFailure.Broken;
		word = (bytes.get(position) << 24) | (bytes.get(position + 1) << 16) | (bytes.get(position + 2) << 8) | bytes.get(position + 3);
		position += 4;
	}

	private function uvar(nbin:Int):Int
	{
		if (bitsLeft == 0)
		{
			nextWord();
			bitsLeft = 32;
		}
		var result = 0;
		while (true)
		{
			bitsLeft--;
			if (((word >>> bitsLeft) & 1) != 0) break;
			if (bitsLeft == 0)
			{
				nextWord();
				bitsLeft = 32;
			}
			result++;
		}
		while (nbin != 0)
		{
			if (bitsLeft >= nbin)
			{
				result = (result << nbin) | ((word >>> (bitsLeft - nbin)) & mask(nbin));
				bitsLeft -= nbin;
				break;
			}
			result = (result << bitsLeft) | (word & mask(bitsLeft));
			nextWord();
			nbin -= bitsLeft;
			bitsLeft = 32;
		}
		return result;
	}

	private function signed(nbin:Int):Int
	{
		final value = uvar(nbin + 1);
		return (value & 1) != 0 ? ~(value >> 1) : value >> 1;
	}

	private function uint(nbit:Int):Int
	{
		return version == 0 ? uvar(nbit) : uvar(uvar(2));
	}

	private function verbatim32():Int
	{
		return (uvar(8) & 0xFF) | ((uvar(8) & 0xFF) << 8) | ((uvar(8) & 0xFF) << 16) | ((uvar(8) & 0xFF) << 24);
	}

	private function verbatim16():Int
	{
		return (uvar(8) & 0xFF) | ((uvar(8) & 0xFF) << 8);
	}

	private static inline function mask(bits:Int):Int
	{
		return bits >= 32 ? -1 : (1 << bits) - 1;
	}

	/** C's integer division, which truncates toward zero **/
	private static inline function divide(a:Int, b:Int):Int
	{
		return Std.int(a / b);
	}

	private static inline function roundedShiftDown(value:Int, bits:Int):Int
	{
		return bits == 0 ? value : (value >> (bits - 1)) >> 1;
	}

	private static inline function capShort(value:Int):Int
	{
		return value > 32767 ? 32767 : value;
	}

	private static inline function swap(value:Int):Int
	{
		return ((value & 0xFF) << 8) | ((value >> 8) & 0xFF);
	}

	/** An unsigned 8-bit sample made 16-bit, as Lime converts AUDIO_U8 **/
	private static inline function unsigned8(value:Int):Int
	{
		return ((value & 0xFF) - 128) * 256;
	}

	/** SDL_sound's Slinear2ulaw **/
	private static function linearToULaw(sample:Int):Int
	{
		var sign = 0;
		if (sample < 0)
		{
			sign = 0x80;
			sample = -sample;
		}
		if (sample > 32635) sample = 32635;
		sample += 0x84;
		final top = (sample >> 7) & 0xFF;
		var exponent = 0;
		while (top >> (exponent + 1) != 0) exponent++;
		final mantissa = (sample >> (exponent + 3)) & 0x0F;
		return ~(sign | (exponent << 4) | mantissa) & 0xFF;
	}

	/** SDL_sound's Slinear2alaw **/
	private static function linearToALaw(linear:Int):Int
	{
		linear >>= 3;
		var mask = 0xD5;
		if (linear < 0)
		{
			mask = 0x55;
			linear = -linear - 1;
		}
		var segment = 0;
		while (segment < 8 && linear > (0x20 << segment) - 1) segment++;
		if (segment >= 8) return (0x7F ^ mask) & 0xFF;
		var value = segment << 4;
		value |= segment < 2 ? (linear >> 1) & 0x0F : (linear >> segment) & 0x0F;
		return (value ^ mask) & 0xFF;
	}

	private static var ulawTable:Bytes;

	/** SDL_sound's ulaw_outward table: 13 bit shifts by 256 values **/
	private static function ulawOutward():Bytes
	{
		if (ulawTable == null) ulawTable = Bytes.ofHex("7f000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e"
			+ "3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e"
			+ "fffefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e7e6e5e4e3e2e1e0dfdedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecdcccbcac9c8c7c6c5c4c3c2c1c0"
			+ "bfbebdbcbbbab9b8b7b6b5b4b3b2b1b0afaeadacabaaa9a8a7a6a5a4a3a2a1a09f9e9d9c9b9a999897969594939291908f8e8d8c8b8a89888786858483828180"
			+ "70727476787a7c7e7f000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f30313233343536"
			+ "3738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f71737577797b7d"
			+ "fffdfbf9f7f5f3f1efeeedecebeae9e8e7e6e5e4e3e2e1e0dfdedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecdcccbcac9c8c7c6c5c4c3c2c1c0bfbebdbcbbbab9b8"
			+ "b7b6b5b4b3b2b1b0afaeadacabaaa9a8a7a6a5a4a3a2a1a09f9e9d9c9b9a999897969594939291908f8e8d8c8b8a89888786858483828180fefcfaf8f6f4f2f0"
			+ "60626466686a6c6e70717274757678797a7c7d7e7f000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a"
			+ "2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f61636567696b6d6f73777b"
			+ "fffbf7f3efedebe9e7e5e3e1dfdedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecdcccbcac9c8c7c6c5c4c3c2c1c0bfbebdbcbbbab9b8b7b6b5b4b3b2b1b0afaeadac"
			+ "abaaa9a8a7a6a5a4a3a2a1a09f9e9d9c9b9a999897969594939291908f8e8d8c8b8a89888786858483828180fefdfcfaf9f8f6f5f4f2f1f0eeeceae8e6e4e2e0"
			+ "50525456585a5c5e60616264656668696a6c6d6e7071727374757678797a7b7c7d7e7f000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c"
			+ "1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f51535557595b5d5f63676b6f77"
			+ "fff7efebe7e3dfdddbd9d7d5d3d1cfcecdcccbcac9c8c7c6c5c4c3c2c1c0bfbebdbcbbbab9b8b7b6b5b4b3b2b1b0afaeadacabaaa9a8a7a6a5a4a3a2a1a09f9e"
			+ "9d9c9b9a999897969594939291908f8e8d8c8b8a89888786858483828180fefdfcfbfaf9f8f6f5f4f3f2f1f0eeedeceae9e8e6e5e4e2e1e0dedcdad8d6d4d2d0"
			+ "40424446484a4c4e50515254555658595a5c5d5e6061626364656668696a6b6c6d6e707172737475767778797a7b7c7d7e7f000102030405060708090a0b0c0d"
			+ "0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f41434547494b4d4f53575b5f676f"
			+ "ffefe7dfdbd7d3cfcdcbc9c7c5c3c1bfbebdbcbbbab9b8b7b6b5b4b3b2b1b0afaeadacabaaa9a8a7a6a5a4a3a2a1a09f9e9d9c9b9a999897969594939291908f"
			+ "8e8d8c8b8a89888786858483828180fefdfcfbfaf9f8f7f6f5f4f3f2f1f0eeedecebeae9e8e6e5e4e3e2e1e0dedddcdad9d8d6d5d4d2d1d0cecccac8c6c4c2c0"
			+ "31333537393b3d3f404243444647484a4b4c4e4f5051525455565758595a5c5d5e5f6061626364656668696a6b6c6d6e6f707172737475767778797a7b7c7d7e"
			+ "7f000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f30323436383a3c3e4145494d535b67"
			+ "ffe7dbd3cdc9c5c1bebcbab8b6b4b2b0afaeadacabaaa9a8a7a6a5a4a3a2a1a09f9e9d9c9b9a999897969594939291908f8e8d8c8b8a89888786858483828180"
			+ "fefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e6e5e4e3e2e1e0dfdedddcdad9d8d7d6d5d4d2d1d0cfcecccbcac8c7c6c4c3c2c0bfbdbbb9b7b5b3b1"
			+ "20222426282a2c2e30313334353738393b3c3d3f4041424344464748494a4b4c4e4f505152535455565758595a5c5d5e5f606162636465666768696a6b6c6d6e"
			+ "6f707172737475767778797a7b7c7d7e7f000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f21232527292b2d2f32363a3e454d5b"
			+ "ffdbcdc5bebab6b2afadaba9a7a5a3a19f9e9d9c9b9a999897969594939291908f8e8d8c8b8a89888786858483828180fefdfcfbfaf9f8f7f6f5f4f3f2f1f0ef"
			+ "eeedecebeae9e8e7e6e5e4e3e2e1e0dfdedddcdad9d8d7d6d5d4d3d2d1d0cfcecccbcac9c8c7c6c4c3c2c1c0bfbdbcbbb9b8b7b5b4b3b1b0aeacaaa8a6a4a2a0"
			+ "10121416181a1c1e20212224252628292a2c2d2e3031323334353738393a3b3c3d3f404142434445464748494a4b4c4e4f505152535455565758595a5b5c5d5e"
			+ "5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f000102030405060708090a0b0c0d0e0f11131517191b1d1f23272b2f363e4d"
			+ "ffcdbeb6afaba7a39f9d9b99979593918f8e8d8c8b8a89888786858483828180fefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e7e6e5e4e3e2e1e0df"
			+ "dedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecccbcac9c8c7c6c5c4c3c2c1c0bfbdbcbbbab9b8b7b5b4b3b2b1b0aeadacaaa9a8a6a5a4a2a1a09e9c9a9896949290"
			+ "020406080a0c0e10111214151618191a1c1d1e2021222324252628292a2b2c2d2e303132333435363738393a3b3c3d3f404142434445464748494a4b4c4d4e4f"
			+ "505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f0001030507090b0d0f13171b1f272f3e"
			+ "ffbeafa79f9b97938f8d8b8987858381fefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e7e6e5e4e3e2e1e0dfdedddcdbdad9d8d7d6d5d4d3d2d1d0cf"
			+ "cecdcccbcac9c8c7c6c5c4c3c2c1c0bfbdbcbbbab9b8b7b6b5b4b3b2b1b0aeadacabaaa9a8a6a5a4a3a2a1a09e9d9c9a99989695949291908e8c8a8886848280"
			+ "010204050608090a0c0d0e1011121314151618191a1b1c1d1e202122232425262728292a2b2c2d2e303132333435363738393a3b3c3d3e3f4041424344454647"
			+ "48494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f0003070b0f171f2f"
			+ "ffaf9f978f8b8783fefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e7e6e5e4e3e2e1e0dfdedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecdcccbcac9c8c7"
			+ "c6c5c4c3c2c1c0bfbebdbcbbbab9b8b7b6b5b4b3b2b1b0aeadacabaaa9a8a7a6a5a4a3a2a1a09e9d9c9b9a9998969594939291908e8d8c8a8988868584828180"
			+ "01020304050608090a0b0c0d0e101112131415161718191a1b1c1d1e202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f40414243"
			+ "4445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f00070f1f"
			+ "ff9f8f87fefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e7e6e5e4e3e2e1e0dfdedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecdcccbcac9c8c7c6c5c4c3"
			+ "c2c1c0bfbebdbcbbbab9b8b7b6b5b4b3b2b1b0afaeadacabaaa9a8a7a6a5a4a3a2a1a09e9d9c9b9a999897969594939291908e8d8c8b8a898886858483828180"
			+ "0102030405060708090a0b0c0d0e101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f4041"
			+ "42434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f000f"
			+ "ff8ffefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e7e6e5e4e3e2e1e0dfdedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecdcccbcac9c8c7c6c5c4c3c2c1"
			+ "c0bfbebdbcbbbab9b8b7b6b5b4b3b2b1b0afaeadacabaaa9a8a7a6a5a4a3a2a1a09f9e9d9c9b9a999897969594939291908e8d8c8b8a89888786858483828180"
			+ "0102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f40"
			+ "4142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f00"
			+ "fffefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e7e6e5e4e3e2e1e0dfdedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecdcccbcac9c8c7c6c5c4c3c2c1c0"
			+ "bfbebdbcbbbab9b8b7b6b5b4b3b2b1b0afaeadacabaaa9a8a7a6a5a4a3a2a1a09f9e9d9c9b9a999897969594939291908f8e8d8c8b8a89888786858483828180");
		return ulawTable;
	}
}

private enum ShortenFailure
{
	Refused;
	Broken;
}
#end
