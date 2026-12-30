package system;

import lime.app.Application;
import lime.system.Display;
import lime.system.System;
import utest.Assert;
import utest.Test;

/**
	lime-flight's own case beside Lime 8.4.0's DisplayTest. A connected display reaches Display.onConnect with its index
	as the application reads the event, not as SDL queued it, since stock's SDLApplication finds a connected display by
	what it is (Lime's DesktopSourceTest.testAConnectedDisplayIsNotLookedUpByALateIndex): an index taken when SDL queues
	the event is stale once a display before it goes in the same pump.
**/
class DisplayConnectFlightTest extends Test
{
	public function new()
	{
		super();
	}

	#if (openfl_flight_native_host && (hl || cpp) && !macro)
	// Displays can't be plugged in under Xvfb, so the events are pushed to SDL's queue together, before the loop's
	// next pass reads them: two connects of display 0, and a connect of an SDL display ID that is not listed, as a
	// display that has gone again by the time the event is read
	@:timeout(5000)
	public function testTwoDisplaysConnectedInOnePumpAreEachRead(async:utest.Async):Void
	{
		var heard = [];
		var connect = function(display:Display) heard.push("connect " + display.id);
		Display.onConnect.add(connect);

		// The application watches SDL's display events once its window's host is attached, which the loop's first
		// update follows; a case that runs first would otherwise push before anything watches
		Application.current.onUpdate.add(function(_)
		{
			var pushed = push(0) && push(0) && lime._internal.flight.DesktopDisplayOrientation.pushSdl(DISPLAY_CONNECTED, GONE, 0);

			haxe.Timer.delay(function()
			{
				Display.onConnect.remove(connect);
				Assert.isTrue(pushed, "the display events could not be pushed");
				// Without a display, as on headless runners, none can be read
				Assert.equals(System.numDisplays > 0 ? "connect 0|connect 0" : "", heard.join("|"));
				async.done();
			}, 300);
		}, true);
	}

	private static inline var SDL_DISPLAYEVENT = 0x150;
	private static inline var DISPLAY_CONNECTED = 2;
	// An SDL display ID no display has (SDL numbers displays from 1; bit 30 is the overlay's mark for a Lime index)
	private static inline var GONE = 0x3FFF0000;

	/** Pushes SDL 2's display connected event for a Lime display index, as Lime's DisplayTest does **/
	private static function push(display:Int):Bool
	{
		return @:privateAccess lime._internal.backend.native.NativeCFFI.lime_application_test_push_event(SDL_DISPLAYEVENT, display, DISPLAY_CONNECTED, 0,
			0.0, 0.0, 0.0, "");
	}
	#end
}
