package lime.media;

import lime._internal.flight.AudioClip;
#if openfl_flight_native_host
import lime._internal.flight.AudioVoice.AudioSampleSource;
#end
#if (openfl_flight_native_host && !(js && flight_esm))
import lime._internal.format.ShortenDecoder;
import lime._internal.flight.NativeModPlug;
#end
#if (openfl_flight_native_host || lime_vorbis)
import lime.media.vorbis.VorbisFile;
#end
import haxe.crypto.Base64;
import haxe.io.Bytes;
import lime.app.Future;
import lime.app.Promise;
import lime.utils.UInt8Array;

/** Audio data shared by one or more AudioSource instances. **/
@:access(lime.media.AudioSource)
class AudioBuffer
{
	public var bitsPerSample:Int = 0;
	public var channels:Int = 0;
	public var data:UInt8Array;
	/** The length of the sound in milliseconds, or 0 where it is not known **/
	public var duration(get, never):Float;
	public var sampleRate:Int = 0;
	public var src(get, set):Dynamic;

	private var source:Dynamic;
	private var decoded:Future<AudioClip>;
	private var clip:AudioClip;
	private var load:Void->Future<AudioClip>;
	private var generation = 0;
	@:noCompletion private var __isDisposed = false;
	// Lime's open Vorbis stream, which it holds without lime-vorbis as Dynamic; lime-flight decodes through Flight, so
	// it stays null, as stock OpenFL's Sound reads it
	@:noCompletion private var __srcVorbisFile:Dynamic;
	// Lime 8.4's length in milliseconds of a sound it streams (data is null), which stock OpenFL 9.6.0's Sound.length
	// reads; lime-flight knows the length of every sound Flight decodes, so a streamed buffer reports it here
	@:noCompletion private var __srcSDLSoundDuration(get, never):Int;
	/**
		A streamed buffer (`fromBytesStream`, `fromFileStream` and the like) leaves `data` null, as Lime 8.4's does.
		Flight decodes a sound whole, so its 16-bit samples are kept here for `readSamples` instead of being decoded
		again as it plays.
	**/
	private var streamed = false;
	private var streamPCM:Bytes;
	#if (js && html5)
	private var __srcAudio:js.html.AudioElement;
	#end
	#if lime_stock_openfl
	private final browserSource:{duration:Void->Float};
	#end
	#if openfl_flight_native_host
	private var exposedPCM:UInt8Array;
	#end
	#if openfl_flight_native_host
	@:allow(lime.media.AudioSource)
	private var sampleSource:AudioSampleSource;
	#end

	public function new()
	{
		#if lime_stock_openfl
		browserSource = {duration: () -> clip == null ? 0 : clip.duration / 1000};
		#end
	}

	public function dispose():Void
	{
		__isDisposed = true;
		streamPCM = null;
		generation++;
		if (clip != null) clip.dispose();
		clip = null;
		decoded = null;
		load = null;
		source = null;
		#if lime_cffi
		data = null;
		#if openfl_flight_native_host
		exposedPCM = null;
		#end
		#end
		#if (js && html5)
		__srcAudio = null;
		#end
		#if openfl_flight_native_host
		sampleSource = null;
		#end
	}

	public static function fromBase64(base64String:String):AudioBuffer
	{
		if (base64String == null) return null;
		try
		{
			return fromBytes(Base64.decode(base64String.substr(base64String.indexOf(",") + 1)));
		}
		catch (_:haxe.Exception)
		{
			return null;
		}
	}

	public static function fromBytes(bytes:Bytes):AudioBuffer
	{
		if (bytes == null) return null;
		#if (openfl_flight_native_host && !(js && flight_esm))
		if (bytes.length >= 4 && bytes.getString(0, 4) == "OggS")
		{
			final vorbis = fromVorbisBytes(bytes);
			if (vorbis != null) return vorbis;
		}
		final wav = fromWAVBytes(bytes);
		if (wav != null) return wav;
		final aiff = fromAIFFBytes(bytes);
		if (aiff != null) return aiff;
		final au = fromAUBytes(bytes, false);
		if (au != null) return au;
		// A Creative Voice file goes only to SDL_sound's VOC decoder, whose refusal is Lime's
		if (isVOC(bytes)) return fromVOCBytes(bytes);
		// Shorten, which SDL_sound reads from bytes only when the magic number starts them
		if (ShortenDecoder.isShorten(bytes)) return fromShortenBytes(bytes, 5);
		// A tracker module, which Lime names from its header for SDL_sound's ModPlug decoder (#2557)
		if (NativeModPlug.guess(bytes, bytes.length) != null) return fromModuleBytes(bytes);
		#end
		return make(() -> AudioClip.decode(bytes, true));
	}

