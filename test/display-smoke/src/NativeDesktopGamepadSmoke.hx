import lime._internal.flight.DesktopGamepadInput;
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;
import openfl.events.Event;
import openfl.events.GameInputEvent;
import openfl.ui.GameInput;
import openfl.ui.GameInputDevice;

class NativeDesktopGamepadSmoke
{
	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "sdl" ? FlightDesktopBackend.SDL : FlightDesktopBackend.WINIT;
		final mode = Sys.getEnv("OPENFL_FLIGHT_TEST_GAMEPAD");
		final host = new FlightDesktopHost("OpenFL Flight gamepad smoke", 160, 100, true, Sys.args()[0], "openfl-gamepad-smoke", backend);
		try
		{
			if (!GameInput.isSupported || !host.pump(true)) throw "Native gamepad host failed to start.";
			switch (mode)
			{
				case "virtual": checkVirtualGamepad(host);
				case "fail":
					if (GameInput.numDevices != 0 || DesktopGamepadInput.current != null)
						throw "The gamepad attach failure was not exercised.";
				default:
			}
		}
		catch (error:Dynamic)
		{
			host.close();
			throw error;
		}
		host.close();
		if (GameInput.numDevices != 0) throw "Desktop shutdown retained a connected gamepad.";
		Sys.println('PASS native $backend gamepad host (${mode ?? "startup"})');
	}

	static function checkVirtualGamepad(host:FlightDesktopHost):Void
	{
		final input = new GameInput();
		final name = "OpenFL Virtual Gamepad";
		final triggerValues:Array<Float> = [];
		final buttonValues:Array<Float> = [];
		var device:GameInputDevice = null;
		var removed = false;
		input.addEventListener(GameInputEvent.DEVICE_ADDED, event -> {
			if (event.device.name != name) return;
			if (device != null || event.device.id == name || event.device.numControls != 21)
				throw "Unexpected virtual gamepad device.";
			device = event.device;
			device.enabled = true;
			final trigger = device.getControlAt(4);
			final south = device.getControlAt(6);
			trigger.addEventListener(Event.CHANGE, _ -> triggerValues.push(trigger.value));
			south.addEventListener(Event.CHANGE, _ -> buttonValues.push(south.value));
		});
		input.addEventListener(GameInputEvent.DEVICE_REMOVED, event -> {
			if (device != null && event.device == device) removed = true;
		});

		final deadline = Sys.time() + 5;
		while (!removed && Sys.time() < deadline && host.pump(true)) Sys.sleep(0.01);
		if (!removed || triggerValues.length != 2 || Math.abs(triggerValues[0] - 0.5) > 0.001 || triggerValues[1] != 0
			|| buttonValues.join(",") != "1,0")
			throw 'Unexpected virtual gamepad lifecycle, trigger values $triggerValues, button values $buttonValues';
	}
}
