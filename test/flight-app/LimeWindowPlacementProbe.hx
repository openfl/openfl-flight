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
		var resizeStep = 0;
		window.onMove.add((x, y) -> {
			if (x == 37 && y == 53) windowMoved = true;
		});
		window.focus();
		window.move(25, 42);
		window.x = 37;
		window.y = 53;
		if (window.x != 37 || window.y != 53) throw "Sequential position changes lost one axis.";

		app.onUpdate.add(_ -> {
			switch (resizeStep)
			{
				case 0 if (app.moved && windowMoved):
					if (window.x != 37 || window.y != 53) throw "The reported position differs from the move event.";
					window.borderless = true;
					window.resizable = false;
					if (!window.borderless || window.resizable) throw "The requested window style was not applied.";
					window.borderless = false;
					window.resizable = true;
					window.setMaxSize(230, 160);
					#if lime_window_reference
					window.setMinSize(100, 75);
					#else
					final nativeWindow = openfl.window.stage.nativeWindow;
					final maximum = @:privateAccess nativeWindow.maxSize;
					if (maximum.x != 230 || maximum.y != 160) throw "OpenFL did not observe the Lime size limit.";
					@:privateAccess nativeWindow.minSize = new openfl.geom.Point(100, 75);
					#end
					if (window.minWidth != 100 || window.minHeight != 75 || window.maxWidth != 230 || window.maxHeight != 160)
						throw "Window size limits disagree.";
					resizeStep++;
					window.resize(250, 170);
				case 1 if (window.width == 230 && window.height == 160):
					resizeStep++;
					window.resize(30, 40);
				case 2 if (window.width == 100 && window.height == 75):
					resizeStep++;
					Sys.println("PASS Lime native placement, styles, size limits and move callbacks");
					window.close();
				default:
			}
		});
		if (app.exec() != 0 || resizeStep != 3) throw "The window did not deliver the requested geometry changes.";
	}

	override public function onWindowMove(x:Float, y:Float):Void
	{
		if (x == 37 && y == 53) moved = true;
	}
}
