package lime.system;

import lime.app.Event;
#if (target.threaded && (cpp || hl || neko))
import lime.app.Application;
import sys.thread.Deque;
import sys.thread.EventLoop;
import sys.thread.Mutex;
import sys.thread.Thread;
import sys.thread.Tls;
#end

/** Runs a job with progress, completion and error events. **/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class BackgroundWorker
{
	public var canceled(default, null):Bool;
	public var completed(default, null):Bool;
	public var doWork = new Event<Dynamic->Void>();
	public var onComplete = new Event<Dynamic->Void>();
	public var onError = new Event<Dynamic->Void>();
	public var onProgress = new Event<Dynamic->Void>();

	#if (target.threaded && (cpp || hl || neko))
	private var active:BackgroundRun;
	private final workerRun = new Tls<BackgroundRun>();
	private final mutex = new Mutex();
	#end

	public function new() {}

	public function cancel():Void
	{
		#if (target.threaded && (cpp || hl || neko))
		mutex.acquire();
		final run = active;
		active = null;
		canceled = true;
		mutex.release();
		if (run != null) unsubscribe(run);
		#else
		canceled = true;
		#end
	}

	public function run(message:Dynamic = null):Void
	{
		#if (target.threaded && (cpp || hl || neko))
		cancel();
		final run:BackgroundRun = {
			application: Application.current,
			owner: Thread.current(),
			loop: #if (hl || cpp) flighthost.NativeWorkerLoop.current() #else Thread.current().events #end,
			queue: new Deque(),
			terminalQueued: false,
			update: null
		};
		run.update = _ -> receive(run);
		mutex.acquire();
		active = run;
		canceled = false;
		completed = false;
		mutex.release();
		if (run.application != null) run.application.onUpdate.add(run.update);
		try
		{
			Thread.create(() -> {
				workerRun.value = run;
				try doWork.dispatch(message) catch (error:Dynamic) sendError(error);
				workerRun.value = null;
			});
		}
		catch (error:Dynamic)
		{
			cancel();
			throw error;
		}
		#else
		canceled = false;
		completed = false;
		doWork.dispatch(message);
		#end
	}

	public function sendComplete(message:Dynamic = null):Void send(Complete(message));
	public function sendError(message:Dynamic = null):Void send(Error(message));
	public function sendProgress(message:Dynamic = null):Void send(Progress(message));

	private function send(message:BackgroundMessage):Void
	{
		#if (target.threaded && (cpp || hl || neko))
		mutex.acquire();
		final run = workerRun.value ?? active;
		if (run == null || run != active || run.terminalQueued)
		{
			mutex.release();
			return;
		}
		if (message.match(Complete(_))) completed = true;
		run.terminalQueued = !message.match(Progress(_));
		run.queue.add(message);
		mutex.release();
		if (run.application == null) run.loop.run(() -> receive(run));
		#else
		if (message.match(Complete(_))) completed = true;
		if (canceled) return;
		if (!message.match(Progress(_))) canceled = true;
		dispatch(message);
		#end
	}

	private function dispatch(message:BackgroundMessage):Void
	{
		switch (message)
		{
			case Progress(value): onProgress.dispatch(value);
			case Complete(value): onComplete.dispatch(value);
			case Error(value): onError.dispatch(value);
		}
	}

	#if (target.threaded && (cpp || hl || neko))
	private function receive(run:BackgroundRun):Void
	{
		mutex.acquire();
		final message = run == active ? run.queue.pop(false) : null;
		final terminal = message != null && !message.match(Progress(_));
		if (terminal)
		{
			active = null;
			canceled = true;
		}
		mutex.release();
		if (terminal) unsubscribe(run);
		if (message != null) dispatch(message);
	}

	private static function unsubscribe(run:BackgroundRun):Void
	{
		if (run.application == null) return;
		if (run.owner == Thread.current()) run.application.onUpdate.remove(run.update);
		else run.loop.run(() -> run.application.onUpdate.remove(run.update));
	}
	#end
}

private enum BackgroundMessage
{
	Progress(value:Dynamic);
	Complete(value:Dynamic);
	Error(value:Dynamic);
}

#if (target.threaded && (cpp || hl || neko))
private typedef BackgroundRun =
{
	final application:Application;
	final owner:Thread;
	final loop:EventLoop;
	final queue:Deque<BackgroundMessage>;
	var terminalQueued:Bool;
	var update:Int->Void;
}
#end
