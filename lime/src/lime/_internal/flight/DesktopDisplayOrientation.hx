package lime._internal.flight;

#if (openfl_flight_native_host && (hl || cpp))
import haxe.io.Bytes;

#if hl
private typedef OrientationHandle = hl.Bytes;
private typedef RecordPointer = hl.Bytes;
#else
@:include("openfl_desktop_display.h")
@:native("DisplayOrientationEvents")
@:unreflective
private extern class NativeOrientationEvents {}

private typedef OrientationHandle = cpp.Star<NativeOrientationEvents>;
private typedef RecordPointer = cpp.Star<cpp.UInt8>;
#end

/** Observes the existing SDL pump without consuming events from its queue. **/
@:noCompletion
class DesktopDisplayOrientation
{
	private final record = Bytes.alloc(12);
	private var pending:OrientationHandle;

	private function new() {}

	public static function watch():DesktopDisplayOrientation
	{
		final pending = DisplayOrientationAbi.watch();
		if (pending == null) return null;
		final observer = new DesktopDisplayOrientation();
		observer.pending = pending;
		return observer;
	}

	/**
		Gives each display event SDL gave since the last drain, in order, with its kind as Lime's native library numbers
		them (0 a display's orientation changed, 2 a display was connected, 3 disconnected, 4 moved), the display's
		Lime index and, for an orientation change, the orientation
	**/
	public function drain(listener:(kind:Int, display:Int, orientation:Int)->Void):Void
	{
		final data:RecordPointer = #if hl record.getData() #else cpp.Pointer.arrayElem(record.getData(), 0).ptr #end;
		while (pending != null && DisplayOrientationAbi.take(pending, data))
			listener(record.getInt32(8), record.getInt32(0), record.getInt32(4));
	}

	/** Pushes a display event of Lime's `kind` for a Lime display index, as SDL would queue it, for Lime's suite **/
	public static function push(kind:Int, display:Int, data:Int):Bool return DisplayOrientationAbi.push(kind, display, data);

	/** As push, naming the display by its SDL ID, for lime-flight's own cases **/
	public static function pushSdl(kind:Int, display:Int, data:Int):Bool return DisplayOrientationAbi.pushSdl(kind, display, data);

	public function close():Void
	{
		if (pending == null) return;
		DisplayOrientationAbi.unwatch(pending);
		pending = null;
	}
}

#if cpp
@:include("openfl_desktop_display.h")
#end
private extern class DisplayOrientationAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_display_watch_orientation") #else @:native("openfl_desktop_display_watch_orientation") #end
	static function watch():OrientationHandle;

	#if hl @:hlNative("flight", "openfl_desktop_display_take_orientation") #else @:native("openfl_desktop_display_take_orientation") #end
	static function take(pending:OrientationHandle, output:RecordPointer):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_display_push_event") #else @:native("openfl_desktop_display_push_event") #end
	static function push(kind:Int, display:Int, data:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_display_push_sdl_event") #else @:native("openfl_desktop_display_push_sdl_event") #end
	static function pushSdl(kind:Int, display:Int, data:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_display_unwatch_orientation") #else @:native("openfl_desktop_display_unwatch_orientation") #end
	static function unwatch(pending:OrientationHandle):Void;
}
#end
