package lime._internal.backend.flight;

import flighthost.WindowHost;
import lime.app.Application;

@:noCompletion
class ApplicationBootstrap
{
	public static function bind(metadata:Map<String, String> #if html5, canvas:js.html.CanvasElement #end):Application
	{
		#if (js && html5 && flight_esm)
		final input = flighthost.WebInput.forCanvas(canvas);
		#elseif (openfl_flight_native_host && (hl || cpp))
		final input = flighthost.DesktopInput.current;
		#end
		#if ((js && html5 && flight_esm) || (openfl_flight_native_host && (hl || cpp)))
		if (input == null || input.window == null) throw new haxe.Exception("Create the Flight window before binding the Lime application.");
		final application = Application.current == null ? new Application() : Application.current;
		application.meta = metadata;
		application.bind(input.window);
		return application;
		#else
		throw new haxe.Exception("This target has no Flight window host.");
		#end
	}
}
