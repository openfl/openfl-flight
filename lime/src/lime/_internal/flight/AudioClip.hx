package lime._internal.flight;

import lime.app.Future;
import lime.app.Promise;

import haxe.io.Bytes;
#if (js && flight_esm)
import flight.esm.Audio as Audio;
import flight.esm.HostWeb;
import js.lib.Float32Array;
typedef AudioClipResource = flight.esm.types.audio.Types.AudioResource;
#elseif openfl_flight_desktop_audio
import lime._internal.flight.NativeAudioPCM.DecodedPCM;
import haxe.io.Float32Array;
#if hl
import flight._hl._fn.Audio;
#else
import flight._cpp._fn.Audio;
#end
typedef AudioClipResource = flight.AudioResource;
#else
typedef AudioClipResource = Dynamic;
#end

/** Decoded audio which can be shared by independently controlled voices. **/
@:noCompletion
@:unreflective
class AudioClip
{
	public var resource(default, null):AudioClipResource;
	public final duration:Float;
	public final channels:Int;
	public final sampleRate:Int;
	#if openfl_flight_desktop_audio
	public var pcm(default, null):DecodedPCM;
	#end

	private function new(duration:Float, channels:Int, sampleRate:Int)
	{
		this.duration = duration;
		this.channels = channels;
		this.sampleRate = sampleRate;
	}

	#if (openfl_flight_desktop_audio || (js && flight_esm))
	private static function fromResource(resource:AudioClipResource):AudioClip
	{
		final duration = Audio.getAudioResourceDuration(cast resource) * 1000;
		final channels = Std.int(Audio.getAudioResourceChannelCount(cast resource));
		final sampleRate = Std.int(Audio.getAudioResourceSampleRate(cast resource));
		final clip = new AudioClip(duration, channels, sampleRate);
		clip.resource = resource;
		return clip;
	}
	#end

	public static function fromPCM(data:Bytes, bitsPerSample:Int, channels:Int, sampleRate:Int):AudioClip
	{
		#if (openfl_flight_desktop_audio || (js && flight_esm))
		if (data == null || channels <= 0 || sampleRate <= 0) return null;
		if (bitsPerSample != 8 && bitsPerSample != 16 && bitsPerSample != 32) return null;
		final stride = bitsPerSample >> 3;
		final frames = Std.int(data.length / (channels * stride));
		if (frames == 0) return null;
		final samples = [for (_ in 0...channels) new Float32Array(frames)];
		for (frame in 0...frames)
		{
			for (channel in 0...channels)
			{
				final index = (frame * channels + channel) * stride;
				samples[channel][frame] = switch (bitsPerSample)
				{
					case 8: (data.get(index) - 128) / 128;
					case 16:
						final value = data.getUInt16(index);
						(value >= 0x8000 ? value - 0x10000 : value) / 32768;
					case _: data.getFloat(index);
				}
			}
		}
		#if (js && flight_esm)
		final resource = Audio.createAudioResource({channels: samples, length: frames, sampleRate: sampleRate});
		#else
		final resource = NativeAudioPCM.createResource(samples, frames, sampleRate);
		#end
		return resource == null ? null : fromResource(resource);
		#else
		return null;
		#end
	}

	public static function decode(bytes:Bytes, exposePCM:Bool = false):Future<AudioClip>
	{
		if (bytes == null || bytes.length == 0) return cast Future.withError("Empty audio input.");
		#if (js && flight_esm)
		final input = new js.lib.Uint8Array(bytes.getData());
		return wrapWebLoad(Audio.loadAudioResourceFromBytes(HostWeb.webHostAudioDecode, input));
		#elseif openfl_flight_desktop_audio
		final resource = NativeAudioCodecs.decode(bytes, 0, bytes.length);
		if (resource == null) return cast Future.withError("Could not decode audio.");
		final clip = fromResource(resource);
		if (exposePCM)
		{
			final signature = bytes.length >= 4 ? bytes.getString(0, 4) : "";
			// Ogg and FLAC samples come from Flight's decoder; WAV ones are read as they are stored. FLAC wider than
			// 16 bits is narrowed as dr_flac narrows it for Lime 8.4, by a shift; Ogg Vorbis is rounded, as libvorbis does
			clip.pcm = signature == "OggS" || signature == "fLaC"
				? NativeAudioCodecs.readPCM16(resource, signature == "fLaC")
				: WavePCM.read(bytes, clip.channels, clip.sampleRate);
		}
		return Future.withValue(clip);
		#else
		return cast Future.withError("The audio decoder is unavailable.");
		#end
	}

	public static function load(path:String, ?signal:#if (js && flight_esm) js.html.AbortSignal #else Dynamic #end,
			exposePCM:Bool = false):Future<AudioClip>
	{
		if (path == null || path.length == 0) return cast Future.withError("Empty audio path.");
		#if (js && flight_esm)
		return wrapWebLoad(Audio.loadAudioResourceFromUrl(HostWeb.webHostNet, HostWeb.webHostAudioDecode, path,
			signal == null ? js.Lib.undefined : signal));
		#elseif openfl_flight_desktop_audio
		try
		{
			return decode(sys.io.File.getBytes(path), exposePCM);
		}
		catch (error:haxe.Exception)
		{
			return cast Future.withError(error);
		}
		#else
		return cast Future.withError("The audio decoder is unavailable.");
		#end
	}

	#if (js && flight_esm)
	private static function wrapWebLoad(load:js.lib.Promise<AudioClipResource>):Future<AudioClip>
	{
		final promise = new Promise<AudioClip>();
		load.then(resource -> {
			promise.complete(fromResource(resource));
			return null;
		}, error -> {
			promise.error(error);
			return null;
		});
		return promise.future;
	}
	#end

	public function dispose():Void
	{
		if (resource == null) return;
		#if (js && flight_esm)
		Audio.disposeAudioResource(resource);
		#elseif openfl_flight_desktop_audio
		NativeAudioPCM.dispose(resource);
		#end
		resource = null;
	}
}
