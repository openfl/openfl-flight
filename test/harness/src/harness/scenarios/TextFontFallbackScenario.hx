package harness.scenarios;

import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;

/**
	A family that is neither registered nor embedded falls back to the `_serif` default set, as in OpenFL 9.5.2's
	TextEngine and in Flash, where a missing device font uses the default serif face. The family name is invented so
	that no machine has it installed.
**/
class TextFontFallbackScenario
{
	private static inline final MISSING = "OpenFL Harness Missing Family";

	public static function run():Dynamic
	{
		return {
			regular: compare(MISSING, "_serif", false),
			bold: compare(MISSING, "_serif", true),
			formatFont: format(MISSING).font
		};
	}

	private static function compare(font:String, fallback:String, bold:Bool):Dynamic
	{
		final missing = measure(font, bold);
		final serif = measure(fallback, bold);
		return {
			sameWidth: missing.width == serif.width,
			sameHeight: missing.height == serif.height,
			sameTextWidth: missing.textWidth == serif.textWidth,
			sameTextHeight: missing.textHeight == serif.textHeight
		};
	}

	private static function measure(font:String, bold:Bool):{width:Float, height:Float, textWidth:Float, textHeight:Float}
	{
		final field = new TextField();
		field.defaultTextFormat = format(font, bold);
		field.text = "Fallback family";
		field.autoSize = TextFieldAutoSize.LEFT;
		return {
			width: field.width,
			height: field.height,
			textWidth: field.textWidth,
			textHeight: field.textHeight
		};
	}

	private static function format(font:String, bold:Bool = false):TextFormat
	{
		final value = new TextFormat(font, 24);
		value.bold = bold;
		return value;
	}
}
