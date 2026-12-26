package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

/**
	Files, the trash and the process's memory, as Lime 8.4's native library reports them (native/system): the space
	left on a path's volume, whether a path is hidden or a symbolic link, the trash, the private memory and X11's
	idle time, and the mounted volumes. Paths go to the native side as UTF-8.
**/
@:noCompletion
class SystemFiles
{
	/** The space this user can use on the volume holding `path`, in bytes, or -1 **/
	public static function freeSpace(path:String):Float
	{
		return path == null || path == "" ? -1 : SystemAbi.freeSpace(text(path));
	}

	public static function isHidden(path:String):Bool
	{
		return path != null && path != "" && SystemAbi.isHidden(text(path));
	}

	public static function isSymbolicLink(path:String):Bool
	{
		return path != null && path != "" && SystemAbi.isSymbolicLink(text(path));
	}

	/** Moves `path` to the trash; whether it went there **/
	public static function moveToTrash(path:String):Bool
	{
		if (path == null || path == "") return false;
		final bytes = Bytes.ofString(path + "\x00");
		#if cpp
		// A large folder takes a while, during which the collector may run; HashLink's side does the same
		cpp.vm.Gc.enterGCFreeZone();
		final result = SystemAbi.moveToTrash(pointer(bytes));
		cpp.vm.Gc.exitGCFreeZone();
		return result;
		#else
		return SystemAbi.moveToTrash(pointer(bytes));
		#end
	}

	/** The process's own resident memory, in bytes, or -1 **/
	public static function privateMemory():Float return SystemAbi.privateMemory();

	/** X11's idle time in milliseconds, or -1 where it cannot be read, as under Wayland **/
	public static function x11IdleTime():Float return SystemAbi.x11IdleTime();

	/**
		The mounted volumes as Lime's `System::GetStorageVolumes` gives them: records ending in `\x1E` of root,
		name, file system, drive, removable and writable, split by `\x1F`. `null` where they cannot be listed.
	**/
	public static function storageVolumes():Null<String>
	{
		var capacity = 4096;

		while (true)
		{
			final bytes = Bytes.alloc(capacity);
			#if cpp
			// A network mount can take a moment to answer, during which the collector may run
			cpp.vm.Gc.enterGCFreeZone();
			final length = SystemAbi.storageVolumes(pointer(bytes), capacity);
			cpp.vm.Gc.exitGCFreeZone();
			#else
			final length = SystemAbi.storageVolumes(pointer(bytes), capacity);
			#end
			if (length < 0) return null;
			if (length < capacity) return bytes.getString(0, length);
			// The volumes changed size between reads, or there are more of them than fit
			capacity = length + 1024;
		}
	}

	/**
		Fills `length` bytes of `bytes` from `offset` from the platform's cryptographically secure source, as Lime 8.4's
		`lime_system_get_secure_random_bytes` does: false where the range is outside `bytes` or the source failed.
	**/
	public static function secureRandom(bytes:Bytes, offset:Int, length:Int):Bool
	{
		if (bytes == null || offset < 0 || length < 0 || offset > bytes.length || length > bytes.length - offset) return false;
		if (length == 0) return true;
		#if hl
		return SystemAbi.secureRandom(bytes.getData().bytes.offset(offset), length);
		#else
		return SystemAbi.secureRandom(cpp.Pointer.arrayElem(bytes.getData(), offset).ptr, length);
		#end
	}

	private static inline function text(value:String):BytePointer return pointer(Bytes.ofString(value + "\x00"));

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/system", "flighthost_system"))
#if cpp
@:include("flighthost_system.h")
#end
private extern class SystemAbi
{
	#if hl @:hlNative("flighthost_system", "free_space") #else @:native("flighthost_system_free_space") #end
	static function freeSpace(path:BytePointer):Float;

	#if hl @:hlNative("flighthost_system", "is_hidden") #else @:native("flighthost_system_is_hidden") #end
	static function isHidden(path:BytePointer):Bool;

	#if hl @:hlNative("flighthost_system", "is_symbolic_link") #else @:native("flighthost_system_is_symbolic_link") #end
	static function isSymbolicLink(path:BytePointer):Bool;

	#if hl @:hlNative("flighthost_system", "move_to_trash") #else @:native("flighthost_system_move_to_trash") #end
	static function moveToTrash(path:BytePointer):Bool;

	#if hl @:hlNative("flighthost_system", "private_memory") #else @:native("flighthost_system_private_memory") #end
	static function privateMemory():Float;

	#if hl @:hlNative("flighthost_system", "x11_idle_time") #else @:native("flighthost_system_x11_idle_time") #end
	static function x11IdleTime():Float;

	#if hl @:hlNative("flighthost_system", "secure_random") #else @:native("flighthost_system_secure_random") #end
	static function secureRandom(data:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flighthost_system", "storage_volumes") #else @:native("flighthost_system_storage_volumes") #end
	static function storageVolumes(buffer:BytePointer, capacity:Int):Int;
}
#end
