package harness.scenarios;

import openfl.text.Font;
import openfl.text.FontStyle;
import openfl.text.FontType;

class FontMetadataScenario
{
	public static function run():Dynamic
	{
		final instance = new MetadataFont();
		instance.fontName = "Renamed metadata fixture font";
		instance.fontStyle = FontStyle.BOLD_ITALIC;
		instance.fontType = FontType.DEVICE;

		final fonts = Font.enumerateFonts();
		final before = fonts.length;
		Font.registerFont(MetadataFont);
		Font.registerFont(instance);
		final registered = Font.enumerateFonts();
		final result = {
			countAdded: registered.length - before,
			classEntry: describe(registered[before]),
			instanceEntry: describe(registered[before + 1]),
			retainsInstance: registered[before + 1] == instance
		};
		registered.splice(before, registered.length - before);
		return result;
	}

	static function describe(font:Font):Dynamic
	{
		return {name: font.fontName, style: Std.string(font.fontStyle), type: Std.string(font.fontType)};
	}
}

private class MetadataFont extends Font
{
	public function new()
	{
		super("Metadata fixture font");
		fontStyle = FontStyle.BOLD;
		fontType = FontType.EMBEDDED;
	}
}
