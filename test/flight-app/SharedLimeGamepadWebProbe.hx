import js.Browser;
import lime.app.Application as LimeApplication;
import lime.ui.Gamepad;
import lime.ui.GamepadAxis;
import lime.ui.GamepadButton;
import openfl.display.Application;
import openfl.events.Event;
#if !harness_capture
import openfl.events.GameInputEvent;
import openfl.ui.GameInput;
#end

class SharedLimeGamepadWebProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final slots:Array<Dynamic> = [null, null];
		js.Syntax.code("Object.defineProperty(navigator, 'getGamepads', {configurable: true, value: {0}})", () -> slots);
		final rumble:Array<Dynamic> = [];
		final standard:Dynamic = {id: "Virtual standard controller", index: 0, mapping: "standard", connected: true, timestamp: 0,
			buttons: [for (_ in 0...17) {value: 0.0, pressed: false}], axes: [0.0, 0.0, 0.0, 0.0],
			vibrationActuator: {playEffect: (name, options) -> rumble.push([name, options.duration, options.strongMagnitude, options.weakMagnitude])}};
		final raw:Dynamic = {id: "Virtual unmapped controller", index: 1, mapping: "", connected: true, timestamp: 0,
			buttons: [], axes: []};
		final limeApp = new ProbeGamepadApplication();
		final direct:Array<String> = [];
		Gamepad.onConnect.add(gamepad -> {
			if (Gamepad.devices.get(gamepad.id) != gamepad || !gamepad.connected || gamepad.guid != standard.id || gamepad.name != standard.id)
				throw "The connected browser gamepad is missing identity.";
			direct.push('connect:${gamepad.id}');
			gamepad.onAxisMove.add((axis, value) -> direct.push('axis:${axis.toString()}:$value'));
			gamepad.onButtonDown.add(button -> direct.push('down:${button.toString()}'));
			gamepad.onButtonUp.add(button -> direct.push('up:${button.toString()}'));
			gamepad.onDisconnect.add(() -> {
				if (gamepad.connected || Gamepad.devices.exists(gamepad.id)) throw "Disconnected browser gamepad is still in the inventory.";
				direct.push('disconnect:${gamepad.id}');
			});
			gamepad.rumble(0.25, 0.75, 35);
		});
		#if !harness_capture
		final openfl = new GameInput();
		final openflEvents:Array<String> = [];
		openfl.addEventListener(GameInputEvent.DEVICE_ADDED, event -> {
			openflEvents.push('add:${event.device.name}');
			event.device.enabled = true;
			final button = event.device.getControlAt(6);
			button.addEventListener(Event.CHANGE, _ -> openflEvents.push('button:${button.value}'));
		});
		openfl.addEventListener(GameInputEvent.DEVICE_REMOVED, event -> openflEvents.push('remove:${event.device.name}'));
		#end
		final canvas = Browser.document.createCanvasElement();
		Browser.document.body.appendChild(canvas);
		final app = new Application();
		final window = app.createWindow({width: 160, height: 100, element: canvas});
		var frame = 0;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			switch (++frame)
			{
				case 1:
					slots[0] = standard;
					slots[1] = raw;
				case 5:
					standard.buttons[0] = {value: 1, pressed: true};
					standard.buttons[6] = {value: 0.35, pressed: false};
					standard.axes[0] = -0.5;
				case 9: standard.buttons[6] = {value: 0.65, pressed: true};
				case 13:
					standard.buttons[0] = {value: 0, pressed: false};
					standard.buttons[6] = {value: 0, pressed: false};
				case 17:
					standard.connected = false;
					raw.connected = false;
				case 21:
					final expected = ["connect:0", "down:A", "axis:TRIGGER_LEFT:0.35", "axis:LEFT_X:-0.5", "axis:TRIGGER_LEFT:0.65", "up:A",
						"axis:TRIGGER_LEFT:0", "disconnect:0"];
					if (direct.join(",") != expected.join(",") || limeApp.events.join(",") != direct.join(","))
						throw 'Unexpected Lime controller events: $direct and ${limeApp.events}.';
					if (haxe.Json.stringify(rumble) != '[["dual-rumble",35,0.25,0.75]]') throw 'Unexpected rumble request: $rumble.';
					#if !harness_capture
					final expectedOpenFL = ['add:${standard.id}', 'add:${raw.id}', "button:1", "button:0", 'remove:${standard.id}', 'remove:${raw.id}'];
					if (openflEvents.join(",") != expectedOpenFL.join(",")) throw 'Unexpected OpenFL controller events: $openflEvents.';
					#end
					Browser.document.body.dataset.sharedLimeGamepad = haxe.Json.stringify({events: direct, rumble: rumble});
				default:
			}
		});
		#if harness_capture
		app.exec();
		#end
	}
}

private class ProbeGamepadApplication extends LimeApplication
{
	public final events:Array<String> = [];
	public override function onGamepadConnect(gamepad:Gamepad):Void events.push('connect:${gamepad.id}');
	public override function onGamepadDisconnect(gamepad:Gamepad):Void events.push('disconnect:${gamepad.id}');
	public override function onGamepadAxisMove(gamepad:Gamepad, axis:GamepadAxis, value:Float):Void events.push('axis:${axis.toString()}:$value');
	public override function onGamepadButtonDown(gamepad:Gamepad, button:GamepadButton):Void events.push('down:${button.toString()}');
	public override function onGamepadButtonUp(gamepad:Gamepad, button:GamepadButton):Void events.push('up:${button.toString()}');
}
