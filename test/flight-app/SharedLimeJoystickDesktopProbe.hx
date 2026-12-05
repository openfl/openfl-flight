import lime.app.Application as LimeApplication;
import lime.ui.Gamepad;
import lime.ui.Joystick;
import lime.ui.JoystickHatPosition;
import openfl.display.Application;
import openfl.events.Event;
import openfl.ui.GameInput;

class SharedLimeJoystickDesktopProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final limeApp = new RawJoystickApplication();
		final direct:Array<String> = [];
		Joystick.onConnect.add(joystick -> {
			if (Joystick.devices.get(joystick.id) != joystick || !joystick.connected || Gamepad.devices.exists(joystick.id))
				throw "Unmapped joystick was not added to the raw inventory independently.";
			#if !harness_capture
			if (joystick.name != "Lime Virtual Raw Joystick" || joystick.guid == null || joystick.guid.length != 32
				|| joystick.numAxes != 2 || joystick.numButtons != 3 || joystick.numHats != 1)
				throw "Wrong SDL joystick metadata.";
			#end
			direct.push("connect");
			joystick.onAxisMove.add((axis, value) -> direct.push('axis:$axis:$value'));
			joystick.onButtonDown.add(button -> direct.push('down:$button'));
			joystick.onButtonUp.add(button -> direct.push('up:$button'));
			joystick.onHatMove.add((hat, position) -> {
				if (!(position.up && position.right) && !position.center) throw "Wrong joystick hat flags.";
				direct.push('hat:$hat:${(position : Int)}');
			});
			joystick.onDisconnect.add(() -> {
				if (joystick.connected || Joystick.devices.exists(joystick.id)) throw "Disconnected joystick remained in the inventory.";
				direct.push("disconnect");
			});
		});
		Gamepad.onConnect.add(_ -> throw "The raw joystick was exposed as a standard Gamepad.");
		final app = new Application();
		final attributes:Dynamic = {width: 160, height: 100, title: "Lime raw joystick"};
		#if !harness_capture
		attributes.storageRoot = Sys.args()[0];
		attributes.flightBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final failedAttach = Sys.getEnv("OPENFL_FLIGHT_TEST_GAMEPAD") == "fail";
		#end
		final window = app.createWindow(attributes);
		var frame = 0;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			frame++;
			#if harness_capture
			// The stock Linux library has no SDL virtual joystick driver.
			final backend = cast(@:privateAccess app.__backend, lime._internal.backend.native.NativeApplication);
			final info = @:privateAccess backend.joystickEventInfo;
			info.id = 42;
			function dispatch(kind:Int, index:Int = 0, value:Int = 0, axis:Float = 0):Void
			{
				info.type = cast kind;
				info.index = index;
				info.eventValue = value;
				info.x = axis;
				@:privateAccess backend.handleJoystickEvent();
			}
			switch (frame)
			{
				case 2: dispatch(5);
				case 6:
					dispatch(0);
					dispatch(0, 0, 0, -0.5);
					dispatch(3, 2);
					dispatch(1, 0, 3);
					dispatch(0);
					dispatch(4, 2);
					dispatch(1);
				case 10: dispatch(6);
				default:
			}
			#else
			if (failedAttach && frame == 8)
			{
				if (direct.length != 0 || limeApp.events.length != 0) throw "Failed attach announced a joystick.";
				Sys.println("PASS raw joystick attach failure");
				haxe.Timer.delay(window.close, 0);
			}
			if (GameInput.numDevices != 0) throw "OpenFL classified the unmapped joystick as a GameInput device.";
			#end
			if (frame != 22) return;
			final expected = "connect,axis:0:0,axis:0:-0.5,down:2,hat:0:3,axis:0:0,up:2,hat:0:0,disconnect";
			if (direct.join(",") != expected || limeApp.events.join(",") != expected)
				throw 'Unexpected Joystick or Application events: $direct and ${limeApp.events}.';
			Sys.println(haxe.Json.stringify(direct));
			haxe.Timer.delay(window.close, 0);
		});
		app.exec();
	}
}

private class RawJoystickApplication extends LimeApplication
{
	public final events:Array<String> = [];
	public override function onJoystickConnect(joystick:Joystick):Void events.push("connect");
	public override function onJoystickDisconnect(joystick:Joystick):Void events.push("disconnect");
	public override function onJoystickAxisMove(joystick:Joystick, axis:Int, value:Float):Void events.push('axis:$axis:$value');
	public override function onJoystickButtonDown(joystick:Joystick, button:Int):Void events.push('down:$button');
	public override function onJoystickButtonUp(joystick:Joystick, button:Int):Void events.push('up:$button');
	public override function onJoystickHatMove(joystick:Joystick, hat:Int, position:JoystickHatPosition):Void events.push('hat:$hat:${(position : Int)}');
}
