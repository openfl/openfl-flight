import openfl.desktop.NativeApplication;
import openfl.display.Application;
import openfl.events.Event;
import openfl.events.KeyboardEvent;

class NativeApplicationLifecycleProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final nativeApp = NativeApplication.nativeApplication;
		final window = app.createWindow(cast {
			title: "OpenFL application lifecycle",
			width: 128,
			height: 96,
			parameters: {},
			context: {hardware: false}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final nativeWindow = window.stage.nativeWindow;
		final events:Array<String> = [];
		var closed = false;
		var explicitExit = false;
		var closeRequests = 0;
		function record(label:String, active:Bool):Void
		{
			if (nativeWindow.active != active || nativeApp.activeWindow != (active ? nativeWindow : null))
				throw 'Unexpected active state in $label';
			events.push(label);
		}
		nativeWindow.addEventListener(Event.ACTIVATE, _ -> record("window activate", true));
		nativeApp.addEventListener(Event.ACTIVATE, _ -> {
			record("application activate", true);
			Sys.println(events.length == 2 ? "FOCUSED" : "REFOCUSED");
		});
		nativeApp.addEventListener(Event.DEACTIVATE, _ -> record("application deactivate", false));
		nativeWindow.addEventListener(Event.DEACTIVATE, _ -> {
			record("window deactivate", false);
			haxe.Timer.delay(() -> {
				nativeWindow.activate();
				record("focus requested", false);
				Sys.println("FOCUS_REQUESTED");
			}, 1);
		});
		nativeApp.addEventListener(Event.EXITING, event -> {
			event.preventDefault();
			throw "Explicit exit dispatched EXITING.";
		});
		nativeWindow.addEventListener(Event.CLOSING, event -> {
			event.preventDefault();
			if (explicitExit) throw "Explicit exit dispatched CLOSING.";
			closeRequests++;
		});
		nativeWindow.addEventListener(Event.CLOSE, _ -> closed = true);
		window.stage.addEventListener(KeyboardEvent.KEY_DOWN, _ -> {
			final sequence = events.join(", ");
			if (sequence != "window activate, application activate, application deactivate, window deactivate, focus requested, window activate, application activate")
				throw 'Unexpected lifecycle $sequence';
			Sys.println(sequence);
			window.close();
			if (closeRequests != 1 || nativeWindow.closed || closed) throw "The closing listener did not veto Window.close().";
			Sys.println("WINDOW_CLOSE_VETOED");
			explicitExit = true;
			nativeApp.exit(29);
		});
		if (nativeWindow.active || nativeApp.activeWindow != nativeWindow) throw "Unexpected startup active window.";
		Sys.println("READY");
		final status = app.exec();
		if (status != 29 || !closed || !nativeWindow.closed || nativeApp.openedWindows.length != 0 || app.window != null)
			throw "Explicit exit did not close the desktop window and return its exit code.";
		Sys.exit(status);
	}
}
