import lime._internal.backend.flight.ApplicationBootstrap;
import lime.utils.BytePointer;

class SharedLimeBootstrapSmoke
{
	static function main():Void
	{
		final app = new openfl.display.Application();
		final attributes:Dynamic = {width: 64, height: 40};
		#if html5
		final canvas = js.Browser.document.createCanvasElement();
		js.Browser.document.body.appendChild(canvas);
		attributes.element = canvas;
		#else
		attributes.storageRoot = Sys.args()[0];
		attributes.flightBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		#end
		final window = app.createWindow(attributes);
		final metadata = ["company" => "Flight bootstrap probe"];
		final limeApp = ApplicationBootstrap.bind(metadata #if html5, canvas #end);
		final shared = limeApp.window;
		if (lime.app.Application.current != limeApp || shared.application != limeApp || limeApp.meta != metadata || shared.context != window.context)
			throw "The Lime facade did not bind the existing window and metadata.";
		if (shared.width != 64 || shared.height != 40) throw "The Lime facade returned different window dimensions.";
		if (ApplicationBootstrap.bind(metadata #if html5, canvas #end).window != shared || limeApp.windows.length != 1)
			throw "Binding the same host created a duplicate window.";

		var closeCount = 0;
		var exitCount = 0;
		shared.onClose.add(() -> closeCount++);
		limeApp.onExit.add(code -> {
			if (code != 0 || limeApp.window != null) throw "Lime onExit observed an active window or an unexpected code.";
			exitCount++;
		});

		final bytes = haxe.io.Bytes.ofHex("01030507");
		final pointer:BytePointer = bytes;
		final view:lime.utils.UInt8Array = pointer;
		if (pointer[1] != 3 || view[2] != 5) throw "BytePointer did not read its shared bytes.";

		shared.close();
		if (app.window != null || closeCount != 1 || exitCount != 1 || limeApp.windows.length != 0)
			throw "Closing the shared window did not reach both facades.";
		#if html5
		js.Browser.document.body.setAttribute("data-flight-app", "pass");
		#else
		Sys.println("PASS Lime application and window bound to the OpenFL Flight host.");
		#end
	}
}
