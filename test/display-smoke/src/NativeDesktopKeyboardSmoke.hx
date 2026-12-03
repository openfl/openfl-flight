import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;

class NativeDesktopKeyboardSmoke
{
	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "sdl" ? FlightDesktopBackend.SDL : FlightDesktopBackend.WINIT;
		final host = new FlightDesktopHost("OpenFL keyboard smoke", 160, 100, true, Sys.args()[0], "keyboard-smoke", backend);
		final events:Array<String> = [];
		host.setKeyboardListener(event -> {
			switch (event)
			{
				case KeyDown(key) if (key.key.toLowerCase() == "a"):
					if (key.code != "KeyA" || key.repeat || key.control || key.shift) throw 'Unexpected key down $key';
					events.push("down");
				case KeyUp(key) if (key.key.toLowerCase() == "a"): events.push("up");
				case TextInput(text): events.push(text);
				default:
			}
		});
		final deadline = Sys.time() + 6;
		try
		{
			if (!host.pump()) throw "Native keyboard host failed to start.";
			Sys.println("OPENFL_NATIVE_KEYBOARD_READY");
			while (events.length < 3 && Sys.time() < deadline && host.pump()) Sys.sleep(0.01);
		}
		catch (error:Dynamic)
		{
			host.close();
			throw error;
		}
		host.setKeyboardListener(null);
		host.close();
		if (events.join(",") != "down,a,up") throw 'Unexpected $backend keyboard sequence $events';
		Sys.println('PASS native $backend keyboard events and committed text');
	}
}
