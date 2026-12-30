package harness;

import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;

/**
	Flash's text layout rules, checked against the browser's measured widths where the fixtures
	cannot hold exact values because they depend on the installed fonts.
	Widths come from the TextField under test, so these check consistency with Flash's rules,
	not the font itself.
**/
class TextFlashRules {
	private static inline var EPSILON = 0.001;
	// Flash's 2 pixel gutter on each side of a TextField
	private static inline var GUTTERS = 4;

	public static function textField(expected:Dynamic, actual:Dynamic):Void {
		// autoSize: width = textWidth + 4 for every alignment, anchored at the left edge, the right edge or the centre
		final autosize = measure("autosize");
		for (name in ["left", "right", "center"]) {
			final value = Reflect.field(actual.autoSize, name);
			equal('autoSize.$name.width', autosize + GUTTERS, value.width);
			anchor('autoSize.$name', name, Reflect.field(expected.autoSize, name), value, 1);
		}

		for (name in ["left", "right", "center"]) {
			final mutations = Reflect.field(actual.autoSizeMutations, name);
			final fixture = Reflect.field(expected.autoSizeMutations, name);
			equal('autoSizeMutations.$name.first.width', measure("first") + GUTTERS, mutations.first.width);
			equal('autoSizeMutations.$name.second.width', measure("a much longer value") + GUTTERS, mutations.second.width);
			anchor('autoSizeMutations.$name.first', name, fixture.first, mutations.first, 1);
			anchor('autoSizeMutations.$name.second', name, fixture.second, mutations.second, 1);
		}

		// The widest line, "one" at 20 pixels, and the same while the field is resized or unwrapped
		final scale = actual.autoSizeWrappingAndScale;
		final widest = Math.max(measureHtml('<font size="20">one</font>'), measureHtml('<font size="12">two</font>'));
		for (name in ["wrapped", "resized", "unwrapped"]) {
			equal('autoSizeWrappingAndScale.$name.textWidth', widest, Reflect.field(scale, name).textWidth);
		}
		// Unwrapped, autoSize RIGHT sizes the field to textWidth + 4, scaled by scaleX = 2, keeping its right edge
		equal("autoSizeWrappingAndScale.unwrapped.width", (widest + GUTTERS) * 2, scale.unwrapped.width);
		anchor("autoSizeWrappingAndScale.unwrapped", "right", expected.autoSizeWrappingAndScale.unwrapped, scale.unwrapped, 2);

		// Word wrap fills each line as far as the measured widths allow, and one line is visible at a time
		final layout = new TextField();
		layout.width = 60;
		layout.height = 24;
		layout.multiline = true;
		layout.wordWrap = true;
		layout.text = "one two three four\nfive six";
		wrappedLines("layout", layout, 60);
		equal("layout.numLines", layout.numLines, actual.layout.numLines);
		equal("layout.maxScrollV", actual.layout.numLines - expected.layout.numLines + expected.layout.maxScrollV, actual.layout.maxScrollV);

		final lifecycle = actual.measurementLifecycle;
		equal("measurementLifecycle.first.textWidth", measure("Hello"), lifecycle.first.textWidth);
		equal("measurementLifecycle.multiline.textWidth", Math.max(measure("Hello"), measure("world")), lifecycle.multiline.textWidth);
		final bold = new TextFormat(null, 24, null, true);
		equal("measurementLifecycle.formatted.textWidth", Math.max(measure("Hello", bold), measure("world", bold)), lifecycle.formatted.textWidth);
	}

	/** text/unmapped: the populated field (width 55, word wrap) measures its text, and the text fits inside its gutters **/
	public static function textUnmapped(actual:Dynamic):Void {
		final width:Float = actual.derivedProperties.populated.textWidth;
		if (!(width > 0)) throw 'derivedProperties.populated.textWidth is $width: the text was not measured';
		if (width > 55 - 4) throw 'derivedProperties.populated.textWidth is $width, wider than the wrapped field\'s 51';
	}

