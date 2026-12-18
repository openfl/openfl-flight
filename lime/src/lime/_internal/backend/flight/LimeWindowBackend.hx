package lime._internal.backend.flight;

import lime.ui.Window;

/**
	What `Window.__backend` gives code that reaches past Lime's public API, as Lime's own backends do.
	Only the calls measured in use are here; each one goes through the window's public behaviour.
	flixel-ui 2.6.3 FlxInputText calls setTextInputEnabled in the browser.
**/
@:noCompletion
class LimeWindowBackend
{
	private final window:Window;

	public function new(window:Window)
	{
		this.window = window;
	}

	public function setTextInputEnabled(value:Bool):Bool
	{
		return window.textInputEnabled = value;
	}
}
