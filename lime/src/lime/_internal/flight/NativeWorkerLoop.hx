package lime._internal.flight;

#if (hl || cpp)
import sys.thread.EventLoop;
import sys.thread.EventLoop.NextEventTime;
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

	/**
		When the next of an event loop's events is due, in `Sys.time()` seconds: now if one waits to run, at its next
		timer, or never. A main thread's loop also counts `haxe.MainLoop`'s events, which it runs.

		It is read without running the loop: `EventLoop.progress()` first clears the loop's wake lock with a wait, and
		a wait blocks the thread even when it returns at once, which a loop polled every turn would pay every turn.
	**/
	@:access(sys.thread.EventLoop)
	@:access(haxe.MainLoop)
	@:access(haxe.MainEvent)
	public static function nextEventTime(loop:EventLoop):NextEventTime
	{
		var at = Math.POSITIVE_INFINITY;
		loop.mutex.acquire();
		final now = loop.oneTimeEventsIdx > 0;
		if (!now)
		{
			var current = loop.regularEvents;
			while (current != null)
			{
				if (!current.cancelled && current.nextRunTime < at) at = current.nextRunTime;
				current = current.next;
			}
		}
		loop.mutex.release();
		if (now) return Now;
		if (loop.isMainThread)
		{
			// MainLoop's times are Timer.stamp()'s
			final offset = Sys.time() - haxe.Timer.stamp();
			var event = haxe.MainLoop.pending;
			while (event != null)
			{
				if (event.f != null && event.nextRun + offset < at) at = event.nextRun + offset;
				event = event.next;
			}
		}
		return at == Math.POSITIVE_INFINITY ? Never : At(at);
	}

	/** Whether an event loop has an event to run now **/
	public static function hasDueEvents(loop:EventLoop):Bool
	{
		return switch (nextEventTime(loop))
		{
			case Now: true;
			case At(time): time <= Sys.time();
			default: false;
		}
	}

	public static function pumpDesktopLoop():Void
	{
		if (desktopLoop == null || pumping) return;
		if (!hasDueEvents(desktopLoop)) return;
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
