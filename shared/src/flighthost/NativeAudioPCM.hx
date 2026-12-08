package flighthost;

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
		// Flight's native constructor panics for parameters outside the AudioBuffer contract.
		if (frames <= 0 || channels.length == 0 || channels.length > 32
			|| !Math.isFinite(sampleRate) || sampleRate < 3000 || sampleRate > 768000) return null;
		final buffer = AudioAbi.createAudioBuffer(frames, channels.length, sampleRate);
		if (buffer == null) return null;
		for (channel in 0...channels.length)
		{
			final data = channels[channel].getData().bytes.getData();
			final pointer = #if hl data.bytes #else (cast cpp.Pointer.ofArray(data).raw : cpp.Star<cpp.Void>) #end;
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