	#if (openfl_flight_native_host && !(js && flight_esm))
	/**
		An Ogg Vorbis sound decoded whole to 16-bit samples with the host's libvorbis, as Lime 8.4 decodes it through
		SDL_sound. Flight's own decoder gives up on long streams; its playback resource is made from these samples.
	**/
	@:noCompletion private static function fromVorbisBytes(bytes:Bytes):AudioBuffer
	{
		final file = VorbisFile.fromBytes(bytes);
		if (file == null) return null;
		final info = file.info();
		if (info == null || info.channels <= 0 || info.rate <= 0)
		{
			file.clear();
			return null;
		}
		// The length the stream declares, from its last granule position, as Lime's decoder gives
		final declared = file.pcmTotal();
		final limit = haxe.Int64.toInt(declared) > 0 ? haxe.Int64.toInt(declared) * info.channels * 2 : -1;
		final output = new haxe.io.BytesBuffer();
		final chunk = Bytes.alloc(4096 * 4);
		while (true)
		{
			final read = file.read(chunk, 0, chunk.length, false, 2, true);
			// A hole in the stream (OV_HOLE) is skipped, as libvorbis' own readers do; any other error ends it
			if (read == -3) continue;
			if (read <= 0) break;
			if (limit >= 0 && output.length + read >= limit)
			{
				output.addBytes(chunk, 0, limit - output.length);
				break;
			}
			output.addBytes(chunk, 0, read);
		}
		file.clear();
		final samples = output.getBytes();
		if (samples.length == 0) return null;
		final buffer = new AudioBuffer();
		buffer.channels = info.channels;
		buffer.sampleRate = info.rate;
		buffer.bitsPerSample = 16;
		buffer.data = UInt8Array.fromBytes(samples);
		return buffer;
	}
	#end

	#if (openfl_flight_native_host && !(js && flight_esm))
	/**
		An integer PCM WAV read chunk by chunk, each odd-sized chunk followed by its pad byte as RIFF has it, and
		converted to 16-bit samples, as Lime 8.4 decodes it through SDL_sound. Flight's reader misplaces the chunks
		after an odd-sized one. Anything else, compressed or floating-point, is left to Flight.
	**/
	@:noCompletion private static function fromWAVBytes(bytes:Bytes):AudioBuffer
	{
		if (bytes.length < 12 || bytes.getString(0, 4) != "RIFF" || bytes.getString(8, 4) != "WAVE") return null;
		var position = 12;
		var format = -1;
		var channels = 0;
		var rate = 0;
		var bits = 0;
		var samples:Bytes = null;
		while (position + 8 <= bytes.length)
		{
			final id = bytes.getString(position, 4);
			final size = bytes.getInt32(position + 4);
			final start = position + 8;
			if (size < 0) return null;
			final length = Std.int(Math.min(size, bytes.length - start));
			if (id == "fmt " && length >= 16)
			{
				format = bytes.getUInt16(start);
				channels = bytes.getUInt16(start + 2);
				rate = bytes.getInt32(start + 4);
				bits = bytes.getUInt16(start + 14);
				// WAVE_FORMAT_EXTENSIBLE names its format in the first two bytes of its sub-format GUID
				if (format == 0xFFFE && length >= 26) format = bytes.getUInt16(start + 24);
			}
			else if (id == "data")
			{
				samples = bytes.sub(start, length);
				break;
			}
			position = start + size + (size & 1);
		}
		if (format != 1 || samples == null || channels <= 0 || rate <= 0 || (bits != 8 && bits != 16 && bits != 24 && bits != 32))
			return null;
		final frame = channels * Std.int(bits / 8);
		final whole = samples.length - samples.length % frame;
		final buffer = new AudioBuffer();
		buffer.channels = channels;
		buffer.sampleRate = rate;
		buffer.bitsPerSample = 16;
		buffer.data = UInt8Array.fromBytes(to16Bit(whole == samples.length ? samples : samples.sub(0, whole), bits));
		return buffer;
	}

	/**
		An AIFF, or an AIFC whose COMM chunk names no compression, as SDL_sound 2 reads it for Lime 8.4: big-endian
		samples of up to 16 bits from the SSND chunk, as many frames as the COMM chunk names, made 16-bit as Lime makes
		them. Flight reads no AIFF.
	**/
	@:noCompletion private static function fromAIFFBytes(bytes:Bytes):AudioBuffer
	{
		if (bytes.length < 12 || bytes.getString(0, 4) != "FORM") return null;
		final kind = bytes.getString(8, 4);
		if (kind != "AIFF" && kind != "AIFC") return null;
		var channels = 0;
		var frames = 0;
		var bits = 0;
		var rate = 0;
		var compressed = false;
		var haveCommon = false;
		var samplesStart = -1;
		var samplesSize = 0;
		var position = 12;
		while (position + 8 <= bytes.length)
		{
			final id = bytes.getString(position, 4);
			final size = bigEndian32(bytes, position + 4);
			final start = position + 8;
			if (size < 0) return null;
			if (id == "COMM" && start + 18 <= bytes.length)
			{
				haveCommon = true;
				channels = bigEndian16(bytes, start);
				frames = bigEndian32(bytes, start + 2);
				bits = bigEndian16(bytes, start + 6);
				rate = extendedRate(bytes, start + 8);
				// SDL_sound 2 reads a COMM chunk's compression type in the wrong byte order, so it refuses every one that
				// names a type, even NONE. Lime 8.4 decodes only the plain 18-byte COMM, and so does this.
				compressed = size > 18;
			}
			else if (id == "SSND" && start + 8 <= bytes.length)
			{
				samplesStart = start + 8 + bigEndian32(bytes, start);
				samplesSize = size - 8;
			}
			// SDL_sound steps from chunk to chunk by their sizes alone
			position = start + size;
		}
		if (!haveCommon || compressed || channels < 1 || channels > 2 || rate <= 0 || bits < 1 || bits > 16 || samplesStart < 0)
			return null;
		final width = bits <= 8 ? 1 : 2;
		if (frames == 0 && samplesSize > 0) frames = Std.int(samplesSize / (width * channels));
		final available = Std.int(Math.max(0, bytes.length - samplesStart) / (width * channels));
		if (frames > available) frames = available;
		if (frames <= 0) return null;
		final count = frames * channels;
		final output = Bytes.alloc(count * 2);
		for (i in 0...count)
		{
			final sample = width == 1 ? signed8(bytes.get(samplesStart + i)) * 256 : (bytes.get(samplesStart + i * 2) << 8) | bytes.get(samplesStart + i * 2 + 1);
			output.set(i * 2, sample & 0xFF);
			output.set(i * 2 + 1, (sample >> 8) & 0xFF);
		}
		return pcmBuffer(channels, rate, output);
	}

