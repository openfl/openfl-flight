package lime.media.vorbis;

import haxe.Int64;
import haxe.io.Bytes;
#if openfl_flight_desktop_audio_samples
import haxe.io.Float32Array;
#end

#if openfl_flight_desktop_audio
#if hl
private typedef VorbisHandle = hl.Bytes;
private typedef BytePointer = hl.Bytes;
#else
private typedef VorbisHandle = cpp.Star<cpp.Void>;
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end
#end

// Operation numbers match the dispatch in openfl_vorbis.c.
private enum abstract VorbisQuery(Int) to Int
{
	var BITRATE = 0;
	var BITRATE_INSTANT = 1;
	var SEEKABLE = 2;
	var SERIAL_NUMBER = 3;
	var STREAMS = 4;
}

private enum abstract VorbisPosition(Int) to Int
{
	var PCM_TELL = 0;
	var PCM_TOTAL = 1;
	var RAW_TELL = 2;
	var RAW_TOTAL = 3;
}

private enum abstract VorbisSeek(Int) to Int
{
	var PCM = 0;
	var PCM_LAP = 1;
	var PCM_PAGE = 2;
	var PCM_PAGE_LAP = 3;
	var RAW = 4;
	var RAW_LAP = 5;
}

private enum abstract VorbisTimeSeek(Int) to Int
{
	var EXACT = 0;
	var LAP = 1;
	var PAGE = 2;
	var PAGE_LAP = 3;
}

/** A seekable Ogg Vorbis stream. **/
#if hl
@:keep
#end
class VorbisFile
{
	private static inline final INVALID_ARGUMENT = -131;

	public var bitstream(default, null):Int = 0;

	#if openfl_flight_desktop_audio
	private var handle:VorbisHandle;

