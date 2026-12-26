package openfl.ui;

#if !flash
#if (js && flight_esm)
import flight.esm.Input as FlightInput;
import flight.esm.signals.Contract as FlightSignals;
import flight.esm.types.input.Types.InputGamepadAxisData as FlightGamepadAxisData;
import flight.esm.types.input.Types.InputGamepadButtonData as FlightGamepadButtonData;
import flight.esm.types.input.Types.InputGamepadConnectData as FlightGamepadConnectData;
import flight.esm.types.input.Types.InputManager as FlightInputManager;
import lime._internal.flight.BrowserGamepadInput;
import js.Browser;
#elseif !(flight >= "0.6.0" && (hl || cpp))
import flight.Input as FlightInput;
import flight.Signals as FlightSignals;
import flight.types.InputGamepadAxisData as FlightGamepadAxisData;
import flight.types.InputGamepadButtonData as FlightGamepadButtonData;
import flight.types.InputGamepadConnectData as FlightGamepadConnectData;
import flight.types.InputIngressSource as FlightInputSource;
import flight.types.InputManager as FlightInputManager;
#if (js && html5)
import flight.HostWeb as FlightHostWeb;
import js.Browser;
#elseif clay
import clay.Clay;
import flight.hostClay.HostClay as FlightHostClay;
#elseif (!lime_flight && lime)
import flight.hostLime.HostLime as FlightHostLime;
import flight.hostLime.LimeInput as FlightLimeInput;
import lime.app.Application as LimeApplication;
#end
#end
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.events.EventType;
import openfl.events.GameInputEvent;

