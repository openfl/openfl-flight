package lime._internal.backend.flight;

import lime.ui.Window;

/**
	What `Window.__backend` gives code that reaches past Lime's public API, as Lime's own backends do.
	Only the calls measured in use are here; each one goes through the window's public behaviour.
	flixel-ui 2.6.3 FlxInputText calls setTextInputEnabled in the browser. The Lime 8.4 suite's OpenGLTest passes
	`handle` to `NativeCFFI.lime_window_context_make_current` to make a window's context current, and its
	WindowFullscreenStateTest reads `getFullscreen`.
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

	// None once the window is closed, as Lime's native handle is released then
	private inline function get_handle():Window return @:privateAccess window.host.events.closed ? null : window;

	public function setTextInputEnabled(value:Bool):Bool
	{
		return window.textInputEnabled = value;
	}

	/**
		Whether the host window is fullscreen, as the window system reports it, which Lime 8.4's backend reads from
		SDL; the Lime 8.4 suite's WindowFullscreenStateTest checks the window's state against it
	**/
	public function getFullscreen():Bool
	{
		final host = @:privateAccess window.host;
		return host != null && !host.events.closed && host.operations.getFullscreen != null && host.operations.getFullscreen();
	}
}
