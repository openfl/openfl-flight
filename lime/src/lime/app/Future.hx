package lime.app;

#if (lime_threads && !html5)
#if target.threaded
import lime._internal.app.PromiseWork;
import lime.system.WorkOutput;
#end
#end

/**
	`Future` is an implementation of Futures and Promises, with the exception that
	in addition to "success" and "failure" states (represented as "complete" and "error"),
	Lime `Future` introduces "progress" feedback as well to increase the value of
	`Future` values.

	```haxe
	var future = Image.loadFromFile ("image.png");
	future.onComplete (function (image) { trace ("Image loaded"); });
	future.onProgress (function (loaded, total) { trace ("Loading: " + loaded + ", " + total); });
	future.onError (function (error) { trace (error); });

	Image.loadFromFile ("image.png").then (function (image) {

		return Future.withValue (image.width);

	}).onComplete (function (width) { trace (width); })
	```

	`Future` values can be chained together for asynchronous processing of values.

	If an error occurs earlier in the chain, the error is propagated to all `onError` callbacks.

	`Future` will call `onComplete` callbacks, even if completion occurred before registering the
	callback. This resolves race conditions, so even functions that return immediately can return
	values using `Future`.

	`Future` values are meant to be immutable, if you wish to update a `Future`, you should create one
	using a `Promise`, and use the `Promise` interface to influence the error, complete or progress state
	of a `Future`.
**/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(lime.app.Promise) /*@:generic*/ class Future<T>
{
	/**
		If the `Future` has finished with an error state, the `error` value
	**/
	public var error(default, null):Dynamic;

	/**
		Whether the `Future` finished with a completion state
	**/
	public var isComplete(default, null):Bool;

	/**
		Whether the `Future` finished with an error state
	**/
	public var isError(default, null):Bool;

	/**
		If the `Future` has finished with a completion state, the completion `value`
	**/
	public var value(default, null):T;

	@:noCompletion private var __completeListeners:Array<T->Void>;
	@:noCompletion private var __errorListeners:Array<Dynamic->Void>;
	@:noCompletion private var __progressListeners:Array<Int->Int->Void>;
	@:noCompletion private var __listenersPending = false;
	@:noCompletion private var __waitingForWork = false;

	/**
		@param work			Optional: a function to compute this future's value.
		@param useThreads	Whether to run `work` on a background thread, where supported.
		If false or if this isn't a system target, it will run immediately on the main thread.
	**/
	public function new(work:Void->T = null, useThreads:Bool = false)
	{
		isComplete = false;
		isError = false;
		if (work != null)
		{
			#if (lime_threads && !html5)
			#if target.threaded
			if (useThreads)
			{
				__waitingForWork = true;
				var promise = new Promise<T>();
				promise.future = this;

				FutureWork.run(work, promise);
			}
			else
			#end
			#end
			{
				try
				{
					value = work();
					isComplete = true;
				}
				catch (e:Dynamic)
				{
					error = e;
					isError = true;
				}
			}
		}
	}

	/**
		Create a new `Future` instance based on complete and (optionally) error and/or progress `Event` instances
	**/
	public static function ofEvents<T>(onComplete:{
		function add(listener:T->Void, ?once:Bool, ?priority:Int):Void;
		function remove(listener:T->Void):Void;
	}, onError:Event<Dynamic->Void> = null,
			onProgress:Event<Int->Int->Void> = null):Future<T>
	{
		var promise = new Promise<T>();

		var pending = promise;
		var completeListener:T->Void = null;
		var errorListener:Dynamic->Void = null;
		var progressListener:Int->Int->Void = null;
		function detach():Void
		{
			pending = null;
			onComplete.remove(completeListener);
			if (onError != null) onError.remove(errorListener);
			if (onProgress != null) onProgress.remove(progressListener);
		}
		completeListener = value -> {
			if (pending == null) return;
			final receiver = pending;
			detach();
			receiver.complete(value);
		};
		errorListener = error -> {
			if (pending == null) return;
			final receiver = pending;
			detach();
			receiver.error(error);
		};
		progressListener = (loaded, total) -> {
			if (pending != null) pending.progress(loaded, total);
		};
		onComplete.add(completeListener, true);
		if (onError != null) onError.add(errorListener, true);
		if (onProgress != null) onProgress.add(progressListener);

		return promise.future;
	}

	/**
		Register a listener for when the `Future` completes.

		If the `Future` has already completed, this is called immediately with the result
		@param	listener	A callback method to receive the result value
		@return	The current `Future`
	**/
	public function onComplete(listener:T->Void):Future<T>
	{
		if (listener != null)
		{
			if (isComplete && !__listenersPending)
			{
				listener(value);
			}
			else if (!isError)
			{
				if (__completeListeners == null)
				{
					__completeListeners = new Array();
				}

				__completeListeners.push(listener);
			}
		}

		return this;
	}

	/**
		Register a listener for when the `Future` ends with an error state.

		If the `Future` has already ended with an error, this is called immediately with the error value
		@param	listener	A callback method to receive the error value
		@return	The current `Future`
	**/
	public function onError(listener:Dynamic->Void):Future<T>
	{
		if (listener != null)
		{
			if (isError && !__listenersPending)
			{
				listener(error);
			}
			else if (!isComplete)
			{
				if (__errorListeners == null)
				{
					__errorListeners = new Array();
				}

				__errorListeners.push(listener);
			}
		}

		return this;
	}

	/**
		Register a listener for when the `Future` updates progress.

		If the `Future` is already completed, this will not be called.
		@param	listener	A callback method to receive the progress value
		@return	The current `Future`
	**/
	public function onProgress(listener:Int->Int->Void):Future<T>
	{
		if (listener != null)
		{
			if (__progressListeners == null)
			{
				__progressListeners = new Array();
			}

			__progressListeners.push(listener);
		}

		return this;
	}

	/**
		Attempts to block on an asynchronous `Future`, returning when it is completed.
		@param	waitTime	(Optional) A timeout before this call will stop blocking
		@return	This current `Future`
	**/
	public function ready(waitTime:Int = -1):Future<T>
	{
		#if (lime_threads && !html5)
		#if target.threaded
		if (isComplete || isError)
		{
			return this;
		}
		else
		{
			var time = haxe.Timer.stamp();
			var end = time + waitTime / 1000;

			while (__waitingForWork && !isComplete && !isError && time <= end && PromiseWork.pending > 0)
			{
				PromiseWork.update();
				if (!isComplete && !isError) Sys.sleep(0.001);
				time = haxe.Timer.stamp();
			}

			return this;
		}
		#else
		return this;
		#end
		#else
		return this;
		#end
	}

	/**
		Attempts to block on an asynchronous `Future`, returning the completion value when it is finished.
		@param	waitTime	(Optional) A timeout before this call will stop blocking
		@return	The completion value, or `null` if the request timed out or blocking is not possible
	**/
	public function result(waitTime:Int = -1):Null<T>
	{
		ready(waitTime);

		if (isComplete)
		{
			return value;
		}
		else
		{
			return null;
		}
	}

	/**
		Chains two `Future` instances together, passing the result from the first
		as input for creating/returning a new `Future` instance of a new or the same type
	**/
	public function then<U>(next:T->Future<U>):Future<U>
	{
		if (isComplete)
		{
			try
			{
				return next(value);
			}
			catch (error:Dynamic)
			{
				final failed = new Promise<U>();
				return failed.error(error).future;
			}
		}
		else if (isError)
		{
			var future = new Future<U>();
			future.isError = true;
			future.error = error;
			return future;
		}
		else
		{
			var promise = new Promise<U>();

			onError(promise.error);
			onProgress(promise.progress);

			onComplete(function(val)
			{
				var future:Future<U>;
				try
				{
					future = next(val);
				}
				catch (error:Dynamic)
				{
					promise.error(error);
					return;
				}
				future.onError(promise.error);
				future.onComplete(promise.complete);
			});

			return promise.future;
		}
	}

	/**
		Decodes one of Lime's own assets on a background thread where threads are available. The
		decodes have a pool of their own, so an image or sound doesn't wait behind the application's
		futures, nor they behind it, as in Lime 8.4.
	**/
	@:noCompletion public static function __decode<T>(work:Void->T):Future<T>
	{
		#if (lime_threads && !html5)
		#if target.threaded
		final promise = new Promise<T>();
		final future = new Future<T>();
		promise.future = future;
		future.__waitingForWork = true;
		PromiseWork.runDecode(@:privateAccess FutureWork.runJob, cast work, promise.complete, promise.error);
		return future;
		#else
		return new Future(work, true);
		#end
		#else
		return new Future(work, true);
		#end
	}

	/**
		Creates a `Future` instance which has finished with an error value
		@param	error	The error value to set
		@return	A new `Future` instance
	**/
	public static function withError(error:Dynamic):Future<Dynamic>
	{
		var future = new Future<Dynamic>();
		future.isError = true;
		future.error = error;
		return future;
	}

	/**
		Creates a `Future` instance which has finished with a completion value
		@param	value	The completion value to set
		@return	A new `Future` instance
	**/
	public static function withValue<T>(value:T):Future<T>
	{
		var future = new Future<T>();
		future.isComplete = true;
		future.value = value;
		return future;
	}
}

#if (lime_threads && !html5)
#if target.threaded
/**
	The class that handles asynchronous `work` functions passed to `new Future()`.
**/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:dox(hide) class FutureWork
{

	public static var minThreads(default, set):Int = 0;
	public static var maxThreads(default, set):Int = 1;
	public static var activeJobs(get, never):Int;

	@:allow(lime.app.Future)
	private static function run<T>(work:Void->T, promise:Promise<T>):Void
	{
		PromiseWork.run(runJob, work, MULTI_THREADED, promise.complete, promise.error, promise.progress);
	}

	private static function runJob(work:Void->Dynamic, output:WorkOutput):Void
	{
		var value:Dynamic;
		try
		{
			value = work();
		}
		catch (error:Dynamic)
		{
			output.sendError(error);
			return;
		}
		output.sendComplete(value);
	}

	@:noCompletion private static inline function set_minThreads(value:Int):Int return minThreads = PromiseWork.minThreads = value;
	@:noCompletion private static inline function set_maxThreads(value:Int):Int return maxThreads = PromiseWork.maxThreads = value;
	@:noCompletion private static inline function get_activeJobs():Int return PromiseWork.active;
}
#end
#end
