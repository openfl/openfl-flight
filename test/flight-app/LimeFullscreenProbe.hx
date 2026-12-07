import lime.app.Application;

class LimeFullscreenProbe
{
	static function main():Void
	{
		final app = new FullscreenApplication();
		#if (js && html5)
		final document = js.Browser.document;
		final element = document.createDivElement();
		document.body.appendChild(element);
		final window = app.createWindow({element: element, width: 160, height: 100, context: {hardware: false}});
		final second = app.createWindow({width: 80, height: 60, context: {hardware: false}});
		final coupled = new openfl.display.Application().createWindow({width: 100, height: 70});
		coupled.stage.addEventListener(openfl.events.FullScreenEvent.FULL_SCREEN, _ -> {
			throw "Page fullscreen changed when a standalone element entered fullscreen.";
		});
		final button = document.createButtonElement();
		button.id = "toggle-fullscreen";
		button.textContent = "Enter fullscreen";
		element.appendChild(button);
		var entries = 0;
		window.onFullscreen.add(() -> {
			entries++;
			if (document.fullscreenElement != element || !window.fullscreen || second.fullscreen)
				throw "The browser changed the fullscreen state of the wrong Lime window.";
			button.textContent = "Exit fullscreen";
		});
		second.onFullscreen.add(() -> throw "The second window received a fullscreen event for its sibling.");
		document.addEventListener("fullscreenchange", _ -> {
			if (document.fullscreenElement != null) return;
			if (window.fullscreen || second.fullscreen || entries != 1 || app.entries != 1)
				throw "The browser fullscreen callbacks or exit state were incorrect.";
			coupled.close();
			second.close();
			window.close();
			document.body.dataset.flightApp = "pass";
		});
		button.addEventListener("click", _ -> window.fullscreen = !window.fullscreen);
		#elseif sys
		final window = app.createWindow({title: "Lime fullscreen", width: 160, height: 100});
		var entries = 0;
		window.onFullscreen.add(() -> {
			entries++;
			#if !lime_window_reference
			if (!window.fullscreen) throw "Lime dispatched the event before the desktop went fullscreen.";
			#end
			haxe.Timer.delay(() -> window.fullscreen = false, 60);
		});
		haxe.Timer.delay(() -> window.fullscreen = true, 60);
		final deadline = Sys.time() + 6;
		app.onUpdate.add(_ -> {
			if (Sys.time() > deadline) throw "The native fullscreen round trip timed out.";
			if (entries != 0 && !window.fullscreen)
			{
				if (entries != 1 || app.entries != 1) throw "The native fullscreen callbacks fired more than once.";
				Sys.println("PASS Lime native fullscreen and primary application callback");
				window.close();
			}
		});
		app.exec();
		#end
	}
}

private class FullscreenApplication extends Application
{
	public var entries(default, null) = 0;

	public override function onWindowFullscreen():Void
	{
		entries++;
	}
}
