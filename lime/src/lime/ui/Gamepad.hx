package lime.ui;

import flighthost.GamepadHost;
import flighthost.GamepadHost.GamepadDevice;
import flighthost.GamepadHost.GamepadInputEvent;
import lime.app.Event;
#if openfl_flight_desktop_gamepad
import flighthost.DesktopGamepadInput;
#end
#if (js && html5)
import flighthost.BrowserGamepadInput;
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

	private static function __start():Void
	{
		for (device in GamepadHost.snapshot()) __connect(device);
		#if (js && html5)
		BrowserGamepadInput.start();
		#end
	}

	private static function __onHostInput(event:GamepadInputEvent):Void
	{
		switch (event)
		{
			case Connect(device): __connect(device);
			case Disconnect(id):
				final gamepad = devices.get(id);
				if (gamepad == null) return;
				gamepad.connected = false;
				devices.remove(id);
				gamepad.onDisconnect.dispatch();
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
			case Reset:
				for (gamepad in devices) gamepad.connected = false;
				devices.clear();
		}
	}

	private static function __connect(device:GamepadDevice):Void
	{
		if (devices.exists(device.id) || GamepadHost.get(device.id) != device) return;
		final gamepad = new Gamepad(device.id);
		devices.set(device.id, gamepad);
		onConnect.dispatch(gamepad);
	}

	@:noCompletion private inline function get_guid():String
	{
		return #if (js && html5) __jsGamepad?.id #else GamepadHost.get(id)?.guid #end;
	}

	@:noCompletion private inline function get_name():String
	{
		return #if (js && html5) __jsGamepad?.id #else GamepadHost.get(id)?.name #end;
	}
}
