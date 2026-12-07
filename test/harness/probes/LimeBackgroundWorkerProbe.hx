import lime.system.BackgroundWorker;
#if (target.threaded && (cpp || hl || neko))
import lime.app.Application;
import sys.thread.Lock;
import sys.thread.Thread;
#end

class LimeBackgroundWorkerProbe
{
	static function main():Void
	{
		#if (target.threaded && (cpp || hl || neko))
		final owner = Thread.current();
		#if lime_flight
		verifyWithoutApplication();
		#end
		final app = new Application();
		#end
		final worker = new BackgroundWorker();
		final observed = [];
		worker.doWork.add(value -> {
			#if (target.threaded && (cpp || hl || neko))
			if (Thread.current() == owner) throw "The native job ran on its caller's thread.";
			#end
			worker.sendProgress(value);
			worker.sendComplete(value + 1);
		});
		worker.onProgress.add(value -> observed.push("progress " + Std.string(value)));
		worker.onComplete.add(value -> {
			#if (target.threaded && (cpp || hl || neko))
			if (Thread.current() != owner) throw "Completion left the worker's owning thread.";
			#end
			if (!worker.canceled || !worker.completed) throw "Completion observed the wrong worker state.";
			observed.push("complete " + Std.string(value));
		});
		worker.run(41);
		#if (target.threaded && (cpp || hl || neko))
		pump(app, () -> observed.length == 2);
		#end
		if (observed.join(",") != "progress 41,complete 42") throw 'Unexpected worker event sequence $observed';

		#if (lime_flight && target.threaded && (cpp || hl || neko))
		verifyCanceledRun(app);
		#end
		#if html5
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime worker progress, completion and lifecycle");
		#end
	}

	#if (target.threaded && (cpp || hl || neko))
	static function pump(app:Application, done:Void->Bool):Void
	{
		final deadline = Sys.time() + 3;
		while (!done() && Sys.time() < deadline)
		{
			if (app != null) app.onUpdate.dispatch(1);
			Thread.current().events.progress();
			Sys.sleep(0.01);
		}
		if (!done()) throw "Timed out delivering Lime worker messages.";
	}
	#end

	#if (lime_flight && target.threaded && (cpp || hl || neko))
	static function verifyWithoutApplication():Void
	{
		final worker = new BackgroundWorker();
		final owner = Thread.current();
		var received = false;
		worker.doWork.add(_ -> worker.sendError("failure"));
		worker.onError.add(value -> {
			if (value != "failure" || owner != Thread.current() || !worker.canceled || worker.completed)
				throw "The standalone error callback reached the wrong state or thread.";
			received = true;
		});
		worker.run();
		pump(null, () -> received);
	}

	static function verifyCanceledRun(app:Application):Void
	{
		final worker = new BackgroundWorker();
		final oldStarted = new Lock();
		final oldCanFinish = new Lock();
		final oldFinished = new Lock();
		final completed:Array<String> = [];
		worker.doWork.add(value -> {
			if (value == "canceled")
			{
				oldStarted.release();
				if (!oldCanFinish.wait(3)) throw "The replacement job did not start.";
				worker.sendComplete(value);
				oldFinished.release();
			}
			else
			{
				worker.sendComplete(value);
			}
		});
		worker.onComplete.add(value -> completed.push(value));
		worker.run("canceled");
		if (!oldStarted.wait(3)) throw "The worker did not start.";
		worker.cancel();
		worker.run("replacement");
		oldCanFinish.release();
		if (!oldFinished.wait(3)) throw "The canceled worker did not unwind.";
		pump(app, () -> completed.length > 0);
		app.onUpdate.dispatch(1);
		if (completed.join(",") != "replacement") throw 'A canceled job delivered a completion $completed';
	}
	#end
}
