package openfl.display._internal;

#if (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
import lime._internal.flight.DesktopLoopWindow;
import lime._internal.flight.WindowHost;
import openfl.display.Window;

/**
	An OpenFL desktop window as lime.app.Application's loop runs it. The loop dispatches the application's update once a
	frame, through the primary window's host, then draws each window: here, the Stage's frame and its presentation.
**/
@:noCompletion
@:access(openfl.display.Window)
class FlightDesktopLoopWindow implements DesktopLoopWindow
{
	public final host:WindowHost;

	private final window:Window;
	// When this window last drew a frame, in seconds (haxe.Timer.stamp), for its Stage's frame time
	private var lastFrame:Null<Float>;

	public function new(window:Window, host:WindowHost)
	{
		this.window = window;
		this.host = host;
	}

	public var seen(get, never):Bool;

	private function get_seen():Bool return window.__visible && !window.__minimized;

	public function waitsForEvents():Bool return window.__desktopHost?.waitsForEvents() == true;

	public function waitForEvents(milliseconds:Float):Void window.__desktopHost?.waitForEvents(milliseconds);

	public function pump(primary:Bool):Void window.__pumpDesktop();

	public function render():Void
	{
		if (window.__desktopHost == null) return;
		final time = haxe.Timer.stamp();
		final elapsed = (time - (lastFrame ?? time)) * 1000;
		lastFrame = time;
		window.__desktopPressedSinceFrame.clear();
		if (!window.__onDesktopFrame(elapsed)) window.__closeDesktopWindow();
	}

	public function close():Void window.__closeDesktopWindow();
}
#end
