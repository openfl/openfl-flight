import lime.app.Application as LimeApplication;
import lime.ui.Gamepad;
import lime.ui.GamepadAxis;
import lime.ui.GamepadButton;
import openfl.display.Application;
import openfl.events.Event;
import openfl.events.GameInputEvent;
import openfl.ui.GameInput;

class SharedLimeGamepadDesktopProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final limeApp = new DesktopGamepadApplication();
		final direct:Array<String> = [];
		final controlFrames:Array<Int> = [];
		final subframe = Sys.getEnv("OPENFL_GAMEPAD_FIXTURE_SUBFRAME") != null;
		var frame = 0;
		Gamepad.onConnect.add(gamepad -> {
			if (Gamepad.devices.get(gamepad.id) != gamepad || !gamepad.connected) throw "The controller is missing from the inventory.";
			#if !harness_capture
			if (gamepad.guid == null || gamepad.guid.length != 32 || gamepad.name == null || gamepad.name == "")
				throw "The desktop controller did not expose its connection data.";
			#end
			direct.push("connect");
			gamepad.onAxisMove.add((axis, value) -> {
				direct.push('axis:${axis.toString()}:${Math.round(value * 100)}');
				controlFrames.push(frame);
			});
			gamepad.onButtonDown.add(button -> {
				direct.push('down:${button.toString()}');
				controlFrames.push(frame);
			});
			gamepad.onButtonUp.add(button -> {
				direct.push('up:${button.toString()}');
				controlFrames.push(frame);
			});
			gamepad.onDisconnect.add(() -> {
				if (gamepad.connected || Gamepad.devices.exists(gamepad.id)) throw "Disconnected controller is still in the inventory.";
				direct.push("disconnect");
			});
			#if !harness_capture
			gamepad.rumble(0.25, 0.75, 35);
			#end
		});
		#if !harness_capture
		final input = new GameInput();
		final openflEvents:Array<String> = [];
		input.addEventListener(GameInputEvent.DEVICE_ADDED, event -> {
			openflEvents.push("connect");
			event.device.enabled = true;
			final trigger = event.device.getControlAt(4);
			final button = event.device.getControlAt(6);
			trigger.addEventListener(Event.CHANGE, _ -> openflEvents.push('axis:TRIGGER_LEFT:${Math.round(trigger.value * 100)}'));
			button.addEventListener(Event.CHANGE, _ -> openflEvents.push(button.value == 1 ? "down:A" : "up:A"));
		});
		input.addEventListener(GameInputEvent.DEVICE_REMOVED, _ -> openflEvents.push("disconnect"));
		final failedAttach = Sys.getEnv("OPENFL_FLIGHT_TEST_GAMEPAD") == "fail";
		#end
		final app = new Application();
		final attributes:Dynamic = {width: 160, height: 100, title: "Shared desktop gamepad"};
		#if !harness_capture
		attributes.storageRoot = Sys.args()[0];
		attributes.flightBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		#end
		final window = app.createWindow(attributes);
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frame++;
			#if harness_capture
			// This Linux Lime binary lacks SDL virtual devices, so enter at its native callback.
			final backend = cast(@:privateAccess app.__backend, lime._internal.backend.native.NativeApplication);
			final info = @:privateAccess backend.gamepadEventInfo;
			info.id = 42;
			info.axis = 4;
			info.button = 0;
			switch (frame)
			{
				case 2:
					info.type = cast 3;
					@:privateAccess backend.handleGamepadEvent();
				case 6, 10:
					if (subframe && frame == 10) return;
					info.type = cast 0;
					info.axisValue = frame == 6 ? 0.5 : 0;
					@:privateAccess backend.handleGamepadEvent();
					info.type = cast(frame == 6 ? 1 : 2);
					@:privateAccess backend.handleGamepadEvent();
					if (subframe)
					{
						info.type = cast 0;
						info.axisValue = 0;
						@:privateAccess backend.handleGamepadEvent();
						info.type = cast 2;
						@:privateAccess backend.handleGamepadEvent();
					}
				case 14:
					info.type = cast 4;
					@:privateAccess backend.handleGamepadEvent();
				default:
			}
			#else
			if (failedAttach && frame == 8)
			{
				if (direct.length != 0 || openflEvents.length != 0 || GameInput.numDevices != 0) throw "Failed attach announced a controller.";
				Sys.println("PASS shared gamepad attach failure");
				haxe.Timer.delay(window.close, 0);
			}
			#end
			if (frame != 22) return;
			if (direct.join(",") != limeApp.events.join(",")) throw 'Gamepad and Application received different events: $direct and ${limeApp.events}.';
			#if !harness_capture
			if (direct.join(",") != openflEvents.join(",")) throw 'Gamepad and GameInput received different events: $direct and $openflEvents.';
			#end
			final expected = ["connect", "axis:TRIGGER_LEFT:50", "down:A", "axis:TRIGGER_LEFT:0", "up:A", "disconnect"];
			if (direct.join(",") != expected.join(",")) throw 'Unexpected virtual gamepad events: $direct.';
			if (subframe && Lambda.exists(controlFrames, published -> published != controlFrames[0]))
				throw 'The two SDL updates reached different host turns: $controlFrames.';
			Sys.println(haxe.Json.stringify(direct));
			haxe.Timer.delay(window.close, 0);
		});
		app.exec();
	}
}

private class DesktopGamepadApplication extends LimeApplication
{
	public final events:Array<String> = [];
	public override function onGamepadConnect(gamepad:Gamepad):Void events.push("connect");
	public override function onGamepadDisconnect(gamepad:Gamepad):Void events.push("disconnect");
	public override function onGamepadAxisMove(gamepad:Gamepad, axis:GamepadAxis, value:Float):Void events.push('axis:${axis.toString()}:${Math.round(value * 100)}');
	public override function onGamepadButtonDown(gamepad:Gamepad, button:GamepadButton):Void events.push('down:${button.toString()}');
	public override function onGamepadButtonUp(gamepad:Gamepad, button:GamepadButton):Void events.push('up:${button.toString()}');
}
