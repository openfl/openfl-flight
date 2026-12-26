import openfl.display.BitmapData;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;

/**
	Where a TextField underline sits, against stock OpenFL 9.5.2 + Lime 8.4.0-rc.1 (hxcpp, Cairo).
	Each case draws one underlined line into a BitmapData and finds the underline: the rows inked
	across nearly the whole run width. Run with the fixture font path as the first argument.
	`-D harness_capture` prints the measured rows; otherwise they are checked against STOCK.
**/
class TextUnderlineCapture
{
	// size => [first underline row, last underline row], measured on stock with NotoSerif-Regular.ttf.
	private static final STOCK:Map<Int, Array<Int>> = [12 => [16, 16], 16 => [21, 21], 20 => [25, 25], 32 => [39, 40]];

	static function main():Void
	{
		final font = Font.fromFile(Sys.args()[0]);
		if (font == null) throw "Could not load the underline fixture font.";
		Font.registerFont(font);
		var failures = 0;
		for (size in [12, 16, 20, 32])
		{
			final rows = measure(font.fontName, size);
			Sys.println('TEXT UNDERLINE $size ${rows[0]} ${rows[1]}');
			#if !harness_capture
			final expected = STOCK.get(size);
			if (rows[0] != expected[0] || rows[1] != expected[1])
			{
				Sys.println('MISMATCH size $size: underline rows ${rows[0]}..${rows[1]}, stock ${expected[0]}..${expected[1]}');
				failures++;
			}
			#end
		}
		if (failures > 0) throw '$failures underline case(s) differ from stock.';
		Sys.println("PASS TextUnderlineCapture");
	}

	private static function measure(family:String, size:Int):Array<Int>
	{
		final field = new TextField();
		field.embedFonts = true;
		field.autoSize = TextFieldAutoSize.LEFT;
		final format = new TextFormat(family, size, 0x000000);
		format.underline = true;
		field.defaultTextFormat = format;
		field.text = "Underline";
		final width = Math.ceil(field.width) + 4;
		final height = Math.ceil(field.height) + 8;
		final image = new BitmapData(width, height, false, 0xFFFFFF);
		image.draw(field);
		// The run spans from the 2 px gutter to the end of the text; an underline row is dark across
		// at least 90% of it, which glyph rows never are.
		final left = 2;
		final right = Std.int(field.textWidth) + 2;
		var first = -1;
		var last = -1;
		for (y in 0...height)
		{
			var dark = 0;
			for (x in left...right)
				if ((image.getPixel(x, y) & 0xFF) < 160) dark++;
			if (dark >= (right - left) * 0.9)
			{
				if (first < 0) first = y;
				last = y;
			}
		}
		image.dispose();
		return [first, last];
	}
}
