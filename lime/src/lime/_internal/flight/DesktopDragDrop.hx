package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

/** A drag event from the window system: what `DesktopDragDrop.next` gives **/
typedef DesktopDragEvent =
{
	/** 1 enter, 2 over, 3 leave, 4 drop, 5 a drag out ended **/
	var type:Int;

	/** The id the target window was given **/
	var window:Int;

	var x:Int;
	var y:Int;

	/** The actions the source allows: 1 copy, 2 move, 4 link **/
	var allowed:Int;

	/** For a drag out that ended, the id it was started with, and the action the drop took **/
	var drag:Int;

	var action:Int;
}

/**
	Drag and drop between a window and other applications, on X11 through XDND (native/dragdrop), on its own
	connection to the X server, polled from the desktop loop. Data goes both ways as MIME types and their bytes.

	A target window's drags come from `next`: an enter, over or drop is answered with `respond`, and its data can be
	read with `offers` and `get` until then.
**/
@:noCompletion
class DesktopDragDrop
{
	private static var used = false;
	private static final out = Bytes.alloc(7 * 4);

	/** Whether drags work here: an X server is reachable and libX11 loads **/
	public static function isSupported():Bool
	{
		used = true;
		return DragDropAbi.isSupported();
	}

	/** Lets the X11 `window` take drags, which `next` then gives with `id`, or gives them back **/
	public static function setTarget(window:Float, id:Int, enabled:Bool):Bool
	{
		used = true;
		return DragDropAbi.setTarget(window, id, enabled);
	}

	/**
		Drags `items` out of the X11 `window`, whose pointer `display` holds while its button is down. Returns -1 as
		the drag goes on, until `next` gives its end with `id`, or 0 when it cannot start.
	**/
	public static function start(window:Float, display:Float, items:Array<{mime:String, data:Bytes}>, allowed:Int, id:Int):Int
	{
		used = true;
		final output = new haxe.io.BytesOutput();
		output.bigEndian = false;
		for (item in items)
		{
			final mime = Bytes.ofString(item.mime);
			output.writeInt32(mime.length);
			output.write(mime);
			output.writeInt32(item.data.length);
			output.write(item.data);
		}
		final encoded = output.getBytes();
		if (encoded.length == 0) return 0;
		return DragDropAbi.start(window, display, pointer(encoded), encoded.length, allowed, id);
	}

	/** The next drag event, or null when there is none, or drags were never used **/
	public static function next():DesktopDragEvent
	{
		if (!used) return null;
		final type = DragDropAbi.next(pointer(out));
		if (type == 0) return null;
		return {
			type: type,
			window: out.getInt32(4),
			x: out.getInt32(8),
			y: out.getInt32(12),
			allowed: out.getInt32(16),
			drag: out.getInt32(20),
			action: out.getInt32(24)
		};
	}

	/** The action the drop would take, or took, for the last enter, over or drop; 0 refuses it **/
	public static function respond(action:Int):Void
	{
		if (used) DragDropAbi.respond(action);
	}

	/** Whether the drag being answered offers `mime` **/
	public static function offers(mime:String):Bool
	{
		if (!used) return false;
		final name = Bytes.ofString(mime);
		return DragDropAbi.offers(pointer(name), name.length);
	}

	/** The drag's data as `mime`, or null **/
	public static function get(mime:String):Bytes
	{
		if (!used) return null;
		final name = Bytes.ofString(mime);
		var bytes = Bytes.alloc(256);
		var length = DragDropAbi.get(pointer(name), name.length, pointer(bytes), bytes.length);
		if (length > bytes.length)
		{
			bytes = Bytes.alloc(length);
			length = DragDropAbi.get(pointer(name), name.length, pointer(bytes), bytes.length);
		}
		if (length < 0 || length > bytes.length) return null;
		return bytes.sub(0, length);
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData().bytes #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/dragdrop", "flighthost_dragdrop"))
#if cpp
@:include("flighthost_dragdrop.h")
#end
private extern class DragDropAbi
{
	#if hl @:hlNative("flighthost_dragdrop", "is_supported") #else @:native("flighthost_dragdrop_is_supported") #end
	static function isSupported():Bool;

	#if hl @:hlNative("flighthost_dragdrop", "set_target") #else @:native("flighthost_dragdrop_set_target") #end
	static function setTarget(window:Float, id:Int, enabled:Bool):Bool;

	#if hl @:hlNative("flighthost_dragdrop", "start") #else @:native("flighthost_dragdrop_start") #end
	static function start(window:Float, display:Float, items:BytePointer, length:Int, allowed:Int, id:Int):Int;

	#if hl @:hlNative("flighthost_dragdrop", "next") #else @:native("flighthost_dragdrop_next") #end
	static function next(out:BytePointer):Int;

	#if hl @:hlNative("flighthost_dragdrop", "respond") #else @:native("flighthost_dragdrop_respond") #end
	static function respond(action:Int):Void;

	#if hl @:hlNative("flighthost_dragdrop", "offers") #else @:native("flighthost_dragdrop_offers") #end
	static function offers(mime:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flighthost_dragdrop", "get") #else @:native("flighthost_dragdrop_get") #end
	static function get(mime:BytePointer, length:Int, destination:BytePointer, capacity:Int):Int;
}
#end
