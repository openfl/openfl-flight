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
		final window = app.createWindow({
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
		final expected = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "winit" ? "custom" : "opengl";
		final context:String = stage.window.context.type;
		if (context != expected) throw 'Unexpected render context $context for $expected';
		#end
		var deactivations = 0;
		stage.addEventListener(Event.DEACTIVATE, _ -> {
			deactivations++;
			if (stage.window != null) throw "Stage still exposes its window after it closed.";
		});
		window.close();
		window.close();
		if (deactivations != 1 || window.stage != null) throw 'Expected one close deactivation, got $deactivations';
		Sys.println("PASS desktop Window.close deactivated Stage once.");
	}
}
