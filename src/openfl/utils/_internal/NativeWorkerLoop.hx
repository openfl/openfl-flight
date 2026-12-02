package openfl.utils._internal;

#if (hl || cpp)
import sys.thread.EventLoop;
import sys.thread.Thread;

/** Schedules native worker callbacks on the thread that started the operation. **/
@:noCompletion
class NativeWorkerLoop
{
	private static var desktopThread:Thread;
	private static var desktopLoop:EventLoop;
	private static var pumping = false;

	public static function current():EventLoop
	{
		var thread = Thread.current();
		return desktopLoop != null && thread == desktopThread ? desktopLoop : thread.events;
	}

	public static function openDesktopLoop():Void
	{
		desktopThread = Thread.current();
		desktopLoop = new EventLoop();
	}

	public static function closeDesktopLoop():Void
	{
		desktopLoop = null;
		desktopThread = null;
	}

	public static function pumpDesktopLoop():Void
	{
		if (desktopLoop == null || pumping) return;
		pumping = true;
		try
		{
			desktopLoop.progress();
		}
		catch (error:Dynamic)
		{
			pumping = false;
			throw error;
		}
		pumping = false;
	}
}
#end
