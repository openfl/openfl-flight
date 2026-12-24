package lime._internal.backend.flight;

import lime.ui.Window;
#if (lime >= "8.4.0-rc.1" && !(js && html5))
import lime._internal.backend.native.NativeMenu;
#end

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

	#if (lime_stock_openfl && openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
	/** Selects the window's context, as Lime's NativeWindow does for stock OpenFL's Stage drawing after an event **/
	public function render():Void
	{
		@:privateAccess window.application.__desktopWindow(window)?.makeContextCurrent();
	}

	/** Presents what was drawn, as Lime's NativeWindow does after stock OpenFL's Stage drew after an event **/
	public function contextFlip():Void
	{
		@:privateAccess window.application.__desktopWindow(window)?.presentContext();
	}
	#end

	#if (lime >= "8.4.0-rc.1")
	/** The window's drags, made as the window is first asked to take or start one **/
	public var drag(get, never):WindowDragDrop;

	private var __drag:WindowDragDrop;

	private function get_drag():WindowDragDrop
	{
		if (__drag == null) __drag = new WindowDragDrop(window);
		return __drag;
	}

	#if (js && html5)
	// The window's menu bar and the menus opened from it, drawn in the page, as Lime's HTML5 window has them
	private var menus:lime._internal.backend.html5.HTML5Menu;

	// Where the pointer last was, for a context menu given no position, as Lime's HTML5 window keeps it
	private var cacheMouseX = 0.0;
	private var cacheMouseY = 0.0;

	public function cacheMouse(x:Float, y:Float):Void
	{
		cacheMouseX = x;
		cacheMouseY = y;
	}

	public function setMenu(menu:lime.ui.Menu):Void
	{
		// Windows without a menu of their own show the application's
		if (menu == null && window.application != null)
		{
			menu = @:privateAccess window.application.__menu;
		}

		if (menus == null)
		{
			if (menu == null) return;
			menus = new lime._internal.backend.html5.HTML5Menu(window);
			@:privateAccess window.host.events.subscribeClose(close);
		}

		menus.setMenu(menu);
		// The content goes below the menu bar
		final host = @:privateAccess window.host;
		if (host.webSetTopInset != null) host.webSetTopInset(menus.height);
	}

	public function popupMenu(menu:lime.ui.Menu, x:Null<Float>, y:Null<Float>):Void
	{
		if (menu == null) return;

		if (x == null || y == null)
		{
			x = cacheMouseX;
			y = cacheMouseY;
		}

		// From window coordinates to the page
		var left = 0.0;
		var top = 0.0;
		var scaleX = 1.0;
		var scaleY = 1.0;

		if (canvas != null)
		{
			var rect = canvas.getBoundingClientRect();
			left = rect.left;
			top = rect.top;
			if (window.width > 0) scaleX = rect.width / window.width;
			if (window.height > 0) scaleY = rect.height / window.height;
		}
		else if (div != null)
		{
			var rect = div.getBoundingClientRect();
			left = rect.left;
			top = rect.top;
		}

		if (menus == null)
		{
			menus = new lime._internal.backend.html5.HTML5Menu(window);
			@:privateAccess window.host.events.subscribeClose(close);
		}
		menus.popup(menu, left + x * scaleX, top + y * scaleY);
	}

	public function handleMenuKeyEquivalent(keyCode:lime.ui.KeyCode, modifier:lime.ui.KeyModifier):Bool
	{
		return menus != null && menus.handleKeyEquivalent(keyCode, modifier);
	}

	public function handleMenuSelect(id:Int):Void {}

	/** The menus follow the window's appearance, as Lime's HTML5 window has them do **/
	public function setAppearance():Void
	{
		if (menus != null) menus.setAppearance();
	}

	private function close():Void
	{
		if (menus != null)
		{
			menus.close();
			menus = null;
		}
	}
	#else
	// The items of the menu bar installed natively, which their IDs index; none, as no host here has a window
	// menu bar (NativeMenu.getSupport() is 0), the state Lime's native window keeps where installing one fails
	private var menuItems:Array<lime.ui.MenuItem>;

	public function setMenu(menu:lime.ui.Menu):Void
	{
		menuItems = null;
		NativeMenu.setInstalled(NativeMenu.SOURCE_WINDOW, window.id, null, null);
	}

	/** A context menu, which needs a native menu; as Lime's native window without one, nothing is shown **/
	public function popupMenu(menu:lime.ui.Menu, x:Null<Float>, y:Null<Float>):Void {}

	/** Selects the menu bar item `keyCode` with `modifier` is the key equivalent of, as Lime's native window does **/
	public function handleMenuKeyEquivalent(keyCode:lime.ui.KeyCode, modifier:lime.ui.KeyModifier):Bool
	{
		final item = NativeMenu.getKeyEquivalentItem(menuItems, keyCode, modifier);
		if (item == null) return false;

		@:privateAccess item.__select();
		return true;
	}

	public function handleMenuSelect(id:Int):Void
	{
		final item = NativeMenu.getItem(menuItems, id);
		if (item != null) @:privateAccess item.__select();
	}
	#end
	#end

	#if (js && html5)
	/** The canvas the window draws to, as Lime's HTML5 window has it **/
	public var canvas(get, never):js.html.CanvasElement;

	private function get_canvas():js.html.CanvasElement
	{
		final canvas = @:privateAccess window.host?.webCanvas;
		if (canvas != null) return canvas;
		final element:js.html.Element = window.element;
		if (element == null) return null;
		if (Std.isOfType(element, js.html.CanvasElement)) return cast element;
		return cast element.querySelector("canvas");
	}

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
