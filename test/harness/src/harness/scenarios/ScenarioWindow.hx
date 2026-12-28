package harness.scenarios;

import openfl.display.Window;

/** Supplies Stage dimensions for scenarios that do not create an OS window. */
class ScenarioWindow
{
	public static function create(width:Int, height:Int, scale:Float):Window
	{
		final window = Type.createEmptyInstance(Window);
		#if harness_capture
		Reflect.setField(window, "__width", width);
		Reflect.setField(window, "__height", height);
		Reflect.setField(window, "__scale", scale);
		Reflect.setField(window, "__fullscreen", false);
		#else
		// openfl.display.Window extends lime.ui.Window, as stock's does, and Lime's Window reads its size, scale and
		// state from its host: a host that answers with the scenario's size, as an OS window that is not drawn would
		@:privateAccess window.__width = width;
		@:privateAccess window.__height = height;
		@:privateAccess window.__fullscreen = false;
		var title = "";
		var visible = true;
		var frameRate = 60.0;
		final operations:lime._internal.flight.WindowHost.WindowOperations = {
			// The size scenarios set on the window, as a window's host reports what its window was resized to
			measure: () -> {width: @:privateAccess window.__width, height: @:privateAccess window.__height, scale: scale},
			context: () -> null,
			getFrameRate: () -> frameRate,
			setFrameRate: value -> frameRate = value,
			getTitle: () -> title,
			setTitle: value -> title = value,
			getVisible: () -> visible,
			setVisible: value -> visible = value,
			getFullscreen: () -> @:privateAccess window.__fullscreen,
			setFullscreen: value -> @:privateAccess window.__fullscreen = value,
			resize: (newWidth, newHeight) -> {
				@:privateAccess window.__width = newWidth;
				@:privateAccess window.__height = newHeight;
			},
			close: () -> {},
			exec: () -> 0,
			textInputEnabled: () -> false,
			setTextInputEnabled: _ -> false,
			exitCode: () -> 0
		};
		Reflect.setField(window, "host", new lime._internal.flight.WindowHost(new lime._internal.flight.WindowEvents(), operations));
		#end
		return window;
	}
}
