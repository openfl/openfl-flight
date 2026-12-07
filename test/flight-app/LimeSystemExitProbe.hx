import lime.app.Application;
import lime.system.System;

class LimeSystemExitProbe
{
	static function main():Void
	{
		final app = new Application();
		#if (js && html5)
		final container = js.Browser.document.createDivElement();
		js.Browser.document.body.appendChild(container);
		final window = app.createWindow({element: container, width: 40, height: 30, context: {hardware: false}});
		#end

		final codes:Array<Int> = [];
		app.onExit.add(code -> {
			codes.push(code);
			if (code == 17) app.onExit.cancel();
			#if sys
			else if (code == 29 && codes.join(",") == "17,29") Sys.println("PASS Lime canceled one exit and propagated the next code");
			#end
		}, false, 10000);

		System.exit(17);
		if (codes.join(",") != "17") throw "Lime ignored a canceled exit.";

		#if (js && html5)
		if (app.window != window || container.firstElementChild == null) throw "A canceled exit closed the browser window.";
		System.exit(29);
		if (codes.join(",") != "17,29" || app.window != null || container.firstElementChild != null)
			throw "System.exit dispatched twice or left the browser window attached.";
		js.Browser.document.body.dataset.flightApp = "pass";
		#elseif sys
		System.exit(29);
		throw "Lime did not exit with the requested code.";
		#end
	}
}
