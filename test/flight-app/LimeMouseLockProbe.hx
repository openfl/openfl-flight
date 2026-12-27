import haxe.Json;
import lime.app.Application;

class LimeMouseLockProbe
{
	static function main():Void
	{
		#if stock_lime_mouse_lock
		harness.CaptureProvenance.requireReference();
		#end
		final app = new Application();
		#if borrow_openfl_window
		final openfl = new openfl.display.Application();
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		openfl.createWindow(cast {title: "Lime Mouse Lock Probe", x: 50, y: 50, width: 150, height: 90, flightBackend: backend});
		final window = app.window;
		if ((window.context.type == lime.graphics.RenderContextType.CUSTOM) != (backend == "winit"))
			throw 'The Lime window did not borrow the requested $backend host.';
		#else
		final window = app.createWindow(cast {title: "Lime Mouse Lock Probe", x: 50, y: 50, width: 150, height: 90});
		#end
		final absolute:Array<Array<Float>> = [];
		final relative:Array<Array<Float>> = [];
		var locked = false;
		window.onMouseMove.add((x, y) -> {
			if (locked) absolute.push([x, y]);
		});
		window.onMouseMoveRelative.add((x, y) -> {
			if (locked && (x != 0 || y != 0)) relative.push([x, y]);
		});

		// The focus mode moves focus to another client while locked and back again.
		final focusChange = Sys.getEnv("LIME_MOUSE_LOCK_FOCUS") == "1";
		var refocused = -1;
		var updates = 0;
		if (focusChange)
		{
			window.onFocusOut.add(() -> {
				if (!locked) return;
				if (!window.mouseLock) throw "The mouse lock request did not survive losing focus.";
				Sys.println("BLURRED");
				Sys.stdout().flush();
			});
			window.onFocusIn.add(() -> {
				if (!locked || refocused >= 0) return;
				if (!window.mouseLock) throw "The mouse lock request did not survive regaining focus.";
				refocused = updates;
				Sys.println("REFOCUSED");
				Sys.stdout().flush();
			});
		}
		final finish = () -> {
			locked = false;
			window.mouseLock = false;
			if (window.mouseLock) throw "The window did not release relative mouse mode.";
			// The grab returns with focus, so the clamped position continues from where it was.
			final expectedAbsolute = [[80, 30], [120, 30], [149, 30], [149, 30], [149, 30], [149, 30]];
			final expectedRelative = [for (_ in 0...6) [40, 0]];
			if (Json.stringify(absolute) != Json.stringify(expectedAbsolute)
				|| Json.stringify(relative) != Json.stringify(expectedRelative))
				throw 'Unexpected locked coordinates $absolute and relative motion $relative across a focus change';
			Sys.println("PASS native Lime relative mouse mode across a focus change");
			window.close();
		};
		app.onUpdate.add(_ -> {
			++updates;
			if (focusChange && refocused >= 0 && updates == refocused + 60)
			{
				finish();
				return;
			}
			switch (updates)
			{
				case 30:
					if (window.mouseLock) throw "The cursor started locked.";
					window.mouseLock = true;
					locked = window.mouseLock;
					if (!locked) throw "The window did not acquire relative mouse mode.";
					Sys.println("LOCKED");
					Sys.stdout().flush();
				case 90 if (!focusChange):
					locked = false;
					window.mouseLock = false;
					if (window.mouseLock) throw "The window did not release relative mouse mode.";
					final expectedAbsolute = [[80, 30], [120, 30], [149, 30], [149, 30], [149, 30], [149, 30]];
					final expectedRelative = [for (_ in 0...6) [40, 0]];
					if (Json.stringify(absolute) != Json.stringify(expectedAbsolute)
						|| Json.stringify(relative) != Json.stringify(expectedRelative))
						throw 'Unexpected locked coordinates $absolute and relative motion $relative';
					Sys.println("PASS native Lime relative mouse mode");
					window.close();
				default:
			}
		});
		Sys.println("READY Lime Mouse Lock Probe");
		Sys.stdout().flush();
		app.exec();
	}
}
