import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;

class CaretScrollProbe
{
	public static function check(font:String, embedded:Bool):Void
	{
		for (type in [TextFieldType.INPUT, TextFieldType.DYNAMIC])
		{
			final field = new TextField();
			field.type = type;
			field.embedFonts = embedded;
			field.defaultTextFormat = new TextFormat(font, 20);
			field.text = "WWWWWWWWWWWWWWW";
			final target = field.getCharBoundaries(5);
			field.width = target.x - 1;
			field.height = 40;
			var scrolls = 0;
			field.addEventListener(Event.SCROLL, _ -> scrolls++);
			field.setSelection(0, 5);
			if (field.scrollH != 24 || field.caretIndex != 5 || field.selectionBeginIndex != 0 || scrolls != 1)
				throw "Programmatic horizontal selection did not move by one OpenFL step.";
			field.setSelection(5, 0);
			if (field.scrollH != 0 || field.caretIndex != 0 || field.selectionEndIndex != 5 || scrolls != 2)
				throw "A reversed programmatic selection did not follow its caret.";

			field.multiline = true;
			field.width = 180;
			field.text = "zero\none\ntwo\nthree\n";
			final lineHeight = field.getLineMetrics(0).height;
			field.height = Math.ceil(lineHeight * 1.5);
			field.setSelection(0, field.text.indexOf("two"));
			if (field.scrollV != 3 || field.bottomScrollV != 3)
				throw "Programmatic vertical selection did not show its caret line.";
			field.setSelection(0, field.length);
			final last = type == TextFieldType.INPUT ? 5 : 4;
			if (field.scrollV != last || field.bottomScrollV != last || field.maxScrollV != last)
				throw "Programmatic selection did not honor the trailing caret line.";
		}
	}
}
