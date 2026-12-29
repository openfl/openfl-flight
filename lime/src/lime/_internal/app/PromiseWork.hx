package lime._internal.app;

import lime.system.ThreadPool;
import lime.system.WorkOutput;
import lime.system.WorkOutput.State;
import lime.system.WorkOutput.ThreadMode;
import lime.system.WorkOutput.WorkFunction;

// The thread pools behind Promise.completeAsync and Future's work, in a module of their own: hxcpp has no class for
// the generic Promise, so a type in its module would include a header it never writes
@:access(lime.system.ThreadPool)
@:noCompletion class PromiseWork
{
	#if cpp
	// hxcpp includes the generic Promise's header in each of its specializations, and writes that header only where some
	// code makes a Promise<T> of a type parameter, as Future does. An app that only makes a Promise<DropAction> (window drag
	// and drop) dropped that code, and its build failed, so this keeps one
	@:keep private static function promiseClass<T>():lime.app.Promise<T>
		return new lime.app.Promise<T>();
	#end

	#if (lime_threads && !html5)
	#if target.threaded
	public static final settlement = new sys.thread.Mutex();
	#end
	#end
	static final receivers = new Map<Int, {complete:Dynamic->Dynamic, error:Dynamic->Dynamic, progress:Int->Int->Dynamic}>();
	static final decodeReceivers = new Map<Int, {complete:Dynamic->Dynamic, error:Dynamic->Dynamic, progress:Int->Int->Dynamic}>();
	static var pool:ThreadPool;
	// Lime 8.4 decodes its own images and sounds on a pool of their own, so they don't wait behind the
	// application's futures, nor those behind them (lime #2527)
	static var decodePool:ThreadPool;
	public static var minThreads(default, set):Int = 0;
	public static var maxThreads(default, set):Int = 1;
	public static var pending(default, null):Int = 0;
	public static var active(get, never):Int;

	public static function run(work:WorkFunction<State->WorkOutput->Void>, state:State, mode:ThreadMode, complete:Dynamic->Dynamic,
			error:Dynamic->Dynamic, progress:Int->Int->Dynamic):Int
	{
		if (pool == null) pool = makePool(minThreads, maxThreads, receivers);
		return start(pool, receivers, work, state, mode, complete, error, progress);
	}

	/** Runs one of Lime's own decodes on the decode pool **/
	public static function runDecode(work:WorkFunction<State->WorkOutput->Void>, state:State, complete:Dynamic->Dynamic, error:Dynamic->Dynamic):Int
	{
		if (decodePool == null) decodePool = makePool(0, 2, decodeReceivers);
		return start(decodePool, decodeReceivers, work, state, MULTI_THREADED, complete, error, (_, _) -> null);
	}

	static function makePool(min:Int, max:Int, targets:Map<Int, {complete:Dynamic->Dynamic, error:Dynamic->Dynamic, progress:Int->Int->Dynamic}>):ThreadPool
	{
		final created = new ThreadPool(min, max, MULTI_THREADED);
		created.onComplete.add(value -> finish(created, targets, value, true));
		created.onError.add(error -> finish(created, targets, error, false));
		created.onProgress.add(value -> {
			final receiver = targets.get(created.activeJob.id);
			if (receiver != null && Reflect.isObject(value) && Std.isOfType(value.progress, Int) && Std.isOfType(value.total, Int))
				receiver.progress(value.progress, value.total);
		});
		return created;
	}

	static function start(target:ThreadPool, targets:Map<Int, {complete:Dynamic->Dynamic, error:Dynamic->Dynamic, progress:Int->Int->Dynamic}>,
			work:WorkFunction<State->WorkOutput->Void>, state:State, mode:ThreadMode, complete:Dynamic->Dynamic, error:Dynamic->Dynamic,
			progress:Int->Int->Dynamic):Int
	{
		final id = target.run(work, state, mode);
		targets.set(id, {complete: complete, error: error, progress: progress});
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
		else if (decodeReceivers.remove(id))
		{
			pending--;
			decodePool.cancelJob(id);
		}
	}

	public static function update():Void
	{
		if (!ThreadPool.isMainThread()) return;
		if (pool != null) pool.__update(0);
		if (decodePool != null) decodePool.__update(0);
	}

	static function finish(source:ThreadPool, targets:Map<Int, {complete:Dynamic->Dynamic, error:Dynamic->Dynamic, progress:Int->Int->Dynamic}>,
			value:Dynamic, succeeded:Bool):Void
	{
		final id = source.activeJob.id;
		final receiver = targets.get(id);
		if (receiver == null) return;
		targets.remove(id);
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
