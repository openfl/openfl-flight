import lime.app.Application;

class LimeWindowPlacementProbe extends Application
{
	private var moved = false;

	static function main():Void
	{
		final app = new LimeWindowPlacementProbe();
		#if lime_window_reference
		final window = app.createWindow({width: 200, height: 120, resizable: true});
		#else
		final openfl = new openfl.display.Application();
		openfl.createWindow({
			width: 200, height: 120, resizable: true, storageRoot: Sys.args()[0],
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
		});
		final window = app.window;
		#end
		var windowMoved = false;
		window.onMove.add((x, y) -> {
			if (x == 37 && y == 53) windowMoved = true;
		});
		window.focus();
		window.move(25, 42);
		window.x = 37;
		window.y = 53;
		if (window.x != 37 || window.y != 53) throw "Sequential position changes lost one axis.";

		app.onUpdate.add(_ -> {
			if (!app.moved || !windowMoved) return;
			if (window.x != 37 || window.y != 53) throw "The reported position differs from the move event.";
			Sys.println("PASS Lime window position and application move callbacks");
			window.close();
		});
		if (app.exec() != 0 || !app.moved || !windowMoved) throw "The window move did not reach both Lime callbacks.";
	}

	override public function onWindowMove(x:Float, y:Float):Void
	{
		if (x == 37 && y == 53) moved = true;
	}
}
