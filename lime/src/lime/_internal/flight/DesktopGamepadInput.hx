package lime._internal.flight;

#if openfl_flight_desktop_gamepad
import flight.SdlServiceHost;
import haxe.io.Bytes;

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

@:noCompletion
class DesktopGamepadInput
{
	public static var current(default, null):DesktopGamepadInput;

	private var handle:GamepadHandle;
	private var record = Bytes.alloc(128);
	private final guid = Bytes.alloc(33);

	public static function attach(host:SdlServiceHost):DesktopGamepadInput
	{
		final handle = GamepadAbi.attach(#if openfl_flight_desktop_gamepad_service host #end);
		if (handle == null) return null;
		final gamepad = new DesktopGamepadInput();
		gamepad.handle = handle;
		current = gamepad;
		return gamepad;
	}

	private function new() {}

	public function pump():Void
	{
		if (handle == null) return;
		GamepadAbi.poll(handle);
		#if openfl_flight_desktop_joystick
		pumpJoysticks();
		#end
		while (handle != null)
		{
			final length = readRecord(false);
			if (length == 0) return;
			var device = record.getInt32(4);
			switch (record.getInt32(0))
			{
				case 1:
					final deviceGuid = GamepadAbi.guid(handle, device, pointer(guid), guid.length) ? guid.getString(0, 32) : null;
					GamepadHost.connect({id: device, name: record.getString(16, length - 16), guid: deviceGuid});
				case 2: GamepadHost.disconnect(device);
				case 3: GamepadHost.events.dispatch(Axis(device, record.getInt32(8), record.getFloat(12)));
				case 4: GamepadHost.events.dispatch(Button(device, record.getInt32(8), record.getFloat(12) != 0));
				case 5: GamepadHost.events.dispatch(Sensor(device, record.getInt32(8), record.getFloat(12), record.getFloat(16), record.getFloat(20)));
				case 6, 7, 8: GamepadHost.events.dispatch(Touchpad(device, record.getInt32(0) - 6, record.getInt32(8), record.getFloat(12), record.getFloat(16)));
				default:
			}
		}
	}

	#if openfl_flight_desktop_joystick
	private function pumpJoysticks():Void
	{
		while (handle != null)
		{
			final length = readRecord(true);
			if (length == 0) return;
			final id = record.getInt32(4);
			final index = record.getInt32(8);
			switch (record.getInt32(0))
			{
				case 1:
					JoystickHost.publish(Connect({id: id, axes: record.getInt32(16), buttons: record.getInt32(20), hats: record.getInt32(24),
						guid: record.getString(28, 32), name: record.getString(60, length - 60)}));
				case 2: JoystickHost.publish(Disconnect(id));
				case 3: JoystickHost.publish(Axis(id, index, record.getFloat(12)));
				case 4: JoystickHost.publish(Button(id, index, record.getFloat(12) != 0));
				case 5: JoystickHost.publish(Hat(id, index, Std.int(record.getFloat(12))));
				default:
			}
		}
	}
	#end

	private function readRecord(joystick:Bool):Int
	{
		while (true)
		{
			final destination = pointer(record);
			final length = #if openfl_flight_desktop_joystick joystick ? GamepadAbi.readJoystick(handle, destination, record.length) : #end
				GamepadAbi.read(handle, destination, record.length);
			if (length <= record.length) return length;
			record = Bytes.alloc(length);
		}
	}

	public function close():Void
	{
		if (handle == null) return;
		GamepadAbi.detach(handle);
		handle = null;
		current = null;
		#if openfl_flight_desktop_joystick
		JoystickHost.publish(Reset);
		#end
		GamepadHost.reset();
	}

	public static function addMappings(mappings:Array<String>):Void
	{
		if (mappings == null || mappings.length == 0) return;
		final bytes = Bytes.ofString(mappings.join("\n") + "\n");
		GamepadAbi.addMappings(pointer(bytes), bytes.length);
	}

	public function rumble(id:Int, low:Float, high:Float, duration:Int):Void
	{
		if (handle != null && GamepadAbi.rumble(handle, id, motor(low), motor(high), duration)) return;
		#if openfl_flight_desktop_gamepad_control
		// A controller Flight has not opened yet, as a virtual one just attached, is rumbled through SDL directly
		control(id, GamepadControl.RUMBLE, motor(low), motor(high), duration);
		#end
	}

	/** A motor intensity from 0 to 1 as SDL's 16-bit value, truncated as Lime does **/
	public static inline function motor(value:Float):Int
		return Std.int((value < 0 ? 0 : value > 1 ? 1 : value) * 0xFFFF);

	#if openfl_flight_desktop_gamepad_control
	/** One of the controller operations SDL gives by instance id (see GamepadControl), or -1 where it can't be done **/
	public static inline function control(id:Int, operation:GamepadControl, a:Int = 0, b:Int = 0, c:Int = 0):Int
		return GamepadAbi.control(id, operation, a, b, c);

	/** Pushes a gamepad sensor (0x659) or touchpad (0x656 to 0x658) event as SDL would queue it, for Lime's suite **/
	public static inline function pushEvent(type:Int, id:Int, index:Int, finger:Int, x:Float, y:Float, z:Float):Bool
		return GamepadAbi.pushEvent(type, id, index, finger, x, y, z);
	#end

	private static inline function pointer(bytes:Bytes):RecordPointer
		return #if hl bytes.getData() #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
}

#if cpp
@:include("openfl_desktop_gamepad.h")
#end
private extern class GamepadAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_gamepad_attach") #else @:native("openfl_attach_desktop_gamepad") #end
	static function attach(#if openfl_flight_desktop_gamepad_service host:SdlServiceHost #end):GamepadHandle;

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_poll") #else @:native("openfl_poll_desktop_gamepad") #end
	static function poll(handle:GamepadHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_read") #else @:native("openfl_read_desktop_gamepad") #end
	static function read(handle:GamepadHandle, destination:RecordPointer, capacity:Int):Int;

	#if openfl_flight_desktop_joystick
	#if hl @:hlNative("flight", "openfl_desktop_joystick_read") #else @:native("openfl_read_desktop_joystick") #end
	static function readJoystick(handle:GamepadHandle, destination:RecordPointer, capacity:Int):Int;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_detach") #else @:native("openfl_detach_desktop_gamepad") #end
	static function detach(handle:GamepadHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_guid") #else @:native("openfl_desktop_gamepad_guid") #end
	static function guid(handle:GamepadHandle, id:Int, destination:RecordPointer, capacity:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_rumble") #else @:native("openfl_rumble_desktop_gamepad") #end
	static function rumble(handle:GamepadHandle, id:Int, low:Int, high:Int, duration:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_add_mappings") #else @:native("openfl_add_desktop_gamepad_mappings") #end
	static function addMappings(mappings:RecordPointer, length:Int):Int;

	#if openfl_flight_desktop_gamepad_control
	#if hl @:hlNative("flight", "openfl_desktop_gamepad_control") #else @:native("openfl_desktop_gamepad_control") #end
	static function control(id:Int, operation:Int, a:Int, b:Int, c:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_gamepad_push_event") #else @:native("openfl_desktop_gamepad_push_event") #end
	static function pushEvent(type:Int, id:Int, index:Int, finger:Int, x:Float, y:Float, z:Float):Bool;
	#end
}

#if openfl_flight_desktop_gamepad_control
/** The operations of openfl_desktop_gamepad_control **/
enum abstract GamepadControl(Int) to Int
{
	/** The controller's kind, as Lime's GamepadType **/
	var TYPE = 0;
	var HAS_LED = 1;
	/** `a` the color as 0xRRGGBB **/
	var SET_LED = 2;
	var HAS_TRIGGER_RUMBLE = 3;
	/** `a` and `b` the left and right motors as 16-bit values, `c` the duration in milliseconds **/
	var RUMBLE_TRIGGERS = 4;
	/** `a` the sensor **/
	var HAS_SENSOR = 5;
	/** `a` the sensor and `b` 1 to turn it on or 0 off **/
	var SET_SENSOR_ENABLED = 6;
	/** `a` and `b` the low and high frequency motors as 16-bit values, `c` the duration in milliseconds **/
	var RUMBLE = 7;
	/** Attaches a virtual controller that keeps what it is told, and gives its id **/
	var ATTACH_VIRTUAL = 8;
	var DETACH_VIRTUAL = 9;
	/** What a virtual controller was told: its light, then its low, high, left and right motors, -1 where untold **/
	var VIRTUAL_LED = 10;
	var VIRTUAL_LOW_RUMBLE = 11;
	var VIRTUAL_HIGH_RUMBLE = 12;
	var VIRTUAL_LEFT_RUMBLE = 13;
	var VIRTUAL_RIGHT_RUMBLE = 14;
}
#end
#end
