/*
 * Copyright (C)2005-2019 Haxe Foundation
 *
 * Permission is hereby granted, free of charge, to any person obtaining a
 * copy of this software and associated documentation files (the "Software"),
 * to deal in the Software without restriction, including without limitation
 * the rights to use, copy, modify, merge, publish, distribute, sublicense,
 * and/or sell copies of the Software, and to permit persons to whom the
 * Software is furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in
 * all copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING
 * FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
 * DEALINGS IN THE SOFTWARE.
 */

package haxe;

// lime-flight's haxe.Timer, as Lime 8.4 ships one (MIT). Without lime_cffi it is Haxe's own class, below unchanged
// from Haxe 4.3.7's standard library (MIT). With lime_cffi it is Lime's contract on Flight's loop.
#if (!lime_cffi || macro)
// Each (target.threaded && !cppia) of Haxe's own Timer is asked as target.threaded alone, inside or after cppia, which
// Haxe 3 can parse (Lime 8.4.0's HaxeThreeSourceTest)
#if target.threaded
#if !cppia
import sys.thread.Thread;
import sys.thread.EventLoop;
#end
#end

/**
	The `Timer` class allows you to create asynchronous timers on platforms that
	support events.

	The intended usage is to create an instance of the `Timer` class with a given
	interval, set its `run()` method to a custom function to be invoked and
	eventually call `stop()` to stop the `Timer`.

	Note that a running `Timer` may or may not prevent the program to exit
	automatically when `main()` returns.

	It is also possible to extend this class and override its `run()` method in
	the child class.

	Notice for threaded targets:
	`Timer` instances require threads they were created in to run with Haxe's event loops.
	Main thread of a Haxe program always contains an event loop. For other cases use 
	`sys.thread.Thread.createWithEventLoop` and `sys.thread.Thread.runWithEventLoop` methods.
**/
class Timer {
	#if (flash || js)
	private var id:Null<Int>;
	#elseif cppia
	private var event:MainLoop.MainEvent;
	#elseif target.threaded
	var thread:Thread;
	var eventHandler:EventHandler;
	#else
	private var event:MainLoop.MainEvent;
	#end

	/**
		Creates a new timer that will run every `time_ms` milliseconds.

		After creating the Timer instance, it calls `this.run` repeatedly,
		with delays of `time_ms` milliseconds, until `this.stop` is called.

		The first invocation occurs after `time_ms` milliseconds, not
		immediately.

		The accuracy of this may be platform-dependent.
	**/
	public function new(time_ms:Int) {
		#if flash
		var me = this;
		id = untyped __global__["flash.utils.setInterval"](function() {
			me.run();
		}, time_ms);
		#elseif js
		var me = this;
		id = untyped setInterval(function() me.run(), time_ms);
		#elseif cppia
		var dt = time_ms / 1000;
		event = MainLoop.add(function() {
			@:privateAccess event.nextRun += dt;
			run();
		});
		event.delay(dt);
		#elseif target.threaded
		thread = Thread.current();
		eventHandler = thread.events.repeat(() -> this.run(), time_ms);
		#else
		var dt = time_ms / 1000;
		event = MainLoop.add(function() {
			@:privateAccess event.nextRun += dt;
			run();
		});
		event.delay(dt);
		#end
	}

	/**
		Stops `this` Timer.

		After calling this method, no additional invocations of `this.run`
		will occur.

		It is not possible to restart `this` Timer once stopped.
	**/
	public function stop() {
		#if (flash || js)
		if (id == null)
			return;
		#if flash
		untyped __global__["flash.utils.clearInterval"](id);
		#elseif js
		untyped clearInterval(id);
		#end
		id = null;
		#elseif cppia
		if (event != null) {
			event.stop();
			event = null;
		}
		#elseif target.threaded
		thread.events.cancel(eventHandler);
		#else
		if (event != null) {
			event.stop();
			event = null;
		}
		#end
	}

	/**
		This method is invoked repeatedly on `this` Timer.

		It can be overridden in a subclass, or rebound directly to a custom
		function:

		```haxe
		var timer = new haxe.Timer(1000); // 1000ms delay
		timer.run = function() { ... }
		```

		Once bound, it can still be rebound to different functions until `this`
		Timer is stopped through a call to `this.stop`.
	**/
	public dynamic function run() {}

	/**
		Invokes `f` after `time_ms` milliseconds.

		This is a convenience function for creating a new Timer instance with
		`time_ms` as argument, binding its `run()` method to `f` and then stopping
		`this` Timer upon the first invocation.

		If `f` is `null`, the result is unspecified.
	**/
	public static function delay(f:Void->Void, time_ms:Int) {
		var t = new haxe.Timer(time_ms);
		t.run = function() {
			t.stop();
			f();
		};
		return t;
	}

