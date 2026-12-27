import openfl.desktop.NativeApplication;
import openfl.display.Application;
import openfl.display.Window;
import openfl.events.Event;

class NativeApplicationAutoExitProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final mode = Sys.args()[0];
		final status = switch (mode)
		{
			case "automatic": 0;
			case "veto": 31;
			case "disabled": 32;
			case "replacement": 33;
			default: throw 'Unknown auto-exit probe mode $mode';
		};
		final veto = mode == "veto" || mode == "replacement";
		final app = new Application();
		final nativeApp = NativeApplication.nativeApplication;
		if (!nativeApp.autoExit) throw "Expected autoExit to start enabled.";
		final window = openWindow(app);
		final nativeWindow = window.stage.nativeWindow;
		var closed = false;
		var exiting = false;
		var continued = false;
		function continueAfterClose():Void
		{
			if (app.window != null || exiting != veto) throw "Unexpected application state after the last window closed.";
			continued = true;
			Sys.println("WINDOWLESS_TIMER");
			if (mode == "replacement")
			{
				final replacement = openWindow(app);
				final windows = nativeApp.openedWindows;
				if (app.window != replacement || windows.length != 1 || windows[0] != replacement.stage.nativeWindow || !nativeWindow.closed)
					throw "Unexpected replacement window registration.";
				var frames = 0;
				replacement.stage.addEventListener(Event.ENTER_FRAME, _ -> {
					if (++frames != 2) return;
					Sys.println("REPLACEMENT_FRAME");
					nativeApp.exit(status);
				});
			}
			else
			{
				nativeApp.exit(status);
			}
		}
		nativeWindow.addEventListener(Event.CLOSE, _ -> {
			if (closed || !nativeWindow.closed || nativeApp.openedWindows.length != 0) throw "Expected one close after window removal.";
			closed = true;
			if (mode == "disabled") nativeApp.autoExit = false;
			Sys.println("WINDOW_CLOSED");
			if (mode != "automatic") haxe.Timer.delay(continueAfterClose, 50);
		});
		nativeApp.addEventListener(Event.EXITING, event -> {
			if (!closed || app.window != null || exiting || mode == "disabled" || event.target != nativeApp || event.bubbles || !event.cancelable)
				throw "Unexpected automatic exit event.";
			exiting = true;
			Sys.println("EXITING");
			if (veto) event.preventDefault();
		});
		haxe.Timer.delay(nativeWindow.close, 20);
		final actual = app.exec();
		if (actual != status || !closed || exiting != (mode != "disabled") || continued != (mode != "automatic"))
			throw 'Unexpected return from Application.exec() in $mode (status $actual)';
		Sys.exit(actual);
	}

	static function openWindow(app:Application):Window
	{
		return app.createWindow(cast {
			title: "OpenFL automatic exit",
			width: 128,
			height: 96,
			parameters: {},
			context: {hardware: false}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[1], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
	}
}
