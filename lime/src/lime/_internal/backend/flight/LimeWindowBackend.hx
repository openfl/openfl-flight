package lime._internal.backend.flight;

import lime.ui.Window;

/**
	What `Window.__backend` gives code that reaches past Lime's public API, as Lime's own backends do.
	Only the calls measured in use are here; each one goes through the window's public behaviour.
	flixel-ui 2.6.3 FlxInputText calls setTextInputEnabled in the browser. The Lime 8.4 suite's OpenGLTest passes
	`handle` to `NativeCFFI.lime_window_context_make_current` to make a window's context current.
**/
@:noCompletion
class LimeWindowBackend
{
	private final window:Window;

	public function new(window:Window)
	{
		this.window = window;
	}

	/** The window itself, which `NativeCFFI.lime_window_context_make_current` takes as Lime's native handle **/
	public var handle(get, never):Window;

	private inline function get_handle():Window return window;

	public function setTextInputEnabled(value:Bool):Bool
	{
		return window.textInputEnabled = value;
	}
}
