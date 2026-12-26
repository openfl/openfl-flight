package lime._internal.flight;

#if openfl_flight_desktop_keyboard
import haxe.io.Bytes;

typedef FlightDesktopKey =
{
	final key:String;
	final code:String;
	final keyCode:Int;
	final location:Int;
	final control:Bool;
	final alt:Bool;
	final shift:Bool;
	final command:Bool;
	final repeat:Bool;
	final timeStamp:Float;
}

enum FlightDesktopKeyboardEvent
{
	KeyDown(key:FlightDesktopKey);
	KeyUp(key:FlightDesktopKey);
	TextInput(text:String);
	TextEdit(composition:String, start:Int, length:Int);
}

#if hl
private typedef KeyboardHandle = hl.Bytes;
private typedef WindowHandle = hl.Bytes;
private typedef RecordPointer = hl.Bytes;
#else
@:include("openfl_desktop_keyboard.h")
@:native("OpenflDesktopKeyboardInput")
@:unreflective
private extern class NativeKeyboardHandle {}

private typedef KeyboardHandle = cpp.Star<NativeKeyboardHandle>;
private typedef WindowHandle = cpp.ConstStar<cpp.Void>;
private typedef RecordPointer = cpp.Star<cpp.UInt8>;
#end

@:allow(lime._internal.flight.DesktopInput)
@:noCompletion
class FlightDesktopKeyboardInput
{
	private var handle:KeyboardHandle;
	private var buffer = Bytes.alloc(128);

	private function new() {}

	private static function attach(sdl:flight.SdlGlHost, winit:flight.WinitHost):FlightDesktopKeyboardInput
	{
		final input = new FlightDesktopKeyboardInput();
		final window:WindowHandle = winit == null ? cast sdl : cast winit;
		input.handle = KeyboardAbi.attach(window, winit != null);
		if (input.handle == null) throw new haxe.Exception("Could not subscribe to Flight desktop keyboard input.");
		return input;
	}

	private function drain(listener:FlightDesktopKeyboardEvent->Void):Void
	{
		while (handle != null)
		{
			final destination:RecordPointer = #if hl buffer.getData() #else cpp.Pointer.arrayElem(buffer.getData(), 0).ptr #end;
			final length = KeyboardAbi.read(handle, destination, buffer.length);
			if (length == 0) return;
			if (length > buffer.length)
			{
				buffer = Bytes.alloc(length);
				continue;
			}
			final kind = buffer.get(0);
			final keyLength = buffer.getInt32(12);
			final key = buffer.getString(24, keyLength);
			switch (kind)
			{
				case 1, 2:
					final flags = buffer.get(1);
					final event:FlightDesktopKey = {
						key: key,
						code: buffer.getString(24 + keyLength, length - 24 - keyLength),
						keyCode: buffer.getInt32(4),
						location: buffer.getInt32(8),
						control: flags & 1 != 0,
						alt: flags & 2 != 0,
						shift: flags & 4 != 0,
						command: flags & 8 != 0,
						repeat: flags & 16 != 0,
						timeStamp: buffer.getDouble(16)
					};
					listener(kind == 1 ? KeyDown(event) : KeyUp(event));
				case 3: listener(TextInput(key));
				case 4:
					final hasRange = (buffer.get(1) & 1) != 0;
					listener(TextEdit(key, hasRange ? buffer.getInt32(4) : -1, hasRange ? buffer.getInt32(8) : -1));
				default:
			}
		}
	}

	#if openfl_flight_desktop_keyboard_text_input
	/** Attaches the window's text input while `enabled`; the host starts text input or allows IME only then **/
	private function setTextInput(enabled:Bool):Void
	{
		if (handle != null) KeyboardAbi.setTextInput(handle, enabled);
	}
	#end

	private function close():Void
	{
		if (handle == null) return;
		KeyboardAbi.detach(handle);
		handle = null;
	}
}

#if cpp
@:include("openfl_desktop_keyboard.h")
#end
private extern class KeyboardAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_keyboard_attach") #else @:native("openfl_attach_desktop_keyboard") #end
	static function attach(window:WindowHandle, winit:Bool):KeyboardHandle;

	#if hl @:hlNative("flight", "openfl_desktop_keyboard_read") #else @:native("openfl_read_desktop_keyboard") #end
	static function read(handle:KeyboardHandle, output:RecordPointer, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_keyboard_detach") #else @:native("openfl_detach_desktop_keyboard") #end
	static function detach(handle:KeyboardHandle):Void;

	#if openfl_flight_desktop_keyboard_text_input
	#if hl @:hlNative("flight", "openfl_desktop_keyboard_set_text_input") #else @:native("openfl_desktop_keyboard_set_text_input") #end
	static function setTextInput(handle:KeyboardHandle, enabled:Bool):Bool;
	#end
}
#end
