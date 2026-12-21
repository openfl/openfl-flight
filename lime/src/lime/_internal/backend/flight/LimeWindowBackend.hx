package lime._internal.backend.flight;

import lime.ui.Window;

/**
	What `Window.__backend` gives code that reaches past Lime's public API, as Lime's own backends do.
	Only the calls measured in use are here; each one goes through the window's public behaviour.
	flixel-ui 2.6.3 FlxInputText calls setTextInputEnabled in the browser. The Lime 8.4 suite's OpenGLTest passes
	`handle` to `NativeCFFI.lime_window_context_make_current` to make a window's context current, and its
	WindowFullscreenStateTest reads `getFullscreen`. Lime 8.4's DragDropTest reads the browser window's `canvas` or
	`div` to send drag events to.
**/
@:noCompletion
class LimeWindowBackend
{
	private final window:Window;

	public function new(window:Window)
	{
		this.window = window;
	}

	#if (lime >= "8.4.0-rc.1")
	/** The window's drags, made as the window is first asked to take or start one **/
	public var drag(get, never):WindowDragDrop;

	private var __drag:WindowDragDrop;

	private function get_drag():WindowDragDrop
	{
		if (__drag == null) __drag = new WindowDragDrop(window);
		return __drag;
	}
	#end

	#if (js && html5)
	/** The canvas the window draws to, as Lime's HTML5 window has it **/
	public var canvas(get, never):js.html.CanvasElement;

	private function get_canvas():js.html.CanvasElement return WindowDragDrop.canvasOf(window);

	/** The window's element, where it is a div that holds no canvas, as Lime's HTML5 DOM window has it **/
	public var div(get, never):js.html.DivElement;

	private function get_div():js.html.DivElement
	{
		final element:js.html.Element = window.element;
		return canvas == null && Std.isOfType(element, js.html.DivElement) ? cast element : null;
	}
	#end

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
