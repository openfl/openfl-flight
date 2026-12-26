package openfl._internal.flight;

#if openfl_flight_desktop_video
import flight.Texture;
import haxe.io.Bytes;

#if hl
private typedef VideoHandle = hl.Bytes;
private typedef VideoBytes = hl.Bytes;
#else
private typedef VideoHandle = cpp.Star<cpp.Void>;
private typedef VideoBytes = cpp.Star<cpp.UInt8>;
#end

/** Owns the texture and sampling state for one desktop video surface. */
@:noCompletion
class DesktopVideoSurface
{
	private var handle:VideoHandle;
	public final texture:Texture;

	public function new()
	{
		handle = VideoAbi.createSurface();
		texture = VideoAbi.surfaceTexture(handle);
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	#if cpp
	private static function finalize(surface:DesktopVideoSurface):Void VideoAbi.destroySurface(surface.handle);
	#end

	public inline function update(source:DesktopVideoPlayback):Bool
		return VideoAbi.updateSurface(handle, source == null ? null : @:privateAccess source.handle);

	public inline function isLinear():Bool return VideoAbi.isSurfaceLinear(handle);
}

/** Owns one decoder session shared by all surfaces using the same renderer. */
@:noCompletion
class DesktopVideoPlayback
{
	private var handle:VideoHandle;
	#if openfl_flight_desktop_video_info
	private final metadata = Bytes.alloc(16);
	public var width(default, null):Int;
	public var height(default, null):Int;
	public var duration(default, null):Float;
	#end

	public function new(wgpu:Bool, address:String, paused:Bool, position:Float)
	{
		final bytes = Bytes.ofString(address);
		final data = bytes.getData();
		final pointer:VideoBytes = #if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).ptr #end;
		handle = VideoAbi.createPlayback(wgpu, pointer, bytes.length, paused, position);
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	#if cpp
	private static function finalize(playback:DesktopVideoPlayback):Void playback.close();
	#end

	public function close():Void
	{
		if (handle == null) return;
		VideoAbi.destroyPlayback(handle);
		handle = null;
	}

	public inline function pause(value:Bool):Void VideoAbi.pausePlayback(handle, value);
	public inline function seek(position:Float):Void VideoAbi.seekPlayback(handle, position);
	public inline function time():Float return VideoAbi.playbackTime(handle);

	#if openfl_flight_desktop_video_info
	public function poll():DesktopVideoLoadState
	{
		final data = metadata.getData();
		final pointer:VideoBytes = #if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).ptr #end;
		final state:DesktopVideoLoadState = VideoAbi.playbackInfo(handle, pointer);
		if (state == Ready)
		{
			width = metadata.getInt32(0);
			height = metadata.getInt32(4);
			duration = metadata.getDouble(8);
		}
		return state;
	}
	#end
}

#if openfl_flight_desktop_video_info
@:noCompletion
enum abstract DesktopVideoLoadState(Int) from Int
{
	var Failed = -1;
	var Loading = 0;
	var Ready = 1;
}
#end

#if cpp
@:include("openfl_desktop_video.h")
#end
private extern class VideoAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_video_surface_create") #else @:native("openfl_desktop_video_surface_create") #end
	static function createSurface():VideoHandle;
	#if cpp @:native("openfl_desktop_video_surface_destroy")
	static function destroySurface(surface:VideoHandle):Void;
	#end
	#if hl @:hlNative("flight", "openfl_desktop_video_surface_texture") #else @:native("openfl_desktop_video_surface_texture") #end
	static function surfaceTexture(surface:VideoHandle):Texture;
	#if hl @:hlNative("flight", "openfl_desktop_video_surface_linear") #else @:native("openfl_desktop_video_surface_linear") #end
	static function isSurfaceLinear(surface:VideoHandle):Bool;
	#if hl @:hlNative("flight", "openfl_desktop_video_surface_update") #else @:native("openfl_desktop_video_surface_update") #end
	static function updateSurface(surface:VideoHandle, source:VideoHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_video_playback_create") #else @:native("openfl_desktop_video_playback_create") #end
	static function createPlayback(wgpu:Bool, address:VideoBytes, length:Int, paused:Bool, seek:Float):VideoHandle;
	#if hl @:hlNative("flight", "openfl_desktop_video_playback_destroy") #else @:native("openfl_desktop_video_playback_destroy") #end
	static function destroyPlayback(source:VideoHandle):Void;
	#if hl @:hlNative("flight", "openfl_desktop_video_playback_pause") #else @:native("openfl_desktop_video_playback_pause") #end
	static function pausePlayback(source:VideoHandle, paused:Bool):Void;
	#if hl @:hlNative("flight", "openfl_desktop_video_playback_seek") #else @:native("openfl_desktop_video_playback_seek") #end
	static function seekPlayback(source:VideoHandle, time:Float):Void;
	#if hl @:hlNative("flight", "openfl_desktop_video_playback_time") #else @:native("openfl_desktop_video_playback_time") #end
	static function playbackTime(source:VideoHandle):Float;
	#if openfl_flight_desktop_video_info
	#if hl @:hlNative("flight", "openfl_desktop_video_playback_info") #else @:native("openfl_desktop_video_playback_info") #end
	static function playbackInfo(source:VideoHandle, metadata:VideoBytes):Int;
	#end
}
#end
