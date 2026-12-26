package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
private typedef CameraHandle = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
private typedef CameraHandle = cpp.Star<cpp.Void>;
#end

/**
	A camera capture, as Lime 8.4's native library captures: its CameraCapture and, on Linux, its GStreamer backend,
	which loads GStreamer as it is needed (native/camera, over native/thirdparty/lime/media/video). It is freed when it
	is collected, as Lime's CFFI pointer is, which closes it if it is open.
**/
@:noCompletion
class CameraCaptures
{
	private var handle:CameraHandle;

	// The handle is set after, as hxcpp's reflective constructor can't take a pointer
	private function new()
	{
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	/** Whether the platform's camera framework can be loaded **/
	public static function isSupported():Bool
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		final supported = CameraAbi.isSupported();
		cpp.vm.Gc.exitGCFreeZone();
		return supported;
		#else
		return CameraAbi.isSupported();
		#end
	}

	/** 0 undetermined, 1 granted and 2 denied **/
	public static function getPermissionStatus():Int
	{
		return CameraAbi.getPermissionStatus();
	}

	public static function requestPermission():Void
	{
		CameraAbi.requestPermission();
	}

	/** The cameras as Lime's binding lists them, or null where they cannot be listed **/
	public static function getDevices():String
	{
		var buffer = Bytes.alloc(4096);
		var total = listDevices(buffer);
		if (total > buffer.length)
		{
			buffer = Bytes.alloc(total);
			total = listDevices(buffer);
		}
		if (total < 0) return null;
		return buffer.getString(0, total < buffer.length ? total : buffer.length);
	}

	private static function listDevices(buffer:Bytes):Int
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		final total = CameraAbi.getDevices(pointer(buffer), buffer.length);
		cpp.vm.Gc.exitGCFreeZone();
		return total;
		#else
		return CameraAbi.getDevices(pointer(buffer), buffer.length);
		#end
	}

	/** Opens the camera with `id`, or the default one when it is null or empty; null when it cannot **/
	public static function open(id:String, width:Int, height:Int, frameRate:Float):CameraCaptures
	{
		if (id != null && id.indexOf("\x00") >= 0) return null;
		final bytes = id == null || id == "" ? null : Bytes.ofString(id + "\x00");
		#if cpp
		final idPointer:BytePointer = bytes == null ? null : pointer(bytes);
		cpp.vm.Gc.enterGCFreeZone();
		final handle = CameraAbi.open(idPointer, width, height, frameRate);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final handle = CameraAbi.open(bytes == null ? null : pointer(bytes), width, height, frameRate);
		#end
		if (handle == null) return null;
		final capture = new CameraCaptures();
		capture.handle = handle;
		return capture;
	}

	public function close():Void
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		CameraAbi.close(handle);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		CameraAbi.close(handle);
		#end
	}

	public function getProperty(property:Int):Float
	{
		return CameraAbi.getProperty(handle, property);
	}

	public function isConnected():Bool
	{
		return CameraAbi.isConnected(handle);
	}

	/** With no buffer, or one out of range, the frame's length is asked for, as Lime's binding does **/
	public function readFrame(format:Int, buffer:Bytes, position:Int, length:Int):Int
	{
		if (buffer == null || position < 0 || length < 0 || position > buffer.length || length > buffer.length - position)
		{
			return CameraAbi.readFrame(handle, format, null, 0);
		}
		return CameraAbi.readFrame(handle, format, length == 0 ? null : pointer(buffer, position), length);
	}

	public function start():Bool
	{
		return CameraAbi.start(handle);
	}

	public function stop():Void
	{
		CameraAbi.stop(handle);
	}

	// On HashLink the Bytes' own pointer, as getData() makes an object
	private static inline function pointer(bytes:Bytes, offset:Int = 0):BytePointer
	{
		#if hl
		return @:privateAccess bytes.b.offset(offset);
		#else
		return cpp.Pointer.arrayElem(bytes.getData(), offset).ptr;
		#end
	}

	#if cpp
	private static function finalize(capture:CameraCaptures):Void
	{
		CameraAbi.release(capture.handle);
		capture.handle = null;
	}
	#end
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/camera", "flighthost_camera", null, null, ["video"]))
#if cpp
@:include("flighthost_camera.h")
#end
private extern class CameraAbi
{
	#if hl @:hlNative("flighthost_camera", "is_supported") #else @:native("flighthost_camera_is_supported") #end
	static function isSupported():Bool;

	#if hl @:hlNative("flighthost_camera", "get_permission_status") #else @:native("flighthost_camera_get_permission_status") #end
	static function getPermissionStatus():Int;

	#if hl @:hlNative("flighthost_camera", "request_permission") #else @:native("flighthost_camera_request_permission") #end
	static function requestPermission():Void;

	#if hl @:hlNative("flighthost_camera", "get_devices") #else @:native("flighthost_camera_get_devices") #end
	static function getDevices(data:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_camera", "open") #else @:native("flighthost_camera_open") #end
	static function open(id:BytePointer, width:Int, height:Int, frameRate:Float):CameraHandle;

	#if cpp
	@:native("flighthost_camera_release")
	static function release(handle:CameraHandle):Void;
	#end

	#if hl @:hlNative("flighthost_camera", "close") #else @:native("flighthost_camera_close") #end
	static function close(handle:CameraHandle):Void;

	#if hl @:hlNative("flighthost_camera", "get_property") #else @:native("flighthost_camera_get_property") #end
	static function getProperty(handle:CameraHandle, property:Int):Float;

	#if hl @:hlNative("flighthost_camera", "is_connected") #else @:native("flighthost_camera_is_connected") #end
	static function isConnected(handle:CameraHandle):Bool;

	#if hl @:hlNative("flighthost_camera", "read_frame") #else @:native("flighthost_camera_read_frame") #end
	static function readFrame(handle:CameraHandle, format:Int, data:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_camera", "start") #else @:native("flighthost_camera_start") #end
	static function start(handle:CameraHandle):Bool;

	#if hl @:hlNative("flighthost_camera", "stop") #else @:native("flighthost_camera_stop") #end
	static function stop(handle:CameraHandle):Void;
}
#end
