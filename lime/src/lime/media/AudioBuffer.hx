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
	public var sampleRate:Int = 0;
	public var src(get, set):Dynamic;

	private var source:Dynamic;
	private var decoded:Future<AudioClip>;
	private var clip:AudioClip;
	private var load:Void->Future<AudioClip>;
	private var generation = 0;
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
		return make(() -> AudioClip.decode(bytes, true));
	}

	public static function fromFile(path:String):AudioBuffer
	{
		if (path == null) return null;
		return make(() -> AudioClip.load(path, null, true));
	}

	public static function fromFiles(paths:Array<String>):AudioBuffer
	{
		if (paths == null || paths.length == 0) return null;
		return make(() -> loadFirst(paths));
	}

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
		return loadBuffer(fromFile(path));
	}

	public static function loadFromFiles(paths:Array<String>):Future<AudioBuffer>
	{
		return loadBuffer(fromFiles(paths));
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
			if (value.pcm != null)
			{
				bitsPerSample = value.pcm.bitsPerSample;
				exposedPCM = UInt8Array.fromBytes(value.pcm.bytes);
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
