package lime._internal.flight;

#if js
import lime._internal.flight.GamepadHost.GamepadDevice;
import lime._internal.flight.GamepadHost.GamepadInputEvent;
import lime._internal.flight.JoystickHost.JoystickDevice;
import lime._internal.flight.JoystickHost.JoystickInputEvent;
import js.Browser;
import js.html.Gamepad;

private typedef BrowserGamepadState =
{
	var gamepad:Gamepad;
	final device:JoystickDevice;
	final standard:Bool;
	final axes:Array<Float>;
	final values:Array<Float>;
	final pressed:Array<Bool>;
}

private enum BrowserLimeControllerEvent
{
	Standard(event:GamepadInputEvent);
	RawJoystick(event:JoystickInputEvent);
}

/** Polls the browser once and presents raw and standard-mapped controller events. **/
@:noCompletion
class BrowserGamepadInput
{
	public static final events = new HostSignal<GamepadInputEvent>();
	private static final devices = new Map<Int, BrowserGamepadState>();
	private static final standardButtons = [0, 1, 2, 3, 9, 10, -1, -1, 4, 6, 7, 8, 11, 12, 13, 14, 5];
	private static var started = false;

	public static function start():Void
	{
		if (started || !Browser.supported || !Reflect.isFunction(getDeviceReader())) return;
		started = true;
		frame(0);
	}

	public static function get(id:Int):Gamepad
	{
		final state = devices.get(id);
		if (state != null) return state.gamepad;
		final gamepads = readGamepads();
		return gamepads == null ? null : gamepads[id];
	}

	public static function snapshot():Array<GamepadDevice> return [for (state in devices) state.device];

	public static function rumble(gamepad:Gamepad, low:Float, high:Float, duration:Int):Void
	{
		if (gamepad == null) return;
		final actuators:Array<Dynamic> = Reflect.field(gamepad, "hapticActuators");
		final actuator:Dynamic = Reflect.field(gamepad, "vibrationActuator") ?? (actuators == null ? null : actuators[0]);
		if (actuator == null) return;
		if (Reflect.isFunction(Reflect.field(actuator, "playEffect")))
			actuator.playEffect("dual-rumble", {duration: duration, strongMagnitude: low, weakMagnitude: high});
		else if (Reflect.isFunction(Reflect.field(actuator, "pulse"))) actuator.pulse(low, duration);
	}

	private static function readGamepads():Array<Gamepad>
	{
		final reader = getDeviceReader();
		return try Reflect.callMethod(Browser.navigator, reader, []) catch (_:Dynamic) null;
	}

	private static function getDeviceReader():Dynamic
		return Reflect.field(Browser.navigator, "getGamepads") ?? Reflect.field(Browser.navigator, "webkitGetGamepads");

	private static function frame(_:Float):Void
	{
		Browser.window.requestAnimationFrame(frame);
		final gamepads = readGamepads();
		if (gamepads == null) return;
		final raw:Array<GamepadInputEvent> = [];
		final lime:Array<BrowserLimeControllerEvent> = [];
		for (id in devices.keys())
		{
			final state = devices.get(id);
			final gamepad = gamepads[id];
			if (gamepad != null && gamepad.connected && gamepad.id == state.device.name && isStandard(gamepad) == state.standard) continue;
			devices.remove(id);
			raw.push(Disconnect(id));
			lime.push(RawJoystick(Disconnect(id)));
			if (state.standard) lime.push(Standard(Disconnect(id)));
		}
		for (gamepad in gamepads)
		{
			if (gamepad == null || !gamepad.connected) continue;
			final id = gamepad.index;
			final state = devices.get(id);
			if (state == null)
			{
				final device:JoystickDevice = {id: id, name: gamepad.id, guid: gamepad.id, axes: gamepad.axes.length,
					buttons: gamepad.buttons.length, hats: 0};
				final mapped = isStandard(gamepad);
				devices.set(id, {gamepad: gamepad, device: device, standard: mapped, axes: gamepad.axes.copy(),
					values: [for (button in gamepad.buttons) button.value], pressed: [for (button in gamepad.buttons) button.pressed]});
				raw.push(Connect(device));
				lime.push(RawJoystick(Connect(device)));
				if (mapped) lime.push(Standard(Connect(device)));
			}
			else update(state, gamepad, raw, lime);
		}
		publish(raw, lime);
	}

	private static function isStandard(gamepad:Gamepad):Bool return cast(gamepad.mapping, String) == "standard";

	private static function update(state:BrowserGamepadState, gamepad:Gamepad, raw:Array<GamepadInputEvent>, lime:Array<BrowserLimeControllerEvent>):Void
	{
		state.gamepad = gamepad;
		final id = gamepad.index;
		final buttons:Array<GamepadInputEvent> = [];
		for (index in 0...gamepad.buttons.length)
		{
			final button = gamepad.buttons[index];
			if ((state.pressed[index] ?? false) != button.pressed) buttons.push(Button(id, index, button.pressed));
			state.pressed[index] = button.pressed;
			if (button.value != state.values[index])
			{
				if (index == 6 || index == 7)
				{
					lime.push(RawJoystick(Axis(id, gamepad.axes.length + index - 6, button.value)));
					if (state.standard) lime.push(Standard(Axis(id, index - 2, button.value)));
				}
				else
				{
					final down = button.value > 0;
					lime.push(RawJoystick(Button(id, index, down)));
					if (state.standard && index < standardButtons.length) lime.push(Standard(Button(id, standardButtons[index], down)));
				}
			}
			state.values[index] = button.value;
		}
		for (index in 0...gamepad.axes.length)
		{
			final value = gamepad.axes[index];
			if (value == state.axes[index]) continue;
			state.axes[index] = value;
			final event = GamepadInputEvent.Axis(id, index, value);
			raw.push(event);
			lime.push(RawJoystick(Axis(id, index, value)));
			if (state.standard) lime.push(Standard(event));
		}
		for (button in buttons) raw.push(button);
	}

	private static function publish(raw:Array<GamepadInputEvent>, lime:Array<BrowserLimeControllerEvent>):Void
	{
		var failure:haxe.Exception = null;
		for (event in raw)
		{
			try events.dispatch(event) catch (error:haxe.Exception) if (failure == null) failure = error;
		}
		for (event in lime)
		{
			try
			{
				switch (event)
				{
					case RawJoystick(input): JoystickHost.publish(input);
					case Standard(Connect(device)): GamepadHost.connect(device);
					case Standard(Disconnect(id)): GamepadHost.disconnect(id);
					case Standard(input): GamepadHost.events.dispatch(input);
				}
			}
			catch (error:haxe.Exception) if (failure == null) failure = error;
		}
		if (failure != null) throw failure;
	}
}
#end
