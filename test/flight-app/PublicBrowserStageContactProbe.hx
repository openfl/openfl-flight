import js.Browser;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Sprite;
import openfl.display.StageAlign;
import openfl.display.StageScaleMode;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;
import openfl.ui.Multitouch;
import openfl.ui.MultitouchInputMode;

class PublicBrowserStageContactProbe
{
	static function main():Void
	{
		final window = new Application().createWindow({width: 200, height: 100, allowHighDPI: true});
		final stage = window.stage;
		@:privateAccess stage.__setLogicalSize(160, 100);
		stage.align = StageAlign.BOTTOM_RIGHT;
		stage.scaleMode = StageScaleMode.SHOW_ALL;
		Multitouch.inputMode = MultitouchInputMode.TOUCH_POINT;

		final events:Array<Dynamic> = [];
		function record(event:Dynamic):Void
		{
			events.push(event);
			Browser.document.body.dataset.contactEvents = haxe.Json.stringify(events);
		}

		for (entry in [{name: "left", x: 20}, {name: "right", x: 90}])
		{
			final sprite = new Sprite();
			sprite.name = entry.name;
			sprite.x = entry.x;
			sprite.y = 20;
			sprite.graphics.beginFill(0x44AA88);
			sprite.graphics.drawRect(0, 0, 45, 45);
			sprite.graphics.endFill();
			Lib.current.addChild(sprite);
			for (type in [TouchEvent.TOUCH_BEGIN, TouchEvent.TOUCH_MOVE, TouchEvent.TOUCH_END, TouchEvent.TOUCH_TAP])
			{
				sprite.addEventListener(type, event -> record({
					type: event.type, target: event.target.name, id: event.touchPointID, primary: event.isPrimaryTouchPoint,
					localX: event.localX, stageX: event.stageX, stageY: event.stageY, pressure: event.pressure
				}));
			}
			for (type in [MouseEvent.MOUSE_DOWN, MouseEvent.MOUSE_UP, MouseEvent.CLICK])
				sprite.addEventListener(type, event -> record({
					type: event.type, target: event.target.name, localX: event.localX, stageX: event.stageX, stageY: event.stageY
				}));
		}
		stage.addEventListener(Event.ENTER_FRAME, _ -> Browser.document.body.dataset.contactReady = "1");
	}
}
