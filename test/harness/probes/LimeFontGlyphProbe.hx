import lime.text.Font;

class LimeFontGlyphProbe
{
	static function main():Void
	{
		final font = Font.fromFile(Sys.args()[0]);
		if (font == null) throw "Could not load fixture font.";
		final characters = "AéΩ繪\u0000Z";
		final glyphs = font.getGlyphs(characters);
		if (glyphs == null || glyphs.join(",") != "36,171,373,0" || glyphs[0] != font.getGlyph("AB"))
			throw "Failed to map the characters to glyphs.";
		Sys.println("PASS Lime glyph lookup, Unicode code points and missing glyphs");
	}
}
