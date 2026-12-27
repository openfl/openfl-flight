import lime.ui.Touch;
import openfl.display.Application;
import openfl.events.Event;
import openfl.events.TouchEvent;
#if js
import js.Browser;
import js.html.PointerEvent;
import js.html.Touch as DomTouch;
import js.html.TouchEvent as DomTouchEvent;
#else
import lime._internal.flight.FlightDesktopPointerInput.FlightDesktopPointerAction;
#end

class SharedLimeTouchSmoke
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final limeApp = new TouchApplication();
		final app = new Application();
		final attributes:Dynamic = {width: 200, height: 100, title: "Shared Lime touch"};
		#if js
		final canvas = Browser.document.createCanvasElement();
		Browser.document.body.appendChild(canvas);
		attributes.element = canvas;
		#else
		attributes.storageRoot = Sys.args()[0];
		attributes.flightBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		#end
		final window = app.createWindow(attributes);
		// openfl's Window is the lime Window, as in stock OpenFL; the separate lime Application owns none
		final shared:lime.ui.Window = window;
		final limeTouches:Array<String> = [];
		final mouse:Array<String> = [];
		var first:Touch = null;
		var stageTouches = 0;
		function record(action:String, touch:Touch):Void
		{
			if (action == "start" && first == null) first = touch;
			if (touch.id == (#if js 31 #else 499 #end) && touch != first) throw "The primary Lime contact changed object identity.";
			limeTouches.push('${action}:${touch.device}:${touch.id}:${touch.x}:${touch.y}:${touch.dx}:${touch.dy}:${touch.pressure}');
		}
		Touch.onStart.add(touch -> record("start", touch));
		Touch.onMove.add(touch -> record("move", touch));
		Touch.onEnd.add(touch -> record("end", touch));
		Touch.onCancel.add(touch -> record("cancel", touch));
		shared.onMouseDown.add((x, y, _) -> mouse.push('down:$x:$y'));
		shared.onMouseMove.add((x, y) -> mouse.push('move:$x:$y'));
		shared.onMouseUp.add((x, y, _) -> mouse.push('up:$x:$y'));
		for (type in [TouchEvent.TOUCH_BEGIN, TouchEvent.TOUCH_MOVE, TouchEvent.TOUCH_END])
			window.stage.addEventListener(type, _ -> stageTouches++);
		var ran = false;
		window.stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (ran) return;
			ran = true;
			mouse.resize(0);
			#if js
			canvas.style.width = "100px";
			canvas.style.height = "64px";
			final bounds = canvas.getBoundingClientRect();
			function send(action:String, id:Int, x:Float, y:Float, pressure:Float):Void
			{
				final clientX = Std.int(bounds.left + bounds.width * x);
				final clientY = Std.int(bounds.top + bounds.height * y);
				final touch = new DomTouch({identifier: id, target: canvas, clientX: clientX, clientY: clientY, force: pressure});
				if (canvas.dispatchEvent(new DomTouchEvent(action, {changedTouches: [touch], bubbles: true, cancelable: true})))
					throw "The Lime touch handler did not cancel the native browser default.";
				#if !harness_capture
				final pointer = switch (action)
				{
					case "touchstart": "pointerdown";
					case "touchmove": "pointermove";
					case "touchend": "pointerup";
					default: "pointercancel";
				};
				canvas.dispatchEvent(new PointerEvent(pointer, {pointerType: "touch", pointerId: id, isPrimary: id == 31,
					clientX: clientX, clientY: clientY, pressure: pressure, bubbles: true}));
				#end
			}
			send("touchstart", 31, 0.25, 0.5, 0.5);
			send("touchstart", 42, 0.75, 0.5, 0.25);
			send("touchmove", 31, 0.5, 0.625, 0.75);
			send("touchend", 31, 0.5, 0.625, 0);
			send("touchcancel", 42, 0.75, 0.5, 0);
			final expected = ["start:0:31:0.25:0.5:0:0:0.5", "start:0:42:0.75:0.5:0:0:0.25", "move:0:31:0.5:0.625:0.25:0.125:0.75",
				"end:0:31:0.5:0.625:0:0:0", "cancel:0:42:0.75:0.5:0:0:0"];
			if (mouse.join(",") != "down:50:50,move:100:62.5,up:100:62.5") throw 'Unexpected Lime mouse emulation $mouse.';
			#if !harness_capture
			if (stageTouches != 5) throw 'OpenFL and Lime did not receive independent browser contact streams. Saw $stageTouches.';
			#end
			#else
			function send(action:FlightDesktopPointerAction, id:Int, finger:Int, device:Int, x:Float, y:Float, pressure:Float,
					dx:Float = 0, dy:Float = 0):Void
			{
				@:privateAccess window.__desktopHost.input.pointer.dispatch({action: action, button: 0, control: false, alt: false, shift: false,
					command: false, x: x, y: y, deltaX: 0, deltaY: 0, timeStamp: 0, wheelPixels: false, fromTouch: false,
					contact: {id: id, fingerId: finger, deviceId: device, pressure: pressure, width: 0, height: 0, dx: dx, dy: dy}});
			}
			send(DOWN, 1, 499, 51, 50, 50, 0.5);
			send(DOWN, 2, 777, 81, 150, 50, 0.25);
			send(MOVE, 1, 499, 51, 150, 75, 0.75, 25, 12.5);
			send(UP, 1, 499, 51, 150, 75, 0);
			send(CANCEL, 2, 777, 81, 150, 50, 0);
			final delta = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND") == "winit" ? "0.5:0.25" : "0.125:0.125";
			final expected = ["start:51:499:0.25:0.5:0:0:0.5", "start:81:777:0.75:0.5:0:0:0.25", 'move:51:499:0.75:0.75:$delta:0.75',
				"end:51:499:0.75:0.75:0:0:0", "cancel:81:777:0.75:0.5:0:0:0"];
			if (stageTouches != 5 || mouse.length != 0) throw 'Unexpected native OpenFL contact or mouse count $stageTouches, $mouse.';
			#end
			if (limeTouches.join(";") != expected.join(";")) throw 'Unexpected Lime touch trace $limeTouches.';
			if (limeApp.actions.join(",") != "start,start,move,end,cancel") throw 'Incorrect Lime Application touch overrides ${limeApp.actions}.';
			#if js
			Browser.document.body.dataset.limeTouch = limeTouches.join(";");
			#else
			Sys.println(limeTouches.join(";"));
			Sys.println("PASS shared Lime and OpenFL desktop touch");
			haxe.Timer.delay(window.close, 0);
			#end
		});
		#if (sys || harness_capture)
		app.exec();
		#end
	}
}

private class TouchApplication extends lime.app.Application
{
	public final actions:Array<String> = [];
	public override function onTouchStart(touch:Touch):Void actions.push("start");
	public override function onTouchMove(touch:Touch):Void actions.push("move");
	public override function onTouchEnd(touch:Touch):Void actions.push("end");
	public override function onTouchCancel(touch:Touch):Void actions.push("cancel");
}
