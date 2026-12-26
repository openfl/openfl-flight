package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

/**
	Local servers and connections between the processes of one user, as Lime 8.4's native library makes them with
	native-ipc (native/local-socket, over native/thirdparty/native-ipc). A server or connection is named by its id,
	which its events carry; 0 names none. Every call is made from the main thread.
**/
@:noCompletion
class LocalSockets
{
	// type, id, length and error of the event polled
	private static var event:Bytes;

	public static function isSupported():Bool
	{
		return LocalSocketAbi.isSupported();
	}

	/** A connection to the server on `name`, made in the background, or 0 **/
	public static function connect(name:String, timeout:Int):Int
	{
		return LocalSocketAbi.connect(pointer(utf8(name)), timeout);
	}

	/** A server listening on `name`, or 0, with `lastError` saying why **/
	public static function listen(name:String):Int
	{
		return LocalSocketAbi.listen(pointer(utf8(name)));
	}

	/** Why the last `listen` failed, as `lime.net.LocalSocketError` numbers it **/
	public static function lastError():Int
	{
		return LocalSocketAbi.lastError();
	}

	public static function close(id:Int):Void
	{
		#if cpp
		// An endpoint's threads are let go, which takes a moment at most, during which the collector may run
		cpp.vm.Gc.enterGCFreeZone();
		LocalSocketAbi.close(id);
		cpp.vm.Gc.exitGCFreeZone();
		#else
		LocalSocketAbi.close(id);
		#end
	}

	public static function bytesPending(id:Int):Int
	{
		return LocalSocketAbi.bytesPending(id);
	}

	/** Sends `length` bytes of `data` from `offset` as one message **/
	public static function send(id:Int, data:Bytes, offset:Int, length:Int):Bool
	{
		if (length <= 0) return LocalSocketAbi.send(id, null, 0);
		#if hl
		return LocalSocketAbi.send(id, data.getData().bytes.offset(offset), length);
		#else
		return LocalSocketAbi.send(id, cpp.Pointer.arrayElem(data.getData(), offset).ptr, length);
		#end
	}

	public static function setMaxQueued(id:Int, bytes:Int):Void
	{
		LocalSocketAbi.setMaxQueued(id, bytes);
	}

	/**
		Polls the next event, or returns false when none is waiting. `eventType`, `eventID`, `eventLength` and
		`eventError` are its fields, as Lime's `LocalSocketEventInfo` has them, and its message and accepted connection
		are there until the next poll.
	**/
	public static function poll():Bool
	{
		if (event == null) event = Bytes.alloc(16);
		return LocalSocketAbi.poll(pointer(event));
	}

	public static inline function eventType():Int return event.getInt32(0);

	public static inline function eventID():Int return event.getInt32(4);

	public static inline function eventLength():Int return event.getInt32(8);

	public static inline function eventError():Int return event.getInt32(12);

	/** The message of the event polled, into `buffer` **/
	public static function read(buffer:Bytes):Void
	{
		if (buffer != null && buffer.length > 0) LocalSocketAbi.read(pointer(buffer), buffer.length);
	}

	/** The connection of the accept event polled, or 0 **/
	public static function takeAccepted():Int
	{
		return LocalSocketAbi.takeAccepted();
	}

	private static function utf8(value:String):Bytes
	{
		final text = Bytes.ofString(value == null ? "" : value);
		final terminated = Bytes.alloc(text.length + 1);
		terminated.blit(0, text, 0, text.length);
		terminated.set(text.length, 0);
		return terminated;
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/local-socket", "flighthost_local_socket", null, null, ["ipc"]))
#if cpp
@:include("flighthost_local_socket.h")
#end
private extern class LocalSocketAbi
{
	#if hl @:hlNative("flighthost_local_socket", "is_supported") #else @:native("flighthost_local_socket_is_supported") #end
	static function isSupported():Bool;

	#if hl @:hlNative("flighthost_local_socket", "connect") #else @:native("flighthost_local_socket_connect") #end
	static function connect(name:BytePointer, timeout:Int):Int;

	#if hl @:hlNative("flighthost_local_socket", "listen") #else @:native("flighthost_local_socket_listen") #end
	static function listen(name:BytePointer):Int;

	#if hl @:hlNative("flighthost_local_socket", "last_error") #else @:native("flighthost_local_socket_last_error") #end
	static function lastError():Int;

	#if hl @:hlNative("flighthost_local_socket", "close") #else @:native("flighthost_local_socket_close") #end
	static function close(id:Int):Void;

	#if hl @:hlNative("flighthost_local_socket", "bytes_pending") #else @:native("flighthost_local_socket_bytes_pending") #end
	static function bytesPending(id:Int):Int;

	#if hl @:hlNative("flighthost_local_socket", "send") #else @:native("flighthost_local_socket_send") #end
	static function send(id:Int, data:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flighthost_local_socket", "set_max_queued") #else @:native("flighthost_local_socket_set_max_queued") #end
	static function setMaxQueued(id:Int, bytes:Int):Void;

	#if hl @:hlNative("flighthost_local_socket", "poll") #else @:native("flighthost_local_socket_poll") #end
	static function poll(event:BytePointer):Bool;

	#if hl @:hlNative("flighthost_local_socket", "read") #else @:native("flighthost_local_socket_read") #end
	static function read(buffer:BytePointer, length:Int):Void;

	#if hl @:hlNative("flighthost_local_socket", "take_accepted") #else @:native("flighthost_local_socket_take_accepted") #end
	static function takeAccepted():Int;
}
#end
