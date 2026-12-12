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
		openfl.createWindow({title: "Lime Mouse Lock Probe", x: 50, y: 50, width: 150, height: 90, flightBackend: backend});
		final window = app.window;
		if ((window.context.type == lime.graphics.RenderContextType.CUSTOM) != (backend == "winit"))
			throw 'The Lime window did not borrow the requested $backend host.';
		#else
		final window = app.createWindow({title: "Lime Mouse Lock Probe", x: 50, y: 50, width: 150, height: 90});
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

		var updates = 0;
		app.onUpdate.add(_ -> {
			switch (++updates)
			{
				case 30:
					if (window.mouseLock) throw "The cursor started locked.";
					window.mouseLock = true;
					locked = window.mouseLock;
					if (!locked) throw "The window did not acquire relative mouse mode.";
					Sys.println("LOCKED");
					Sys.stdout().flush();
				case 90:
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
