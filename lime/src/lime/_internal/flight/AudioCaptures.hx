package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
private typedef DevicePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
private typedef DevicePointer = cpp.Star<cpp.Void>;
#end

/**
	An OpenAL capture device, as Lime 8.4's native library records with ALC's capture calls: OpenAL Soft at Lime's pin,
	linked statically (native/audio-capture over native/thirdparty/openal). Only capture goes through it; playback
	stays on Flight's mixer. A device stays open until it is closed, as an OpenAL device does.
**/
@:noCompletion
class AudioCaptures
{
	private var handle:DevicePointer;

	// The handle is set after, as hxcpp's reflective constructor can't take a pointer
	private function new() {}

	/** Whether this platform records through OpenAL Soft **/
	public static function isSupported():Bool
	{
		return CaptureAbi.isSupported();
	}

	/**
		alcGetString with no device. For the device specifiers, every name, as Lime's lime_alc_get_string_list gives
		them; otherwise the one string. Null where OpenAL gives nothing.
	**/
	public static function getStrings(param:Int):Array<String>
	{
		return strings(null, param);
	}

	/** Opens a capture device, the default one when `name` is null; null when it cannot be opened **/
	public static function open(name:String, frequency:Int, format:Int, bufferSize:Int):AudioCaptures
	{
		if (name != null && name.indexOf("\x00") >= 0) return null;
		final bytes = name == null ? null : Bytes.ofString(name + "\x00");
		#if cpp
		final namePointer:BytePointer = bytes == null ? null : pointer(bytes);
		cpp.vm.Gc.enterGCFreeZone();
		final handle = CaptureAbi.open(namePointer, frequency, format, bufferSize);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final handle = CaptureAbi.open(bytes == null ? null : pointer(bytes), frequency, format, bufferSize);
		#end
		if (handle == null) return null;
		final device = new AudioCaptures();
		device.handle = handle;
		return device;
	}

	/** Whether OpenAL closed it. A closed device is not used again **/
	public function close():Bool
	{
		if (handle == null) return false;
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		final closed = CaptureAbi.close(handle);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		final closed = CaptureAbi.close(handle);
		#end
		if (closed) handle = null;
		return closed;
	}

	public function start():Void
	{
		if (handle != null) CaptureAbi.start(handle);
	}

	public function stop():Void
	{
		if (handle != null) CaptureAbi.stop(handle);
	}

	/** alcCaptureSamples into `buffer`, which the caller has checked holds `samples` frames of the device's format **/
	public function samples(buffer:Bytes, samples:Int):Void
	{
		if (handle == null || samples <= 0) return;
		CaptureAbi.samples(handle, pointer(buffer), samples);
	}

	/** alcGetIntegerv for one value **/
	public function getInteger(param:Int):Int
	{
		return handle == null ? 0 : CaptureAbi.getInteger(handle, param);
	}

	/** alcGetError for this device **/
	public function getError():Int
	{
		return handle == null ? 0 : CaptureAbi.getError(handle);
	}

	/** alcGetString for this device **/
	public function getString(param:Int):String
	{
		if (handle == null) return null;
		final result = strings(handle, param);
		return result == null ? null : result[0];
	}

	/** Whether this device, or OpenAL itself when `device` is null, has the ALC extension `name` **/
	public static function isExtensionPresent(device:AudioCaptures, name:String):Bool
	{
		if (name == null || name.indexOf("\x00") >= 0) return false;
		if (device != null && device.handle == null) return false;
		return CaptureAbi.isExtensionPresent(device == null ? null : device.handle, pointer(Bytes.ofString(name + "\x00")));
	}

	/** alcGetError with no device **/
	public static function getGlobalError():Int
	{
		return CaptureAbi.getError(null);
	}

	private static function strings(device:DevicePointer, param:Int):Array<String>
	{
		var buffer = Bytes.alloc(1024);
		var total = read(device, param, buffer);
		if (total > buffer.length)
		{
			buffer = Bytes.alloc(total);
			total = read(device, param, buffer);
		}
		if (total < 0) return null;
		final length = total < buffer.length ? total : buffer.length;
		if (device != null || length == 0 || buffer.get(length - 1) != 0) return [buffer.getString(0, length)];
		// The names, each ending in a null character, and an empty name ending the list
		final names = [];
		var start = 0;
		for (i in 0...length)
		{
			if (buffer.get(i) != 0) continue;
			if (i == start) break;
			names.push(buffer.getString(start, i - start));
			start = i + 1;
		}
		return names;
	}

	private static function read(device:DevicePointer, param:Int, buffer:Bytes):Int
	{
		#if cpp
		cpp.vm.Gc.enterGCFreeZone();
		final total = CaptureAbi.getString(device, param, pointer(buffer), buffer.length);
		cpp.vm.Gc.exitGCFreeZone();
		return total;
		#else
		return CaptureAbi.getString(device, param, pointer(buffer), buffer.length);
		#end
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
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/audio-capture", "flighthost_audio_capture", null, null, ["openal"]))
#if cpp
@:include("flighthost_audio_capture.h")
#end
private extern class CaptureAbi
{
	#if hl @:hlNative("flighthost_audio_capture", "is_supported") #else @:native("flighthost_audio_capture_is_supported") #end
	static function isSupported():Bool;

	#if hl @:hlNative("flighthost_audio_capture", "get_string") #else @:native("flighthost_audio_capture_get_string") #end
	static function getString(device:DevicePointer, param:Int, data:BytePointer, length:Int):Int;

	#if hl @:hlNative("flighthost_audio_capture", "open") #else @:native("flighthost_audio_capture_open") #end
	static function open(name:BytePointer, frequency:Int, format:Int, bufferSize:Int):DevicePointer;

	#if hl @:hlNative("flighthost_audio_capture", "close") #else @:native("flighthost_audio_capture_close") #end
	static function close(device:DevicePointer):Bool;

	#if hl @:hlNative("flighthost_audio_capture", "start") #else @:native("flighthost_audio_capture_start") #end
	static function start(device:DevicePointer):Void;

	#if hl @:hlNative("flighthost_audio_capture", "stop") #else @:native("flighthost_audio_capture_stop") #end
	static function stop(device:DevicePointer):Void;

	#if hl @:hlNative("flighthost_audio_capture", "samples") #else @:native("flighthost_audio_capture_samples") #end
	static function samples(device:DevicePointer, data:BytePointer, samples:Int):Void;

	#if hl @:hlNative("flighthost_audio_capture", "get_integer") #else @:native("flighthost_audio_capture_get_integer") #end
	static function getInteger(device:DevicePointer, param:Int):Int;

	#if hl @:hlNative("flighthost_audio_capture", "get_error") #else @:native("flighthost_audio_capture_get_error") #end
	static function getError(device:DevicePointer):Int;

	#if hl @:hlNative("flighthost_audio_capture", "is_extension_present") #else @:native("flighthost_audio_capture_is_extension_present") #end
	static function isExtensionPresent(device:DevicePointer, name:BytePointer):Bool;
}
#end
