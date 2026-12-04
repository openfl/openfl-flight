package openfl.display._internal;

#if openfl_flight_desktop_input
import haxe.io.Bytes;

enum abstract FlightDesktopPointerAction(Int) from Int
{
	var MOVE = 1;
	var DOWN = 2;
	var UP = 3;
	var CANCEL = 4;
	var WHEEL = 5;
	var RELATIVE_MOVE = 6;
	var LEAVE = 7;
}

typedef FlightDesktopPointerEvent =
{
	final action:FlightDesktopPointerAction;
	final button:Int;
	final control:Bool;
	final alt:Bool;
	final shift:Bool;
	final command:Bool;
	final x:Float;
	final y:Float;
	final deltaX:Float;
	final deltaY:Float;
	final wheelPixels:Bool;
	final timeStamp:Float;
}

#if hl
private typedef PointerInputHandle = hl.Bytes;
private typedef NativeWindowHandle = hl.Bytes;
private typedef RecordPointer = hl.Bytes;
#else
@:include("openfl_desktop_input.h")
@:native("OpenflDesktopPointerInput")
@:unreflective
private extern class NativePointerInput {}

private typedef PointerInputHandle = cpp.Star<NativePointerInput>;
private typedef NativeWindowHandle = cpp.ConstStar<cpp.Void>;
private typedef RecordPointer = cpp.Star<cpp.UInt8>;
#end

@:allow(openfl.display._internal.FlightDesktopHost)
@:noCompletion
class FlightDesktopPointerInput
{
	private final record = Bytes.alloc(48);
	private var input:PointerInputHandle;

	private function new() {}

	private static function attach(sdl:flight.SdlGlHost, winit:flight.WinitHost):FlightDesktopPointerInput
	{
		var subscription = new FlightDesktopPointerInput();
		var window:NativeWindowHandle = winit == null ? cast sdl : cast winit;
		subscription.input = DesktopPointerAbi.attach(window, winit != null);
		if (subscription.input == null) throw new haxe.Exception("Could not subscribe to Flight desktop pointer events.");
		return subscription;
	}

	private function drain(listener:FlightDesktopPointerEvent->Void):Void
	{
		var destination:RecordPointer = #if hl record.getData() #else cpp.Pointer.arrayElem(record.getData(), 0).ptr #end;
		while (input != null && DesktopPointerAbi.read(input, destination))
		{
			var modifiers = record.get(2);
			listener({
				action: record.get(0),
				wheelPixels: record.get(1) == 2,
				button: record.getInt32(4),
				control: modifiers & 1 != 0,
				alt: modifiers & 2 != 0,
				shift: modifiers & 4 != 0,
				command: modifiers & 8 != 0,
				x: record.getDouble(8),
				y: record.getDouble(16),
				deltaX: record.getDouble(24),
				deltaY: record.getDouble(32),
				timeStamp: record.getDouble(40)
			});
		}
	}

	private function close():Void
	{
		if (input == null) return;
		DesktopPointerAbi.detach(input);
		input = null;
	}
}

#if cpp
@:include("openfl_desktop_input.h")
#end
private extern class DesktopPointerAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_pointer_attach") #else @:native("openfl_attach_desktop_pointer") #end
	static function attach(window:NativeWindowHandle, winit:Bool):PointerInputHandle;

	#if hl @:hlNative("flight", "openfl_desktop_pointer_read") #else @:native("openfl_read_desktop_pointer") #end
	static function read(input:PointerInputHandle, destination:RecordPointer):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_pointer_detach") #else @:native("openfl_detach_desktop_pointer") #end
	static function detach(input:PointerInputHandle):Void;
}
#end
