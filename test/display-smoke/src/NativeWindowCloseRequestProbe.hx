import openfl.desktop.NativeApplication;
import openfl.display.Application;
import openfl.events.Event;

class NativeWindowCloseRequestProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final nativeApp = NativeApplication.nativeApplication;
		final window = app.createWindow(cast {
			title: "OpenFL close request",
			width: 128,
			height: 96,
			parameters: {},
			context: {hardware: false}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final stage = window.stage;
		final nativeWindow = stage.nativeWindow;
		var requests = 0;
		var framesAfterVeto = 0;
		var renderedAfterVeto = false;
		var closed = false;
		var exiting = false;

		nativeWindow.addEventListener(Event.CLOSING, event -> {
			if (nativeWindow.closed || event.target != nativeWindow || event.bubbles || !event.cancelable || app.window != window)
				throw "Unexpected close request.";
			switch (++requests)
			{
				case 1:
					event.preventDefault();
					Sys.println("CLOSE_VETOED");
				case 2:
					if (!renderedAfterVeto) throw "The native window stopped running after a veto.";
					Sys.println("CLOSE_ACCEPTED");
				default: throw "Unexpected additional close request.";
			}
		});
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (requests != 1 || renderedAfterVeto) return;
			if (closed || window.stage != stage || nativeWindow.closed || nativeApp.openedWindows[0] != nativeWindow)
				throw "The vetoed window was removed.";
			if (++framesAfterVeto < 2) return;
			renderedAfterVeto = true;
			Sys.println("VETO_FRAME");
		});
		nativeWindow.addEventListener(Event.CLOSE, _ -> {
			if (requests != 2 || closed || !nativeWindow.closed || nativeApp.openedWindows.length != 0) throw "Unexpected final window close.";
			closed = true;
			Sys.println("WINDOW_CLOSED");
		});
		nativeApp.addEventListener(Event.EXITING, _ -> {
			if (!closed || exiting) throw "Unexpected application exit.";
			exiting = true;
			Sys.println("EXITING");
		});
		Sys.println("READY");
		if (app.exec() != 0 || !exiting) throw "The accepted close request did not exit.";
	}
}
