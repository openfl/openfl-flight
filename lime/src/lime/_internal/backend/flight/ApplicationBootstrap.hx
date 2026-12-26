package lime._internal.backend.flight;

import lime._internal.flight.WindowHost;
import lime.app.Application;

@:noCompletion
class ApplicationBootstrap
{
	public static function bind(metadata:Map<String, String> #if html5, canvas:js.html.CanvasElement #end):Application
	{
		#if (js && html5 && flight_esm)
		final input = lime._internal.flight.WebInput.forCanvas(canvas);
		#elseif (openfl_flight_native_host && (hl || cpp))
		final input = lime._internal.flight.DesktopInput.current;
		#end
		#if ((js && html5 && flight_esm) || (openfl_flight_native_host && (hl || cpp)))
		if (input == null || input.window == null) throw new haxe.Exception("Create the Flight window before binding the Lime application.");
		return Application.bindHost(input.window, metadata);
		#else
		throw new haxe.Exception("This target has no Flight window host.");
		#end
	}
}
