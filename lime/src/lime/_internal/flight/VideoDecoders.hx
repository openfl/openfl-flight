package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
private typedef VideoHandle = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
private typedef VideoHandle = cpp.Star<cpp.Void>;
#end

/**
	A video decoder, as Lime 8.4's native library decodes video: its VideoDecoder and, on Linux, its GStreamer backend,
	which loads GStreamer as it is needed (native/video, over native/thirdparty/lime/media/video). It is freed when it
	is collected, as Lime's CFFI pointer is, which closes it if it is open.
**/
@:noCompletion
class VideoDecoders
{
	// The stream's details, as native/video writes them
	private static inline var INFO_COUNT = 12;

	private var handle:VideoHandle;
	private final info = Bytes.alloc(INFO_COUNT * 8);

	// The handle is set after, as hxcpp's reflective constructor can't take a pointer
	private function new()
	{
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	// Lime frees a decoder's texture frame on a context that shares it, by the groups its windows' contexts are in;
	// lime-flight's windows number them (GLShareGroups), and say which is current from when a decoder is first made
	private static function listenToShareGroups():Void
	{
		if (@:privateAccess GLShareGroups.listener != null) return;
		// Wrapped, as hxcpp can't take a native extern function as a value
		@:privateAccess GLShareGroups.listener = {current: group -> VideoAbi.glCurrentGroup(group), gone: group -> VideoAbi.glGroupGone(group)};
		final current = @:privateAccess GLShareGroups.currentGroup();
		if (current != null) VideoAbi.glCurrentGroup(current);
	}

	/** Whether the platform's media framework can be loaded **/
	public static function isSupported():Bool
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		final supported = VideoAbi.isSupported();
		cpp.vm.Gc.exitGCFreeZone();
		return supported;
		#else
		return VideoAbi.isSupported();
		#end
	}

