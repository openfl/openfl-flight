import js.Browser;
import openfl.display.Application;
import openfl.events.Event;

class PublicStageZoomWebSmoke
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({width: 100, height: 60, allowHighDPI: true});
		final stage = window.stage;
		stage.color = 0x112233;
		final canvas = Browser.document.querySelector("canvas");
		final changes:Array<Dynamic> = [];
		stage.addEventListener(Event.BROWSER_ZOOM_CHANGE, event -> {
			changes.push({factor: stage.browserZoomFactor, contents: stage.contentsScaleFactor, width: canvas.getAttribute("width"),
				color: stage.color, targeted: event.target == stage, bubbles: event.bubbles, cancelable: event.cancelable});
			Browser.document.body.dataset.zoomChanges = haxe.Json.stringify(changes);
		});
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Browser.document.body.dataset.zoomReady == null)
				Browser.document.body.dataset.zoomReady = Std.string(stage.browserZoomFactor);
		});
	}
}
