import lime.app.Application;

class LimeX11WindowNotificationsProbe
{
	static function main():Void
	{
		#if stock_x11_notifications
		harness.CaptureProvenance.requireReference();
		#end
		final app = new Application();
		final attributes = {title: "Lime X11 Notices Probe", x: 50, y: 50, width: 150, height: 90};
		#if borrow_openfl_window
		final openfl = new openfl.display.Application();
		openfl.createWindow(cast {title: attributes.title, x: attributes.x, y: attributes.y,
			width: attributes.width, height: attributes.height, flightBackend: "winit"});
		final window = app.window;
		if (window.context.type != lime.graphics.RenderContextType.CUSTOM)
			throw "The Lime window did not borrow the Winit host.";
		#else
		final window = app.createWindow(attributes);
		#end
		final trace:Array<String> = [];
		var ready = false;
		function record(name:String):Void
		{
			if (ready) trace.push(name);
		}
		window.onShow.add(() -> record("show"));
		window.onHide.add(() -> record("hide"));
		window.onExpose.add(() -> record("expose"));
		window.onMaximize.add(() -> record("maximize"));
		window.onMinimize.add(() -> record("minimize"));
		window.onRestore.add(() -> record("restore"));
		var updates = 0;
		app.onUpdate.add(_ -> {
			switch (++updates)
			{
				case 20:
					ready = true;
					Sys.println("READY Lime X11 Notices Probe");
					Sys.stdout().flush();
				case 180:
					final expected = [
						"hide", "minimize", "restore", "show", "expose",
						"expose", "maximize", "expose", "restore", "expose",
						"hide", "minimize", "restore", "show", "expose",
						"expose", "expose"
					];
					if (trace.join(",") != expected.join(",")) throw 'Unexpected Lime X11 notifications $trace';
					Sys.println("PASS native Lime X11 window notifications");
					window.close();
				default:
			}
		});
		app.exec();
	}
}
