package openfl.media;

#if !flash
#if (js && flight_esm)
import flight.esm.Audio as FlightAudio;
import flight.esm.HostWeb as FlightHostWeb;
import flight.esm.Media as FlightMedia;
import flight.esm.types.audio.Types.AudioResource as FlightAudioResource;
import flight.esm.types.media.Types.AudioChannel as FlightAudioChannel;
import flight.esm.types.net.Types.HostNetCapability as FlightNetHost;
import js.html.AbortController;
import js.lib.Float32Array as FlightFloat32Array;
import js.lib.Uint8Array as FlightUInt8Array;
#elseif (flight >= "0.6.0" && (hl || cpp))
import flight.AudioResource as FlightAudioResource;
import haxe.io.Float32Array as FlightFloat32Array;
import lime._internal.flight.NativeAudioPCM;
import lime._internal.flight.NativeAudioCodecs;
import openfl.events.SecurityErrorEvent;
import openfl.net.URLLoader;
import openfl.net.URLLoaderDataFormat;
#if openfl_flight_desktop_audio
import flight.AudioChannel as FlightAudioChannel;
import openfl.display._internal.FlightDesktopHost;
#end
#else
import flight.Audio as FlightAudio;
import flight.Media as FlightMedia;
import flight.types.AudioChannel as FlightAudioChannel;
import flight.types.AudioResource as FlightAudioResource;
import flight.types.HasNetHttp as FlightNetHost;
import flight._internal._Float32Array as FlightFloat32Array;
import flight._internal._UInt8Array as FlightUInt8Array;
#if (js && html5)
import flight.HostWeb as FlightHostWeb;
#elseif (clay && sys)
import flight.hostClay.HostClay as FlightHostClay;
#elseif ((!lime_flight && lime) && sys)
import flight.hostLime.HostLime as FlightHostLime;
import lime.app.Application as LimeApplication;
#end
#end
import haxe.io.Bytes;
import openfl.errors.IOError;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.net.URLRequest;
import openfl.utils.ByteArray;
import openfl.utils.Endian;
import openfl.utils.Future;
#if ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
import openfl.utils.Promise;
#end
#if (lime_flight || lime)
import lime.media.AudioBuffer;
#end
#if openfl_flight_desktop_audio_samples
import openfl._internal.flight.NativeVorbisStream;
#end