	/**
		A Sun/NeXT .au sound, as SDL_sound 2 reads it for Lime 8.4: 8-bit mu-law, 8-bit or 16-bit big-endian linear
		samples, made 16-bit. With `headerless`, the bytes are taken as 8 kHz mono mu-law, as SDL_sound takes a file named
		.au that has no header. Flight reads no AU.
	**/
	@:noCompletion private static function fromAUBytes(bytes:Bytes, headerless:Bool):AudioBuffer
	{
		var encoding = 1;
		var rate = 8000;
		var channels = 1;
		var start = 0;
		var length = bytes.length;
		if (bytes.length >= 24 && bytes.getString(0, 4) == ".snd")
		{
			start = bigEndian32(bytes, 4);
			final size = bigEndian32(bytes, 8);
			encoding = bigEndian32(bytes, 12);
			rate = bigEndian32(bytes, 16);
			channels = bigEndian32(bytes, 20);
			if (start < 24 || start > bytes.length) return null;
			length = bytes.length - start;
			// An unknown length (0xFFFFFFFF) reads to the end
			if (size >= 0 && size < length) length = size;
		}
		else if (!headerless)
		{
			return null;
		}
		if ((encoding != 1 && encoding != 2 && encoding != 3) || channels < 1 || channels > 2 || rate <= 0) return null;
		final width = encoding == 3 ? 2 : 1;
		final count = Std.int(length / (width * channels)) * channels;
		if (count <= 0) return null;
		final output = Bytes.alloc(count * 2);
		for (i in 0...count)
		{
			final sample = switch (encoding)
			{
				case 1: muLaw(bytes.get(start + i));
				case 2: signed8(bytes.get(start + i)) * 256;
				default: (bytes.get(start + i * 2) << 8) | bytes.get(start + i * 2 + 1);
			}
			output.set(i * 2, sample & 0xFF);
			output.set(i * 2 + 1, (sample >> 8) & 0xFF);
		}
		return pcmBuffer(channels, rate, output);
	}

	/**
		A Creative Voice file, as SDL_sound 2 reads it for Lime 8.4 (`SDL_sound_voc.c` at `502409fb`), block by block
		into decode buffers of Lime's size, with its quirks kept since they decide what Lime gives: the format and rate
		come from the first sound block; silence advances the stream without adding to it; a marker skips two bytes more
		than it holds; an extended block leaves the channel count unset, so Lime refuses the sound; a read past the end
		of a block fails the whole decode, while a block that can't be used ends the sound there. Flight reads no VOC.
	**/
	@:noCompletion private static function fromVOCBytes(bytes:Bytes):AudioBuffer
	{
		if (bytes.length < 22 || bytes.getString(0, 19) != "Creative Voice File" || bytes.get(19) != 0x1A) return null;
		final reader = new VOCReader(bytes, bytes.get(20) | (bytes.get(21) << 8));
		if (!reader.open()) return null;
		// Lime takes one or two channels at a rate above 0 (PrepareSample)
		if (reader.channels < 1 || reader.channels > 2 || reader.rate <= 0) return null;
		final width = reader.wordSize ? 2 : 1;
		// Each decode buffer holds whole frames: SDL_SOUND_BUFFER_SIZE, 64 KiB, made a multiple of the frame size
		final frame = reader.channels * width;
		final bufferSize = 65536 - 65536 % frame;
		final output = new haxe.io.BytesBuffer();
		final buffer = Bytes.alloc(bufferSize);
		while (true)
		{
			final decoded = reader.read(buffer, bufferSize);
			if (reader.failed) return null;
			if (decoded == 0) break;
			// Each decode is converted on its own, so a part sample at the end of one is dropped
			final count = Std.int(decoded / width);
			for (i in 0...count)
			{
				final sample = width == 1 ? (buffer.get(i) - 128) * 256 : (buffer.get(i * 2) | (buffer.get(i * 2 + 1) << 8));
				output.addByte(sample & 0xFF);
				output.addByte((sample >> 8) & 0xFF);
			}
			if (reader.ended) break;
		}
		final samples = output.getBytes();
		final whole = samples.length - samples.length % (reader.channels * 2);
		if (whole <= 0) return null;
		return pcmBuffer(reader.channels, reader.rate, whole == samples.length ? samples : samples.sub(0, whole));
	}

	/** A Shorten stream whose version byte is at `start - 1`, decoded as SDL_sound 2 decodes it (see ShortenDecoder) **/
	@:noCompletion private static function fromShortenBytes(bytes:Bytes, start:Int):AudioBuffer
	{
		final decoded = start < 0 ? null : ShortenDecoder.decode(bytes, start);
		return decoded == null ? null : pcmBuffer(decoded.channels, decoded.rate, decoded.samples);
	}

