import harness.scenarios.WholeTransformAssignmentScenario;
import openfl.display.Application;
import openfl.events.Event;

class WholeTransformAssignmentProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		#if interp
		Sys.println(haxe.Json.stringify(WholeTransformAssignmentScenario.run()));
		#else
		final app = new Application();
		final attributes:Dynamic = {width: 160, height: 100, title: "Whole Transform assignment"};
		#if js
		final canvas = js.Browser.document.createCanvasElement();
		js.Browser.document.body.appendChild(canvas);
		attributes.element = canvas;
		#elseif !harness_capture
		attributes.storageRoot = Sys.args()[0];
		attributes.flightBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		#end
		final window = app.createWindow(attributes);
		var ran = false;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (ran) return;
			ran = true;
			final result = haxe.Json.stringify(WholeTransformAssignmentScenario.run());
			#if js
			js.Browser.document.body.dataset.wholeTransformAssignment = result;
			#else
			Sys.println(result);
			haxe.Timer.delay(window.close, 0);
			#end
		});
		#if (!js || harness_capture)
		app.exec();
		#end
		#end
	}
}
