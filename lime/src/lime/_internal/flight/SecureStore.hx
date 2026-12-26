package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

/**
	Values kept by key for an application id, encrypted by the system, as Lime 8.4's native library keeps them
	(native/secure-storage): on Linux in the Secret Service through libsecret, opened where it is installed. Each
	call waits for the system's store, which may prompt the user, so the collector is let run meanwhile. Strings go
	to the native side as UTF-8.
**/
@:noCompletion
class SecureStore
{
	public static function isSupported():Bool
	{
		#if cpp cpp.vm.Gc.enterGCFreeZone(); #end
		final result = SecureStoreAbi.isSupported();
		#if cpp cpp.vm.Gc.exitGCFreeZone(); #end
		return result;
	}

	public static function clear(id:String):Bool
	{
		if (id == null) return false;
		final idText = text(id);
		#if cpp cpp.vm.Gc.enterGCFreeZone(); #end
		final result = SecureStoreAbi.clear(pointer(idText));
		#if cpp cpp.vm.Gc.exitGCFreeZone(); #end
		return result;
	}

	/** The value kept for `key`, or `null` where it has none or it can't be read **/
	public static function get(id:String, key:String):Null<Bytes>
	{
		if (id == null || key == null) return null;
		final idText = text(id), keyText = text(key);
		var buffer = Bytes.alloc(256);

		while (true)
		{
			#if cpp cpp.vm.Gc.enterGCFreeZone(); #end
			final length = SecureStoreAbi.get(pointer(idText), pointer(keyText), pointer(buffer), buffer.length);
			#if cpp cpp.vm.Gc.exitGCFreeZone(); #end
			if (length < 0) return null;
			if (length <= buffer.length) return buffer.sub(0, length);
			// Larger than the buffer: read it again whole
			buffer = Bytes.alloc(length);
		}
	}

	public static function remove(id:String, key:String):Bool
	{
		if (id == null || key == null) return false;
		final idText = text(id), keyText = text(key);
		#if cpp cpp.vm.Gc.enterGCFreeZone(); #end
		final result = SecureStoreAbi.remove(pointer(idText), pointer(keyText));
		#if cpp cpp.vm.Gc.exitGCFreeZone(); #end
		return result;
	}

	public static function set(id:String, key:String, value:Bytes):Bool
	{
		if (id == null || key == null || value == null) return false;
		final idText = text(id), keyText = text(key);
		// A pointer to an empty Bytes' data may be null, which the native side refuses with a length above zero only
		final data = value.length > 0 ? value : Bytes.alloc(1);
		#if cpp cpp.vm.Gc.enterGCFreeZone(); #end
		final result = SecureStoreAbi.set(pointer(idText), pointer(keyText), pointer(data), value.length);
		#if cpp cpp.vm.Gc.exitGCFreeZone(); #end
		return result;
	}

	private static inline function text(value:String):Bytes return Bytes.ofString(value + "\x00");

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/secure-storage", "flighthost_secure_storage"))
#if cpp
@:include("flighthost_secure_storage.h")
#end
private extern class SecureStoreAbi
{
	#if hl @:hlNative("flighthost_secure_storage", "is_supported") #else @:native("flighthost_secure_storage_is_supported") #end
	static function isSupported():Bool;

	#if hl @:hlNative("flighthost_secure_storage", "clear") #else @:native("flighthost_secure_storage_clear") #end
	static function clear(id:BytePointer):Bool;

	#if hl @:hlNative("flighthost_secure_storage", "get") #else @:native("flighthost_secure_storage_get") #end
	static function get(id:BytePointer, key:BytePointer, buffer:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flighthost_secure_storage", "remove") #else @:native("flighthost_secure_storage_remove") #end
	static function remove(id:BytePointer, key:BytePointer):Bool;

	#if hl @:hlNative("flighthost_secure_storage", "set") #else @:native("flighthost_secure_storage_set") #end
	static function set(id:BytePointer, key:BytePointer, data:BytePointer, length:Int):Bool;
}
#end
