package lime.ui;

import lime._internal.flight.JoystickHost;
import lime._internal.flight.JoystickHost.JoystickInputEvent;
import lime.app.Event;
#if (js && html5)
import lime._internal.flight.BrowserGamepadInput;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class Joystick
{
	public static var devices = new Map<Int, Joystick>();
	public static var onConnect = new Event<Joystick->Void>();

	public var connected(default, null):Bool;
	public var guid(get, never):String;
	public var id(default, null):Int;
	public var name(get, never):String;
	public var numAxes(get, never):Int;
	public var numButtons(get, never):Int;
	public var numHats(get, never):Int;
	public var onAxisMove = new Event<Int->Float->Void>();
	public var onButtonDown = new Event<Int->Void>();
	public var onButtonUp = new Event<Int->Void>();
	public var onDisconnect = new Event<Void->Void>();
	public var onHatMove = new Event<Int->JoystickHatPosition->Void>();

	private static function __init__():Void
	{
		JoystickHost.events.subscribe(__onHostInput);
	}

	public function new(id:Int)
	{
		this.id = id;
		connected = true;
	}

	private static function __onHostInput(event:JoystickInputEvent):Void
	{
		switch (event)
		{
			case Connect(device):
				if (devices.exists(device.id) || JoystickHost.get(device.id) != device) return;
				final joystick = new Joystick(device.id);
				devices.set(device.id, joystick);
				onConnect.dispatch(joystick);
			case Disconnect(id):
				final joystick = devices.get(id);
				if (joystick == null) return;
				joystick.connected = false;
				devices.remove(id);
				joystick.onDisconnect.dispatch();
			case Axis(id, index, value):
				final joystick = devices.get(id);
				if (joystick != null) joystick.onAxisMove.dispatch(index, value);
			case Button(id, index, down):
				final joystick = devices.get(id);
				if (joystick != null) (down ? joystick.onButtonDown : joystick.onButtonUp).dispatch(index);
			case Hat(id, index, position):
				final joystick = devices.get(id);
				if (joystick != null) joystick.onHatMove.dispatch(index, position);
			case Reset:
				for (joystick in devices) joystick.connected = false;
				devices.clear();
		}
	}

	@:noCompletion private inline function get_guid():String
	{
		return JoystickHost.get(id)?.guid #if (js && html5) ?? BrowserGamepadInput.get(id)?.id #end;
	}

	@:noCompletion private inline function get_name():String
	{
		return JoystickHost.get(id)?.name #if (js && html5) ?? BrowserGamepadInput.get(id)?.id #end;
	}

	@:noCompletion private inline function get_numAxes():Int
	{
		return JoystickHost.get(id)?.axes #if (js && html5) ?? BrowserGamepadInput.get(id)?.axes.length #end ?? 0;
	}

	@:noCompletion private inline function get_numButtons():Int
	{
		return JoystickHost.get(id)?.buttons #if (js && html5) ?? BrowserGamepadInput.get(id)?.buttons.length #end ?? 0;
	}

	@:noCompletion private inline function get_numHats():Int return JoystickHost.get(id)?.hats ?? 0;
}