	/** A tracker module rendered whole, as SDL_sound's ModPlug decoder renders it for Lime (see NativeModPlug) **/
	@:noCompletion private static function fromModuleBytes(bytes:Bytes):AudioBuffer
	{
		final samples = NativeModPlug.render(bytes);
		return samples == null ? null : pcmBuffer(NativeModPlug.CHANNELS, NativeModPlug.SAMPLE_RATE, samples);
	}

	private static inline function isVOC(bytes:Bytes):Bool
	{
		return bytes.length >= 20 && bytes.getString(0, 19) == "Creative Voice File" && bytes.get(19) == 0x1A;
	}

	private static function pcmBuffer(channels:Int, rate:Int, samples:Bytes):AudioBuffer
	{
		final buffer = new AudioBuffer();
		buffer.channels = channels;
		buffer.sampleRate = rate;
		buffer.bitsPerSample = 16;
		buffer.data = UInt8Array.fromBytes(samples);
		return buffer;
	}

	private static inline function signed8(value:Int):Int
	{
		return value >= 128 ? value - 256 : value;
	}

	private static inline function bigEndian16(bytes:Bytes, position:Int):Int
	{
		return (bytes.get(position) << 8) | bytes.get(position + 1);
	}

	private static inline function bigEndian32(bytes:Bytes, position:Int):Int
	{
		return (bytes.get(position) << 24) | (bytes.get(position + 1) << 16) | (bytes.get(position + 2) << 8) | bytes.get(position + 3);
	}

	/** The G.711 mu-law expansion, which gives SDL_sound's ulaw_to_linear table **/
	private static function muLaw(value:Int):Int
	{
		final code = ~value & 0xFF;
		final magnitude = (((code & 0x0F) << 3) + 0x84) << ((code & 0x70) >> 4);
		return (code & 0x80) != 0 ? 0x84 - magnitude : magnitude - 0x84;
	}

	/** An AIFF sample rate, an 80-bit IEEE extended number, as SDL_sound's SANE_to_Uint32 reads it: 0 when out of range **/
	private static function extendedRate(bytes:Bytes, position:Int):Int
	{
		final exponent = bytes.get(position);
		final shift = bytes.get(position + 1);
		if ((exponent & 0x80) != 0 || exponent <= 0x3F || exponent > 0x40 || (exponent == 0x40 && shift > 0x1C)) return 0;
		final mantissa = (bytes.get(position + 2) << 23) | (bytes.get(position + 3) << 15) | (bytes.get(position + 4) << 7)
			| (bytes.get(position + 5) >> 1);
		return mantissa >>> (29 - shift);
	}
	#end

	#if (openfl_flight_native_host && sys && !(js && flight_esm))
	/**
		The files decoded here rather than by Flight: Ogg Vorbis through libvorbis (see fromVorbisBytes), WAV, AIFF, AU
		and VOC. `handled` is false for any other file, and for one of these Flight may still read. Only bytes and
		samples are touched, so a worker can run it.
	**/
	@:noCompletion private static function decodeFile(path:String):{handled:Bool, buffer:AudioBuffer}
	{
		final signature = fileSignature(path);
		// A file named .au without the .snd header is 8 kHz mu-law, as SDL_sound takes it from the extension alone
		final headerlessAU = signature != "RIFF" && signature != "FORM" && signature != ".snd" && signature != "OggS"
			&& signature != "fLaC" && haxe.io.Path.extension(path).toLowerCase() == "au";
		if (signature == "OggS" || signature == "RIFF" || signature == "FORM" || signature == ".snd" || signature == "Crea"
			|| headerlessAU)
		{
			final bytes = try sys.io.File.getBytes(path) catch (_:haxe.Exception) null;
			final decoded = bytes == null ? null : switch (signature)
			{
				case "OggS": fromVorbisBytes(bytes);
				case "RIFF": fromWAVBytes(bytes);
				case "FORM": fromAIFFBytes(bytes);
				case "Crea": fromVOCBytes(bytes);
				default: fromAUBytes(bytes, headerlessAU);
			}
			if (decoded != null || (bytes != null && isVOC(bytes))) return {handled: true, buffer: decoded};
		}
		return {handled: false, buffer: null};
	}
	#end

	public static function fromFile(path:String):AudioBuffer
	{
		if (path == null) return null;
		#if (openfl_flight_native_host && sys && !(js && flight_esm))
		final decodedHere = decodeFile(path);
		if (decodedHere.handled) return decodedHere.buffer;
		final signature = fileSignature(path);
		// A tracker module: Lime names a file from its first 20 bytes, then by its extension, and SDL_sound's ModPlug
		// decoder takes the names it lists
		final header = fileHeader(path, 20);
		final named = header == null ? null : NativeModPlug.guess(header, header.length);
		if (named != null || (signature != "fLaC" && NativeModPlug.EXTENSIONS.indexOf(haxe.io.Path.extension(path).toUpperCase()) > -1))
		{
			final bytes = try sys.io.File.getBytes(path) catch (_:haxe.Exception) null;
			final decoded = bytes == null ? null : fromModuleBytes(bytes);
			if (decoded != null) return decoded;
		}
		// SDL_sound searches a file named .shn for the Shorten magic number, and takes others only when they start with it
		final shorten = haxe.io.Path.extension(path).toLowerCase() == "shn";
		if (shorten || signature == ShortenDecoder.MAGIC)
		{
			final bytes = try sys.io.File.getBytes(path) catch (_:haxe.Exception) null;
			if (bytes != null && (shorten || ShortenDecoder.isShorten(bytes)))
				return fromShortenBytes(bytes, shorten ? ShortenDecoder.search(bytes) : 5);
		}
		#end
		return make(() -> AudioClip.load(path, null, true));
	}

