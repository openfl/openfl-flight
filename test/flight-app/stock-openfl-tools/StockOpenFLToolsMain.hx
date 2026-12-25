import openfl.display.Sprite;
import openfl.events.Event;

// Stock OpenFL 9.5.2 built by lime-flight's tools: the document class is constructed by the tools' generated entry
// code, which must compile against stock OpenFL and give the document the stage once it is added, as stock's does.
class StockOpenFLToolsMain extends Sprite
{
	public function new()
	{
		super();
		addEventListener(Event.ADDED_TO_STAGE, (_) ->
		{
			final ok = stage != null && stage.stageWidth == 64 && stage.stageHeight == 48;
			report(ok ? "PASS stock OpenFL document reached the stage" : 'FAIL stage ${stage == null ? "null" : stage.stageWidth + "x" + stage.stageHeight}');
		});
	}

	static function report(message:String):Void
	{
		#if js
		js.Browser.document.body.dataset.stockOpenfl = message;
		js.Browser.console.log(message);
		#else
		Sys.println(message);
		Sys.exit(StringTools.startsWith(message, "PASS") ? 0 : 1);
		#end
	}
}
