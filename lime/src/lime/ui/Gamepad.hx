package lime.ui;

import lime._internal.flight.GamepadHost;
import lime._internal.flight.GamepadHost.GamepadDevice;
import lime._internal.flight.GamepadHost.GamepadInputEvent;
import lime.app.Event;
#if openfl_flight_desktop_gamepad
import lime._internal.flight.DesktopGamepadInput;
#end
#if (js && html5)
import lime._internal.flight.BrowserGamepadInput;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(lime.app.Application)
class Gamepad
{
	public static var devices = new Map<Int, Gamepad>();
	public static var onConnect = new Event<Gamepad->Void>();

	public var connected(default, null):Bool;
	public var guid(get, never):String;
	public var id(default, null):Int;
	public var name(get, never):String;
	public var onAxisMove = new Event<GamepadAxis->Float->Void>();
	public var onButtonDown = new Event<GamepadButton->Void>();
	public var onButtonUp = new Event<GamepadButton->Void>();
	public var onDisconnect = new Event<Void->Void>();

	#if (lime >= "8.4.0-rc.1")
	/**
		Dispatched with a motion sensor's readings along the x, y and z axes, while
		it is enabled with `setSensorEnabled()`. Native targets only.
	**/
	public var onSensorUpdate = new Event<GamepadSensorType->Float->Float->Float->Void>();

	/**
		Dispatched when a finger touches the touchpad, as on PlayStation
		controllers, with the finger and where it is, from 0 to 1 across and down.
		Native targets only, as are `onTouchpadMove` and `onTouchpadUp`.
	**/
	public var onTouchpadDown = new Event<Int->Float->Float->Void>();

	/**
		Dispatched when a finger moves on the touchpad, with the finger and where it
		is, from 0 to 1 across and down.
	**/
	public var onTouchpadMove = new Event<Int->Float->Float->Void>();

	/**
		Dispatched when a finger leaves the touchpad, with the finger and where it
		was, from 0 to 1 across and down.
	**/
	public var onTouchpadUp = new Event<Int->Float->Float->Void>();

	/**
		The kind of controller this is, as for showing the right button prompts.
		Browsers do not say, so on HTML5 it is `UNKNOWN`.
	**/
	public var type(get, never):GamepadType;
	#end

	#if (js && html5)
	private var __jsGamepad:js.html.Gamepad;
	#end

	private static function __init__():Void
	{
		GamepadHost.events.subscribe(__onHostInput);
	}

	public function new(id:Int)
	{
		this.id = id;
		connected = true;
		#if (js && html5)
		__jsGamepad = BrowserGamepadInput.get(id);
		#end
	}

	public static function addMappings(mappings:Array<String>):Void
	{
		#if openfl_flight_desktop_gamepad
		DesktopGamepadInput.addMappings(mappings);
		#end
	}

