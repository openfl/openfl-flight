import lime.app.Application;
import lime.system.Orientation;
import lime.system.System;
import lime.ui.Window;

class LimeApplicationLifecycleProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final app = new LifecycleApplication();
		final expectedOrientation = #if (js && html5) System.getDisplay(0).orientation #else Orientation.UNKNOWN #end;
		if (app.deviceOrientation != expectedOrientation) throw "The application reported the wrong device orientation.";
		var deviceEvents = 0;
		app.onDeviceOrientationChange.add(value -> {
			if (value != Orientation.PORTRAIT_FLIPPED) throw "The device orientation event changed its payload.";
			deviceEvents++;
		});
		app.onDeviceOrientationChange.dispatch(Orientation.PORTRAIT_FLIPPED);
		if (deviceEvents != 1) throw "The application did not deliver the device orientation event.";
		var displays = new Array<String>();
		app.onDisplayOrientationChange.add((index, value) -> displays.push('$index:${(cast value : Int)}'));
		app.onDisplayOrientationChange.dispatch(2, Orientation.LANDSCAPE_FLIPPED);
		if (displays.join(",") != "2:2") throw "The display orientation event changed its payload.";
		displays.resize(0);

		final primary = app.createWindow({title: "Lifecycle primary", width: 96, height: 72, hidden: true});
		final secondary = app.createWindow({title: "Lifecycle secondary", width: 96, height: 72, hidden: true});
		if (primary == null || secondary == null || app.window != primary) throw "The application did not register both windows.";
		app.calls.resize(0);
		emit(secondary);
		if (app.calls.length != 0) throw "A secondary window called a primary-window handler.";
		emit(primary);
		checkCalls(app.calls);

		#if lime_flight
		primary.close();
		if (app.window != secondary) throw "The application did not promote the remaining window.";
		app.calls.resize(0);
		emit(primary);
		if (app.calls.length != 0) throw "A closed window retained the application listeners.";
		emit(secondary);
		checkCalls(app.calls);
		#if (sys && openfl_flight_desktop_display_orientation)
		if (Sys.getEnv("OPENFL_DISPLAY_ORIENTATION_FIXTURE") != null)
		{
			final deadline = Sys.time() + 3;
			app.onUpdate.add(_ -> {
				if (Sys.time() > deadline) throw 'SDL display orientation events did not arrive: $displays';
				if (displays.length == 0) return;
				if (displays.join(",") != "0:3,0:2") throw 'Unexpected SDL display orientation events: $displays';
				secondary.close();
			});
			if (app.exec() != 0 || app.windows.length != 0 || displays.length != 2 || deviceEvents != 1)
				throw "The orientation watcher did not deliver the SDL events and close with the last window.";
			Sys.println("PASS SDL display orientation after primary window close");
		}
		#end
		#end

		#if (js && html5)
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime primary window callbacks and device orientation");
		#end
	}

	static function emit(window:Window):Void
	{
		window.onActivate.dispatch();
		window.onEnter.dispatch();
		window.onTextEdit.dispatch("日本", 1, 1);
		window.onDropFile.dispatch("document.txt");
		window.onExpose.dispatch();
		window.onLeave.dispatch();
		window.onMinimize.dispatch();
		window.onRestore.dispatch();
		window.onDeactivate.dispatch();
	}

	static function checkCalls(calls:Array<String>):Void
	{
		final expected = "activate|enter|edit 日本 1 1|drop document.txt|expose|leave|minimize|restore|deactivate";
		if (calls.join("|") != expected) throw 'Unexpected application callback order or payload: $calls';
	}
}

private class LifecycleApplication extends Application
{
	public final calls:Array<String> = [];

	override public function onWindowActivate():Void calls.push("activate");
	override public function onWindowEnter():Void calls.push("enter");
	override public function onTextEdit(text:String, start:Int, length:Int):Void calls.push('edit $text $start $length');
	override public function onWindowDropFile(file:String):Void calls.push('drop $file');
	override public function onWindowExpose():Void calls.push("expose");
	override public function onWindowLeave():Void calls.push("leave");
	override public function onWindowMinimize():Void calls.push("minimize");
	override public function onWindowRestore():Void calls.push("restore");
	override public function onWindowDeactivate():Void calls.push("deactivate");
}