	public static function textFieldBehavior(expected:Dynamic, actual:Dynamic):Void {
		// letterSpacing goes between characters, so 11 characters add 10 spacings
		final text = "format size";
		equal("formatMetrics.before.width", measure(text), actual.formatMetrics.before.width);
		final format = new TextFormat(null, 26, null, true, true);
		format.leading = 4;
		final unspaced = measure(text, format);
		equal("formatMetrics.after.width", unspaced + (text.length - 1) * 2.5, actual.formatMetrics.after.width);

		// A character's boundary is its glyph's width, and a point inside the first glyph hits it
		final hits = actual.hitQueries;
		equal("hitQueries.firstBoundary.width", measure("a"), hits.firstBoundary.width);
		equal("hitQueries.secondLineBoundary.width", measure("c"), hits.secondLineBoundary.width);
		// The point (3, 3) is 1 pixel past the left gutter
		equal("hitQueries.firstCharAtPoint", measure("a") > 1 ? 0 : -1, hits.firstCharAtPoint);

		// Wrapped lines are contiguous, cover the text, and each fills as far as the measured widths allow
		final source = "alpha beta gamma\ndelta epsilon";
		final queries = actual.lineQueries;
		final lines:Array<Dynamic> = queries.lines;
		equal("lineQueries.numLines", lines.length, queries.numLines);
		var offset = 0;
		var joined = "";
		var middleLine = -1;
		for (i in 0...lines.length) {
			final line = lines[i];
			equal('lineQueries.lines[$i].index', i, line.index);
			equal('lineQueries.lines[$i].offset', offset, line.offset);
			equal('lineQueries.lines[$i].length', (line.text : String).length, line.length);
			if (8 >= offset && 8 < offset + line.length) middleLine = i;
			offset += Std.int(line.length);
			joined += line.text;
		}
		if (joined != source) throw 'lineQueries.lines: the lines join to "$joined", not the text';
		equal("lineQueries.middleCharLine", middleLine, queries.middleCharLine);
		equal("lineQueries.lastCharLine", lines.length - 1, queries.lastCharLine);
		final wrapped = new TextField();
		wrapped.width = 34;
		wrapped.multiline = true;
		wrapped.wordWrap = true;
		wrapped.text = source;
		final live = wrappedLines("lineQueries", wrapped, 34);
		if (live.join("|") != [for (line in lines) (line.text : String)].join("|")) {
			throw 'lineQueries.lines: ${[for (line in lines) line.text]} differ from a fresh field\'s $live';
		}

		equal("lines.line.width", measure("Hello"), actual.lines.line.width);
		equal("metrics.textWidth", measure("Hello"), actual.metrics.textWidth);
	}

	private static function measure(text:String, format:TextFormat = null):Float {
		final field = new TextField();
		field.text = text;
		if (format != null) field.setTextFormat(format, 0, field.length);
		return field.textWidth;
	}

	private static function measureHtml(html:String):Float {
		final field = new TextField();
		field.htmlText = html;
		return field.textWidth;
	}

	/** autoSize keeps the left edge, the right edge or the centre where the fixture's field has it, in unscaled width. **/
	private static function anchor(path:String, alignment:String, fixture:Dynamic, actual:Dynamic, scaleX:Float):Void {
		final edge = switch (alignment) {
			case "left": 0.0;
			case "right": 1.0;
			default: 0.5;
		}
		equal('$path.x', fixture.x + (fixture.width - actual.width) * edge / scaleX, actual.x);
	}

	/**
		Checks a wrapped field's lines: each fits the field, and the next line's first word (or, for a word
		split because it is wider than a line, its next character) would not have fitted on it.
	**/
	private static function wrappedLines(path:String, field:TextField, width:Float):Array<String> {
		final available = width - GUTTERS;
		final lines = [for (i in 0...field.numLines) field.getLineText(i)];
		for (i in 0...lines.length) {
			final line = lines[i];
			final content = StringTools.rtrim(line);
			if (content.length > 1 && measure(content) > available + EPSILON) {
				throw '$path line $i "$line" is ${measure(content)} wide, wider than $available';
			}
			if (StringTools.endsWith(line, "\n") || StringTools.endsWith(line, "\r") || i == lines.length - 1) continue;
			final next = lines[i + 1];
			final candidate = if (content.length < line.length) {
				final word = next.split(" ")[0].split("\n")[0];
				// A word wider than a whole line starts its own line and is split there
				if (measure(word) > available) continue;
				content + " " + word;
			} else {
				line + next.charAt(0);
			}
			if (measure(candidate) <= available + EPSILON) {
				throw '$path line $i "$line" stops early: "$candidate" is ${measure(candidate)} wide and fits $available';
			}
		}
		return lines;
	}

	private static function equal(path:String, expected:Float, actual:Float):Void {
		if (Math.isNaN(actual) || Math.abs(expected - actual) > EPSILON) {
			throw 'Flash rule $path: expected $expected, got $actual';
		}
	}
}
