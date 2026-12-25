import js.Browser;
import lime.app.Application;

/**
	A Lime window of width 0 and height 0 on no element fills the page and follows the browser's resizes, with an
	onResize for each, as on Lime's HTML5 window. Reports the window size and the onResize count for
	check-browser.mjs --page-fill-resize.
**/
class LimePageFillResizeWebProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow({});
		var resizes = 0;
		function report():Void
		{
			Browser.document.body.dataset.pageFill = '${window.width}x${window.height}:$resizes';
		}
		window.onResize.add((_, _) -> {
			resizes++;
			report();
		});
		report();
		app.exec();
	}
}
