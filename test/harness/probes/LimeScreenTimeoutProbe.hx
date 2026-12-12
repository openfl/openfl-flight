import lime.app.Application;
import lime.system.System;

class LimeScreenTimeoutProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		System.allowScreenTimeout = false;
		if (!System.allowScreenTimeout) throw "Screen timeout was disabled before the application initialized video.";
		final app = new Application();
		#if ((hl || cpp) && (lime_cffi || openfl_flight_desktop_screen_timeout))
		if (System.allowScreenTimeout) throw "The native application did not use SDL's initial screen timeout setting.";
		System.allowScreenTimeout = true;
		if (!System.allowScreenTimeout) throw "Could not enable the screen saver before opening a window.";
		final first = app.createWindow({title: "Primary screen timeout probe", width: 96, height: 72, hidden: true});
		final second = app.createWindow({title: "Secondary screen timeout probe", width: 96, height: 72, hidden: true});
		if (!System.allowScreenTimeout) throw "Opening a window reset the application's screen timeout setting.";
		System.allowScreenTimeout = false;
		if (System.allowScreenTimeout) throw "Could not disable the screen saver for an open window.";
		first.close();
		if (System.allowScreenTimeout) throw "Closing the primary window reset the screen timeout setting.";
		System.allowScreenTimeout = true;
		if (!System.allowScreenTimeout) throw "The remaining window lost access to the screen saver setting.";
		#if lime_flight
		System.allowScreenTimeout = false;
		second.close();
		if (!System.allowScreenTimeout) throw "Closing the application left video initialized for the screen timeout setting.";
		#else
		// The reference can exit the process when its final window closes.
		Sys.println("PASS Lime screen timeout setting and application lifecycle");
		second.close();
		return;
		#end
		#else
		System.allowScreenTimeout = false;
		if (!System.allowScreenTimeout) throw "The disabled video backend changed the screen timeout setting.";
		#end
		#if (js && html5)
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime screen timeout setting and application lifecycle");
		#end
	}
}