	#if (openfl_flight_native_host && sys && !(js && flight_esm))
	private static function fileHeader(path:String, length:Int):Bytes
	{
		try
		{
			final input = sys.io.File.read(path, true);
			final bytes = Bytes.alloc(length);
			final read = try input.readBytes(bytes, 0, length) catch (_:haxe.Exception) 0;
			input.close();
			return bytes.sub(0, read);
		}
		catch (_:haxe.Exception)
		{
			return null;
		}
	}

	private static function fileSignature(path:String):String
	{
		try
		{
			final input = sys.io.File.read(path, true);
			final magic = try input.readString(4) catch (_:haxe.Exception) "";
			input.close();
			return magic;
		}
		catch (_:haxe.Exception)
		{
			return "";
		}
	}
	#end

	public static function fromFiles(paths:Array<String>):AudioBuffer
	{
		if (paths == null || paths.length == 0) return null;
		#if (openfl_flight_native_host && sys && !(js && flight_esm))
		// The first file that decodes, each as fromFile decodes it, as Lime does
		for (path in paths)
		{
			final buffer = fromFile(path);
			if (buffer != null) return buffer;
		}
		return null;
		#else
		return make(() -> loadFirst(paths));
		#end
	}

	/** A streamed buffer from compressed audio bytes: `data` stays null, and sources decode it as they play **/
	public static function fromBytesStream(bytes:Bytes):AudioBuffer
	{
		return stream(fromBytes(bytes));
	}

	/** A streamed buffer from an audio file **/
	public static function fromFileStream(path:String):AudioBuffer
	{
		return stream(fromFile(path));
	}

	/** A streamed buffer from the first of `paths` that holds audio **/
	public static function fromFilesStream(paths:Array<String>):AudioBuffer
	{
		return stream(fromFiles(paths));
	}

