package harness.scenarios;

import openfl.text.StyleSheet;
import openfl.text.TextField;
import openfl.text.TextFormat;

class TextHTMLScenario
{
	public static function run():Dynamic
	{
		final multiline = new TextField();
		multiline.multiline = true;
		multiline.htmlText = '<P Align="right">P</P><br/><b>B<u>U<i>I</i>V</u>W</b><em>E</em>'
			+ '<textformat blockindent="2" indent="3" leftmargin="4" rightmargin="5" leading="6" tabstops="7 11">'
			+ '<font face="_serif" size="19" color="#123456">F<font size="-2">S</font></font></textformat>'
			+ '<li><a href="event:open" target="_blank">L</a></li><unknown>X</unknown>';

		final entities = new TextField();
		entities.htmlText = '&amp; &lt; &gt; &quot; &apos; &#039; &nbsp; &#65; &#x42; &unknown;<BR />end';

		final sheet = new StyleSheet();
		sheet.parseCSS("span {color:#112233; font-style:italic} .accent {font-weight:bold; font-size:18px}"
			+ "span.accent {color:#445566; letter-spacing:2} a {color:#010203} a:link {color:#112211; text-decoration:underline}");
		final styled = new TextField();
		styled.styleSheet = sheet;
		styled.htmlText = '<span class="accent">A</span><span>T</span><unknown class="accent">C</unknown>'
			+ '<a class="accent" href="event:sheet">L</a>';

		return {
			multiline: multiline.text,
			tagFormats: [for (marker in ["P", "B", "U", "I", "V", "W", "E", "F", "S", "•", "L", "X"]) format(multiline, marker)],
			entities: entities.text,
			styles: [for (marker in ["A", "T", "C", "L"]) format(styled, marker)]
		};
	}

	private static function format(field:TextField, marker:String):Dynamic
	{
		final index = field.text.indexOf(marker);
		if (index < 0) throw 'Missing HTML marker $marker.';
		final value:TextFormat = field.getTextFormat(index, index + 1);
		return {
			character: marker, font: value.font, size: value.size, color: value.color, align: value.align, bold: value.bold,
			italic: value.italic, underline: value.underline, url: value.url, target: value.target, blockIndent: value.blockIndent,
			indent: value.indent, leading: value.leading, left: value.leftMargin, right: value.rightMargin, tabStops: value.tabStops,
			letterSpacing: value.letterSpacing
		};
	}
}
