import openfl.geom.Rectangle;
import openfl.text.TextField;
import openfl.text.TextFormat;

class TextFieldQueryProbe
{
	public static function check(fontName:String, embedded:Bool = false):Void
	{
		final field = new TextField();
		final format = new TextFormat(fontName, 20);
		format.tabStops = [64];
		field.defaultTextFormat = format;
		field.embedFonts = embedded;
		field.multiline = true;
		field.width = 160;
		field.height = 32;
		field.text = "Wié\nalpha\ntab\tstop\n";
		field.setTextFormat(new TextFormat(null, 15), 1, 2);
		final wide = field.getCharBoundaries(0);
		final narrow = field.getCharBoundaries(1);
		final accent = field.getCharBoundaries(2);
		if (wide == null || narrow == null || accent == null || wide.width <= narrow.width || accent.width <= 0)
			throw "The text query did not measure proportional and accented glyphs.";
		checkHit(field, wide, 0, 0);
		checkHit(field, narrow, 1, 0);
		checkHit(field, accent, 2, 0);

		final nextIndex = field.text.indexOf("alpha");
		final before = field.getCharBoundaries(nextIndex);
		field.scrollV = 2;
		final after = field.getCharBoundaries(nextIndex);
		if (before == null || after == null || !after.equals(before) || field.scrollV != 2 || field.getLineIndexOfChar(nextIndex) != 1)
			throw "Vertical scrolling changed the layout coordinates of a glyph.";
		after.y -= field.getLineMetrics(0).height;
		checkHit(field, after, nextIndex, 1);

		final tabIndex = field.text.indexOf("\t");
		final tab = field.getCharBoundaries(tabIndex);
		final afterTab = field.getCharBoundaries(tabIndex + 1);
		if (tab == null || afterTab == null || tab.width <= 0 || Math.abs(tab.right - afterTab.x) > 0.01
			|| Math.abs(afterTab.x - 64) > 0.01)
			throw "The measured tab did not advance to the configured stop.";
		if (field.getCharBoundaries(field.length - 1) != null || field.getLineText(field.numLines - 1) != "tab\tstop\n")
			throw "The final newline was returned as a glyph or omitted from the final line.";

		field.multiline = false;
		field.width = 52;
		field.text = "WWWWWWWW";
		if (field.scrollV != 1) throw "Replacing multiline text did not reset the effective vertical scroll.";
		final unscrolled = field.getCharBoundaries(4);
		if (unscrolled == null) throw "The horizontal scrolling fixture has no character bounds.";
		field.scrollH = Std.int(unscrolled.x - 6);
		final scrolled = field.getCharBoundaries(4);
		if (scrolled == null || field.scrollH <= 0 || !scrolled.equals(unscrolled))
			throw "Horizontal scrolling changed the layout coordinates of a glyph.";
		scrolled.x -= field.scrollH;
		checkHit(field, scrolled, 4, 0);

		field.scrollH = 0;
		field.text = "AV";
		final kerning = new TextFormat();
		kerning.kerning = true;
		field.setTextFormat(kerning, 0, 2);
		final kernedWidth = field.textWidth;
		kerning.kerning = false;
		field.setTextFormat(kerning, 0, 2);
		if (kernedWidth >= field.textWidth) throw "The format run did not preserve the AV kerning pair.";

		field.width = wide.width * 5;
		field.height = 150;
		field.wordWrap = true;
		field.text = "WWWW WWWW WWWW";
		if (field.getLineOffset(1) != 5 || field.getLineLength(0) != 5 || field.getLineText(0) != "WWWW "
			|| field.getLineIndexOfChar(4) != 0 || field.getCharBoundaries(4) != null)
			throw "A trimmed wrapping space did not remain part of its source line.";

		field.wordWrap = false;
		field.multiline = true;
		field.text = "a\n\nb\n\n";
		final blank = field.getLineMetrics(1);
		if (field.numLines != 4 || field.getLineOffset(1) != 2 || blank.width != 0 || blank.height <= 0
			|| field.getLineText(3) != "\n" || field.getLineIndexOfChar(field.length) != 4)
			throw "The line queries omitted an interior or trailing empty line.";
		if (field.getLineIndexAtPoint(3, 2 + field.getLineMetrics(0).height + blank.height / 2) != 1)
			throw "The empty line was missing from vertical hit testing.";

		field.text = "W🙂i";
		final supplementary = field.getCharBoundaries(1);
		final followingIndex = field.text.indexOf("i");
		final following = field.getCharBoundaries(followingIndex);
		if (supplementary == null || following == null || supplementary.width <= 0 || following.width <= 0
			|| Math.abs(following.x - supplementary.right) > 0.01)
			throw "The glyph after a UTF-16 surrogate pair did not retain its advance.";
		checkHit(field, supplementary, 1, 0);
		checkHit(field, following, followingIndex, 0);
		field.replaceText(1, followingIndex, "é");
		final replaced = field.getCharBoundaries(2);
		if (field.text != "Wéi" || replaced == null || replaced.width <= 0)
			throw "Replacing a supplementary character damaged the following glyph.";
		checkHit(field, replaced, 2, 0);
		checkLongWords(field);
	}

	private static function checkLongWords(field:TextField):Void
	{
		field.text = "WWW";
		field.width = field.textWidth + 4.25;
		field.wordWrap = true;
		field.text = "WWWWWWW\nWWWWWWW iii";
		if (field.getLineText(0) != "WWW" || field.getLineText(1) != "WWW" || field.getLineText(2) != "W\n"
			|| field.getLineOffset(3) != 8 || field.getLineText(3) != "WWW" || field.getLineText(4) != "WWW")
			throw "An overwide word was left intact before a hard break or a space.";

		field.text = "WWW-WWW iii";
		if (field.getLineText(0) != "WWW" || field.getLineOffset(1) != 3 || field.getLineText(1).charAt(0) != "-")
			throw "The hyphen moved across the measured wrapping boundary.";

		field.text = "WWWWWWW iii";
		field.setTextFormat(new TextFormat(null, 30), 2, 3);
		if (field.getLineText(0) != "WW" || field.getLineOffset(1) != 2)
			throw "The word break ignored a larger format run.";

		field.wordWrap = false;
		field.text = "ẂẂẂ";
		field.width = field.textWidth + 4.25;
		field.wordWrap = true;
		field.text = "ẂẂẂẂ iii";
		if (field.getLineText(0) != "ẂẂẂ" || field.getLineOffset(1) != 6)
			throw "The measured wrap did not keep combining marks with their letters.";
	}

	private static function checkHit(field:TextField, bounds:Rectangle, charIndex:Int, lineIndex:Int):Void
	{
		final y = bounds.y + bounds.height / 2;
		for (fraction in [0.25, 0.75])
		{
			final x = bounds.x + bounds.width * fraction;
			if (field.getCharIndexAtPoint(x, y) != charIndex || field.getLineIndexAtPoint(x, y) != lineIndex)
				throw 'Unexpected character or line hit for $charIndex at ($x, $y).';
		}
	}
}
