package lime._internal.flight;

#if (flight >= "0.6.0" && (hl || cpp))
import flight.Audio.freeAudioBufferRef;
import flight.Audio.freeAudioResourceRef;
import flight.AudioResource;
import haxe.io.Bytes;
import haxe.io.Float32Array;
#if hl
import flight._hl._fn.Audio as AudioAbi;
#else
import flight._cpp._fn.Audio as AudioAbi;
#end

typedef DecodedPCM =
{
	final bitsPerSample:Int;
	final bytes:Bytes;
}

@:noCompletion class NativeAudioPCM
{
	public static function createResource(channels:Array<Float32Array>, frames:Int, sampleRate:Float):AudioResource
	{
		final nativeRate:Single = sampleRate;
		if (frames <= 0 || channels.length == 0 || channels.length > 32 || !Math.isFinite(nativeRate) || nativeRate <= 0) return null;
		// Flight allocates AudioBuffer storage under Web Audio's sample-rate limits.
		// OpenFL PCM keeps the supplied rate for duration and playback.
		final allocationRate = Math.max(3000, Math.min(768000, nativeRate));
		final buffer = AudioAbi.createAudioBuffer(frames, channels.length, allocationRate);
		if (buffer == null) return null;
		if (nativeRate != allocationRate)
		{
			final pcm:flight.AudioBuffer = cast buffer;
			pcm.sampleRate = nativeRate;
		}
		for (channel in 0...channels.length)
		{
			final data = channels[channel].getData().bytes.getData();
			final pointer = #if hl data.bytes #else (cast cpp.Pointer.ofArray(data).raw : cpp.Star<cpp.Float32>) #end;
			AudioAbi.copyToAudioBufferChannel(buffer, pointer, frames, channel);
		}
		final resource:AudioResource = cast AudioAbi.createAudioResource(buffer);
		freeAudioBufferRef(cast buffer);
		return resource;
	}

	public static function dispose(resource:AudioResource):Void
	{
		AudioAbi.disposeAudioResource(cast resource);
		freeAudioResourceRef(resource);
	}

	public static function getDuration(resource:AudioResource):Float
	{
		return AudioAbi.getAudioResourceDuration(cast resource);
	}
}
#end
