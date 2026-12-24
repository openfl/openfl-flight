package lime.media;

import flighthost.AudioClip;
#if openfl_flight_desktop_audio_samples
import flighthost.AudioVoice.AudioSampleSource;
#end
#if (openfl_flight_desktop_audio_samples || lime_vorbis)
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
	#if (lime >= "8.4.0-rc.1")
	/** The length of the sound in milliseconds, or 0 where it is not known **/
	public var duration(get, never):Float;
	#end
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
	#if openfl_flight_desktop_audio
	private var exposedPCM:UInt8Array;
	#end
	#if openfl_flight_desktop_audio_samples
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
		#if (lime >= "8.4.0-rc.1" && lime_cffi)
		data = null;
		#if openfl_flight_desktop_audio
		exposedPCM = null;
		#end
		#end
		#if (js && html5)
		__srcAudio = null;
		#end
		#if openfl_flight_desktop_audio_samples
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
		#if (openfl_flight_desktop_audio_samples && !(js && flight_esm))
		if (bytes.length >= 4 && bytes.getString(0, 4) == "OggS")
		{
			final vorbis = fromVorbisBytes(bytes);
			if (vorbis != null) return vorbis;
		}
		final wav = fromWAVBytes(bytes);
		if (wav != null) return wav;
		#end
		return make(() -> AudioClip.decode(bytes, true));
	}

	#if (openfl_flight_desktop_audio_samples && !(js && flight_esm))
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

	#if (openfl_flight_desktop_audio_samples && !(js && flight_esm))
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
	#end

	public static function fromFile(path:String):AudioBuffer
	{
		if (path == null) return null;
		#if (openfl_flight_desktop_audio_samples && sys && !(js && flight_esm))
		// An Ogg Vorbis file decodes as its bytes do, through libvorbis (see fromVorbisBytes)
		final signature = fileSignature(path);
		if (signature == "OggS" || signature == "RIFF")
		{
			final bytes = try sys.io.File.getBytes(path) catch (_:haxe.Exception) null;
			final decoded = bytes == null ? null : signature == "OggS" ? fromVorbisBytes(bytes) : fromWAVBytes(bytes);
			if (decoded != null) return decoded;
		}
		#end
		return make(() -> AudioClip.load(path, null, true));
	}

	#if (openfl_flight_desktop_audio_samples && sys && !(js && flight_esm))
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
		#if (openfl_flight_desktop_audio_samples && sys && !(js && flight_esm))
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

	#if (lime >= "8.4.0-rc.1")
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
			#if openfl_flight_desktop_audio_samples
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

	#if openfl_flight_desktop_audio_samples
	/** Reads a VorbisFile buffer's frames and puts the file's position back, as Lime 8.4 does **/
	private static function readVorbis(file:VorbisFile, position:Int, count:Int, output:Bytes, outputOffset:Int, frameSize:Int):Int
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
			#if openfl_flight_desktop_audio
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

	private function get_duration():Float
	{
		final frameBits = channels * bitsPerSample;
		final length = data != null ? data.byteLength : (streamPCM == null ? -1 : streamPCM.length);
		if (length >= 0 && frameBits > 0 && sampleRate > 0) return (length * 8.0 / frameBits) / sampleRate * 1000;
		#if openfl_flight_desktop_audio_samples
		if (sampleSource != null) return sampleSource.duration;
		#end
		return clip == null ? 0 : clip.duration;
	}
	#end

	public static function fromVorbisFile(vorbisFile:#if lime_vorbis VorbisFile #else Dynamic #end):AudioBuffer
	{
		#if openfl_flight_desktop_audio_samples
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
		#if ((hl || cpp) && !macro && lime >= "8.4.0-rc.1")
		// A URL is downloaded, then decoded from its bytes, as Lime 8.4 does
		if (path != null && ~/^https?:\/\//i.match(path))
		{
			return new lime.net.HTTPRequest<Bytes>().load(path).then(bytes -> loadBuffer(fromBytes(bytes)));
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
			#if openfl_flight_desktop_audio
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
			#if openfl_flight_desktop_audio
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
		#if openfl_flight_desktop_audio_samples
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
