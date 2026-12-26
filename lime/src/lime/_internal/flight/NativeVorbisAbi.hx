package lime._internal.flight;

#if openfl_flight_desktop_audio
#if hl
typedef VorbisHandle = hl.Bytes;
typedef VorbisBytePointer = hl.Bytes;
#else
typedef VorbisHandle = cpp.Star<cpp.Void>;
typedef VorbisBytePointer = cpp.Star<cpp.UInt8>;
#end

@:build(lime._internal.flight.NativeBindingBuild.link("native/vorbis", "openfl_vorbis", null, ["ogg", "vorbis"]))
#if cpp
@:include("openfl_vorbis.h")
#end
@:noCompletion
extern class NativeVorbisAbi
{
	#if hl @:hlNative("openfl_vorbis", "live_count") #else @:native("openfl_vorbis_live_count") #end
	public static function liveCount():Int;
	#if hl @:hlNative("openfl_vorbis", "open_bytes") #else @:native("openfl_vorbis_open_bytes") #end
	public static function openBytes(bytes:VorbisBytePointer, length:Int):VorbisHandle;
	#if hl @:hlNative("openfl_vorbis", "open_file") #else @:native("openfl_vorbis_open_file") #end
	public static function openFile(path:VorbisBytePointer):VorbisHandle;
	#if hl @:hlNative("openfl_vorbis", "close") #else @:native("openfl_vorbis_close") #end
	public static function close(handle:VorbisHandle):Void;
	#if hl @:hlNative("openfl_vorbis", "query") #else @:native("openfl_vorbis_query") #end
	public static function query(handle:VorbisHandle, operation:Int, stream:Int):Int;
	#if hl @:hlNative("openfl_vorbis", "position") #else @:native("openfl_vorbis_position") #end
	public static function position(handle:VorbisHandle, operation:Int, stream:Int, result:VorbisBytePointer):Void;
	#if hl @:hlNative("openfl_vorbis", "time") #else @:native("openfl_vorbis_time") #end
	public static function time(handle:VorbisHandle, total:Bool, stream:Int):Float;
	#if hl @:hlNative("openfl_vorbis", "seek") #else @:native("openfl_vorbis_seek") #end
	public static function seek(handle:VorbisHandle, operation:Int, low:Int, high:Int):Int;
	#if hl @:hlNative("openfl_vorbis", "seek_time") #else @:native("openfl_vorbis_seek_time") #end
	public static function seekTime(handle:VorbisHandle, operation:Int, seconds:Float):Int;
	#if hl @:hlNative("openfl_vorbis", "crosslap") #else @:native("openfl_vorbis_crosslap") #end
	public static function crosslap(handle:VorbisHandle, other:VorbisHandle):Int;
	#if hl @:hlNative("openfl_vorbis", "info") #else @:native("openfl_vorbis_info") #end
	public static function info(handle:VorbisHandle, stream:Int, result:VorbisBytePointer):Bool;
	#if hl @:hlNative("openfl_vorbis", "comment") #else @:native("openfl_vorbis_comment") #end
	public static function comment(handle:VorbisHandle, stream:Int, index:Int, result:VorbisBytePointer, length:Int):Int;
	#if hl @:hlNative("openfl_vorbis", "read") #else @:native("openfl_vorbis_read") #end
	public static function read(handle:VorbisHandle, output:VorbisBytePointer, offset:Int, length:Int, bigEndian:Bool, word:Int, signed:Bool):Int;
	#if hl @:hlNative("openfl_vorbis", "read_float") #else @:native("openfl_vorbis_read_float") #end
	public static function readFloat(handle:VorbisHandle, output:VorbisBytePointer, length:Int, samples:Int):Int;
	#if hl @:hlNative("openfl_vorbis", "bitstream") #else @:native("openfl_vorbis_bitstream") #end
	public static function bitstream(handle:VorbisHandle):Int;
	#if hl @:hlNative("openfl_vorbis", "render_stereo") #else @:native("openfl_vorbis_render_stereo") #end
	public static function renderStereo(handle:VorbisHandle, output:VorbisBytePointer, frames:Int, start:Float, step:Float):Int;
}
#end