	public static function loadFromFileStream(path:String):Future<AudioBuffer>
	{
		#if ((hl || cpp) && !macro)
		// A URL is downloaded, then streamed from its bytes, as Lime 8.4 does
		if (path != null && ~/^https?:\/\//i.match(path))
		{
			return new lime.net.HTTPRequest<Bytes>().load(path).then(bytes -> loadBuffer(fromBytesStream(bytes)));
		}
		#end
		return loadBuffer(fromFileStream(path));
	}

	public static function loadFromFilesStream(paths:Array<String>):Future<AudioBuffer>
	{
		return loadBuffer(fromFilesStream(paths));
	}

	/**
		Copies up to `count` frames from frame `position` into `output` at `outputOffset`, as interleaved samples of
		`bitsPerSample` each, and returns the number copied: fewer near the end, and 0 where nothing can be read.
		Streamed buffers are read from their own samples, apart from any source playing them.
	**/
	public function readSamples(position:Int, count:Int, output:Bytes, outputOffset:Int = 0):Int
	{
		final frameSize = Std.int(channels * bitsPerSample / 8);
		if (__isDisposed || output == null || position < 0 || count <= 0 || frameSize <= 0 || outputOffset < 0) return 0;
		final room = Std.int((output.length - outputOffset) / frameSize);
		if (count > room) count = room;
		if (count <= 0) return 0;
		#if js
		if (data != null)
		{
			final frames = Std.int(data.byteLength / frameSize);
			if (position >= frames) return 0;
			if (count > frames - position) count = frames - position;
			for (i in 0...count * frameSize) output.set(outputOffset + i, data[position * frameSize + i]);
			return count;
		}
		final source:Bytes = streamPCM;
		final start = 0;
		final length = streamPCM == null ? 0 : streamPCM.length;
		#else
		final source:Bytes = data != null ? data.buffer : streamPCM;
		final start = data != null ? data.byteOffset : 0;
		final length = data != null ? data.byteLength : (streamPCM == null ? 0 : streamPCM.length);
		#end
		if (source == null)
		{
			#if openfl_flight_native_host
			final file = Std.downcast(this.source, VorbisFile);
			if (file != null) return readVorbis(file, position, count, output, outputOffset, frameSize);
			#end
			return 0;
		}
		final frames = Std.int(length / frameSize);
		if (position >= frames) return 0;
		if (count > frames - position) count = frames - position;
		output.blit(outputOffset, source, start + position * frameSize, count * frameSize);
		return count;
	}

	#if openfl_flight_native_host
	/** Reads a VorbisFile buffer's frames and puts the file's position back, as Lime 8.4 does **/
	private static function readVorbis(file:VorbisFile, position:Int, count:Int, output:Bytes, outputOffset:Int, frameSize:Int):Int
	{
		// readSamples may run on several threads at once (Lime 8.4.0); the file's position is shared, so one reads at a time
		#if target.threaded
		vorbisReadLock.acquire();
		try
		{
			final read = readVorbisLocked(file, position, count, output, outputOffset, frameSize);
			vorbisReadLock.release();
			return read;
		}
		catch (e:Dynamic)
		{
			vorbisReadLock.release();
			throw e;
		}
		#else
		return readVorbisLocked(file, position, count, output, outputOffset, frameSize);
		#end
	}

	#if target.threaded
	private static final vorbisReadLock = new sys.thread.Mutex();
	#end

	private static function readVorbisLocked(file:VorbisFile, position:Int, count:Int, output:Bytes, outputOffset:Int, frameSize:Int):Int
	{
		if (!file.seekable()) return 0;
		final previous = file.pcmTell();
		if (file.pcmSeek(haxe.Int64.ofInt(position)) != 0) return 0;
		var copied = 0;
		final wanted = count * frameSize;
		while (copied < wanted)
		{
			final read = file.read(output, outputOffset + copied, wanted - copied, false, 2, true);
			if (read == -3) continue;
			if (read <= 0) break;
			copied += read;
		}
		file.pcmSeek(previous);
		return Std.int(copied / frameSize);
	}
	#end

	private static function stream(buffer:AudioBuffer):AudioBuffer
	{
		if (buffer == null) return null;
		buffer.streamed = true;
		if (buffer.data != null)
		{
			// Samples decoded already, as an Ogg Vorbis sound's are
			buffer.streamPCM = #if js buffer.data.toBytes().sub(buffer.data.byteOffset, buffer.data.byteLength) #else buffer.data.buffer.sub(buffer.data.byteOffset, buffer.data.byteLength) #end;
			#if openfl_flight_native_host
			if (buffer.exposedPCM == buffer.data) buffer.exposedPCM = null;
			#end
			if (buffer.clip == null && buffer.load == null)
			{
				final pcm = buffer.streamPCM;
				final bits = buffer.bitsPerSample;
				final channels = buffer.channels;
				final rate = buffer.sampleRate;
				buffer.load = () -> {
					final clip = AudioClip.fromPCM(pcm, bits, channels, rate);
					return clip == null ? cast Future.withError("No audio data.") : Future.withValue(clip);
				};
			}
			buffer.data = null;
		}
		return buffer;
	}

	@:noCompletion private function get___srcSDLSoundDuration():Int
	{
		return data == null ? Std.int(get_duration()) : 0;
	}

	private function get_duration():Float
	{
		final frameBits = channels * bitsPerSample;
		final length = data != null ? data.byteLength : (streamPCM == null ? -1 : streamPCM.length);
		if (length >= 0 && frameBits > 0 && sampleRate > 0) return (length * 8.0 / frameBits) / sampleRate * 1000;
		#if openfl_flight_native_host
		if (sampleSource != null) return sampleSource.duration;
		#end
		return clip == null ? 0 : clip.duration;
	}

	public static function fromVorbisFile(vorbisFile:#if lime_vorbis VorbisFile #else Dynamic #end):AudioBuffer
	{
		#if openfl_flight_native_host
		final file = Std.downcast(vorbisFile, VorbisFile);
		if (file != null && file.info() != null)
		{
			final buffer = new AudioBuffer();
			buffer.src = file;
			return buffer;
		}
		#end
		return null;
	}

	public static function loadFromFile(path:String):Future<AudioBuffer>
	{
		#if ((hl || cpp) && !macro)
		// A URL is downloaded, then decoded from its bytes, as Lime 8.4 does
		if (path != null && ~/^https?:\/\//i.match(path))
		{
			return new lime.net.HTTPRequest<Bytes>().load(path).then(bytes -> loadBuffer(fromBytes(bytes)));
		}
		#end
		#if (openfl_flight_native_host && sys && !(js && flight_esm))
		// The file is decoded on a worker, as Lime 8.4 decodes it, so a long sound doesn't hold the main thread; the
		// buffer is finished on the main thread, and a file Flight reads is loaded there as before
		if (path != null)
		{
			return Future.__decode(() -> decodeFile(path)).then(decoded -> loadBuffer(decoded.handled ? decoded.buffer : fromFile(path)));
		}
		#end
		return loadBuffer(fromFile(path));
	}

	public static function loadFromFiles(paths:Array<String>):Future<AudioBuffer>
	{
		return loadBuffer(fromFiles(paths));
	}

	/**
		Little-endian 16-bit samples from 8, 16, 24 or 32-bit integer ones, as SDL_sound gives them: 8-bit samples
		are unsigned and centred on 128, and wider ones keep their top 16 bits.
	**/
	@:noCompletion private static function to16Bit(samples:Bytes, bits:Int):Bytes
	{
		if (bits == 16) return samples;
		final bytesPerSample = bits >> 3;
		final count = Std.int(samples.length / bytesPerSample);
		final output = Bytes.alloc(count * 2);
		for (i in 0...count)
		{
			if (bits == 8)
			{
				final sample = (samples.get(i) - 128) * 256;
				output.set(i * 2, sample & 0xFF);
				output.set(i * 2 + 1, (sample >> 8) & 0xFF);
			}
			else
			{
				// The two most significant bytes of a little-endian sample
				final position = i * bytesPerSample + bytesPerSample - 2;
				output.set(i * 2, samples.get(position));
				output.set(i * 2 + 1, samples.get(position + 1));
			}
		}
		return output;
	}

	private static function make(load:Void->Future<AudioClip>):AudioBuffer
	{
		final buffer = new AudioBuffer();
		buffer.load = load;
		#if !(js && flight_esm)
		if (buffer.getClip().isError) return null;
		#end
		return buffer;
	}

	private static function loadBuffer(buffer:AudioBuffer):Future<AudioBuffer>
	{
		if (buffer == null) return cast Future.withError("Could not load audio.");
		return buffer.getClip().then(_ -> Future.withValue(buffer));
	}

	private static function loadFirst(paths:Array<String>):Future<AudioClip>
	{
		final result = new Promise<AudioClip>();
		var index = 0;
		function next():Void
		{
			while (index < paths.length)
			{
				final candidate = AudioClip.load(paths[index++], null, true);
				if (candidate.isError) continue;
				candidate.onComplete(result.complete).onError(_ -> next());
				return;
			}
			result.error("Could not load audio from any supplied file.");
		}
		next();
		return result.future;
	}

	@:allow(lime.media.AudioSource)
	private function getClip():Future<AudioClip>
	{
		if (clip != null) return Future.withValue(clip);
		if (decoded != null) return decoded;
		final attempt = generation;
		if (data != null && load == null
			#if openfl_flight_native_host
			// Loaded samples already have a decoded playback resource.
			&& data != exposedPCM
			#end
		)
		{
			final pcm = AudioClip.fromPCM(data.toBytes(), bitsPerSample, channels, sampleRate);
			if (pcm != null)
			{
				clip = pcm;
				return Future.withValue(pcm);
			}
		}
		if (load == null) return cast Future.withError("No audio data.");
		final promise = new Promise<AudioClip>();
		decoded = promise.future;
		load().onComplete(value -> {
			if (attempt != generation)
			{
				value.dispose();
				promise.error("The audio buffer was replaced.");
				return;
			}
			clip = value;
			channels = value.channels;
			sampleRate = value.sampleRate;
			#if openfl_flight_native_host
			if (value.pcm != null && streamed)
			{
				// A streamed buffer keeps its samples to itself
				bitsPerSample = 16;
				if (streamPCM == null) streamPCM = to16Bit(value.pcm.bytes, value.pcm.bitsPerSample);
			}
			else if (value.pcm != null)
			{
				// As Lime 8.4, which decodes through SDL_sound: every PCM sound comes out as 16-bit samples
				bitsPerSample = 16;
				exposedPCM = UInt8Array.fromBytes(to16Bit(value.pcm.bytes, value.pcm.bitsPerSample));
				data = exposedPCM;
			}
			else if (exposedPCM != null)
			{
				if (data == exposedPCM)
				{
					data = null;
					bitsPerSample = 0;
				}
				exposedPCM = null;
			}
			#end
			promise.complete(value);
		}).onError(promise.error);
		return promise.future;
	}

	private function get_src():Dynamic
	{
		#if lime_stock_openfl
		if (source == null || !Reflect.isFunction(Reflect.field(source, "duration"))) return browserSource;
		#end
		return source;
	}

	#if (js && html5)
	private function __setHTML5Audio(audio:js.html.AudioElement):Void
	{
		#if !lime_howlerjs
		src = audio;
		#else
		__srcAudio = audio;
		#end
	}
	#end

	private function set_src(value:Dynamic):Dynamic
	{
		dispose();
		__isDisposed = false;
		source = value;
		#if (js && html5 && !lime_howlerjs)
		__srcAudio = Std.downcast(value, js.html.AudioElement);
		#end
		if (Std.isOfType(value, String)) load = () -> AudioClip.load(cast value, null, true);
		else if (Std.isOfType(value, Bytes)) load = () -> AudioClip.decode(cast value, true);
		#if openfl_flight_native_host
		else if (value is VorbisFile)
		{
			final file:VorbisFile = cast value;
			final info = file.info();
			if (info != null)
			{
				bitsPerSample = 16;
				channels = info.channels;
				sampleRate = info.rate;
				data = null;
				exposedPCM = null;
				final duration = file.timeTotal() * 1000;
				if (duration > 0) sampleSource = {duration: duration, render: file.renderStereo};
			}
		}
		#end
		return value;
	}
}

/**
	SDL_sound 2's Creative Voice decoder (`SDL_sound_voc.c` at `502409fb`, zlib license), as Lime 8.4 drives it:
	`open` is `VOC_open`, `read` is one `VOC_read` into a buffer. Its counts are C's unsigned 32-bit ones, held in
	Floats so a block shorter than its header wraps as SDL_sound's does.
**/
#if (openfl_flight_native_host && !(js && flight_esm))
@:noCompletion
private class VOCReader
{
	private static inline var TERM = 0;
	private static inline var DATA = 1;
	private static inline var CONT = 2;
	private static inline var SILENCE = 3;
	private static inline var MARKER = 4;
	private static inline var TEXT = 5;
	private static inline var LOOP = 6;
	private static inline var LOOPEND = 7;
	private static inline var EXTENDED = 8;
	private static inline var DATA_16 = 9;
	private static inline var NO_CODE = -1.0;

	/** The rate and channel count Lime reads after opening, and whether the samples are 16-bit **/
	public var rate(default, null) = 0;
	public var channels(default, null) = 0;
	public var wordSize(default, null) = false;
	/** A read failed (SDL_sound's error flag), or the sound ended (its end of file) **/
	public var failed(default, null) = false;
	public var ended(default, null) = false;

	private final bytes:Bytes;
	private var position:Int;
	private var rest = 0.0;
	private var code = NO_CODE;
	private var silent = false;
	private var extended = false;
	private var blockWords = false;
	private var blockChannels = 0;
	private var actualRate = 0.0;
	private var error = false;
	private var bufferPosition = 0;

	public function new(bytes:Bytes, dataOffset:Int)
	{
		this.bytes = bytes;
		position = dataOffset;
	}

	public function open():Bool
	{
		// SDL_RWseek past the end of the data fails for memory, and for a file the first block can't be read
		if (position > bytes.length) return false;
		if (!getBlock() || code == NO_CODE) return false;
		wordSize = blockWords;
		channels = blockChannels;
		rate = Std.int(actualRate);
		return true;
	}

	public function read(buffer:Bytes, size:Int):Int
	{
		bufferPosition = 0;
		while (bufferPosition < size)
		{
			if (readWaveform(buffer, size - bufferPosition) == 0 || !getBlock())
			{
				if (error) failed = true;
				else ended = true;
				break;
			}
			if (failed) break;
		}
		return bufferPosition;
	}

	private function readWaveform(buffer:Bytes, max:Int):Int
	{
		if (rest == 0 && !getBlock()) return 0;
		if (rest == 0) return 0;
		if (rest < max) max = Std.int(rest);
		if (silent)
		{
			// SDL_sound counts the silence out without moving its place in the buffer, so it adds nothing
			rest -= max;
			return max;
		}
		final count = Std.int(Math.min(max, bytes.length - position));
		buffer.blit(bufferPosition, bytes, position, count);
		position += count;
		if (count < max) failed = true;
		rest -= count;
		bufferPosition += count;
		return count;
	}

	private function getBlock():Bool
	{
		silent = false;
		while (rest == 0)
		{
			if (position >= bytes.length) return true;
			final block = bytes.get(position++);
			if (block == TERM) return true;
			if (position + 3 > bytes.length)
			{
				position = bytes.length;
				return true;
			}
			final length:Float = bytes.get(position) | (bytes.get(position + 1) << 8) | (bytes.get(position + 2) << 16);
			position += 3;
			switch (block)
			{
				case DATA:
					final rateCode = readByte();
					if (rateCode < 0) return false;
					if (!extended)
					{
						if (rateCode == 0 || (code != NO_CODE && rateCode != code)) return false;
						code = rateCode;
						actualRate = Math.ffloor(1000000.0 / (256 - rateCode));
						blockChannels = 1;
					}
					final packing = readByte();
					if (packing != 0) return false;
					extended = false;
					rest = unsigned(length - 2);
					blockWords = false;
					return true;
				case DATA_16:
					if (position + 4 > bytes.length) return fail();
					final sampleRate:Float = (bytes.get(position) | (bytes.get(position + 1) << 8) | (bytes.get(position + 2) << 16)) + bytes.get(position + 3) * 16777216.0;
					position += 4;
					if (sampleRate == 0 || (code != NO_CODE && sampleRate != code)) return false;
					code = sampleRate;
					actualRate = sampleRate;
					final bits = readByte();
					if (bits < 0) return false;
					if (bits == 8) blockWords = false;
					else if (bits == 16) blockWords = true;
					else return false;
					final count = readByte();
					if (count < 0) return false;
					blockChannels = count;
					if (!skip(6)) return false;
					rest = unsigned(length - 12);
					return true;
				case CONT:
					rest = length;
					return true;
				case SILENCE:
					if (position + 2 > bytes.length) return fail();
					var period:Float = bytes.get(position) | (bytes.get(position + 1) << 8);
					position += 2;
					final rateCode = readByte();
					if (rateCode < 0 || rateCode == 0) return false;
					if (code != NO_CODE && rateCode != code)
					{
						// Uint16 = (int * int) / (Uint32 arithmetic): the divisor wraps for a rate above 256
						final divisor = unsigned(256 - code);
						if (divisor == 0) return fail();
						period = Math.ffloor(period * (256 - rateCode) / divisor) % 65536;
					}
					else code = rateCode;
					rest = period;
					silent = true;
					return true;
				case LOOP, LOOPEND:
					if (!skip(Std.int(length))) return false;
				case EXTENDED:
					extended = true;
					if (position + 2 > bytes.length) return fail();
					final extendedCode:Float = bytes.get(position) | (bytes.get(position + 1) << 8);
					position += 2;
					if (extendedCode == 0 || (code != NO_CODE && extendedCode != code)) return false;
					code = extendedCode;
					final packing = readByte();
					if (packing != 0) return false;
					final mode = readByte();
					if (mode < 0) return false;
					final count = mode != 0 ? 2 : 1;
					// The channels go to the sample's format but not to the stream's own count, which stays as it was
					actualRate = Math.ffloor(Math.ffloor(256000000 / (65536 - extendedCode)) / count);
				case MARKER:
					// The marker's two bytes, then its length again as the default skips it
					if (!skip(2) || !skip(Std.int(length))) return false;
				default:
					if (!skip(Std.int(length))) return false;
			}
		}
		return true;
	}

	private function readByte():Int
	{
		if (position >= bytes.length)
		{
			fail();
			return -1;
		}
		return bytes.get(position++);
	}

	private function skip(count:Int):Bool
	{
		if (position + count > bytes.length)
		{
			position = bytes.length;
			return fail();
		}
		position += count;
		return true;
	}

	private function fail():Bool
	{
		error = true;
		return false;
	}

	private static inline function unsigned(value:Float):Float
	{
		return value < 0 ? value + 4294967296.0 : value;
	}
}
#end