/** Loads audio and creates playback channels. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.media.SoundMixer)
@:access(openfl.media.SoundChannel)
#if lime_flight
@:access(lime.media.AudioBuffer)
#end
class Sound extends EventDispatcher
{
	public var bytesLoaded(default, null):Int;
	public var bytesTotal(default, null):Int;
	public var id3(get, never):ID3Info;
	public var isBuffering(default, null):Bool;
	public var length(get, never):Float;
	public var url(default, null):String;

	@:noCompletion private var __flightResource:FlightAudioResource;
	#if lime_flight
	@:noCompletion private var __buffer:AudioBuffer;
	#end
	#if openfl_flight_desktop_audio_samples
	private var __musicStream:NativeVorbisStream;
	#end
	@:noCompletion private var __loadGeneration:Int = 0;
	#if (js && flight_esm)
	@:noCompletion private var __abortController:AbortController;
	#elseif (flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private var __nativeLoader:URLLoader;
	#end
	@:noCompletion private var __pendingChannels:Array<PendingChannel> = [];
	@:noCompletion private var __urlLoading:Bool = false;
	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private static var __netHost:FlightNetHost;
	@:noCompletion private static var __netHostResolved:Bool;
	#end

	#if (js && html5)
	public var sampleRate(get, never):Int;
	#end

	#if lime_openal
	public var sampleRate(get, never):Int;
	#end

	#if (js && html5 && openfljs)
	@:noCompletion private static function __init__():Void
	{
		untyped js.lib.Object.defineProperties(Sound.prototype, {
			id3: {get: Sound.prototype.get_id3},
			length: {get: Sound.prototype.get_length},
			sampleRate: {get: Sound.prototype.get_sampleRate}
		});
	}
	#end

	public function new(stream:URLRequest = null, context:SoundLoaderContext = null)
	{
		super(this);
		bytesLoaded = 0;
		bytesTotal = 0;
		isBuffering = false;
		url = null;

		if (stream != null) load(stream, context);
	}

	public function close():Void
	{
		__invalidateLoad();
		var channels = SoundMixer.__soundChannels.copy();
		for (channel in channels)
		{
			if (channel.__sound == this) channel.stop();
		}
		__disposeResource();
		__pendingChannels = [];
		__urlLoading = false;
	}

	#if (lime_flight || lime)
	public static function fromAudioBuffer(buffer:AudioBuffer):Sound
	{
		var sound = new Sound();
		#if lime_flight
		sound.__buffer = buffer;
		#else
		if (buffer != null && buffer.data != null)
		{
			var bytes:Bytes = cast buffer.data.buffer;
			sound.__flightResource = __createFlightPCMResource(bytes, buffer.bitsPerSample, buffer.channels, buffer.sampleRate);
		}
		#end
		return sound;
	}
	#end

	#if openfl_flight_desktop_audio_samples
	@:noCompletion private static function __fromMusicFile(path:String):Sound
	{
		final stream = NativeVorbisStream.open(path);
		if (stream == null) return null;
		final sound = new Sound();
		sound.__musicStream = stream;
		return sound;
	}
	#end

	public static function fromFile(path:String):Sound
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		final sound = __fromNativeBytes(ByteArray.fromFile(path));
		if (sound == null) throw new IOError("Error loading sound from file: " + path);
		return sound;
		#else
		return null;
		#end
	}

	public function load(stream:URLRequest, context:SoundLoaderContext = null):Void
	{
		var generation = __invalidateLoad();
		url = stream == null ? null : stream.url;
		__disposeResource();
		__urlLoading = true;
		bytesLoaded = 0;
		bytesTotal = 0;
		isBuffering = false;
		dispatchEvent(new Event(Event.OPEN));
		if (generation != __loadGeneration) return;

		#if (flight >= "0.6.0" && (hl || cpp))
		__loadNativeAudio(stream, generation);
		#else
		var audioContext = SoundMixer.__getFlightAudioContext();
		var host = __getNetHost();
		if (stream == null || stream.url == null || audioContext == null || host == null)
		{
			#if (js && html5)
			__failFlightLoad(generation, "Audio loading is unavailable");
			#end
			return;
		}
		#if (js && flight_esm)
		__abortController = new AbortController();
		var loading = FlightAudio.loadAudioResourceFromUrl(host, audioContext, stream.url, __abortController.signal);
		#else
		var loading = FlightAudio.loadAudioResourceFromUrl(host, audioContext, stream.url);
		#end
		loading.then(function(resource:FlightAudioResource):FlightAudioResource
		{
			__defer(function():Void __completeFlightLoad(generation, resource));
			return resource;
		}, function(error:Any):FlightAudioResource
		{
			__defer(function():Void __failFlightLoad(generation, Std.string(error)));
			return cast null;
		});
		#end
	}

	#if (flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private static function __fromNativeBytes(bytes:ByteArray):Sound
	{
		if (bytes == null || bytes.length == 0) return null;
		final resource = NativeAudioCodecs.decode(bytes, 0, bytes.length);
		if (resource == null) return null;
		final sound = new Sound();
		sound.__flightResource = resource;
		return sound;
	}

	@:noCompletion private function __loadNativeAudio(stream:URLRequest, generation:Int):Void
	{
		if (stream == null || stream.url == null || stream.url == "")
		{
			__failFlightLoad(generation, "A sound path is required");
			return;
		}

		final loader = new URLLoader();
		__nativeLoader = loader;
		loader.dataFormat = URLLoaderDataFormat.BINARY;
		function fail(message:String):Void
		{
			if (__nativeLoader != loader) return;
			__nativeLoader = null;
			loader.close();
			__failFlightLoad(generation, message);
		}
		loader.addEventListener(Event.COMPLETE, _ -> {
			if (__nativeLoader != loader) return;
			final bytes:ByteArray = cast loader.data;
			final resource = bytes == null ? null : NativeAudioCodecs.decode(bytes, 0, bytes.length);
			if (resource == null)
			{
				fail("Could not decode sound from " + stream.url);
				return;
			}
			__nativeLoader = null;
			__completeFlightLoad(generation, resource, bytes.length);
		});
		loader.addEventListener(ProgressEvent.PROGRESS, event -> {
			if (__nativeLoader == loader)
				dispatchEvent(new ProgressEvent(ProgressEvent.PROGRESS, false, false, event.bytesLoaded, event.bytesTotal));
		});
		loader.addEventListener(IOErrorEvent.IO_ERROR, event -> fail(event.text));
		loader.addEventListener(SecurityErrorEvent.SECURITY_ERROR, event -> fail(event.text));

		try
		{
			loader.load(stream);
		}
		catch (error:Dynamic)
		{
			fail(Std.string(error));
		}
	}
	#end

	public function loadCompressedDataFromByteArray(bytes:ByteArray, bytesLength:Int):Void
	{
		if (bytes == null || bytesLength <= 0 || bytesLength > bytes.length - bytes.position)
		{
			dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR));
			return;
		}

		var generation = __invalidateLoad();
		__disposeResource();
		#if (flight >= "0.6.0" && (hl || cpp))
		final resource = NativeAudioCodecs.decode(bytes, bytes.position, bytesLength);
		if (resource == null)
		{
			__failFlightLoad(generation, "Could not decode the supplied audio data");
			return;
		}
		__completeFlightByteLoad(generation, resource, bytesLength);
		#else
		var data = new FlightUInt8Array(bytesLength);
		for (i in 0...bytesLength) data[i] = bytes[bytes.position + i];
		__urlLoading = true;

		var audioContext = SoundMixer.__getFlightAudioContext();
		if (audioContext == null)
		{
			__failFlightLoad(generation, "Audio playback is unavailable");
			return;
		}
		var mimeType = FlightAudio.detectAudioMimeType(data);
		#if (js && flight_esm)
		__abortController = new AbortController();
		var loading = FlightAudio.loadAudioResourceFromBytes(audioContext, data, mimeType, __abortController.signal);
		#else
		var loading = FlightAudio.loadAudioResourceFromBytes(audioContext, data, mimeType);
		#end
		loading.then(function(resource:FlightAudioResource):FlightAudioResource
		{
			__completeFlightByteLoad(generation, resource, bytesLength);
			return resource;
		}, function(error:Any):FlightAudioResource
		{
			__failFlightLoad(generation, Std.string(error));
			return cast null;
		});
		#end
	}

	@:noCompletion private function __completeFlightByteLoad(generation:Int, resource:FlightAudioResource, sourceSize:Int):Void
	{
		if (generation != __loadGeneration)
		{
			__disposeFlightResource(resource);
			return;
		}
		__flightResource = resource;
		__urlLoading = false;
		dispatchEvent(new Event(Event.OPEN));
		if (generation == __loadGeneration) __completeFlightLoad(generation, resource, sourceSize);
	}

	public static function loadFromFile(path:String):Future<Sound>
	{
		#if (js && flight_esm)
		if (path == null || path == "") return cast Future.withError("A sound path is required");

		final promise = new Promise<Sound>();
		final sound = new Sound();
		final complete = (_:Event) -> promise.complete(sound);
		final error = (event:IOErrorEvent) -> promise.error(event.text);
		final progress = (event:ProgressEvent) -> promise.progress(Std.int(event.bytesLoaded), Std.int(event.bytesTotal));
		function cleanup():Void
		{
			sound.removeEventListener(Event.COMPLETE, complete);
			sound.removeEventListener(IOErrorEvent.IO_ERROR, error);
			sound.removeEventListener(ProgressEvent.PROGRESS, progress);
		}
		promise.future.onComplete(_ -> cleanup());
		promise.future.onError(_ -> cleanup());
		sound.addEventListener(Event.COMPLETE, complete);
		sound.addEventListener(IOErrorEvent.IO_ERROR, error);
		sound.addEventListener(ProgressEvent.PROGRESS, progress);
		try
		{
			sound.load(new URLRequest(path));
		}
		catch (error:Dynamic)
		{
			promise.error(error);
		}
		return promise.future;
		#elseif (flight >= "0.6.0" && (hl || cpp))
		if (path == null || path == "") return cast Future.withError("A sound path is required");
		return ByteArray.loadFromFile(path).then(bytes -> {
			final sound = __fromNativeBytes(bytes);
			return sound == null ? cast Future.withError("Could not decode sound from " + path) : Future.withValue(sound);
		});
		#else
		return cast Future.withError("Flight audio loading is not implemented");
		#end
	}

	public static function loadFromFiles(paths:Array<String>):Future<Sound>
	{
		#if ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
		if (paths == null || paths.length == 0) return cast Future.withError("A sound path is required");
		final sources = paths.filter(path -> path != null && path != "");
		final promise = new Promise<Sound>();
		function attempt(index:Int, error:Dynamic):Void
		{
			if (index >= sources.length)
			{
				promise.error(error);
				return;
			}
			loadFromFile(sources[index]).onProgress(promise.progress).onComplete(promise.complete).onError(error -> attempt(index + 1, error));
		}
		attempt(0, "A sound path is required");
		return promise.future;
		#else
		return cast Future.withError("Flight audio loading is not implemented");
		#end
	}

	public function loadPCMFromByteArray(bytes:ByteArray, samples:Int, format:String = "float", stereo:Bool = true, sampleRate:Float = 44100):Void
	{
		if (bytes == null)
		{
			dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR));
			return;
		}

		final bitsPerSample = format == "float" ? 32 : 16;
		final channels = stereo ? 2 : 1;
		final requestedBytes = Std.int(samples * channels * (bitsPerSample / 8));
		final offset = bytes.position;
		final available = bytes.length - offset;
		// A zero length chooses the rest of the bytes. At position zero the
		// reference keeps the existing buffer if it is smaller than requested.
		final bytesLength = requestedBytes == 0 || (offset == 0 && requestedBytes >= available) ? available : requestedBytes;
		final rate = Std.int(sampleRate);
		#if (flight >= "0.6.0" && (hl || cpp))
		if (bytesLength < 0 || bytesLength > available || rate <= 0 || !Math.isFinite(sampleRate))
		{
			dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR, false, false, "Invalid PCM samples or sample rate"));
			return;
		}
		#else
		if (bytesLength < 0 || bytesLength > available) throw haxe.io.Error.OutsideBounds;
		#end

		final source:Bytes = bytes;
		final resource = __createFlightPCMResource(source.sub(offset, bytesLength), bitsPerSample, channels, rate);
		#if (flight >= "0.6.0" && (hl || cpp))
		if (resource == null)
		{
			dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR, false, false, "Flight could not create the PCM resource"));
			return;
		}
		#end
		__invalidateLoad();
		__disposeResource();
		__flightResource = resource;
		__urlLoading = false;
		dispatchEvent(new Event(Event.OPEN));
		dispatchEvent(new ProgressEvent(ProgressEvent.PROGRESS, false, false, bytesLength, bytesLength));
		dispatchEvent(new Event(Event.COMPLETE));
	}

	public function play(startTime:Float = 0.0, loops:Int = 0, sndTransform:SoundTransform = null):SoundChannel
	{
		if (SoundMixer.__soundChannels.length >= SoundMixer.MAX_ACTIVE_CHANNELS) return null;

		final channel = new SoundChannel(this, sndTransform, __urlLoading ? 0 : startTime
			#if openfl_flight_desktop_audio , loops > 1 ? Std.int(startTime) : 0 #end);
		if (__urlLoading)
		{
			// OpenFL 9.5.2 retains only the most recently requested source while a
			// URL load is pending. Earlier logical channels remain registered, but
			// are never bound to that load's eventual resource.
			__pendingChannels = [{ channel: channel, loops: loops, startTime: startTime }];
		}
		#if openfl_flight_desktop_audio_samples
		else if (__musicStream != null)
		{
			final offset = __prepareBufferVoice(channel, startTime, loops);
			channel.__audioSource.playSamples(__musicStream.source, offset, null);
		}
		#end
		#if (lime_flight && (openfl_flight_desktop_audio || (js && flight_esm)))
		else if (__buffer != null)
		{
			__playAudioBuffer(channel, startTime, loops);
		}
		#end
		#if (openfl_flight_desktop_audio || !(flight >= "0.6.0" && (hl || cpp)))
		else if (__flightResource != null)
		{
			channel.__bindFlightChannel(__playFlightResource(__flightResource, startTime, loops, sndTransform));
		}
		#end
		#if (openfl_flight_desktop_audio_samples || (js && html5 && flight_esm))
		else
		{
			channel.__startSampleData();
		}
		#end
		return channel;
	}

	#if (openfl_flight_desktop_audio_samples || (lime_flight && (openfl_flight_desktop_audio || (js && flight_esm))))
	private function __prepareBufferVoice(channel:SoundChannel, startTime:Float, loops:Int):Float
	{
		channel.__updateTransform();
		channel.__audioSource.loops = loops > 1 ? loops - 1 : 0;
		#if openfl_flight_desktop_audio
		final offset:Float = Std.int(startTime);
		channel.__audioSource.currentTime = offset;
		channel.__decodedVoiceBound = true;
		return offset;
		#else
		return startTime;
		#end
	}
	#end

	#if (lime_flight && (openfl_flight_desktop_audio || (js && flight_esm)))
	private function __playAudioBuffer(channel:SoundChannel, startTime:Float, loops:Int):Void
	{
		final buffer = __buffer;
		final voice = channel.__audioSource;
		final offset = __prepareBufferVoice(channel, startTime, loops);
		#if openfl_flight_desktop_audio_samples
		final samples = buffer.sampleSource;
		if (samples != null)
		{
			voice.playSamples(samples, offset, null);
			return;
		}
		#end
		buffer.getClip().onComplete(clip -> {
			if (!channel.__isValid || __buffer != buffer) return;
			voice.playClip(clip, offset, null);
		}).onError(_ -> channel.stop());
	}
	#end

	#if (openfl_flight_desktop_audio || !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private function __playFlightResource(resource:FlightAudioResource, startTime:Float, loops:Int,
			sndTransform:SoundTransform):FlightAudioChannel
	{
		final transform = sndTransform == null ? new SoundTransform() : sndTransform;
		#if openfl_flight_desktop_audio
		final host = FlightDesktopHost.current;
		if (host == null) return null;
		final pan = SoundMixer.__soundTransform.pan + transform.pan;
		return host.playAudio(resource, Std.int(startTime), SoundMixer.__soundTransform.volume * transform.volume, Math.max(-1, Math.min(1, pan)),
			loops > 1 ? loops - 1 : 0);
		#else
		#if (js && flight_esm)
		var sampleRate = FlightAudio.getAudioResourceSampleRate(resource);
		if (sampleRate < 3000 || sampleRate > 768000) return null;
		#end
		var audioDevice = SoundMixer.__getFlightAudioDevice();
		if (audioDevice == null) return null;
		var backend = SoundMixer.__getFlightAudioDeviceBackend();
		if (backend == null) return null;
		return FlightMedia.playAudioResource(backend, audioDevice, resource, {
			currentTime: startTime,
			gain: SoundMixer.__soundTransform.volume * transform.volume,
			loops: loops > 1 ? loops - 1 : 0
		});
		#end
	}

	#end

	@:noCompletion private function __completeFlightLoad(generation:Int, resource:FlightAudioResource, ?sourceSize:Int):Void
	{
		if (generation != __loadGeneration)
		{
			__disposeFlightResource(resource);
			return;
		}
		#if (js && flight_esm)
		__abortController = null;
		#end
		__flightResource = resource;
		__urlLoading = false;
		#if (flight >= "0.6.0" && (hl || cpp))
		final byteSize = sourceSize ?? 0;
		#else
		final byteSize = sourceSize ?? Std.int(FlightAudio.getAudioResourceByteSize(resource));
		#end
		// The portable 9.5.2 properties stay at zero even though the completion
		// progress event reports the decoded resource size.
		dispatchEvent(new ProgressEvent(ProgressEvent.PROGRESS, false, false, byteSize, byteSize));
		if (generation != __loadGeneration) return;
		dispatchEvent(new Event(Event.COMPLETE));
		if (generation != __loadGeneration) return;

		var pending = __pendingChannels;
		__pendingChannels = [];
		#if (openfl_flight_desktop_audio || !(flight >= "0.6.0" && (hl || cpp)))
		for (item in pending)
		{
			var channel:SoundChannel = item.channel;
			channel.__bindFlightChannel(__playFlightResource(resource, item.startTime, item.loops, channel.soundTransform));
		}
		#end
	}

	@:noCompletion private function __disposeResource():Void
	{
		#if lime_flight
		if (__buffer != null)
		{
			for (channel in SoundMixer.__soundChannels.copy())
				if (channel.__sound.__buffer == __buffer) channel.stop();
			__buffer.dispose();
			__buffer = null;
		}
		#end
		#if openfl_flight_desktop_audio_samples
		if (__musicStream != null)
		{
			for (channel in SoundMixer.__soundChannels.copy())
				if (channel.__sound == this) channel.stop();
			__musicStream.close();
			__musicStream = null;
		}
		#end
		if (__flightResource == null) return;
		__disposeFlightResource(__flightResource);
		__flightResource = null;
	}

	@:noCompletion private static function __disposeFlightResource(resource:FlightAudioResource):Void
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		NativeAudioPCM.dispose(resource);
		#else
		FlightAudio.disposeAudioResource(resource);
		#end
	}

	@:noCompletion private function __failFlightLoad(generation:Int, message:String):Void
	{
		if (generation != __loadGeneration) return;
		#if (js && flight_esm)
		__abortController = null;
		#end
		__urlLoading = false;
		__pendingChannels = [];
		dispatchEvent(new IOErrorEvent(IOErrorEvent.IO_ERROR, false, false, message));
	}

	@:noCompletion private function __invalidateLoad():Int
	{
		__loadGeneration++;
		#if (js && flight_esm)
		var controller = __abortController;
		__abortController = null;
		if (controller != null) controller.abort();
		#elseif (flight >= "0.6.0" && (hl || cpp))
		final loader = __nativeLoader;
		__nativeLoader = null;
		if (loader != null) loader.close();
		#end
		return __loadGeneration;
	}

	@:noCompletion private static function __createFlightPCMResource(bytes:Bytes, bitsPerSample:Int, channels:Int, sampleRate:Float):FlightAudioResource
	{
		if (bytes == null || channels <= 0 || bitsPerSample <= 0)
		{
			return #if (flight >= "0.6.0" && (hl || cpp)) null #else FlightAudio.createAudioResource() #end;
		}
		var bytesPerSample = Std.int(bitsPerSample / 8);
		var frameCount = Std.int(bytes.length / (bytesPerSample * channels));
		var output:Array<FlightFloat32Array> = [];
		for (channel in 0...channels) output.push(new FlightFloat32Array(frameCount));
		for (frame in 0...frameCount)
		{
			for (channel in 0...channels)
			{
				var at = (frame * channels + channel) * bytesPerSample;
				output[channel][frame] = switch (bitsPerSample)
				{
					case 8: (bytes.get(at) - 128) / 128;
					case 32: bytes.getFloat(at);
					default:
						var sample = bytes.get(at) | (bytes.get(at + 1) << 8);
						(sample >= 0x8000 ? sample - 0x10000 : sample) / 32768;
				};
			}
		}
		#if (js && flight_esm)
		// OpenFL accepts PCM metadata outside the Web Audio playback range.
		if (frameCount > 0 && sampleRate > 0 && (sampleRate < 3000 || sampleRate > 768000))
		{
			return FlightAudio.createAudioResource({channels: output, length: frameCount, sampleRate: sampleRate});
		}
		#elseif (flight >= "0.6.0" && (hl || cpp))
		return NativeAudioPCM.createResource(output, frameCount, sampleRate);
		#end
		#if !(flight >= "0.6.0" && (hl || cpp))
		return FlightAudio.createAudioResourceFromSamples(output, sampleRate);
		#end
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private static function __defer(callback:Void->Void):Void
	{
		#if (clay || (!lime_flight && lime) || js)
		callback();
		#else
		haxe.Timer.delay(callback, 0);
		#end
	}

	@:noCompletion private static function __getNetHost():FlightNetHost
	{
		if (__netHost != null || __netHostResolved) return __netHost;

		#if (js && (html5 || flight_esm))
		__netHost = cast FlightHostWeb.webHostNet;
		__netHostResolved = true;
		#elseif (clay && sys)
		__netHost = cast FlightHostClay.createClayHost();
		__netHostResolved = true;
		#elseif ((!lime_flight && lime) && sys)
		if (LimeApplication.current != null)
		{
			__netHost = cast FlightHostLime.createLimeHost(LimeApplication.current);
			__netHostResolved = true;
		}
		#else
		__netHostResolved = true;
		#end

		return __netHost;
	}
	#end

	#if (js && html5)
	@:noCompletion private function get_sampleRate():Int
	{
		#if flight_esm
		final context = SoundMixer.__getWebAudioContext();
		if (context != null) return Std.int(context.sampleRate);
		#end
		return 44100;
	}
	#end

	#if lime_openal
	@:noCompletion private function get_sampleRate():Int
	{
		return 44100;
	}
	#end

	@:noCompletion private function get_id3():ID3Info
	{
		return new ID3Info();
	}

	@:noCompletion private function get_length():Float
	{
		#if openfl_flight_desktop_audio_samples
		if (__musicStream != null) return Std.int(__musicStream.source.duration);
		#end
		#if lime_flight
		if (__buffer != null)
		{
			#if openfl_flight_desktop_audio_samples
			if (__buffer.sampleSource != null) return Std.int(__buffer.sampleSource.duration);
			#end
			if (__buffer.clip != null) return Std.int(__buffer.clip.duration);
			final bitsPerFrame = __buffer.channels * (__buffer.bitsPerSample : Float);
			return __buffer.data == null || bitsPerFrame <= 0 || __buffer.sampleRate <= 0 ? 0
				: Std.int(__buffer.data.length * 8000.0 / (bitsPerFrame * __buffer.sampleRate));
		}
		#end
		if (__flightResource == null) return 0;
		return #if (flight >= "0.6.0" && (hl || cpp)) NativeAudioPCM.getDuration(__flightResource) #else FlightAudio.getAudioResourceDuration(__flightResource) #end
			* 1000;
	}
}
@:noCompletion private typedef PendingChannel = {
	channel:SoundChannel,
	loops:Int,
	startTime:Float,
};

#else
typedef Sound = flash.media.Sound;
#end
