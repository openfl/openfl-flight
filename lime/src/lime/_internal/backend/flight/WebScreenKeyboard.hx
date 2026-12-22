package lime._internal.backend.flight;

#if (js && html5 && lime >= "8.4.0-rc.1")
import js.Browser;
import lime.ui.Window;

/**
	The keyboard on the screen over a window on HTML5, as Lime 8.4's HTML5 window reads it: from the browser's
	VirtualKeyboard API where the page has it overlay the content, and otherwise from a visual viewport cut short while
	text input is on. Carried from Lime 8.4.0-rc.1's `HTML5Window`, where it is part of the window's backend.
**/
@:noCompletion
@:access(lime.ui.Window)
class WebScreenKeyboard
{
	public static function supported():Bool
	{
		// Phones and tablets, whose pointer is a finger, type on a keyboard on the screen
		return (Browser.window : Dynamic).matchMedia != null && Browser.window.matchMedia("(pointer: coarse)").matches;
	}

	private final window:Window;
	private var virtualKeyboard:Dynamic;
	private var virtualKeyboardReported:Bool = false;
	private var visualViewport:Dynamic;

	public function new(window:Window)
	{
		this.window = window;

		// The keyboard on the screen, from the browser's VirtualKeyboard API where it has it, and from the
		// visual viewport, which the keyboard cuts short, where it doesn't or doesn't report through it
		virtualKeyboard = (Browser.navigator : Dynamic).virtualKeyboard;
		if (virtualKeyboard != null)
		{
			virtualKeyboard.addEventListener("geometrychange", handleVirtualKeyboardEvent);
		}

		visualViewport = (Browser.window : Dynamic).visualViewport;
		if (visualViewport != null)
		{
			visualViewport.addEventListener("resize", handleVisualViewportEvent);
			visualViewport.addEventListener("scroll", handleVisualViewportEvent);
		}
	}

	public function dispose():Void
	{
		if (virtualKeyboard != null)
		{
			virtualKeyboard.removeEventListener("geometrychange", handleVirtualKeyboardEvent);
			virtualKeyboard = null;
		}

		if (visualViewport != null)
		{
			visualViewport.removeEventListener("resize", handleVisualViewportEvent);
			visualViewport.removeEventListener("scroll", handleVisualViewportEvent);
			visualViewport = null;
		}
	}

	private function handleVirtualKeyboardEvent(event:js.html.Event):Void
	{
		if (virtualKeyboard == null) return;

		var rect:Dynamic = virtualKeyboard.boundingRect;

		if (rect != null && rect.width > 0 && rect.height > 0)
		{
			virtualKeyboardReported = true;
			setScreenKeyboard(rect.x, rect.y, rect.width, rect.height);
		}
		else
		{
			window.__setScreenKeyboard(false, 0, 0, 0, 0);
		}
	}

	private function handleVisualViewportEvent(event:js.html.Event):Void
	{
		// A keyboard that overlays the page leaves the visual viewport as it is
		if (visualViewport == null || virtualKeyboardReported || (virtualKeyboard != null && virtualKeyboard.overlaysContent == true)) return;

		var bottom:Float = visualViewport.offsetTop + visualViewport.height;
		var covered = Browser.window.innerHeight - bottom;

		// A pinch that zooms in cuts it short too, so it is the keyboard only while text input is on and the
		// page is at its own scale
		if (window.textInputEnabled && covered >= 1 && Math.abs(visualViewport.scale - 1) < 0.01)
		{
			setScreenKeyboard(0, bottom, Browser.window.innerWidth, covered);
		}
		else
		{
			window.__setScreenKeyboard(false, 0, 0, 0, 0);
		}
	}

	// The keyboard on the screen, in the page's client coordinates
	private function setScreenKeyboard(x:Float, y:Float, width:Float, height:Float):Void
	{
		var topLeft = getWindowPosition(x, y);
		var bottomRight = getWindowPosition(x + width, y + height);
		window.__setScreenKeyboard(true, topLeft[0], topLeft[1], bottomRight[0] - topLeft[0], bottomRight[1] - topLeft[1]);
	}

	private function getWindowPosition(clientX:Float, clientY:Float):Array<Float>
	{
		if (window.element == null) return [clientX, clientY];

		var backend = window.__backend;
		var canvas = backend.canvas;
		var div = backend.div;
		var target:js.html.Element = canvas != null ? canvas : (div != null ? div : window.element);
		var rect = target.getBoundingClientRect();

		if ((div != null && canvas == null) || rect.width == 0 || rect.height == 0)
		{
			return [clientX - rect.left, clientY - rect.top];
		}

		return [
			(clientX - rect.left) * (window.width / rect.width),
			(clientY - rect.top) * (window.height / rect.height)
		];
	}
}
#end
