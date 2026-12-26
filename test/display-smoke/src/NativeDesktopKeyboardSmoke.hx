import lime._internal.flight.DesktopInput;
import openfl.display._internal.FlightDesktopHost;
import openfl.display._internal.FlightDesktopHost.FlightDesktopBackend;

class NativeDesktopKeyboardSmoke
{
	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "sdl" ? FlightDesktopBackend.SDL : FlightDesktopBackend.WINIT;
		final host = new FlightDesktopHost("OpenFL keyboard smoke", 160, 100, true, Sys.args()[0], "keyboard-smoke", backend);
		final events:Array<String> = [];
		final otherEvents:Array<String> = [];
		final focus:Array<Bool> = [];
		final otherFocus:Array<Bool> = [];
		final releaseFocus = host.input.events.subscribeFocus(value -> focus.push(value));
		DesktopInput.current.events.subscribeFocus(value -> otherFocus.push(value));
		var releaseKeyboard:Void->Void = null;
		releaseKeyboard = DesktopInput.current.subscribeKeyboard(event -> {
			switch (event)
			{
				case KeyDown(key) if (key.key.toLowerCase() == "a"):
					otherEvents.push("down");
					releaseKeyboard();
				case KeyUp(_) | TextInput(_): throw "A released listener received another keyboard event.";
				default:
			}
		});
		host.input.subscribeKeyboard(event -> {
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
			if (!host.pump(true)) throw "Native keyboard host failed to start.";
			Sys.println("OPENFL_NATIVE_KEYBOARD_READY");
			while ((events.length < 3 || focus.length == 0) && Sys.time() < deadline && host.pump(true)) Sys.sleep(0.01);
			releaseFocus();
			Sys.println("OPENFL_NATIVE_KEYBOARD_FOCUSED");
			while (otherFocus.length < 2 && Sys.time() < deadline && host.pump(true)) Sys.sleep(0.01);
			Sys.println("OPENFL_NATIVE_KEYBOARD_BLURRED");
			while (otherFocus.length < 3 && Sys.time() < deadline && host.pump(true)) Sys.sleep(0.01);
		}
		catch (error:Dynamic)
		{
			host.close();
			throw error;
		}
		host.close();
		if (events.join(",") != "down,a,up") throw 'Unexpected $backend keyboard sequence $events';
		if (otherEvents.join(",") != "down") throw 'Unexpected independent $backend keyboard sequence $otherEvents';
		if (focus.join(",") != "true" || otherFocus.join(",") != "true,false,true,false") throw 'Unexpected $backend focus changes $focus and $otherFocus';
		Sys.println('PASS native $backend shared keyboard, committed text and focus events');
	}
}
