package harness.scenarios;

import openfl.text.*;

class TextValuesScenario
{
	public static function run():Dynamic
	{
		final empty = new TextFormat();
		final format = new TextFormat("example", 16, 0x123456, true, false, true, "https://example.invalid", "_blank", TextFormatAlign.RIGHT, 2, 3, 4, 5);
		format.blockIndent = 6;
		format.tabStops = [10, 20];
		format.letterSpacing = 1.25;
		final metrics = new TextLineMetrics(1, 2, 3, 4, 5, 6);

		return {
			defaults: {font: empty.font, size: empty.size, color: empty.color, bold: empty.bold, italic: empty.italic},
			format: {
				font: format.font, size: format.size, color: format.color, bold: format.bold, italic: format.italic, underline: format.underline,
				url: format.url, target: format.target, align: Std.string(format.align), leftMargin: format.leftMargin,
				rightMargin: format.rightMargin, indent: format.indent, leading: format.leading, blockIndent: format.blockIndent,
				tabStops: format.tabStops, letterSpacing: format.letterSpacing
			},
			metrics: [metrics.x, metrics.width, metrics.height, metrics.ascent, metrics.descent, metrics.leading],
			enums: {
				textFormatAlign: [for (value in [
					TextFormatAlign.CENTER, TextFormatAlign.END, TextFormatAlign.JUSTIFY,
					TextFormatAlign.LEFT, TextFormatAlign.RIGHT, TextFormatAlign.START
				]) Std.string(value)],
				textFieldAutoSize: [for (value in [
					TextFieldAutoSize.CENTER, TextFieldAutoSize.LEFT, TextFieldAutoSize.NONE,
					TextFieldAutoSize.RIGHT
				]) Std.string(value)],
				textFieldType: [for (value in [TextFieldType.DYNAMIC, TextFieldType.INPUT]) Std.string(value)],
				antiAliasType: [for (value in [AntiAliasType.ADVANCED, AntiAliasType.NORMAL]) Std.string(value)],
				gridFitType: [for (value in [GridFitType.NONE, GridFitType.PIXEL, GridFitType.SUBPIXEL]) Std.string(value)],
				fontStyle: [for (value in [
					FontStyle.BOLD, FontStyle.BOLD_ITALIC, FontStyle.ITALIC,
					FontStyle.REGULAR
				]) Std.string(value)],
				fontType: [for (value in [FontType.DEVICE, FontType.EMBEDDED, FontType.EMBEDDED_CFF]) Std.string(value)]
			}
		};
	}
}
