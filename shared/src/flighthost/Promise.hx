package flighthost;

#if (lime >= "8.4.0-rc.1")
import lime.system.ThreadPool;
import lime.system.WorkOutput;
import lime.system.WorkOutput.State;
import lime.system.WorkOutput.ThreadMode;
import lime.system.WorkOutput.WorkFunction;
#end

/**
	`Promise` is an implementation of Futures and Promises, with the exception that
	in addition to "success" and "failure" states (represented as "complete" and "error"),
	Lime `Future` introduces "progress" feedback as well to increase the value of
	`Future` values.

	While `Future` is meant to be read-only, `Promise` can be used to set the state of a future
	for recipients of it's `Future` object. For example:

	```haxe
	function examplePromise ():Future<String> {

		var promise = new Promise<String> ();

		var progress = 0, total = 10;
		var timer = new Timer (100);
		timer.run = function () {

			promise.progress (progress, total);
			progress++;

			if (progress == total) {

				promise.complete ("Done!");
				timer.stop ();

			}

		};

		return promise.future;

	}

	var future = examplePromise ();
	future.onComplete (function (message) { trace (message); });
	future.onProgress (function (loaded, total) { trace ("Progress: " + loaded + ", " + total); });
	```
**/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(flighthost.Future)
#if (!hl && !js && !macro)
@:generic
#end
class Promise<T>
{
	/**
		The `Future` associated with this `Promise`.

		All subsequent calls to set an error, completion or progress state
		will update the status and notify listeners to this `Future`
	**/
	public var future(default, null):Future<T>;

	/**
		Whether the `Promise` (and related `Future`) has finished with a completion state.
		This will be `false` if the `Promise` has not been resolved with a completion or error state.
	**/
	public var isComplete(get, never):Bool;

	/**
		Whether the `Promise` (and related `Future`) has finished with an error state.
		This will be `false` if the `Promise` has not been resolved with a completion or error state.
	**/
	public var isError(get, never):Bool;
	#if (lime >= "8.4.0-rc.1")
	private var workID = -1;
	#end

	#if commonjs
	private static function __init__()
	{
		var p = untyped Promise.prototype;
		untyped Object.defineProperties(p,
			{
				"isComplete": {get: p.get_isComplete},
				"isError": {get: p.get_isError}
			});
	}
	#end

	/**
		Create a new `Promise` instance
	**/
	public function new()
	{
		future = new Future<T>();
	}

	/**
		Resolves this `Promise` with a completion state
		@param	data	The completion value
		@return	The current `Promise`
	**/
	public function complete(data:T):Promise<T>
	{
		#if (lime >= "8.4.0-rc.1")
		settle(data, true);
		#else
		if (!future.isError)
		{
			future.isComplete = true;
			future.value = data;

			if (future.__completeListeners != null)
			{
				for (listener in future.__completeListeners)
				{
					listener(data);
				}

				future.__completeListeners = null;
			}
		}
		#end

		return this;
	}

	#if (lime >= "8.4.0-rc.1")
	/** Starts work asynchronously and forwards its progress and result to this promise. **/
	public function completeAsync(doWork:WorkFunction<State->WorkOutput->Void>, ?state:State, ?mode:ThreadMode = MULTI_THREADED):Void
	{
		if (future.isComplete || future.isError) return;
		PromiseWork.cancel(workID);
		workID = PromiseWork.run(doWork, state, mode, complete, error, progress);
		future.__waitingForWork = true;
	}
	#end

	/**
		Resolves this `Promise` with the complete, error and/or progress state
		of another `Future`
		@param	future	The `Future` to use to resolve this `Promise`
		@return	The current `Promise`
	**/
	public function completeWith(future:Future<T>):Promise<T>
	{
		future.onComplete(complete);
		future.onError(error);
		future.onProgress(progress);

		return this;
	}

	/**
		Resolves this `Promise` with an error state
		@param	msg	The error value
		@return	The current `Promise`
	**/
	public function error(msg:Dynamic):Promise<T>
	{
		#if (lime >= "8.4.0-rc.1")
		settle(msg, false);
		#else
		if (!future.isComplete)
		{
			future.isError = true;
			future.error = msg;

			if (future.__errorListeners != null)
			{
				for (listener in future.__errorListeners)
				{
					listener(msg);
				}

				future.__errorListeners = null;
			}
		}
		#end

		return this;
	}

