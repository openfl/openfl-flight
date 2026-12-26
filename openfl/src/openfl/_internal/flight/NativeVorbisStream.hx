package openfl._internal.flight;

import lime._internal.flight.NativeVorbisAbi;

#if openfl_flight_desktop_audio_samples
import lime._internal.flight.NativeVorbisAbi.VorbisHandle;
import lime._internal.flight.AudioVoice.AudioSampleSource;
import haxe.io.Bytes;
import haxe.io.Float32Array;

/** A file-backed Vorbis decoder for the shared desktop sample mixer. **/
@:noCompletion
class NativeVorbisStream
{
	public final source:AudioSampleSource;

	private var handle:VorbisHandle;

	private function new(duration:Float)
	{
		source = {duration: duration, render: render};
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Function.fromStaticFunction(finalize));
		#end
	}

	public static function open(path:String):NativeVorbisStream
	{
		if (path == null || path.length == 0 || path.indexOf("\x00") >= 0) return null;
		final bytes = Bytes.ofString(path + "\x00").getData();
		final handle = NativeVorbisAbi.openFile(#if hl bytes.bytes #else cpp.Pointer.arrayElem(bytes, 0).ptr #end);
		if (handle == null) return null;
		final duration = NativeVorbisAbi.time(handle, true, -1) * 1000;
		if (duration > 0 && Math.isFinite(duration))
		{
			final stream = new NativeVorbisStream(duration);
			stream.handle = handle;
			return stream;
		}

		NativeVorbisAbi.close(handle);
		return null;
	}

	public function close():Void
	{
		if (handle == null) return;
		NativeVorbisAbi.close(handle);
		handle = null;
	}

	private function render(output:Float32Array, frames:Int, start:Float, step:Float):Int
	{
		if (handle == null || frames <= 0 || frames > (output.length >> 1)) return 0;
		final bytes = output.getData().bytes.getData();
		return NativeVorbisAbi.renderStereo(handle, #if hl bytes.bytes #else cpp.Pointer.arrayElem(bytes, 0).ptr #end, frames,
			start / 1000, step / 1000);
	}

	#if cpp
	private static function finalize(stream:NativeVorbisStream):Void
	{
		stream.close();
	}
	#end
}
#end