	/**
		Measures the time it takes to execute `f`, in seconds with fractions.

		This is a convenience function for calculating the difference between
		`Timer.stamp()` before and after the invocation of `f`.

		The difference is passed as argument to `Log.trace()`, with `"s"` appended
		to denote the unit. The optional `pos` argument is passed through.

		If `f` is `null`, the result is unspecified.
	**/
	public static function measure<T>(f:Void->T, ?pos:PosInfos):T {
		var t0 = stamp();
		var r = f();
		Log.trace((stamp() - t0) + "s", pos);
		return r;
	}

	/**
		Returns a timestamp, in seconds with fractions.

		The value itself might differ depending on platforms, only differences
		between two values make sense.
	**/
	public static inline function stamp():Float {
		#if flash
		return flash.Lib.getTimer() / 1000;
		#elseif js
		#if nodejs
		var hrtime = js.Syntax.code('process.hrtime()'); // [seconds, remaining nanoseconds]
		return hrtime[0] + hrtime[1] / 1e9;
		#else
		return @:privateAccess HxOverrides.now() / 1000;
		#end
		#elseif cpp
		return untyped __global__.__time_stamp();
		#elseif python
		return Sys.cpuTime();
		#elseif sys
		return Sys.time();
		#else
		return 0;
		#end
	}
}
#else
#if target.threaded
import sys.thread.EventLoop;
import sys.thread.EventLoop.EventHandler;
import sys.thread.Mutex;
import sys.thread.Thread;
#end

/**
	Lime 8.4's timer: each runs from `sRunningTimers`, firing when `getMS()` reaches its `mFireAt`, so code that
	advances Lime's timers itself, as OpenFL's socket tests do, sees the fields Lime has. Each is also driven by
	its thread's event loop, as Haxe's own timers are, which Flight's desktop loops run for openfl-flight and
	lime-flight alike. A timer is fired only when it is due, so one advanced by hand is not fired again.
**/
class Timer
{
	private static var sRunningTimers:Array<Timer> = [];
	#if target.threaded
	private static final sLock = new Mutex();
	// The thread the application starts on, whose loop runs the timers of threads that have none
	private static final sMainThread = Thread.current();
	#end

	private var mTime:Float;
	private var mFireAt:Float;
	private var mRunning:Bool;
	#if target.threaded
	private var thread:Thread;
	private var eventHandler:EventHandler;
	#else
	private var event:MainLoop.MainEvent;
	#end

	public function new(time:Float)
	{
		mTime = time;
		mFireAt = getMS() + mTime;
		mRunning = true;
		#if target.threaded
		sLock.acquire();
		sRunningTimers.push(this);
		sLock.release();
		// A thread made with Thread.create has no event loop; as in Lime 8.4, where every timer runs from the
		// application's loop, its timers run on the main thread's
		thread = Thread.current();
		var events:EventLoop = null;
		try events = thread.events catch (_:Dynamic) {}
		if (events == null)
		{
			thread = sMainThread;
			events = thread.events;
		}
		eventHandler = events.repeat(__fire, Std.int(Math.max(1, Math.ceil(time))));
		#else
		sRunningTimers.push(this);
		var interval = Math.max(1, time) / 1000;
		event = MainLoop.add(function()
		{
			@:privateAccess event.nextRun += interval;
			__fire();
		});
		event.delay(interval);
		#end
	}

	public static function delay(f:Void->Void, time:Int)
	{
		var t = new Timer(time);

		t.run = function()
		{
			t.stop();
			f();
		};

		return t;
	}

	private static function getMS():Float
	{
		// As Lime 8.4: the clock of System.getTimer(), in milliseconds since the application started. It runs at
		// the rate of the clock Haxe's event loops keep, which drive the timers.
		return @:privateAccess lime.system.System.__clock();
	}

	public static function measure<T>(f:Void->T, ?pos:PosInfos):T
	{
		var t0 = stamp();
		var r = f();
		Log.trace((stamp() - t0) + "s", pos);
		return r;
	}

	dynamic public function run() {}

	public static inline function stamp():Float
	{
		return getMS() / 1000;
	}

	public function stop():Void
	{
		if (!mRunning) return;
		mRunning = false;
		#if target.threaded
		thread.events.cancel(eventHandler);
		sLock.acquire();
		sRunningTimers.remove(this);
		sLock.release();
		#else
		if (event != null) event.stop();
		event = null;
		sRunningTimers.remove(this);
		#end
	}

	@:noCompletion private function __check(inTime:Float)
	{
		if (inTime >= mFireAt)
		{
			mFireAt += mTime;
			run();
		}
	}

	private function __fire():Void
	{
		if (!mRunning) return;
		var now = getMS();
		// The loop's clock and this one are the same; a millisecond of slack covers its rounding
		if (now + 1 < mFireAt) return;
		// One that fell more than a period behind keeps no more than a period of the runs it missed, as Lime's does
		if (now - mFireAt > mTime) mFireAt = now - mTime;
		mFireAt += mTime;
		run();
	}
}
#end
