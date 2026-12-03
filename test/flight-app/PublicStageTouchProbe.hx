import openfl.Lib;
import openfl.display.Application;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.EventPhase;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;
import openfl.ui.Multitouch;
import openfl.ui.MultitouchInputMode;

class PublicStageTouchProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({
			title: "OpenFL Stage touch probe",
			width: 160, height: 100,
			#if sys
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND"),
			storageRoot: Sys.args()[0],
			#end
			context: {background: 0x111111}
		});
		final stage = window.stage;
		final root = Lib.current;
		final left = box(20, 0x29A86F);
		final right = box(80, 0x994010);
		root.addChild(left);
		root.addChild(right);
		Multitouch.inputMode = MultitouchInputMode.TOUCH_POINT;

		final events:Array<String> = [];
		final routed = [TouchEvent.TOUCH_BEGIN, TouchEvent.TOUCH_END, TouchEvent.TOUCH_TAP];
		for (type in routed)
		{
			stage.addEventListener(type, event -> {
				if (event.eventPhase != EventPhase.CAPTURING_PHASE) throw "Wrong Stage touch capture phase.";
				events.push(event.type + ":capture");
			}, true);
			root.addEventListener(type, event -> {
				if (event.eventPhase != EventPhase.BUBBLING_PHASE || event.localX != 10 || event.localY != 10)
					throw "Bubbling changed the selected touch target's coordinates or phase.";
				events.push(event.type + ":bubble");
			});
		}

		function check(event:TouchEvent, expected:Sprite, name:String):Void
		{
			if (event.target != expected || event.eventPhase != EventPhase.AT_TARGET || event.touchPointID != 0
				|| !event.isPrimaryTouchPoint || event.cancelable || event.pressure != 1 || event.sizeX != 1 || event.sizeY != 1
				|| event.stageY != 30 || event.localY != 10 || event.relatedObject != null)
				throw "Incorrect mouse-derived TouchEvent metadata.";
			events.push(event.type + ":" + name);
		}

		left.addEventListener(TouchEvent.TOUCH_BEGIN, event -> {
			check(event, left, "left");
			if (event.stageX != 30 || event.localX != 10 || !event.bubbles) throw "Wrong touch begin coordinates.";
		});
		left.addEventListener(TouchEvent.TOUCH_OUT, event -> {
			check(event, left, "left");
			if (event.stageX != 90 || event.localX != 70) throw "Wrong touch out coordinates.";
		});
		left.addEventListener(TouchEvent.TOUCH_ROLL_OUT, event -> {
			check(event, left, "left");
			if (event.bubbles) throw "A touch roll event bubbled.";
		});
		right.addEventListener(TouchEvent.TOUCH_ROLL_OVER, event -> {
			check(event, right, "right");
			if (event.bubbles || event.localX != 10) throw "Wrong touch roll-over metadata.";
		});
		right.addEventListener(TouchEvent.TOUCH_OVER, event -> check(event, right, "right"));
		right.addEventListener(TouchEvent.TOUCH_MOVE, event -> {
			// The operating system can send more than one move at the same position.
			if (events.indexOf("touchMove:right") == -1) check(event, right, "right");
		});
		right.addEventListener(TouchEvent.TOUCH_BEGIN, event -> check(event, right, "right"));
		right.addEventListener(TouchEvent.TOUCH_END, event -> check(event, right, "right"));
		right.addEventListener(TouchEvent.TOUCH_TAP, event -> {
			check(event, right, "right");
			Multitouch.inputMode = MultitouchInputMode.NONE;
		});

		var clicks = 0;
		right.addEventListener(MouseEvent.CLICK, _ -> {
			if (++clicks != 2) return;
			final expected = [
				"touchBegin:capture", "touchBegin:left", "touchBegin:bubble",
				"touchMove:right", "touchOut:left", "touchRollOut:left", "touchRollOver:right", "touchOver:right",
				"touchEnd:capture", "touchEnd:right", "touchEnd:bubble",
				"touchBegin:capture", "touchBegin:right", "touchBegin:bubble", "touchRollOver:right", "touchOver:right",
				"touchEnd:capture", "touchEnd:right", "touchEnd:bubble",
				"touchTap:capture", "touchTap:right", "touchTap:bubble"
			];
			if (events.join(",") != expected.join(",")) throw "Unexpected Stage touch sequence " + events.join(",");
			#if sys
			window.close();
			#else
			js.Browser.document.body.dataset.flightApp = "pass";
			#end
		});

		var ready = false;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (ready) return;
			ready = true;
			#if sys
			Sys.println("OPENFL_STAGE_TOUCH_READY");
			#else
			js.Browser.document.body.dataset.flightApp = "ready";
			#end
		});
		#if sys
		final deadline = Sys.time() + 10;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() > deadline) throw "Timed out before exercising Stage touch input.";
		});
		if (app.exec() != 0 || clicks != 2) throw "The native Stage touch probe did not finish.";
		Sys.println("PASS public Stage mouse-derived touch");
		#end
	}

	private static function box(x:Float, color:Int):Sprite
	{
		final sprite = new Sprite();
		sprite.x = x;
		sprite.y = 20;
		sprite.graphics.beginFill(color);
		sprite.graphics.drawRect(0, 0, 40, 40);
		sprite.graphics.endFill();
		return sprite;
	}
}