	private function new()
	{
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Function.fromStaticFunction(finalize));
		#end
	}

	private static function fromHandle(handle:VorbisHandle):VorbisFile
	{
		if (handle == null) return null;
		final reader = new VorbisFile();
		reader.handle = handle;
		return reader;
	}

	#if cpp
	private static function finalize(file:VorbisFile):Void
	{
		file.clear();
	}
	#end
	#end

	public static function fromBytes(bytes:Bytes):VorbisFile
	{
		#if openfl_flight_desktop_audio
		if (bytes == null || bytes.length == 0) return null;
		return fromHandle(VorbisAbi.openBytes(pointer(bytes), bytes.length));
		#else
		return null;
		#end
	}

	public static function fromFile(path:String):VorbisFile
	{
		#if openfl_flight_desktop_audio
		if (path == null || path.length == 0 || path.indexOf("\x00") >= 0) return null;
		return fromHandle(VorbisAbi.openFile(pointer(Bytes.ofString(path + "\x00"))));
		#else
		return null;
		#end
	}

	public function clear():Void
	{
		#if openfl_flight_desktop_audio
		if (handle == null) return;
		VorbisAbi.close(handle);
		handle = null;
		#end
	}

	public function bitrate(bitstream:Int = -1):Int
	{
		return query(BITRATE, bitstream);
	}

	public function bitrateInstant():Int
	{
		return query(BITRATE_INSTANT);
	}

	public function seekable():Bool
	{
		return query(SEEKABLE) > 0;
	}

	public function serialNumber(bitstream:Int = -1):Int
	{
		return query(SERIAL_NUMBER, bitstream);
	}

	public function streams():Int
	{
		return query(STREAMS);
	}

	public function comment(bitstream:Int = -1):VorbisComment
	{
		#if openfl_flight_desktop_audio
		if (handle == null) return null;
		final count = VorbisAbi.comment(handle, bitstream, -2, null, 0);
		if (count < 0) return null;
		final result = new VorbisComment();
		result.vendor = commentString(bitstream, -1);
		result.userComments = [for (index in 0...count) commentString(bitstream, index)];
		return result;
		#else
		return null;
		#end
	}

	public function info(bitstream:Int = -1):VorbisInfo
	{
		#if openfl_flight_desktop_audio
		if (handle == null) return null;
		final data = Bytes.alloc(24);
		if (!VorbisAbi.info(handle, bitstream, pointer(data))) return null;
		final result = new VorbisInfo();
		result.bitrateLower = data.getInt32(0);
		result.bitrateNominal = data.getInt32(4);
		result.bitrateUpper = data.getInt32(8);
		result.channels = data.getInt32(12);
		result.rate = data.getInt32(16);
		result.version = data.getInt32(20);
		return result;
		#else
		return null;
		#end
	}

	public function crosslap(other:VorbisFile):Int
	{
		#if openfl_flight_desktop_audio
		if (handle == null || other == null || other.handle == null) return INVALID_ARGUMENT;
		return VorbisAbi.crosslap(handle, other.handle);
		#else
		return 0;
		#end
	}

	public function pcmSeek(pos:Int64):Int
	{
		return seek(PCM, pos);
	}

	public function pcmSeekLap(pos:Int64):Int
	{
		return seek(PCM_LAP, pos);
	}

	public function pcmSeekPage(pos:Int64):Int
	{
		return seek(PCM_PAGE, pos);
	}

	public function pcmSeekPageLap(pos:Int64):Int
	{
		return seek(PCM_PAGE_LAP, pos);
	}

	public function rawSeek(pos:Int64):Int
	{
		return seek(RAW, pos);
	}

	public function rawSeekLap(pos:Int64):Int
	{
		return seek(RAW_LAP, pos);
	}

	public function pcmTell():Int64
	{
		return position(PCM_TELL);
	}

	public function pcmTotal(bitstream:Int = -1):Int64
	{
		return position(PCM_TOTAL, bitstream);
	}

	public function rawTell():Int64
	{
		return position(RAW_TELL);
	}

	public function rawTotal(bitstream:Int = -1):Int64
	{
		return position(RAW_TOTAL, bitstream);
	}

	public function read(buffer:Bytes, position:Int, length:Int = 4096, bigEndianPacking:Bool = false, wordSize:Int = 2, signed:Bool = true):Int
	{
		#if openfl_flight_desktop_audio
		if (handle == null || buffer == null || position < 0 || length < 0 || length > buffer.length - position
			|| (wordSize != 1 && wordSize != 2)) return INVALID_ARGUMENT;
		if (length == 0) return 0;
		final read = VorbisAbi.read(handle, pointer(buffer), position, length, bigEndianPacking, wordSize, signed);
		bitstream = VorbisAbi.bitstream(handle);
		return read;
		#else
		return 0;
		#end
	}

	/** Reads channel-major Float32 samples. The return value is the frame count. **/
	public function readFloat(pcmChannels:Bytes, samples:Int):Int
	{
		#if openfl_flight_desktop_audio
		if (handle == null || pcmChannels == null || samples < 0) return INVALID_ARGUMENT;
		if (samples == 0 || pcmChannels.length == 0) return 0;
		final read = VorbisAbi.readFloat(handle, pointer(pcmChannels), pcmChannels.length, samples);
		bitstream = VorbisAbi.bitstream(handle);
		return read;
		#else
		return 0;
		#end
	}

	public function timeSeek(s:Float):Int
	{
		return seekTime(EXACT, s);
	}

	public function timeSeekLap(s:Float):Int
	{
		return seekTime(LAP, s);
	}

	public function timeSeekPage(s:Float):Int
	{
		return seekTime(PAGE, s);
	}

	public function timeSeekPageLap(s:Float):Int
	{
		return seekTime(PAGE_LAP, s);
	}

	public function timeTell():Float
	{
		return #if openfl_flight_desktop_audio handle == null ? 0 : VorbisAbi.time(handle, false, -1) #else 0 #end;
	}

	public function timeTotal(bitstream:Int = -1):Float
	{
		return #if openfl_flight_desktop_audio handle == null ? 0 : VorbisAbi.time(handle, true, bitstream) #else 0 #end;
	}

	private function query(operation:VorbisQuery, stream:Int = -1):Int
	{
		return #if openfl_flight_desktop_audio handle == null ? 0 : VorbisAbi.query(handle, operation, stream) #else 0 #end;
	}

	private function position(operation:VorbisPosition, stream:Int = -1):Int64
	{
		#if openfl_flight_desktop_audio
		if (handle != null)
		{
			final result = Bytes.alloc(8);
			VorbisAbi.position(handle, operation, stream, pointer(result));
			return result.getInt64(0);
		}
		#end
		return Int64.ofInt(0);
	}

	private function seek(operation:VorbisSeek, position:Int64):Int
	{
		return #if openfl_flight_desktop_audio handle == null ? INVALID_ARGUMENT : VorbisAbi.seek(handle, operation, position.low, position.high) #else 0 #end;
	}

	private function seekTime(operation:VorbisTimeSeek, seconds:Float):Int
	{
		return #if openfl_flight_desktop_audio handle == null || !Math.isFinite(seconds) ? INVALID_ARGUMENT : VorbisAbi.seekTime(handle, operation, seconds) #else 0 #end;
	}

	#if openfl_flight_desktop_audio
	#if openfl_flight_desktop_audio_samples
	@:allow(lime.media.AudioBuffer)
	private function renderStereo(samples:Float32Array, frames:Int, start:Float, step:Float):Int
	{
		if (handle == null || frames <= 0 || frames > (samples.length >> 1)) return 0;
		final read = VorbisAbi.renderStereo(handle, pointer(samples.getData().bytes), frames, start / 1000, step / 1000);
		bitstream = VorbisAbi.bitstream(handle);
		return read;
	}
	#end

	private function commentString(stream:Int, index:Int):String
	{
		final length = VorbisAbi.comment(handle, stream, index, null, 0);
		if (length <= 0) return length == 0 ? "" : null;
		final bytes = Bytes.alloc(length);
		VorbisAbi.comment(handle, stream, index, pointer(bytes), length);
		return bytes.toString();
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
	#end
}

