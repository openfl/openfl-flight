import lime.app.Application;
import lime.system.ThreadPool;
import lime.system.WorkOutput;
import lime.system.WorkOutput.State;
import lime.system.WorkOutput.ThreadMode;
import lime.utils.Log;

class LimeThreadPoolProbe
{
	static function main():Void
	{
		#if html5
		if (js.Syntax.code("typeof window === 'undefined'")) return;
		#end
		final application = new Application();
		final pool = new ThreadPool(0, 1, SINGLE_THREADED);
		final progress:Array<Int> = [];
		final completed:Array<Int> = [];
		pool.onError.add(error -> throw Std.string(error));
		pool.onProgress.add(value -> progress.push(Std.int(value)));
		pool.onComplete.add(value -> {
			if (pool.activeJob == null) throw "The ThreadPool did not expose the current job during completion.";
			completed.push(Std.int(value));
		});
		final canceled = pool.run(work, {value: 90}, SINGLE_THREADED);
		if (!pool.cancelJob(canceled) || pool.cancelJob(canceled)) throw "A queued job did not cancel exactly once.";
		pool.run(work, {value: 20}, SINGLE_THREADED);
		#if lime_threads
		pool.run(work, {value: 40}, MULTI_THREADED);
		final expected = 2;
		#else
		final expected = 1;
		#end

		final deadline = haxe.Timer.stamp() + 6;
		function ready():Bool
		{
			application.onUpdate.dispatch(16);
			if (completed.length < expected && haxe.Timer.stamp() < deadline) return false;
			progress.sort(Reflect.compare);
			completed.sort(Reflect.compare);
			final expectedProgress = expected == 2 ? "20,40" : "20";
			final expectedComplete = expected == 2 ? "21,41" : "21";
			if (progress.join(",") != expectedProgress || completed.join(",") != expectedComplete)
				throw 'Unexpected thread pool events $progress and $completed';
			checkLog();
			return true;
		}

		#if html5
		final timer = new haxe.Timer(8);
		timer.run = () -> {
			if (!ready()) return;
			timer.stop();
			js.Browser.document.body.dataset.flightApp = "pass";
		};
		#else
		while (!ready()) Sys.sleep(0.008);
		Sys.println("PASS Lime ThreadPool scheduling, cancellation and logging");
		#end
	}

	static function work(state:State, output:WorkOutput):Void
	{
		output.sendProgress(state.value);
		output.sendComplete(Std.int(state.value) + 1);
	}

	static function checkLog():Void
	{
		Log.level = NONE;
		Log.error("suppressed");
		Log.level = ERROR;
		var emitted = "";
		try Log.error("reported") catch (error:Dynamic) emitted = Std.string(error);
		if (emitted != "[LimeThreadPoolProbe] ERROR: reported") throw 'Unexpected Lime log error $emitted';
	}
}