	public inline function rumble(lowFrequencyRumble:Float, highFrequencyRumble:Float, duration:Int):Void
	{
		#if openfl_flight_desktop_gamepad
		final input = DesktopGamepadInput.current;
		if (input != null) input.rumble(id, lowFrequencyRumble, highFrequencyRumble, duration);
		#elseif (js && html5)
		BrowserGamepadInput.rumble(__jsGamepad, lowFrequencyRumble, highFrequencyRumble, duration);
		#end
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		Whether the gamepad has a light whose color can be set with `setLED()`.

		Lime builds SDL without its HIDAPI drivers, which most controllers need for
		sensors, lights and trigger rumble, so this works only where the platform's
		own driver gives it, which on Windows and macOS is rarely.
	**/
	public function hasLED():Bool
	{
		return control(CONTROL_HAS_LED) == 1;
	}

	/**
		Whether the gamepad has the motion sensor given.

		Lime builds SDL without its HIDAPI drivers, which most controllers need for
		sensors, lights and trigger rumble, so this works only where the platform's
		own driver gives it, which on Windows and macOS is rarely.
	**/
	public function hasSensor(sensor:GamepadSensorType):Bool
	{
		return control(CONTROL_HAS_SENSOR, sensor) == 1;
	}

	/**
		Whether the gamepad has rumble motors in its triggers, for
		`rumbleTriggers()`, as Xbox One controllers do.

		Lime builds SDL without its HIDAPI drivers, which most controllers need for
		sensors, lights and trigger rumble, so this works only where the platform's
		own driver gives it, which on Windows and macOS is rarely.
	**/
	public function hasTriggerRumble():Bool
	{
		#if (js && html5)
		// Browsers that list their effects say whether trigger rumble is one
		var actuator:Dynamic = __jsGamepad != null ? untyped __jsGamepad.vibrationActuator : null;
		return actuator != null && actuator.effects != null && actuator.effects.indexOf("trigger-rumble") != -1;
		#else
		return control(CONTROL_HAS_TRIGGER_RUMBLE) == 1;
		#end
	}

	/**
		Rumbles the motors in the gamepad's triggers.
		@param	leftRumble	The intensity of the left trigger's motor, from 0 to 1.
		@param	rightRumble	The intensity of the right trigger's motor, from 0 to 1.
		@param	duration	How long to rumble, in milliseconds.
		@return	Whether the triggers could rumble.

		Lime builds SDL without its HIDAPI drivers, which most controllers need for
		sensors, lights and trigger rumble, so this works only where the platform's
		own driver gives it, which on Windows and macOS is rarely.
	**/
	public function rumbleTriggers(leftRumble:Float, rightRumble:Float, duration:Int):Bool
	{
		#if (js && html5)
		var actuator:Dynamic = __jsGamepad != null ? untyped __jsGamepad.vibrationActuator : null;
		if (actuator == null || untyped !actuator.playEffect) return false;
		if (untyped actuator.effects != null && actuator.effects.indexOf("trigger-rumble") == -1) return false;
		untyped actuator.playEffect("trigger-rumble", {duration: duration, leftTrigger: leftRumble, rightTrigger: rightRumble});
		return true;
		#elseif openfl_flight_desktop_gamepad_control
		return control(CONTROL_RUMBLE_TRIGGERS, DesktopGamepadInput.motor(leftRumble), DesktopGamepadInput.motor(rightRumble), duration) == 1;
		#else
		return false;
		#end
	}

	/**
		Sets the color of the gamepad's light, as on PlayStation controllers.
		@param	color	The color, as `0xRRGGBB`.
		@return	Whether the light could be set.

		Lime builds SDL without its HIDAPI drivers, which most controllers need for
		sensors, lights and trigger rumble, so this works only where the platform's
		own driver gives it, which on Windows and macOS is rarely.
	**/
	public function setLED(color:Int):Bool
	{
		return control(CONTROL_SET_LED, color & 0xFFFFFF) == 1;
	}

	/**
		Turns a motion sensor on or off. While it is on, its readings are
		dispatched with `onSensorUpdate`.
		@return	Whether the sensor could be turned on or off.

		Lime builds SDL without its HIDAPI drivers, which most controllers need for
		sensors, lights and trigger rumble, so this works only where the platform's
		own driver gives it, which on Windows and macOS is rarely.
	**/
	public function setSensorEnabled(sensor:GamepadSensorType, enabled:Bool):Bool
	{
		return control(CONTROL_SET_SENSOR_ENABLED, sensor, enabled ? 1 : 0) == 1;
	}

	// The operations of openfl_desktop_gamepad_control (lime._internal.flight.DesktopGamepadInput.GamepadControl)
	private static inline var CONTROL_TYPE = 0;
	private static inline var CONTROL_HAS_LED = 1;
	private static inline var CONTROL_SET_LED = 2;
	private static inline var CONTROL_HAS_TRIGGER_RUMBLE = 3;
	private static inline var CONTROL_RUMBLE_TRIGGERS = 4;
	private static inline var CONTROL_HAS_SENSOR = 5;
	private static inline var CONTROL_SET_SENSOR_ENABLED = 6;

	/** A controller operation through SDL, by this gamepad's id: -1 where there is no such controller or operation **/
	private inline function control(operation:Int, a:Int = 0, b:Int = 0, c:Int = 0):Int
	{
		#if openfl_flight_desktop_gamepad_control
		return DesktopGamepadInput.control(id, cast operation, a, b, c);
		#else
		return -1;
		#end
	}
	#end

	private static function __start():Void
	{
		for (device in GamepadHost.snapshot()) __connectDevice(device);
		#if (js && html5)
		BrowserGamepadInput.start();
		#end
	}

	private static function __onHostInput(event:GamepadInputEvent):Void
	{
		switch (event)
		{
			case Connect(device): __connectDevice(device);
			case Disconnect(id): __disconnect(id);
			case Axis(id, index, value):
				#if (lime >= "8.4.0-rc.1")
				@:privateAccess lime.system.System.__noteUserInput();
				#end
				final gamepad = devices.get(id);
				if (gamepad != null) gamepad.onAxisMove.dispatch(index, value);
			case Button(id, index, down):
				#if (lime >= "8.4.0-rc.1")
				@:privateAccess lime.system.System.__noteUserInput();
				#end
				final gamepad = devices.get(id);
				if (gamepad != null) (down ? gamepad.onButtonDown : gamepad.onButtonUp).dispatch(index);
			case Sensor(id, sensor, x, y, z):
				#if (lime >= "8.4.0-rc.1")
				final gamepad = devices.get(id);
				if (gamepad != null) gamepad.onSensorUpdate.dispatch(sensor, x, y, z);
				#end
			case Touchpad(id, phase, finger, x, y):
				#if (lime >= "8.4.0-rc.1")
				final gamepad = devices.get(id);
				if (gamepad != null) (phase == 0 ? gamepad.onTouchpadDown : phase == 1 ? gamepad.onTouchpadMove : gamepad.onTouchpadUp).dispatch(finger, x, y);
				#end
			case Reset:
				for (gamepad in devices) gamepad.connected = false;
				devices.clear();
		}
	}

	private static function __connectDevice(device:GamepadDevice):Void
	{
		if (GamepadHost.get(device.id) == device) __connect(device.id);
	}

	@:noCompletion private static function __connect(id:Int):Void
	{
		if (devices.exists(id)) return;
		final gamepad = new Gamepad(id);
		devices.set(id, gamepad);
		onConnect.dispatch(gamepad);
	}

	@:noCompletion private static function __disconnect(id:Int):Void
	{
		final gamepad = devices.get(id);
		if (gamepad != null) gamepad.connected = false;
		devices.remove(id);
		if (gamepad != null) gamepad.onDisconnect.dispatch();
	}

	@:noCompletion private inline function get_guid():String
	{
		return #if (js && html5) __jsGamepad?.id #else GamepadHost.get(id)?.guid #end;
	}

	#if (lime >= "8.4.0-rc.1")
	@:noCompletion private function get_type():GamepadType
	{
		final type = control(CONTROL_TYPE);
		return type < 0 ? UNKNOWN : type;
	}
	#end

	@:noCompletion private inline function get_name():String
	{
		return #if (js && html5) __jsGamepad?.id #else GamepadHost.get(id)?.name #end;
	}
}
