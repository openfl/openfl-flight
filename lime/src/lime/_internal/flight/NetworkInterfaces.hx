package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

/**
	The device's network interfaces, as Lime 8.4's native library lists them (native/network): one record per
	interface, its fields split by 0x1F and the records by 0x1E.
**/
@:noCompletion
class NetworkInterfaces
{
	/** Whether this platform can list its network interfaces **/
	public static function isSupported():Bool
	{
		return NetworkAbi.supported();
	}

	/** The interfaces as Lime's records, or null where they cannot be listed **/
	public static function read():Null<String>
	{
		var capacity = 4096;

		while (true)
		{
			final bytes = Bytes.alloc(capacity);
			#if cpp
			// Asking the adapters can take a moment, during which the collector may run
			cpp.vm.Gc.enterGCFreeZone();
			final length = NetworkAbi.interfaces(pointer(bytes), capacity);
			cpp.vm.Gc.exitGCFreeZone();
			#else
			final length = NetworkAbi.interfaces(pointer(bytes), capacity);
			#end
			if (length < 0) return null;
			if (length < capacity) return bytes.getString(0, length);
			// The interfaces changed between reads, or there are more of them than fit
			capacity = length + 1024;
		}
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/network", "flighthost_network"))
#if cpp
@:include("flighthost_network.h")
#end
private extern class NetworkAbi
{
	#if hl @:hlNative("flighthost_network", "interfaces_supported") #else @:native("flighthost_network_interfaces_supported") #end
	static function supported():Bool;

	#if hl @:hlNative("flighthost_network", "interfaces") #else @:native("flighthost_network_interfaces") #end
	static function interfaces(buffer:BytePointer, capacity:Int):Int;
}
#end
