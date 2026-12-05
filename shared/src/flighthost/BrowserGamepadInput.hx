package flighthost;

#if js
import flighthost.GamepadHost.GamepadDevice;
import flighthost.GamepadHost.GamepadInputEvent;
import js.Browser;
import js.html.Gamepad;

private typedef BrowserGamepadState =
{
	var gamepad:Gamepad;
	final device:GamepadDevice;
	final standard:Bool;
	final axes:Array<Float>;
	final values:Array<Float>;
	final pressed:Array<Bool>;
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
		if (started || !Browser.supported || !Reflect.isFunction(Reflect.field(Browser.navigator, "getGamepads"))) return;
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
		return try Browser.navigator.getGamepads() catch (_:Dynamic) null;
	}

	private static function frame(_:Float):Void
	{
		Browser.window.requestAnimationFrame(frame);
		final gamepads = readGamepads();
		if (gamepads == null) return;
		final raw:Array<GamepadInputEvent> = [];
		final standard:Array<GamepadInputEvent> = [];
		for (id in devices.keys())
		{
			final state = devices.get(id);
			final gamepad = gamepads[id];
			if (gamepad != null && gamepad.connected && gamepad.id == state.device.name && isStandard(gamepad) == state.standard) continue;
			devices.remove(id);
			raw.push(Disconnect(id));
			if (state.standard) standard.push(Disconnect(id));
		}
		for (gamepad in gamepads)
		{
			if (gamepad == null || !gamepad.connected) continue;
			final id = gamepad.index;
			final state = devices.get(id);
			if (state == null)
			{
				final device:GamepadDevice = {id: id, name: gamepad.id, guid: gamepad.id};
				final mapped = isStandard(gamepad);
				devices.set(id, {gamepad: gamepad, device: device, standard: mapped, axes: gamepad.axes.copy(),
					values: [for (button in gamepad.buttons) button.value], pressed: [for (button in gamepad.buttons) button.pressed]});
				raw.push(Connect(device));
				if (mapped) standard.push(Connect(device));
			}
			else update(state, gamepad, raw, standard);
		}
		publish(raw, standard);
	}

	private static function isStandard(gamepad:Gamepad):Bool return cast(gamepad.mapping, String) == "standard";

	private static function update(state:BrowserGamepadState, gamepad:Gamepad, raw:Array<GamepadInputEvent>, standard:Array<GamepadInputEvent>):Void
	{
		state.gamepad = gamepad;
		final id = gamepad.index;
		final buttons:Array<GamepadInputEvent> = [];
		for (index in 0...gamepad.buttons.length)
		{
			final button = gamepad.buttons[index];
			if ((state.pressed[index] ?? false) != button.pressed) buttons.push(Button(id, index, button.pressed));
			state.pressed[index] = button.pressed;
			if (state.standard && button.value != state.values[index])
			{
				if (index == 6 || index == 7) standard.push(Axis(id, index - 2, button.value));
				else if (index < standardButtons.length) standard.push(Button(id, standardButtons[index], button.value > 0));
			}
			state.values[index] = button.value;
		}
		for (index in 0...gamepad.axes.length)
		{
			final value = gamepad.axes[index];
			if (value == state.axes[index]) continue;
			state.axes[index] = value;
			final event = Axis(id, index, value);
			raw.push(event);
			if (state.standard) standard.push(event);
		}
		for (button in buttons) raw.push(button);
	}

	private static function publish(raw:Array<GamepadInputEvent>, standard:Array<GamepadInputEvent>):Void
	{
		var failure:haxe.Exception = null;
		for (event in raw)
		{
			try events.dispatch(event) catch (error:haxe.Exception) if (failure == null) failure = error;
		}
		for (event in standard)
		{
			try
			{
				switch (event)
				{
					case Connect(device): GamepadHost.connect(device);
					case Disconnect(id): GamepadHost.disconnect(id);
					default: GamepadHost.events.dispatch(event);
				}
			}
			catch (error:haxe.Exception) if (failure == null) failure = error;
		}
		if (failure != null) throw failure;
	}
}
#end
