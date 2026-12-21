package lime._internal.backend.flight;

#if (lime >= "8.4.0-rc.1")
import lime.app.BusyWaitMode;
import lime.app.FrameOptions;
import lime.app.FrameProfile;
import lime.app.TimePrecision;
import lime.app.UncapMode;
import lime.app.VSyncMode;

/**
	How the desktop main loop paces its frames, as Lime 8.4's native application configures it from
	`Application.frameProfile`, `frameOptions`, `vsyncMode` and `Window.frameRate`
	(`NativeApplication.configureFrameTiming`). The loop asks it when the next frame is due and how to wait for it.

	The loop polls Flight's host for events between frames, so a wait is broken into short sleeps, after which the
	events that came are handled. The profile sets how short: input wakes the precision and balanced profiles within
	a millisecond or two, and the low-energy profile within 8 milliseconds, as Lime's profiles do on Windows.
**/
class FramePacing
{
	public var profile(default, null):FrameProfile = BALANCED;
	public var frameRate(default, null):Float = 60;
	public var timePrecision(default, null):TimePrecision = AUTO;
	public var busyWait(default, null):BusyWaitMode = AUTO;
	public var uncapMode(default, null):UncapMode = OFF;
	public var backgroundFrameRate(default, null):Float = 30;
	public var idleFrameRate(default, null):Float = 0;
	public var vsyncMode(default, null):VSyncMode = OFF;

	// A frame, or a delivery between frames, asked for from any thread. Single-threaded targets, such as HTML5, need
	// no lock
	private final requestLock = new RequestLock();
	private var requested = false;
	private var deliveryRequested = false;

	public function new() {}

	public function configure(profile:FrameProfile, frameRate:Float, options:FrameOptions):Void
	{
		this.profile = profile ?? BALANCED;
		this.frameRate = frameRate;
		timePrecision = options?.timePrecision ?? AUTO;
		busyWait = options?.busyWait ?? AUTO;
		uncapMode = options?.uncapMode ?? OFF;
		backgroundFrameRate = options?.backgroundFrameRate ?? 30;
		idleFrameRate = options?.idleFrameRate ?? 0;
	}

	public function setVSyncMode(mode:VSyncMode):Void
	{
		vsyncMode = mode ?? OFF;
	}

	/** Asks for a frame, from any thread **/
	public function request():Void
	{
		requestLock.acquire();
		requested = true;
		requestLock.release();
	}

	/** Asks for what threads handed over to be delivered on the main thread, from any thread **/
	public function requestDelivery():Void
	{
		requestLock.acquire();
		deliveryRequested = true;
		requestLock.release();
	}

	/** Whether a delivery was asked for since the last, which the caller now makes **/
	public function takeDelivery():Bool
	{
		requestLock.acquire();
		final result = deliveryRequested;
		deliveryRequested = false;
		requestLock.release();
		return result;
	}

	/** Whether a frame was asked for since the last one, which this one answers **/
	public function takeRequest():Bool
	{
		requestLock.acquire();
		final result = requested;
		requested = false;
		requestLock.release();
		return result;
	}

	private function peekRequest():Bool
	{
		requestLock.acquire();
		final result = requested;
		requestLock.release();
		return result;
	}

	/** Milliseconds now, whole ones with `TimePrecision.MILLISECOND` **/
	public function now():Float
	{
		final stamp = haxe.Timer.stamp() * 1000;
		return timePrecision == MILLISECOND ? Math.ffloor(stamp) : stamp;
	}

	public var uncapped(get, never):Bool;

	private function get_uncapped():Bool
	{
		return profile == UNCAPPED || uncapMode == SOFT || uncapMode == HARD;
	}

	/**
		The rate frames come at: the frame rate, or the background frame rate while no window can be seen, or none for
		an uncapped loop. 0 is no limit.
	**/
	public function rate(seen:Bool):Float
	{
		var rate = uncapped ? 0.0 : frameRate;
		// The background rate applies whatever the profile; 0 keeps the full rate, and a rate at or above the frame
		// rate changes nothing
		if (!seen && backgroundFrameRate > 0 && (rate <= 0 || backgroundFrameRate < rate)) rate = backgroundFrameRate;
		return rate;
	}

	/**
		When the next frame is due, in milliseconds, after one at `last`. With an idle frame rate, frames that were not
		asked for come at it, and one asked for comes as soon as the frame rate allows.
	**/
	public function nextFrame(last:Float, seen:Bool):Float
	{
		final rate = rate(seen);
		final due = rate > 0 ? last + 1000 / rate : last;
		if (idleFrameRate > 0 && (rate <= 0 || idleFrameRate < rate) && !peekRequest()) return Math.max(due, last + 1000 / idleFrameRate);
		return due;
	}

	/** Whether the loop busy-waits the last millisecond before a frame **/
	public var busyWaits(get, never):Bool;

	private function get_busyWaits():Bool
	{
		return busyWait == ON || (busyWait == AUTO && profile == PRECISION);
	}

	/** The longest the loop sleeps before it looks for events again **/
	public var pollInterval(get, never):Float;

	private function get_pollInterval():Float
	{
		return switch (profile)
		{
			case LOW_ENERGY: 0.008;
			case PRECISION: 0.001;
			default: 0.002;
		}
	}

	/**
		Waits until `due` or until it is time to look for events, whichever is first. Returns at once for a hard
		uncapped loop, which polls for events instead of waiting.
	**/
	public function wait(due:Float):Void
	{
		if (uncapMode == HARD) return;
		final remaining = (due - now()) / 1000;
		if (remaining <= 0) return;
		if (busyWaits && remaining <= 0.001)
		{
			while (now() < due) {}
			return;
		}
		// A frame asked for while waiting ends an idle wait at the next look. Only the desktop loop waits; the
		// browser's animation frames pace HTML5
		#if sys
		Sys.sleep(Math.min(busyWaits ? remaining - 0.001 : remaining, pollInterval));
		#end
	}
}
#end

#if target.threaded
private typedef RequestLock = sys.thread.Mutex;
#else
private class RequestLock
{
	public function new() {}

	public inline function acquire():Void {}

	public inline function release():Void {}
}
#end
