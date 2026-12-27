package lime._internal.flight;

#if (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
/**
	A desktop window as `lime.app.Application`'s loop drives it. Lime's own windows (`LimeDesktopWindow`) and
	OpenFL's implement it, so one loop, with Lime 8.4's pacing and its per-turn polling, runs every window, as Lime's
	native loop runs stock OpenFL's.
**/
@:noCompletion
interface DesktopLoopWindow
{
	/** The window's host, whose `update` the loop dispatches for the primary window once a frame **/
	final host:WindowHost;

	/** Whether the window can be seen: shown and not minimised **/
	var seen(get, never):Bool;

	/** Whether the loop can wait for this window's events **/
	function waitsForEvents():Bool;

	/** Waits up to `milliseconds` for this window's next event **/
	function waitForEvents(milliseconds:Float):Void;

	/** Delivers the window's pending events; the primary window also runs the process's services **/
	function pump(primary:Bool):Void;

	/** Draws and presents the window's frame, after the frame's update **/
	function render():Void;

	/** Closes the window, as the loop does for every window when a listener throws **/
	function close():Void;
}
#end
