import openfl.desktop.NativeApplication;
import openfl.display.Application;
import openfl.events.Event;

class NativeStageCloseSmoke
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		NativeApplication.nativeApplication.autoExit = false;
		final window = app.createWindow(cast {
			width: 64,
			height: 64,
			parameters: {},
			context: {hardware: false}
			#if openfl_flight_native_host
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final stage = window.stage;
		#if openfl_flight_native_host
		final context:String = stage.window.context.type;
		if (context != "cairo") throw 'Expected the requested Cairo context, got $context';
		final host = @:privateAccess window.__sharedWindow;
		final transitions = [];
		host.events.updateFocus(true);
		host.events.subscribeFocus(focused -> transitions.push(focused ? "focus" : "blur"));
		host.events.subscribeClose(() -> transitions.push("close"));
		#end
		var deactivations = 0;
		stage.addEventListener(Event.DEACTIVATE, _ -> {
			deactivations++;
			if (stage.window != null) throw "Stage still exposes its window after it closed.";
		});
		window.close();
		window.close();
		if (deactivations != 1 || window.stage != null) throw 'Expected one close deactivation, got $deactivations';
		#if openfl_flight_native_host
		if (transitions.join(",") != "blur,close") throw 'Unexpected shared window close transitions $transitions';
		#end
		Sys.println("PASS desktop Window.close deactivated Stage once.");
	}
}
