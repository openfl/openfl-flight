import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;

class TextFieldAutoSizeProbe
{
	public static function check(fontName:String, embedded:Bool = false):Void
	{
		final field = new TextField();
		field.defaultTextFormat = new TextFormat(fontName, 16);
		field.embedFonts = embedded;
		field.multiline = true;
		field.wordWrap = true;
		field.scaleX = 2;
		field.scaleY = 1.5;
		field.width = 100;
		field.autoSize = TextFieldAutoSize.RIGHT;
		field.htmlText = '<font size="20">one</font><br><font size="12">two</font>';
		if (field.width != 200 || field.numLines != 2 || field.textWidth <= 0 || Math.abs(field.height - (field.textHeight + 4) * 1.5) > 0.01)
			throw "Wrapped auto-size did not keep the assigned width and fit both text lines.";

		field.x = 120;
		field.width = 75;
		field.border = true;
		if (field.width != 150 || field.x != 120) throw "Wrapped text lost its explicit bounds.";
		field.wordWrap = false;
		// As in Flash, the field is resized and moved as wordWrap changes, so x is current before width is read
		final x = field.x;
		final width = field.width;
		if (width <= 8 || Math.abs(width - (field.textWidth + 4) * 2) > 0.01 || Math.abs(x + width / 2 - 195) > 0.01)
			throw "Right auto-size did not move x to keep the edge of the most recently assigned bounds when wordWrap changed.";
		field.text = "";
		if (field.width != 8 || field.height != 6 || Math.abs(field.x - 191) > 0.01)
			throw "An empty auto-sized field did not retain its right edge and four-pixel gutters.";
	}
}