	/** A new decoder, or null where the platform's media framework can't be loaded **/
	public static function create():VideoDecoders
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		final handle = VideoAbi.create();
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final handle = VideoAbi.create();
		#end
		if (handle == null) return null;
		listenToShareGroups();
		final decoder = new VideoDecoders();
		decoder.handle = handle;
		return decoder;
	}

	public function close():Void
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		VideoAbi.close(handle);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		VideoAbi.close(handle);
		#end
	}

	public function getAudioTime():Float
	{
		return VideoAbi.getAudioTime(handle);
	}

	/** Opens `path`: the stream's details, as Lime's binding gives them, or null **/
	public function open(path:String, hardwareDecoding:Bool, format:Int):Dynamic
	{
		if (path == null || path.indexOf("\x00") >= 0) return null;
		final bytes = Bytes.ofString(path + "\x00");
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		final opened = VideoAbi.open(handle, pointer(bytes), hardwareDecoding, format, pointer(info), info.length);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final opened = VideoAbi.open(handle, pointer(bytes), hardwareDecoding, format, pointer(info), info.length);
		#end
		if (!opened) return null;
		inline function value(index:Int):Float return info.getDouble(index * 8);
		return {
			audioChannels: Std.int(value(0)),
			audioSampleRate: Std.int(value(1)),
			audioUnsupported: value(2) != 0,
			duration: value(3),
			frameRate: value(4),
			hasAudio: value(5) != 0,
			hasVideo: value(6) != 0,
			height: Std.int(value(7)),
			pixelAspectRatio: value(8),
			rotation: Std.int(value(9)),
			videoUnsupported: value(10) != 0,
			width: Std.int(value(11))
		};
	}

	/** The last frame's details, as doubles, into `buffer` **/
	public function readFrameInfo(buffer:Bytes):Bool
	{
		return buffer != null && buffer.length > 0 && VideoAbi.readFrameInfo(handle, pointer(buffer), buffer.length);
	}

	/** Lime's VIDEO_READ_ERROR **/
	private static inline var READ_ERROR = -2;

	public function readAudio(buffer:Bytes, position:Int, length:Int):Int
	{
		if (buffer == null || position < 0 || length < 0 || position > buffer.length || length > buffer.length - position) return READ_ERROR;
		if (length == 0) return VideoAbi.readAudio(handle, null, 0);
		return VideoAbi.readAudio(handle, pointer(buffer, position), length);
	}

	/** With no buffer, or one out of range, the frame is taken without being copied, as Lime's binding takes it **/
	public function readFrame(buffer:Bytes, position:Int, length:Int, time:Float):Int
	{
		if (buffer == null || length <= 0 || position < 0 || position > buffer.length || length > buffer.length - position)
		{
			return VideoAbi.readFrame(handle, null, 0, time);
		}
		return VideoAbi.readFrame(handle, pointer(buffer, position), length, time);
	}

	public function seek(time:Float, accurate:Bool):Bool
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		final sought = VideoAbi.seek(handle, time, accurate);
		cpp.vm.Gc.exitGCFreeZone();
		return sought;
		#else
		return VideoAbi.seek(handle, time, accurate);
		#end
	}

	public function setDropLateFrames(value:Bool):Void
	{
		VideoAbi.setDropLateFrames(handle, value);
	}

	// On HashLink the Bytes' own pointer, as getData() makes an object, which reading a frame mustn't
	private static inline function pointer(bytes:Bytes, offset:Int = 0):BytePointer
	{
		#if hl
		return @:privateAccess bytes.b.offset(offset);
		#else
		return cpp.Pointer.arrayElem(bytes.getData(), offset).ptr;
		#end
	}

	#if cpp
	private static function finalize(decoder:VideoDecoders):Void
	{
		VideoAbi.release(decoder.handle);
		decoder.handle = null;
	}
	#end
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/video", "flighthost_video", null, null, ["video"]))
#if cpp
@:include("flighthost_video.h")
#end
private extern class VideoAbi
{
	#if hl @:hlNative("flighthost_video", "is_supported") #else @:native("flighthost_video_is_supported") #end
	static function isSupported():Bool;

	#if hl @:hlNative("flighthost_video", "create") #else @:native("flighthost_video_create") #end
	static function create():VideoHandle;

	#if cpp
	@:native("flighthost_video_release")
	static function release(handle:VideoHandle):Void;
	#end

	#if hl @:hlNative("flighthost_video", "close") #else @:native("flighthost_video_close") #end
	static function close(handle:VideoHandle):Void;

	#if hl @:hlNative("flighthost_video", "get_audio_time") #else @:native("flighthost_video_get_audio_time") #end
	static function getAudioTime(handle:VideoHandle):Float;

	#if hl @:hlNative("flighthost_video", "open") #else @:native("flighthost_video_open") #end
	static function open(handle:VideoHandle, path:BytePointer, hardwareDecoding:Bool, format:Int, info:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flighthost_video", "read_frame_info") #else @:native("flighthost_video_read_frame_info") #end
	static function readFrameInfo(handle:VideoHandle, data:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flighthost_video", "read_audio") #else @:native("flighthost_video_read_audio") #end
	static function readAudio(handle:VideoHandle, data:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_video", "read_frame") #else @:native("flighthost_video_read_frame") #end
	static function readFrame(handle:VideoHandle, data:BytePointer, length:Int, time:Float):Int;

	#if hl @:hlNative("flighthost_video", "seek") #else @:native("flighthost_video_seek") #end
	static function seek(handle:VideoHandle, time:Float, accurate:Bool):Bool;

	#if hl @:hlNative("flighthost_video", "set_drop_late_frames") #else @:native("flighthost_video_set_drop_late_frames") #end
	static function setDropLateFrames(handle:VideoHandle, value:Bool):Void;

	#if hl @:hlNative("flighthost_video", "gl_current_group") #else @:native("flighthost_video_gl_current_group") #end
	static function glCurrentGroup(group:Int):Void;

	#if hl @:hlNative("flighthost_video", "gl_group_gone") #else @:native("flighthost_video_gl_group_gone") #end
	static function glGroupGone(group:Int):Void;
}
#end
