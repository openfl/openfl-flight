import openfl.display.Application;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Stage;
import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;

#if js
import js.Browser;
#end

/**
	Centered and right-aligned multi-line TextFields whose lines have different widths, so each line's alignment shift
	has a different fraction. OpenFL's TextEngine (and Flash) round each line's shift, so every line starts on a whole
	pixel. Each field is shown on the stage (left column) and drawn into a BitmapData (right column). The check reads
	where each line's ink starts and compares it with stock OpenFL's build of the same `populate` code.
**/
class AlignedTextLinesProbe
{
	public static final FIELD_WIDTH = 151;
	public static final FIELD_HEIGHT = 64;

	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {
			title: "Aligned text lines",
			width: 340,
			height: 160,
			#if js element: Browser.document.body, #end
			context: {background: 0x000000, hardware: true #if js , type: cast "webgl" #end}
		});
		populate(window.stage);
	}

	public static function populate(stage:Stage):Void
	{
		stage.color = 0;
		var row = 0;
		for (align in [TextFormatAlign.CENTER, TextFormatAlign.RIGHT])
		{
			final y = 8 + row * (FIELD_HEIGHT + 8);
			final onStage = field(align);
			onStage.x = 8;
			onStage.y = y;
			stage.addChild(onStage);
			// Not selectable, as HaxeFlixel's FlxText, which draws its field into a BitmapData
			final source = field(align);
			source.selectable = false;
			final drawn = new BitmapData(FIELD_WIDTH, FIELD_HEIGHT, true, 0);
			drawn.draw(source);
			final bitmap = new Bitmap(drawn);
			bitmap.x = 176;
			bitmap.y = y;
			stage.addChild(bitmap);
			row++;
		}
		var frames = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			#if js
			if (++frames == 4) Browser.document.body.dataset.alignedText = "ready";
			#elseif sys
			if (++frames == 4) Sys.println("OPENFL_ALIGNED_TEXT_READY");
			#end
		});
	}

	static function field(align:TextFormatAlign):TextField
	{
		final text = new TextField();
		final format = new TextFormat("_sans", 12, 0xFFFFFF);
		format.align = align;
		text.defaultTextFormat = format;
		text.multiline = true;
		text.width = FIELD_WIDTH;
		text.height = FIELD_HEIGHT;
		text.text = "Centered line one\nmid\nA longer third line\nxy";
		return text;
	}
}