/**
	The GameInput class is the entry point into the GameInput API. You can use this API to
	manage the communications between an application and game input devices (for example:
	joysticks, gamepads, and wands).

	The main purpose of this class is to provide access to the supported input devices that
	are connected to your application platform. This static class enumerates the connected
	input devices in a list. You access a device from the list using the
	`getDeviceAt(index:Int)` method.

	The `numDevices` property provides the number of input devices currently connected to
	your platform. Use this value to determine the upper bound of the list of devices.

	Use an instance of this class to listen for events that notify you about the addition
	and removal of input devices. To listen these events, do the following:

	1. Create an instance of the GameInput class.
	2. Add event listeners for the `GameInputEvent.DEVICE_ADDED` and
	`GameInputEvent.DEVICE_REMOVED` events. (Events can only be registered on an instance
	of the class.)

	This class also features the `isSupported` flag, which indicates whether the GameInput
	API is supported on your platform.

	For more information, see the Adobe Air Developer Center article: Game controllers on
	Adobe AIR.

	For Android, this feature supports a minimum Android OS version of 4.1 and requires the
	minimum SWF version 20 and namespace 3.7. For iOS, this feature supports a minimum iOS
	version of 9.0 and requires the minimum SWF version 34 and namespace 23.0.

	**How to Detect One Game Input Device From Among Identical Devices**

	A common requirement for two-or-more player games is detecting one device from among
	identical devices. For example, applications sometimes must determine which device
	represents "Player 1", "Player 2", ..., "Player N".

	Solution:

	1. Add event listeners to every control on all undetected input devices. These event
	listeners listen for `Event.CHANGE` events, which are dispatched whenever a control
	value changes.
	2. The first time any control is activated (for example a button press or trigger pull)
	the application labels that device.
	3. Remove all of the event listeners from the remaining undetected input devices.
	4. Repeat steps 1-3 as required to identify the rest of the undetected input devices.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.ui.GameInputControl)
@:access(openfl.ui.GameInputDevice)
@:final class GameInput extends EventDispatcher
{
	/**
		Indicates whether the current platform supports the GameInput API.
	**/
	public static var isSupported(default, null) = true;

	/**
		Provides the number of connected input devices. When a device is connected, the
		`GameInputEvent.DEVICE_ADDED` event is fired.
	**/
	public static var numDevices(default, null) = 0;

	@:noCompletion private static var __deviceList:Array<GameInputDevice> = new Array();
	@:noCompletion private static var __instances:Array<GameInput> = [];
	@:noCompletion private static var __devices:Map<Int, GameInputDevice> = new Map();
	@:noCompletion private static var __connected:Map<Int, Bool> = new Map();
	#if ((js && flight_esm) || !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private static var __flightInputManager(get, never):FlightInputManager;
	@:noCompletion private static var __flightInputManagerValue:FlightInputManager;
	#if !(js && flight_esm)
	@:noCompletion private static var __flightInputRelease:Void->Void;
	@:noCompletion private static var __flightInputSource:FlightInputSource;
	@:noCompletion private static var __flightInputSourceResolved:Bool;
	#end
	#end

	@:noCompletion private static function __init__():Void {}

	public function new()
	{
		super();

		__instances.push(this);
		#if ((js && flight_esm) || (((!lime_flight && lime) || harness_compare) && !(flight >= "0.6.0" && (hl || cpp))))
		__initializeFlightInput();
		#end
	}

	@SuppressWarnings("checkstyle:Dynamic")
	public override function addEventListener<T>(type:EventType<T>, listener:T->Void, useCapture:Bool = false, priority:Int = 0,
			useWeakReference:Bool = false):Void
	{
		#if ((js && flight_esm) || (((!lime_flight && lime) || harness_compare) && !(flight >= "0.6.0" && (hl || cpp))))
		__initializeFlightInput();
		#end
		super.addEventListener(type, listener, useCapture, priority, useWeakReference);

		if (type == GameInputEvent.DEVICE_ADDED)
		{
			for (device in __deviceList)
			{
				dispatchEvent(new GameInputEvent(GameInputEvent.DEVICE_ADDED, true, false, device));
			}
		}
	}

	/**
		Gets the input device at the specified index location in the list of connected
		input devices.

		The order of devices in the index may change whenever a device is added or removed.
		You can check the name and id properties on a GameInputDevice object to match a
		specific input device.

		@param	index	The index position in the list of input devices.
		@returns	The specified GameInputDevice.
		@throws	RangeError	When the provided index is less than zero or greater than
		(`numDevices` - 1).
	**/
	public static function getDeviceAt(index:Int):GameInputDevice
	{
		#if ((js && flight_esm) || (((!lime_flight && lime) || harness_compare) && !(flight >= "0.6.0" && (hl || cpp))))
		__initializeFlightInput();
		#end
		if (index >= 0 && index < __deviceList.length)
		{
			return __deviceList[index];
		}

		return null;
	}

	@:noCompletion private static function __getDevice(gamepad:Int, name:String = null):GameInputDevice
	{
		if (__devices.exists(gamepad))
		{
			var device = __devices.get(gamepad);
			if (name != null && name != "") device.name = name;
			return device;
		}

		var resolvedID = Std.string(gamepad);
		var resolvedName = name == null || name == "" ? resolvedID : name;
		var device = new GameInputDevice(resolvedID, resolvedName);
		__deviceList.push(device);
		__devices.set(gamepad, device);
		numDevices = __deviceList.length;
		return device;
	}

	#if ((js && flight_esm) || !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private static function get___flightInputManager():FlightInputManager
	{
		__initializeFlightInput();
		return __flightInputManagerValue;
	}

	@:noCompletion private static function __initializeFlightInput():Void
	{
		if (__flightInputManagerValue != null) return;
		#if (js && flight_esm)
		if (!Browser.supported || !Reflect.isFunction(Reflect.field(Browser.navigator, "getGamepads"))) return;
		#end

		var manager = FlightInput.createInputManager();
		__flightInputManagerValue = manager;
		FlightSignals.connectSignal(manager.onGamepadAxisMove, (data:FlightGamepadAxisData) ->
			__onGamepadAxisMove(Std.int(data.gamepad), Std.int(data.axis), data.value));
		FlightSignals.connectSignal(manager.onGamepadButtonDown, (data:FlightGamepadButtonData) ->
			__onGamepadButton(Std.int(data.gamepad), Std.int(data.button), true));
		FlightSignals.connectSignal(manager.onGamepadButtonUp, (data:FlightGamepadButtonData) ->
			__onGamepadButton(Std.int(data.gamepad), Std.int(data.button), false));
		FlightSignals.connectSignal(manager.onGamepadConnect, (data:FlightGamepadConnectData) ->
			__onGamepadConnect(Std.int(data.gamepad), data.id));
		FlightSignals.connectSignal(manager.onGamepadDisconnect, (data:FlightGamepadConnectData) ->
			__onGamepadDisconnect(Std.int(data.gamepad)));

		#if (js && flight_esm)
		BrowserGamepadInput.events.subscribe(__onHostGamepad);
		BrowserGamepadInput.start();
		for (device in BrowserGamepadInput.snapshot()) __onGamepadConnect(device.id, device.name);
		#elseif ((!lime_flight && lime) && !(js && html5))
		__flightInputRelease = FlightLimeInput.attachLimeGamepadInput(manager);
		#else
		var source = __getFlightInputSource();
		if (source != null) FlightInput.attachGamepadInput(manager, source);
		#end
	}

	#if !(js && flight_esm)
	@:noCompletion private static function __getFlightInputSource():FlightInputSource
	{
		if (__flightInputSource != null || __flightInputSourceResolved) return __flightInputSource;

		#if (js && html5)
		if (Browser.supported && FlightHostWeb.webHost != null)
		{
			__flightInputSource = cast Browser.window;
		}
		__flightInputSourceResolved = true;
		#elseif clay
		FlightHostClay.createClayHost();
		__flightInputSource = cast Clay.app;
		__flightInputSourceResolved = true;
		#elseif (!lime_flight && lime)
		if (LimeApplication.current != null && LimeApplication.current.window != null)
		{
			FlightHostLime.createLimeHost(LimeApplication.current);
			__flightInputSource = cast LimeApplication.current.window;
			__flightInputSourceResolved = true;
		}
		#else
		__flightInputSourceResolved = true;
		#end

		return __flightInputSource;
	}
	#end

	#end

	@:noCompletion private static function __onGamepadAxisMove(gamepad:Int, axis:Int, value:Float):Void
	{
		var device = __getDevice(gamepad);
		if (!device.enabled) return;
		var control = device.__axis.get(axis);
		if (control == null)
		{
			control = new GameInputControl(device, "AXIS_" + axis, -1, 1);
			device.__axis.set(axis, control);
			device.__controls.push(control);
		}
		control.value = value;
		control.dispatchEvent(new Event(Event.CHANGE));
	}

	@:noCompletion private static function __onGamepadButton(gamepad:Int, button:Int, pressed:Bool):Void
	{
		var device = __getDevice(gamepad);
		if (!device.enabled) return;
		var control = device.__button.get(button);
		if (control == null)
		{
			control = new GameInputControl(device, "BUTTON_" + button, 0, 1);
			device.__button.set(button, control);
			device.__controls.push(control);
		}
		control.value = pressed ? 1 : 0;
		control.dispatchEvent(new Event(Event.CHANGE));
	}

	@:noCompletion private static function __onGamepadConnect(gamepad:Int, name:String):Void
	{
		var device = __getDevice(gamepad, name);
		if (__connected.exists(gamepad)) return;
		__connected.set(gamepad, true);
		for (instance in __instances)
		{
			instance.dispatchEvent(new GameInputEvent(GameInputEvent.DEVICE_ADDED, true, false, device));
		}
	}

	@:noCompletion private static function __onGamepadDisconnect(gamepad:Int):Void
	{
		var device = __devices.get(gamepad);
		if (device == null) return;
		__connected.remove(gamepad);
		__devices.remove(gamepad);
		__deviceList.remove(device);
		numDevices = __deviceList.length;
		for (instance in __instances)
		{
			instance.dispatchEvent(new GameInputEvent(GameInputEvent.DEVICE_REMOVED, true, false, device));
		}
	}

	#if (openfl_flight_desktop_gamepad || (js && flight_esm))
	@:noCompletion private static function __onHostGamepad(event:lime._internal.flight.GamepadHost.GamepadInputEvent):Void
	{
		switch (event)
		{
			case Connect(device): __onGamepadConnect(device.id, device.name);
			case Disconnect(id): __onGamepadDisconnect(id);
			case Axis(id, index, value): __onGamepadAxisMove(id, index, value);
			case Button(id, index, down): __onGamepadButton(id, index, down);
			case Reset: __clearNativeDevices();
			// Flash's GameInput has no motion sensors or touchpads; they are Lime's Gamepad events
			case Sensor(_, _, _, _, _) | Touchpad(_, _, _, _, _):
		}
	}

	@:noCompletion private static function __clearNativeDevices():Void
	{
		__deviceList.resize(0);
		__devices.clear();
		__connected.clear();
		numDevices = 0;
	}
	#end
}
#else
typedef GameInput = flash.ui.GameInput;
#end
