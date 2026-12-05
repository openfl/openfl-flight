package flighthost;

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
	Reset;
}

/** Shared inventory and events for controllers with a standard mapping. **/
@:noCompletion
@:allow(flighthost.DesktopGamepadInput)
@:allow(flighthost.BrowserGamepadInput)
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
