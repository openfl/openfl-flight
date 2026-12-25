import js.Browser;
import openfl.display.Application;
import openfl.events.Event;

/**
	An OpenFL window of width 0 and height 0 on no element fills the page and follows the browser's resizes, with a
	Stage RESIZE for each, as on Lime's HTML5 window. Reports the Stage size and the RESIZE count for
	check-browser.mjs --page-fill-resize.
**/
class PageFillResizeWebProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({});
		final stage = window.stage;
		var resizes = 0;
		function report():Void
		{
			Browser.document.body.dataset.pageFill = '${stage.stageWidth}x${stage.stageHeight}:$resizes';
		}
		stage.addEventListener(Event.RESIZE, _ -> {
			resizes++;
			report();
		});
		report();
	}
}