	/**
		Sends progress updates to the related `Future`
		@param	progress	A progress value
		@param	total	A total value. This should be equal or greater to the `progress` value
		@return	The current `Promise`
	**/
	public function progress(progress:Int, total:Int):Promise<T>
	{
		#if (lime >= "8.4.0-rc.1")
		if (!future.isError && !future.isComplete)
		{
			if (onMainThread()) notifyProgress(progress, total);
			else haxe.MainLoop.runInMainThread(() -> {
				if (future.__listenersPending || (!future.isComplete && !future.isError)) notifyProgress(progress, total);
			});
		}
		#else
		if (!future.isError && !future.isComplete)
		{
			if (future.__progressListeners != null)
			{
				for (listener in future.__progressListeners)
				{
					listener(progress, total);
				}
			}
		}
		#end

		return this;
	}

	#if (lime >= "8.4.0-rc.1")
	private inline function onMainThread():Bool
	{
		return #if html5 true #else ThreadPool.isMainThread() #end;
	}

	private function settle(outcome:Dynamic, succeeded:Bool):Void
	{
		final main = onMainThread();
		#if (lime_threads && !html5 && target.threaded)
		PromiseWork.settlement.acquire();
		#end
		final pending = !future.isComplete && !future.isError;
		if (pending)
		{
			future.__listenersPending = !main;
			if (succeeded)
			{
				future.value = outcome;
				future.isComplete = true;
			}
			else
			{
				future.error = outcome;
				future.isError = true;
			}
		}
		#if (lime_threads && !html5 && target.threaded)
		PromiseWork.settlement.release();
		#end
		if (!pending) return;
		if (main) notifyOutcome();
		else haxe.MainLoop.runInMainThread(notifyOutcome);
	}

	private function notifyOutcome():Void
	{
		future.__listenersPending = false;
		PromiseWork.cancel(workID);
		workID = -1;
		final complete = future.__completeListeners;
		final errors = future.__errorListeners;
		future.__completeListeners = null;
		future.__errorListeners = null;
		future.__progressListeners = null;
		if (future.isComplete)
		{
			if (complete != null) for (listener in complete) listener(future.value);
		}
		else if (errors != null)
		{
			for (listener in errors) listener(future.error);
		}
	}

	private function notifyProgress(loaded:Int, total:Int):Void
	{
		if (future.__progressListeners != null)
		{
			for (listener in future.__progressListeners) listener(loaded, total);
		}
	}
	#end

	// Get & Set Methods
	@:noCompletion private inline function get_isComplete():Bool
	{
		return future.isComplete;
	}

	@:noCompletion private inline function get_isError():Bool
	{
		return future.isError;
	}
}

#if (lime >= "8.4.0-rc.1")
@:access(lime.system.ThreadPool)
@:noCompletion class PromiseWork
{
	#if (lime_threads && !html5 && target.threaded)
	public static final settlement = new sys.thread.Mutex();
	#end
	static final receivers = new Map<Int, {complete:Dynamic->Dynamic, error:Dynamic->Dynamic, progress:Int->Int->Dynamic}>();
	static var pool:ThreadPool;
	public static var minThreads(default, set):Int = 0;
	public static var maxThreads(default, set):Int = 1;
	public static var pending(default, null):Int = 0;
	public static var active(get, never):Int;

	public static function run(work:WorkFunction<State->WorkOutput->Void>, state:State, mode:ThreadMode, complete:Dynamic->Dynamic,
			error:Dynamic->Dynamic, progress:Int->Int->Dynamic):Int
	{
		if (pool == null)
		{
			pool = new ThreadPool(minThreads, maxThreads, MULTI_THREADED);
			pool.onComplete.add(value -> finish(value, true));
			pool.onError.add(error -> finish(error, false));
			pool.onProgress.add(value -> {
				final receiver = receivers.get(pool.activeJob.id);
				if (receiver != null && Reflect.isObject(value) && Std.isOfType(value.progress, Int) && Std.isOfType(value.total, Int))
					receiver.progress(value.progress, value.total);
			});
		}
		final id = pool.run(work, state, mode);
		receivers.set(id, {complete: complete, error: error, progress: progress});
		pending++;
		return id;
	}

	public static function cancel(id:Int):Void
	{
		if (receivers.remove(id))
		{
			pending--;
			pool.cancelJob(id);
		}
	}

	public static function update():Void
	{
		if (pool != null && ThreadPool.isMainThread()) pool.__update(0);
	}

	static function finish(value:Dynamic, succeeded:Bool):Void
	{
		final id = pool.activeJob.id;
		final receiver = receivers.get(id);
		if (receiver == null) return;
		receivers.remove(id);
		pending--;
		if (succeeded) receiver.complete(value);
		else receiver.error(value);
	}

	static function set_minThreads(value:Int):Int
	{
		if (pool != null) pool.minThreads = value;
		return minThreads = value;
	}

	static function set_maxThreads(value:Int):Int
	{
		if (pool != null) pool.maxThreads = value;
		return maxThreads = value;
	}

	static function get_active():Int return pool == null ? 0 : pool.activeJobs;
}
#end
