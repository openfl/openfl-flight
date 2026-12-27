import openfl.Lib;
import openfl.display.Application;
import openfl.display.Sprite;
import openfl.display.StageAlign;
import openfl.display.StageScaleMode;
import openfl.events.Event;
import openfl.events.EventPhase;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;
import openfl.ui.Multitouch;
import openfl.ui.MultitouchInputMode;
#if harness_capture
import lime.ui.Touch;
#else
import lime._internal.flight.FlightDesktopPointerInput.FlightDesktopPointerAction;
#end

class PublicDesktopStageContactProbe
{
	static function main():Void
	{
		#if harness_capture
		Sys.println(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final window = app.createWindow(cast {title: "OpenFL desktop contact probe", width: 200, height: 100
			#if !harness_capture
			, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND"), storageRoot: Sys.args()[0]
			#end
		});
		final stage = window.stage;
		@:privateAccess stage.__setLogicalSize(160, 100);
		stage.align = StageAlign.BOTTOM_RIGHT;
		stage.scaleMode = StageScaleMode.SHOW_ALL;
		Multitouch.inputMode = MultitouchInputMode.TOUCH_POINT;

		final received:Array<String> = [];
		var captureCount = 0;
		var mouseClicks = 0;
		final left = box(20, "left");
		final right = box(90, "right");
		for (type in [TouchEvent.TOUCH_BEGIN, TouchEvent.TOUCH_MOVE, TouchEvent.TOUCH_END, TouchEvent.TOUCH_TAP])
		{
			stage.addEventListener(type, event -> {
				if (event.eventPhase != EventPhase.CAPTURING_PHASE) throw "Incorrect Stage touch capture phase.";
				captureCount++;
			}, true);
			for (target in [left, right]) target.addEventListener(type, event -> {
				if (event.eventPhase != EventPhase.AT_TARGET || captureCount != received.length + 1 || event.target != target
					|| event.localX != 10 || event.localY != 10 || event.stageX != target.x + 10 || event.stageY != 30
					|| event.sizeX != 1 || event.sizeY != 1 || event.cancelable || !event.bubbles)
					throw 'Incorrect desktop touch delivery for ${event.type} at ${event.stageX}, ${event.stageY}.';
				received.push('${event.type}:${target.name}:${event.touchPointID}:${event.isPrimaryTouchPoint}:${event.pressure}');
			});
		}
		left.addEventListener(MouseEvent.CLICK, _ -> mouseClicks++);

		var ran = false;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (ran) return;
			ran = true;
			#if harness_capture
			final contacts:Map<Int, Touch> = [];
			#end
			function send(action:Int, id:Int, x:Float, pressure:Float):Void
			{
				#if harness_capture
				var contact = contacts.get(id);
				if (contact == null)
				{
					contact = new Touch(x / window.width, 30.49 / window.height, id, 0, 0, pressure, 0);
					contacts.set(id, contact);
				}
				contact.x = x / window.width;
				contact.pressure = pressure;
				switch (action)
				{
					case 1: Touch.onStart.dispatch(contact);
					case 2: Touch.onEnd.dispatch(contact);
					case 3: Touch.onCancel.dispatch(contact);
					default: Touch.onMove.dispatch(contact);
				}
				#else
				final nativeAction:FlightDesktopPointerAction = switch (action)
				{
					case 1: DOWN;
					case 2: UP;
					case 3: CANCEL;
					default: MOVE;
				};
				@:privateAccess window.__onDesktopPointer({action: nativeAction, button: 0, control: false, alt: false, shift: false,
					command: false, x: x, y: 30.49, deltaX: 0, deltaY: 0, timeStamp: 0, wheelPixels: false, fromTouch: false,
					contact: {id: id, fingerId: id, deviceId: 0, width: 0, height: 0, pressure: pressure, dx: 0, dy: 0}});
				#end
			}

			send(1, 7, 70.49, 0.5);
			send(1, 42, 140.49, 0.25);
			send(0, 7, 140.49, 0.75);
			send(2, 42, 140.49, 0);
			send(2, 7, 140.49, 0);
			Multitouch.inputMode = MultitouchInputMode.NONE;
			send(1, 12, 70.49, 0.5);
			send(2, 12, 70.49, 0);
			final expected = ["touchBegin:left:7:true:0.5", "touchBegin:right:42:false:0.25", "touchMove:right:7:true:0.75",
				"touchEnd:right:42:false:0", "touchTap:right:42:false:0", "touchEnd:right:7:true:0", "touchBegin:left:12:true:0.5",
				"touchEnd:left:12:true:0", "touchTap:left:12:true:0"];
			if (received.join(";") != expected.join(";")) throw 'Unexpected desktop touch trace $received.';
			Sys.println(received.join(";"));

			#if !harness_capture
			Multitouch.inputMode = MultitouchInputMode.TOUCH_POINT;
			send(1, 12, 70.49, 0.5);
			send(3, 12, 70.49, 0);
			send(2, 12, 70.49, 0);
			for (action in [FlightDesktopPointerAction.DOWN, FlightDesktopPointerAction.UP])
				@:privateAccess window.__onDesktopPointer({action: action, button: 0, control: false, alt: false, shift: false,
					command: false, x: 70, y: 30, deltaX: 0, deltaY: 0, timeStamp: 1, wheelPixels: false, fromTouch: true, contact: null});
			if (received.length != expected.length + 2 || received[received.length - 1] != "touchEnd:left:12:true:0.5" || mouseClicks != 1)
				throw 'Touch cancellation or SDL mouse emulation produced an unexpected event. $received';
			send(1, 27, 70.49, 0.5);
			send(1, 28, 140.49, 0.25);
			@:privateAccess stage.__windowFocusOut();
			send(2, 27, 70.49, 0);
			send(2, 28, 140.49, 0);
			final cancelled = received.slice(expected.length + 4);
			if (cancelled.length != 2 || cancelled.indexOf("touchEnd:left:27:true:0.5") == -1
				|| cancelled.indexOf("touchEnd:right:28:false:0.25") == -1)
				throw 'Focus loss did not cancel both desktop contacts. $cancelled';
			send(1, 28, 140.49, 0.5);
			if (received[received.length - 1] != "touchBegin:right:28:true:0.5") throw "A new contact did not become primary after focus loss.";
			#end
			Sys.println("PASS public desktop direct touch");
			haxe.Timer.delay(window.close, 0);
		});
		app.exec();
	}

	private static function box(x:Float, name:String):Sprite
	{
		final result = new Sprite();
		result.name = name;
		result.x = x;
		result.y = 20;
		result.graphics.beginFill(0x44AA88);
		result.graphics.drawRect(0, 0, 45, 45);
		result.graphics.endFill();
		Lib.current.addChild(result);
		return result;
	}
}
