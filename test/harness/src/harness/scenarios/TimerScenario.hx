package harness.scenarios;

import openfl.events.TimerEvent;
import openfl.utils.Timer;

class TimerScenario {
	public static function run():Dynamic {
		var result = base();
		var singleRepeat:Dynamic = null;
		var infiniteRepeat:Dynamic = null;
		testSingleRepeat(function(value) singleRepeat = value);
		testInfiniteRepeat(function(value) infiniteRepeat = value);
		result.singleRepeat = singleRepeat;
		result.infiniteRepeat = infiniteRepeat;
		return result;
	}

	// A browser cannot pump its timers synchronously: the same steps, each continuing when its timer has fired
	public static function runAsync(done:Dynamic->Void, fail:Dynamic->Void):Void {
		#if (js && !nodejs)
		asyncFail = fail;
		var result = base();
		testSingleRepeat(function(singleRepeat) {
			result.singleRepeat = singleRepeat;
			testInfiniteRepeat(function(infiniteRepeat) {
				result.infiniteRepeat = infiniteRepeat;
				done(result);
			});
		});
		#else
		var result:Dynamic = null;
		try {
			result = run();
		} catch (error:Dynamic) {
			fail(error);
			return;
		}
		done(result);
		#end
	}

	#if (js && !nodejs)
	private static var asyncFail:Dynamic->Void;
	#end

	private static function base():Dynamic {
		var timer = new Timer(25, 3);
		var initial = describe(timer);

		timer.delay = 40;
		timer.repeatCount = 5;
		var updated = describe(timer);

		timer.delay = 0;
		timer.repeatCount = 0;
		var unlimited = describe(timer);

		return {
			initial: initial,
			updated: updated,
			unlimited: unlimited,
			singleRepeat: null,
			infiniteRepeat: null
		};
	}

	private static function testSingleRepeat(then:Dynamic->Void):Void {
		var timer = new Timer(1, 1);
		var eventTypes:Array<String> = [];
		var counts:Array<Int> = [];
		var runningDuringTimer:Array<Bool> = [];
		var completeCount = 0;
		timer.addEventListener(TimerEvent.TIMER, function(event:TimerEvent):Void {
			eventTypes.push(event.type);
			counts.push(timer.currentCount);
			runningDuringTimer.push(timer.running);
			event.updateAfterEvent();
		});
		timer.addEventListener(TimerEvent.TIMER_COMPLETE, function(event:TimerEvent):Void {
			eventTypes.push(event.type);
			completeCount++;
		});

		var runningBeforeStart = timer.running;
		timer.start();
		var runningAfterStart = timer.running;
		timer.start();
		var runningAfterSecondStart = timer.running;
		pumpUntil(function():Bool return completeCount == 1, function():Void {
		var afterCompletion = describe(timer);
		timer.reset();

		then({
			delayIsMinimum: timer.delay,
			runningBeforeStart: runningBeforeStart,
			runningAfterStart: runningAfterStart,
			runningAfterSecondStart: runningAfterSecondStart,
			eventTypes: eventTypes,
			counts: counts,
			runningDuringTimer: runningDuringTimer,
			completeCount: completeCount,
			afterCompletion: afterCompletion,
			currentCountAfterReset: timer.currentCount,
			runningAfterReset: timer.running
		});
		});
	}

	private static function testInfiniteRepeat(then:Dynamic->Void):Void {
		var timer = new Timer(1, 0);
		var eventTypes:Array<String> = [];
		var counts:Array<Int> = [];
		var completeCount = 0;
		timer.addEventListener(TimerEvent.TIMER, function(event:TimerEvent):Void {
			eventTypes.push(event.type);
			counts.push(timer.currentCount);
			if (counts.length == 3) timer.stop();
		});
		timer.addEventListener(TimerEvent.TIMER_COMPLETE, function(_):Void completeCount++);

		timer.start();
		var runningAfterStart = timer.running;
		timer.start();
		var runningAfterSecondStart = timer.running;
		pumpUntil(function():Bool return counts.length == 3, function():Void {
		var afterStop = describe(timer);
		timer.reset();

		then({
			runningAfterStart: runningAfterStart,
			runningAfterSecondStart: runningAfterSecondStart,
			eventTypes: eventTypes,
			counts: counts,
			completeCount: completeCount,
			afterStop: afterStop,
			currentCountAfterReset: timer.currentCount
		});
		});
	}

	private static function pumpUntil(done:Void->Bool, then:Void->Void):Void {
		var deadline = haxe.Timer.stamp() + 1;
		#if (js && !nodejs)
		function poll():Void {
			if (done()) {
				then();
			} else if (haxe.Timer.stamp() >= deadline) {
				asyncFail("Timer scenario timed out");
			} else {
				haxe.Timer.delay(poll, 2);
			}
		}
		poll();
		#else
		while (!done()) {
			if (haxe.Timer.stamp() >= deadline) throw "Timer scenario timed out";
			Sys.sleep(0.002);
			@:privateAccess haxe.MainLoop.tick();
			#if target.threaded
			sys.thread.Thread.current().events.progress();
			#end
		}
		then();
		#end
	}

	private static function describe(timer:Timer):Dynamic {
		return {
			delay: timer.delay,
			repeatCount: timer.repeatCount,
			currentCount: timer.currentCount,
			running: timer.running
		};
	}
}
