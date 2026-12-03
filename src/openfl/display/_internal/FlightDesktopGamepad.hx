package openfl.display._internal;

#if openfl_flight_desktop_gamepad
import haxe.io.Bytes;
import openfl.ui.GameInput;

#if hl
private typedef GamepadHandle = hl.Bytes;
private typedef RecordPointer = hl.Bytes;
#else
@:include("openfl_desktop_gamepad.h")
@:native("OpenflDesktopGamepadInput")
@:unreflective
private extern class NativeGamepadHandle {}

private typedef GamepadHandle = cpp.Star<NativeGamepadHandle>;
private typedef RecordPointer = cpp.Star<cpp.UInt8>;
#end

@:access(openfl.ui.GameInput)
@:allow(openfl.display._internal.FlightDesktopHost)
@:noCompletion
class FlightDesktopGamepad
{
	private var handle:GamepadHandle;
	private var record = Bytes.alloc(128);

	private static function attach():FlightDesktopGamepad
	{
		final handle = GamepadAbi.attach();
		if (handle == null) return null;
		final gamepad = new FlightDesktopGamepad();
		gamepad.handle = handle;
		return gamepad;
	}

	private function new() {}

	private function pump():Void
	{
		if (handle == null) return;
		GamepadAbi.poll(handle);
		while (handle != null)
		{
			var destination:RecordPointer = #if hl record.getData() #else cpp.Pointer.arrayElem(record.getData(), 0).ptr #end;
			var length = GamepadAbi.read(handle, destination, record.length);
			if (length == 0) return;
			if (length > record.length)
			{
				record = Bytes.alloc(length);
				continue;
			}
			var device = record.getInt32(4);
			switch (record.getInt32(0))
			{
				case 1: GameInput.__onGamepadConnect(device, record.getString(16, length - 16));
				case 2: GameInput.__onGamepadDisconnect(device);
				case 3: GameInput.__onGamepadAxisMove(device, record.getInt32(8), record.getFloat(12));
				case 4: GameInput.__onGamepadButton(device, record.getInt32(8), record.getFloat(12) != 0);
				default:
			}
		}
	}

	private function close():Void
	{
		if (handle == null) return;
		GamepadAbi.detach(handle);
		handle = null;
		GameInput.__clearNativeDevices();
	}
}

#if cpp
@:include("openfl_desktop_gamepad.h")
#end
private extern class GamepadAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_gamepad_attach") #else @:native("openfl_attach_desktop_gamepad") #end
	static function attach():GamepadHandle;

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_poll") #else @:native("openfl_poll_desktop_gamepad") #end
	static function poll(handle:GamepadHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_read") #else @:native("openfl_read_desktop_gamepad") #end
	static function read(handle:GamepadHandle, destination:RecordPointer, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_detach") #else @:native("openfl_detach_desktop_gamepad") #end
	static function detach(handle:GamepadHandle):Void;
}
#end
