import openfl.Lib;
import openfl.display.Application;
import openfl.display.SimpleButton;
import openfl.display.Sprite;
import openfl.display.Stage;
import openfl.display.StageAlign;
import openfl.display.StageScaleMode;
import openfl.events.Event;
import openfl.events.EventPhase;
import openfl.events.FocusEvent;
import openfl.events.KeyboardEvent;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;
import openfl.geom.Rectangle;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.ui.Keyboard;
import openfl.ui.MouseCursor;
import openfl.ui.Multitouch;
import openfl.ui.MultitouchInputMode;
#if sys
import openfl.ui.Mouse;
#else
import js.html.webgl.RenderingContext;
#end

class PublicStageTouchProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL Stage touch probe",
			width: 200, height: 100,
			#if sys
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND"),
			storageRoot: Sys.args()[0],
			#end
			context: {background: 0x111111}
		});
		final stage = window.stage;
		@:privateAccess stage.__setLogicalSize(160, 100);
		stage.align = StageAlign.BOTTOM_RIGHT;
		stage.scaleMode = StageScaleMode.SHOW_ALL;
		if (stage.stageWidth != 160 || stage.stageHeight != 100) throw "Unexpected logical stage size.";
		final root = Lib.current;
		final left = box(20, 0x29A86F);
		final right = box(80, 0x994010);
		left.tabEnabled = right.tabEnabled = true;
		final leftBranch = new Sprite();
		leftBranch.x = 16;
		left.x = 4;
		leftBranch.addChild(left);
		root.addChild(leftBranch);
		final rightBranch = new Sprite();
		rightBranch.x = 76;
		right.x = 4;
		rightBranch.addChild(right);
		root.addChild(rightBranch);
		// Each front branch covers the right point geometrically, but cannot take the hit.
		final disabled = box(80, 0xFFFFFF);
		if (Reflect.field(disabled, "mouseEnabled") != true) throw "Reflection did not read mouseEnabled.";
		Reflect.setField(disabled, "mouseEnabled", false);
		if (disabled.mouseEnabled) throw "Reflection did not write mouseEnabled.";
		disabled.mouseChildren = false;
		root.addChild(disabled);
		final masked = box(80, 0xFFFFFF);
		final mask = box(120, 0xFFFFFF);
		root.addChild(masked);
		root.addChild(mask);
		masked.mask = mask;
		final clipped = box(80, 0xFFFFFF);
		clipped.scrollRect = new Rectangle(0, 0, 5, 40);
		root.addChild(clipped);

		final hitArea = box(0, 0xFFFFFF);
		hitArea.y = 0;
		hitArea.visible = false;
		hitArea.mouseEnabled = false;
		right.addChild(hitArea);
		right.hitArea = hitArea;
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

		var focusChanges = 0;
		left.addEventListener(FocusEvent.MOUSE_FOCUS_CHANGE, event -> {
			if (event.relatedObject != right || !event.cancelable || !event.bubbles || stage.focus != left)
				throw "Wrong old focus or proposed target in MOUSE_FOCUS_CHANGE.";
			if (++focusChanges == 1) event.preventDefault();
		});
		var leftReleases = 0;
		left.addEventListener(MouseEvent.RELEASE_OUTSIDE, _ -> leftReleases++);
		final mouseOrder:Array<String> = [];
		right.addEventListener(MouseEvent.MOUSE_MOVE, event -> {
			if (event.buttonDown && mouseOrder.length == 0)
			{
				mouseOrder.push("move");
				reportPhase("left-held");
			}
		});
		left.addEventListener(MouseEvent.MOUSE_OUT, event -> {
			if (event.relatedObject != null || event.localX != 70) throw "Wrong mouse-out related target or coordinates.";
			mouseOrder.push("out");
		});
		leftBranch.addEventListener(MouseEvent.ROLL_OUT, event -> {
			if (event.target != leftBranch || event.localX != 70 || event.relatedObject != null || event.bubbles)
				throw "Wrong roll-out leaf coordinates or ancestor target.";
			mouseOrder.push("rollOut");
		});
		rightBranch.addEventListener(MouseEvent.ROLL_OVER, event -> {
			if (event.target != rightBranch || event.localX != 10 || event.relatedObject != null || event.bubbles)
				throw "Wrong roll-over leaf coordinates or ancestor target.";
			mouseOrder.push("rollOver");
		});
		right.addEventListener(MouseEvent.MOUSE_OVER, event -> {
			if (event.relatedObject != null || event.localX != 10) throw "Wrong mouse-over related target or coordinates.";
			mouseOrder.push("over");
		});
		var rightDowns = 0;
		right.addEventListener(MouseEvent.MOUSE_DOWN, _ -> {
			if (stage.focus != left) throw "The vetoed mouse focus change took effect.";
			rightDowns++;
		});

		var clicks = 0;
		var keyboardReady = false;
		final updateOrder:Array<String> = [];
		final updateColor = 0x2277B9;
		final rawClickCounts:Array<Int> = [];
		right.addEventListener(MouseEvent.MOUSE_UP, event -> {
			rawClickCounts.push(event.clickCount);
			mouseOrder.push("up");
			if (rawClickCounts.length != 2) return;
			updateOrder.push("target");
			left.graphics.clear();
			left.graphics.beginFill(updateColor);
			left.graphics.drawRect(0, 0, 40, 40);
			left.graphics.endFill();
			stage.invalidate();
			event.updateAfterEvent();
		});
		root.addEventListener(MouseEvent.MOUSE_UP, _ -> {
			if (updateOrder.length > 0) updateOrder.push("bubble");
		});
		root.addEventListener(Event.RENDER, _ -> {
			if (updateOrder.length > 0) updateOrder.push("render");
		});
		root.addEventListener(Event.ENTER_FRAME, _ -> {
			if (updateOrder.length > 0) updateOrder.push("frame");
		});
		var done = false;
		var activated = false;
		var closeDeactivated = false;
		root.addEventListener(Event.ACTIVATE, _ -> activated = true);
		root.addEventListener(Event.DEACTIVATE, _ -> {
			if (stage.window != null) return;
			if (closeDeactivated || root.stage != stage) throw "Stage deactivation did not precede display-list teardown.";
			closeDeactivated = true;
			window.close();
		});
		final keyboardStatus = installKeyboardChecks(root, right, () -> keyboardReady, () -> {
			final finish = () -> {
				done = true;
				window.close();
				if (!activated || !closeDeactivated) throw "Stage did not activate and then deactivate on window close.";
				#if !sys
				js.Browser.document.body.dataset.flightApp = "pass";
				#end
			};
			installWindowFocusChecks(stage, () -> {
				installDragChecks(root, () -> {
					installButtonChecks(root, finish);
					reportPhase("button");
				});
				reportPhase("drag");
			});
			reportPhase("focus");
		});
		stage.addEventListener(MouseEvent.MOUSE_DOWN, event -> {
			if (keyboardReady || clicks != 1) return;
			if (event.target != right || event.eventPhase != EventPhase.CAPTURING_PHASE)
				throw "The Stage capture phase did not see the hit target.";
			event.stopPropagation();
		}, true);
		right.addEventListener(MouseEvent.CLICK, event -> {
			if (keyboardReady) return;
			if (event.clickCount != 0) throw "A Stage click inherited the host button count.";
			if (clicks == 0)
			{
				if (updateOrder.join(",") != "target,bubble,render") throw 'updateAfterEvent dispatched in the wrong order: $updateOrder.';
				#if !sys
				final gl:RenderingContext = cast window.context.webgl;
				final pixels = new js.lib.Uint8Array(4);
				gl.readPixels(70, gl.drawingBufferHeight - 31, 1, 1, RenderingContext.RGBA, RenderingContext.UNSIGNED_BYTE, pixels);
				final actual = pixels[0] << 16 | pixels[1] << 8 | pixels[2];
				if (actual != updateColor || pixels[3] != 255)
					throw 'updateAfterEvent drew #${StringTools.hex(actual, 6)} with alpha ${pixels[3]} before CLICK.';
				#end
				updateOrder.resize(0);
			}
			mouseOrder.push("click");
			if (++clicks != 2) return;
			if (stage.focus != right || focusChanges != 2 || rightDowns != 1 || leftReleases != 1)
				throw "Wrong mouse focus, capture stop, or release-outside behavior.";
			if (rawClickCounts.join(",") != "1,1,2" || mouseOrder.join(",") != "move,out,rollOut,rollOver,over,up,up,click,up,click")
				throw 'Wrong raw click counts or mouse order $rawClickCounts, $mouseOrder.';
			final expected = [
				"touchBegin:capture", "touchBegin:left", "touchBegin:bubble",
				"touchMove:right", "touchOut:left", "touchRollOut:left", "touchRollOver:right", "touchOver:right",
				"touchEnd:capture", "touchEnd:right", "touchEnd:bubble",
				"touchBegin:capture", "touchBegin:right", "touchBegin:bubble", "touchRollOver:right", "touchOver:right",
				"touchEnd:capture", "touchEnd:right", "touchEnd:bubble",
				"touchTap:capture", "touchTap:right", "touchTap:bubble"
			];
			if (events.join(",") != expected.join(",")) throw "Unexpected Stage touch sequence " + events.join(",");
			keyboardReady = true;
			reportPhase("keyboard");
		});

		var ready = false;
		var movedInWindow = false;
		var leftWindow = false;
		stage.addEventListener(MouseEvent.MOUSE_MOVE, _ -> movedInWindow = true);
		stage.addEventListener(Event.MOUSE_LEAVE, event -> {
			if (!ready || leftWindow) return;
			if (!movedInWindow || event.target != stage || event.bubbles || event.cancelable)
				throw "Incorrect Stage mouse leave event or order.";
			leftWindow = true;
			reportPhase("window-left");
		});
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (ready) return;
			ready = true;
			reportPhase("ready");
		});
		#if sys
		final deadline = Sys.time() + 20;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() > deadline) throw "Timed out waiting for Stage input. " + keyboardStatus();
		});
		if (app.exec() != 0 || !done) throw "The native Stage input probe did not finish.";
		Sys.println("PASS public Stage touch, keyboard, window focus, drag, and button state");
		#end
	}

	private static function reportPhase(phase:String):Void
	{
		#if sys
		Sys.println("OPENFL_STAGE_" + phase.toUpperCase());
		#else
		js.Browser.document.body.dataset.flightApp = phase;
		#end
	}

	private static function installWindowFocusChecks(stage:Stage, finish:Void->Void):Void
	{
		final focused = stage.focus;
		var deactivated = false;
		var lostFocus = false;
		stage.addEventListener(Event.DEACTIVATE, _ -> {
			if (stage.window == null) return;
			if (deactivated || stage.focus != focused) throw "Stage blurred after clearing its focus.";
			deactivated = true;
		});
		focused.addEventListener(FocusEvent.FOCUS_OUT, _ -> {
			if (lostFocus) return;
			if (!deactivated || stage.focus != null) throw "Stage focus-out did not follow window deactivation.";
			lostFocus = true;
			reportPhase("blurred");
		});
		stage.addEventListener(Event.ACTIVATE, _ -> {
			if (!lostFocus) return;
			if (stage.focus != null) throw "Stage restored focus before broadcasting activation.";
			haxe.Timer.delay(() -> {
				final expected = #if desktop null #else focused #end;
				if (stage.focus != expected) throw "Unexpected Stage focus after window reactivation.";
				finish();
			}, 10);
		});
	}

	private static function installDragChecks(root:Sprite, finish:Void->Void):Void
	{
		final target = new Sprite();
		target.x = 100;
		target.y = 76;
		target.graphics.beginFill(0x335599);
		target.graphics.drawRect(0, 0, 20, 20);
		target.graphics.endFill();
		root.addChild(target);

		final dragParent = new Sprite();
		dragParent.y = 64;
		dragParent.scaleX = 2;
		final drag = new Sprite();
		drag.x = 4;
		drag.graphics.beginFill(0xCC5522);
		drag.graphics.drawRect(0, 0, 16, 16);
		drag.graphics.endFill();
		dragParent.addChild(drag);
		root.addChild(dragParent);
		drag.addEventListener(MouseEvent.MOUSE_DOWN, _ -> drag.startDrag(false, new Rectangle(48, 14, -18, -9)));
		var released = false;
		function release(_:MouseEvent):Void
		{
			if (drag.x != 48 || drag.y != 14 || drag.dropTarget != target)
				throw 'Incorrect drag bounds or drop target at ${drag.x},${drag.y}.';
			root.stage.removeEventListener(MouseEvent.MOUSE_UP, release);
			target.stopDrag();
			released = true;
		}
		function move(event:MouseEvent):Void
		{
			if (!released || event.stageX != 80) return;
			root.stage.removeEventListener(MouseEvent.MOUSE_MOVE, move);
			haxe.Timer.delay(() -> {
				if (drag.x != 48 || drag.y != 14) throw "Stopping drag on another Sprite did not stop the Stage drag.";
				finish();
			}, 10);
		}
		root.stage.addEventListener(MouseEvent.MOUSE_UP, release);
		root.stage.addEventListener(MouseEvent.MOUSE_MOVE, move);
	}

	private static function installButtonChecks(root:Sprite, finish:Void->Void):Void
	{
		function state(color:Int):Sprite
		{
			final sprite = new Sprite();
			sprite.graphics.beginFill(color);
			sprite.graphics.drawRect(0, 0, 20, 20);
			sprite.graphics.endFill();
			return sprite;
		}
		final up = state(0x335599);
		final over = state(0x448866);
		final down = state(0x995533);
		final button = new SimpleButton(up, over, down, up);
		button.x = 45;
		button.y = 65;
		root.addChild(button);
		final link = new TextField();
		link.x = 130;
		link.y = 60;
		link.width = 28;
		link.height = 20;
		link.selectable = false;
		link.htmlText = '<a href="event:cursor">Link</a>';
		root.addChild(link);
		#if sys
		root.stage.addEventListener(KeyboardEvent.KEY_DOWN, event -> {
			switch (event.keyCode)
			{
				case Keyboard.F6: Reflect.setField(button, "useHandCursor", false);
				case Keyboard.F7: Reflect.setField(button, "useHandCursor", true);
				case Keyboard.F8: Mouse.hide();
				case Keyboard.F9:
					Mouse.cursor = MouseCursor.IBEAM;
					Mouse.show();
				case Keyboard.F10: Mouse.cursor = MouseCursor.AUTO;
				default:
			}
		});
		#end
		button.addEventListener(MouseEvent.MOUSE_OVER, _ -> {
			if (Reflect.field(button, "enabled") != true || Reflect.field(button, "useHandCursor") != true
				|| @:privateAccess button.__getCursor() != MouseCursor.BUTTON)
				throw "Wrong SimpleButton cursor defaults on hover.";
			for (field in ["enabled", "useHandCursor"])
			{
				Reflect.setField(button, field, false);
				if (@:privateAccess button.__getCursor() != null) throw "The live cursor ignored SimpleButton." + field;
				Reflect.setField(button, field, true);
				if (@:privateAccess button.__getCursor() != MouseCursor.BUTTON) throw "The live cursor ignored restoration of SimpleButton." + field;
			}
			#if sys
			reportPhase("button-hover");
			#end
		});
		final order:Array<String> = [];
		for (entry in [
			{type: MouseEvent.MOUSE_OVER, state: over},
			{type: MouseEvent.MOUSE_DOWN, state: down},
			{type: MouseEvent.MOUSE_UP, state: over},
			{type: MouseEvent.CLICK, state: over},
			{type: MouseEvent.MOUSE_OUT, state: up}
		])
		{
			button.addEventListener(entry.type, event -> {
				if (event.target != button || @:privateAccess button.__currentState != entry.state)
					throw "Wrong SimpleButton state during " + event.type;
				order.push(event.type);
				if (event.type != MouseEvent.MOUSE_OUT) return;
				if (order.join(",") != "mouseOver,mouseDown,mouseUp,click,mouseOut")
					throw "Wrong SimpleButton event delivery " + order.join(",");
				haxe.Timer.delay(finish, 10);
			});
		}
	}

	private static function installKeyboardChecks(root:Sprite, button:Sprite, ready:Void->Bool, finish:Void->Void):Void->String
	{
		final stage = root.stage;
		button.buttonMode = true;
		button.focusRect = true;
		button.tabIndex = 2;
		final editor = new TextField();
		editor.x = 20;
		editor.y = 70;
		editor.width = 90;
		editor.height = 24;
		editor.type = TextFieldType.INPUT;
		editor.tabIndex = 4;
		root.addChild(editor);

		final order:Array<String> = [];
		button.addEventListener(Event.COPY, event -> {
			if (!ready() || !event.bubbles || !event.cancelable || event.target != button) throw "Unexpected Stage COPY.";
			order.push("copy");
		});
		button.addEventListener(Event.CUT, _ -> throw "A prevented key dispatched CUT.");
		button.addEventListener(MouseEvent.CLICK, _ -> {
			if (order.length != 0 && order[order.length - 1] == "spaceDown") order.push("spaceClick");
		});
		var tabAttempts = 0;
		button.addEventListener(FocusEvent.KEY_FOCUS_CHANGE, event -> {
			if (event.relatedObject != editor || event.shiftKey || !event.cancelable || stage.focus != button)
				throw "Unexpected Tab focus target.";
			order.push("tab");
			if (++tabAttempts == 1) event.preventDefault();
		});
		root.addEventListener(KeyboardEvent.KEY_DOWN, event -> {
			if (!ready()) return;
			switch (event.keyCode)
			{
				case Keyboard.SPACE if (event.target == button): order.push("spaceDown");
				case Keyboard.X:
					if (event.eventPhase != EventPhase.CAPTURING_PHASE || !event.cancelable) throw "Wrong keyboard capture.";
					order.push(event.ctrlKey && event.target == button ? "cutDown" : "editDown");
					event.preventDefault();
				default:
			}
		}, true);
		root.addEventListener(KeyboardEvent.KEY_UP, event -> {
			if (!ready()) return;
			switch (event.keyCode)
			{
				case Keyboard.SPACE if (event.target == button): order.push("spaceUp");
				case Keyboard.X if (event.target == button):
					order.push("cutUp");
					event.preventDefault();
				case Keyboard.X if (event.target == editor):
					order.push("editUp");
					event.preventDefault();
					haxe.Timer.delay(() -> {
						if (stage.focus != editor || editor.text != "a"
							|| order.join(",") != "copy,cutDown,cutUp,spaceDown,spaceClick,spaceUp,tab,tab,editDown,editUp")
							throw 'Wrong keyboard or Tab sequence $order with editor text ${editor.text}.';
						finish();
					}, 10);
				default:
			}
		});
		return () -> 'Keyboard events $order, Tab attempts $tabAttempts, editor focus ${stage.focus == editor}, editor text "${editor.text}".';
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
