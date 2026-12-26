package lime._internal.flight;

typedef GamepadDevice =
{
	final id:Int;
	final name:String;
	final guid:String;
}

enum GamepadInputEvent
{
	Connect(device:GamepadDevice);
	Disconnect(id:Int);
	Axis(id:Int, index:Int, value:Float);
	Button(id:Int, index:Int, down:Bool);
	/** A motion sensor's readings, with the sensor as SDL and Lime number it (1 accelerometer, 2 gyroscope, ...) **/
	Sensor(id:Int, sensor:Int, x:Float, y:Float, z:Float);
	/** A touchpad finger, with `phase` 0 down, 1 moved and 2 up, and where it is from 0 to 1 across and down **/
	Touchpad(id:Int, phase:Int, finger:Int, x:Float, y:Float);
	Reset;
}

/** Shared inventory and events for controllers with a standard mapping. **/
@:noCompletion
@:allow(lime._internal.flight.DesktopGamepadInput)
@:allow(lime._internal.flight.BrowserGamepadInput)
class GamepadHost
{
	public static var events(get, never):HostSignal<GamepadInputEvent>;
	private static var signal:HostSignal<GamepadInputEvent>;
	private static final devices = new Map<Int, GamepadDevice>();

	private static function get_events():HostSignal<GamepadInputEvent>
	{
		if (signal == null) signal = new HostSignal();
		return signal;
	}

	public static function get(id:Int):GamepadDevice return devices.get(id);
	public static function snapshot():Array<GamepadDevice> return [for (device in devices) device];

	private static function connect(device:GamepadDevice):Void
	{
		devices.set(device.id, device);
		events.dispatch(Connect(device));
	}

	private static function disconnect(id:Int):Void
	{
		devices.remove(id);
		events.dispatch(Disconnect(id));
	}

	private static function reset():Void
	{
		devices.clear();
		events.dispatch(Reset);
	}
}
