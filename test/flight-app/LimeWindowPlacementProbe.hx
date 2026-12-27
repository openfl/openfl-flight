import lime.app.Application;
#if !lime_window_reference
import openfl.ui.MouseCursor as OpenFLMouseCursor;
#end

class LimeWindowPlacementProbe extends Application
{
	private var moved = false;

	static function main():Void
	{
		final app = new LimeWindowPlacementProbe();
		#if lime_window_reference
		final window = app.createWindow(cast {width: 200, height: 120, resizable: true});
		#else
		final openfl = new openfl.display.Application();
		openfl.createWindow(cast {
			width: 200, height: 120, resizable: true, storageRoot: Sys.args()[0],
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
		});
		final window = app.window;
		#end
		var windowMoved = false;
		var resizeStep = 0;
		#if (lime_window_reference || openfl_flight_desktop_window_controls)
		var mouseWarped = false;
		window.onMouseMove.add((x, y) -> {
			if (x == 23 && y == 31) mouseWarped = true;
		});
		final textBounds = new lime.math.Rectangle(3, 5, 12, 20);
		if (window.setTextInputRect(textBounds) != textBounds) throw "Lime did not return the text input bounds.";
		window.opacity = 0.625;
		if (Math.abs(window.opacity - 0.625) > 0.005) throw 'Window opacity was ${window.opacity}.';
		window.opacity = 1.5;
		if (window.opacity != 1) throw 'Window opacity above one read back as ${window.opacity}.';
		window.opacity = 1;
		#end
		window.onMove.add((x, y) -> {
			if (x == 37 && y == 53) windowMoved = true;
		});
		window.focus();
		#if (lime_window_reference || openfl_flight_desktop_window_mouse_lock)
		if (Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") != "winit")
		{
			window.mouseLock = true;
			if (!window.mouseLock) throw "The SDL window did not enter relative mouse mode.";
			window.mouseLock = false;
			if (window.mouseLock) throw "The SDL window did not leave relative mouse mode.";
		}
		#end
		window.cursor = CROSSHAIR;
		if (window.cursor != CROSSHAIR) throw "The desktop crosshair was not applied.";
		window.cursor = null;
		if (window.cursor != null) throw "The desktop cursor did not hide.";
		#if lime_window_reference
		window.cursor = TEXT;
		#else
		@:privateAccess openfl.window.__setSystemCursor(OpenFLMouseCursor.IBEAM);
		#end
		if (window.cursor != TEXT) throw "The desktop cursor did not switch to text.";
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
					#if (lime_window_reference || openfl_flight_desktop_window_controls)
					window.warpMouse(23, 31);
					#end
					resizeStep++;
				case 3 #if (lime_window_reference || openfl_flight_desktop_window_controls) if (mouseWarped) #end:
					resizeStep++;
					window.maximized = true;
					if (!window.maximized || window.minimized) throw "A maximize request did not update Lime placement.";
					#if !lime_window_reference
					if (!openfl.window.maximized || openfl.window.minimized) throw "OpenFL did not observe the Lime maximize.";
					#end
					window.minimized = true;
					if (window.maximized || !window.minimized) throw "A minimize request did not update Lime placement.";
					#if !lime_window_reference
					if (openfl.window.maximized || !openfl.window.minimized) throw "OpenFL did not observe the Lime minimize.";
					#end
					window.minimized = false;
					if (window.minimized || window.maximized) throw "A restore request left Lime minimized or maximized.";
					#if !lime_window_reference
					if (openfl.window.minimized || openfl.window.maximized) throw "OpenFL did not observe the Lime restore.";
					#end
					if (Sys.getEnv("LIME_WINDOW_ALERT_PROBE") == "1") window.alert("The native message box opened.", "Lime Window Alert Probe");
					Sys.println("PASS Lime native placement, styles, size limits and move callbacks");
					window.close();
				default:
			}
		});
		if (app.exec() != 0 || resizeStep != 4) throw "The window did not deliver the requested geometry changes.";
	}

	override public function onWindowMove(x:Float, y:Float):Void
	{
		if (x == 37 && y == 53) moved = true;
	}
}
