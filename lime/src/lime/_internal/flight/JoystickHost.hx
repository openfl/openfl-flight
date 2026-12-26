package lime._internal.flight;

import lime._internal.flight.GamepadHost.GamepadDevice;

typedef JoystickDevice =
{
	> GamepadDevice,
	final axes:Int;
	final buttons:Int;
	final hats:Int;
}

enum JoystickInputEvent
{
	Connect(device:JoystickDevice);
	Disconnect(id:Int);
	Axis(id:Int, index:Int, value:Float);
	Button(id:Int, index:Int, down:Bool);
	Hat(id:Int, index:Int, position:Int);
	Reset;
}

/** Raw controller inventory and events, independent of the standard gamepad mapping. **/
@:noCompletion
@:allow(lime._internal.flight.BrowserGamepadInput)
@:allow(lime._internal.flight.DesktopGamepadInput)
class JoystickHost
{
	public static var events(get, never):HostSignal<JoystickInputEvent>;
	private static var signal:HostSignal<JoystickInputEvent>;
	private static final devices = new Map<Int, JoystickDevice>();

	private static function get_events():HostSignal<JoystickInputEvent>
	{
		if (signal == null) signal = new HostSignal();
		return signal;
	}

	public static function get(id:Int):JoystickDevice return devices.get(id);

	private static function publish(event:JoystickInputEvent):Void
	{
		switch (event)
		{
			case Connect(device): devices.set(device.id, device);
			case Disconnect(id): devices.remove(id);
			case Reset: devices.clear();
			default:
		}
		if (signal != null) signal.dispatch(event);
	}
}