#if openfl_flight_desktop_audio
@:build(flighthost.NativeBindingBuild.link("native/vorbis", "openfl_vorbis", null, ["ogg", "vorbis"]))
#if cpp
@:include("openfl_vorbis.h")
#end
private extern class VorbisAbi
{
	#if hl @:hlNative("openfl_vorbis", "open_bytes") #else @:native("openfl_vorbis_open_bytes") #end
	static function openBytes(bytes:BytePointer, length:Int):VorbisHandle;
	#if hl @:hlNative("openfl_vorbis", "open_file") #else @:native("openfl_vorbis_open_file") #end
	static function openFile(path:BytePointer):VorbisHandle;
	#if hl @:hlNative("openfl_vorbis", "close") #else @:native("openfl_vorbis_close") #end
	static function close(handle:VorbisHandle):Void;
	#if hl @:hlNative("openfl_vorbis", "query") #else @:native("openfl_vorbis_query") #end
	static function query(handle:VorbisHandle, operation:Int, stream:Int):Int;
	#if hl @:hlNative("openfl_vorbis", "position") #else @:native("openfl_vorbis_position") #end
	static function position(handle:VorbisHandle, operation:Int, stream:Int, result:BytePointer):Void;
	#if hl @:hlNative("openfl_vorbis", "time") #else @:native("openfl_vorbis_time") #end
	static function time(handle:VorbisHandle, total:Bool, stream:Int):Float;
	#if hl @:hlNative("openfl_vorbis", "seek") #else @:native("openfl_vorbis_seek") #end
	static function seek(handle:VorbisHandle, operation:Int, low:Int, high:Int):Int;
	#if hl @:hlNative("openfl_vorbis", "seek_time") #else @:native("openfl_vorbis_seek_time") #end
	static function seekTime(handle:VorbisHandle, operation:Int, seconds:Float):Int;
	#if hl @:hlNative("openfl_vorbis", "crosslap") #else @:native("openfl_vorbis_crosslap") #end
	static function crosslap(handle:VorbisHandle, other:VorbisHandle):Int;
	#if hl @:hlNative("openfl_vorbis", "info") #else @:native("openfl_vorbis_info") #end
	static function info(handle:VorbisHandle, stream:Int, result:BytePointer):Bool;
	#if hl @:hlNative("openfl_vorbis", "comment") #else @:native("openfl_vorbis_comment") #end
	static function comment(handle:VorbisHandle, stream:Int, index:Int, result:BytePointer, length:Int):Int;
	#if hl @:hlNative("openfl_vorbis", "read") #else @:native("openfl_vorbis_read") #end
	static function read(handle:VorbisHandle, output:BytePointer, offset:Int, length:Int, bigEndian:Bool, word:Int, signed:Bool):Int;
	#if hl @:hlNative("openfl_vorbis", "read_float") #else @:native("openfl_vorbis_read_float") #end
	static function readFloat(handle:VorbisHandle, output:BytePointer, length:Int, samples:Int):Int;
	#if hl @:hlNative("openfl_vorbis", "bitstream") #else @:native("openfl_vorbis_bitstream") #end
	static function bitstream(handle:VorbisHandle):Int;
	#if hl @:hlNative("openfl_vorbis", "render_stereo") #else @:native("openfl_vorbis_render_stereo") #end
	static function renderStereo(handle:VorbisHandle, output:BytePointer, frames:Int, start:Float, step:Float):Int;
}
#end
