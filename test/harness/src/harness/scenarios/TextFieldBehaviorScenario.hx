package harness.scenarios;

import openfl.display.Sprite;
import openfl.events.Event;
import openfl.geom.Point;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;

class TextFieldBehaviorScenario {
	public static function run():Dynamic {
		return {
			metrics: testMetrics(),
			formatMetrics: testFormatMetrics(),
			lines: testLines(),
			lineQueries: testLineQueries(),
			emptyLineQueries: testEmptyLineQueries(),
			paragraphQueries: testParagraphQueries(),
			hitQueries: testHitQueries(),
			displayHit: testDisplayHit(),
			singleLine: testSingleLine(),
			inputConstraints: testInputConstraints(),
			textFormat: testTextFormat(),
			formatRanges: testFormatRanges(),
			appendText: testAppendText(),
			scrolling: testScrolling(),
			scrolledQueries: testScrolledQueries(),
			replaceText: testReplaceText()
		};
	}

	private static function testMetrics():Dynamic {
		var field = new TextField();
		field.text = "Hello";
		return {
			textWidth: field.textWidth,
			textHeight: field.textHeight
		};
	}

	private static function testFormatMetrics():Dynamic {
		var field = new TextField();
		field.text = "format size";
		var before = {width: field.textWidth, height: field.textHeight};
		var format = new TextFormat(null, 26, null, true, true);
		format.leading = 4;
		format.letterSpacing = 2.5;
		field.setTextFormat(format, 0, field.length);
		var after = {width: field.textWidth, height: field.textHeight};
		return {before: before, after: after};
	}

	private static function testLines():Dynamic {
		var field = new TextField();
		field.multiline = true;
		field.text = "Hello\nWorld";
		var metrics = field.getLineMetrics(0);
		return {
			numLines: field.numLines,
			line: {
				x: metrics.x,
				width: metrics.width,
				height: metrics.height,
				ascent: metrics.ascent,
				descent: metrics.descent,
				leading: metrics.leading
			}
		};
	}

	private static function testLineQueries():Dynamic {
		var field = new TextField();
		field.width = 34;
		field.multiline = true;
		field.wordWrap = true;
		field.text = "alpha beta gamma\ndelta epsilon";
		var lines = [];
		for (i in 0...field.numLines) {
			lines.push({
				index: i,
				offset: field.getLineOffset(i),
				length: field.getLineLength(i),
				text: field.getLineText(i)
			});
		}
		return {
			numLines: field.numLines,
			lines: lines,
			firstCharLine: field.getLineIndexOfChar(0),
			middleCharLine: field.getLineIndexOfChar(8),
			lastCharLine: field.getLineIndexOfChar(field.length - 1),
			pastLine: field.getLineText(field.numLines)
		};
	}

	private static function testHitQueries():Dynamic {
		var field = new TextField();
		field.width = 100;
		field.height = 40;
		field.multiline = true;
		field.text = "ab\ncd";
		return {
			firstBoundary: captureRectangle(field.getCharBoundaries(0)),
			secondLineBoundary: captureRectangle(field.getCharBoundaries(3)),
			invalidBoundary: captureRectangle(field.getCharBoundaries(99)),
			firstLineAtPoint: field.getLineIndexAtPoint(3, 3),
			secondLineAtPoint: field.getLineIndexAtPoint(3, 18),
			outsideLineAtPoint: field.getLineIndexAtPoint(-1, -1),
			firstCharAtPoint: field.getCharIndexAtPoint(3, 3)
		};
	}

	private static function testEmptyLineQueries():Dynamic {
		return [
			captureEmptyLines("", TextFieldType.DYNAMIC),
			captureEmptyLines("\n\n", TextFieldType.DYNAMIC),
			captureEmptyLines("a\n\nb\n\n", TextFieldType.DYNAMIC),
			captureEmptyLines("a\r\n\r", TextFieldType.INPUT)
		];
	}

	private static function captureEmptyLines(value:String, type:TextFieldType):Dynamic {
		var field = new TextField();
		field.type = type;
		field.multiline = true;
		field.height = 150;
		field.text = value;
		var y = 2.0;
		var lines = [for (index in 0...field.numLines) {
			var metrics = field.getLineMetrics(index);
			var hit = field.getLineIndexAtPoint(3, y + metrics.height / 2);
			y += metrics.height;
			{
				offset: field.getLineOffset(index),
				length: field.getLineLength(index),
				text: field.getLineText(index),
				height: metrics.height,
				hit: hit
			};
		}];
		return {
			lines: lines,
			lineAtCharacter: [for (index in 0...field.length + 1) field.getLineIndexOfChar(index)],
			lineBelowText: field.getLineIndexAtPoint(3, y + 2)
		};
	}

	private static function testParagraphQueries():Dynamic {
		var field = new TextField();
		field.multiline = true;
		field.text = "ab\rcd\r\néf\n";
		// OpenFL 9.5.2 populates the paragraph breaks during layout.
		if (field.numLines < 1) throw "Text layout did not produce a line.";
		return [for (index in -1...field.length + 2) {
			start: field.getFirstCharInParagraph(index),
			length: field.getParagraphLength(index)
		}];
	}

	private static function captureRectangle(rect:openfl.geom.Rectangle):Dynamic {
		return rect == null ? null : {x: rect.x, y: rect.y, width: rect.width, height: rect.height};
	}

	private static function testDisplayHit():Dynamic {
		var container = new Sprite();
		var field = new TextField();
		field.x = 100;
		field.y = 50;
		container.addChild(field);
		var point = new Point(130, 75);
		var defaultHit = container.getObjectsUnderPoint(point).indexOf(field) != -1;
		field.width = 20;
		var outsideResized = container.getObjectsUnderPoint(point).indexOf(field) == -1;
		var insideResized = container.getObjectsUnderPoint(new Point(110, 60)).indexOf(field) != -1;
		return {defaultHit: defaultHit, outsideResized: outsideResized, insideResized: insideResized};
	}

	private static function testSingleLine():Dynamic {
		var single = new TextField();
		single.text = "Hello world";

		var multiple = new TextField();
		multiple.multiline = true;
		multiple.text = "First\nSecond\nThird";

		return {
			text: single.getLineText(0),
			offset: single.getLineOffset(0),
			length: single.getLineLength(0),
			numLines: single.numLines,
			multilineNumLines: multiple.numLines,
			caretIndex: single.caretIndex
		};
	}

	private static function testInputConstraints():Dynamic {
		var maxChars = new TextField();
		maxChars.type = openfl.text.TextFieldType.INPUT;
		maxChars.maxChars = 4;
		maxChars.text = "abcdef";
		maxChars.appendText("gh");

		var restricted = new TextField();
		restricted.type = openfl.text.TextFieldType.INPUT;
		restricted.restrict = "A-Z";
		restricted.text = "aB3C";
		restricted.replaceText(1, 2, "z9");

		return {
			maxChars: maxChars.maxChars,
			maxCharsText: maxChars.text,
			maxCharsLength: maxChars.length,
			restrict: restricted.restrict,
			restrictedText: restricted.text
		};
	}

	private static function testTextFormat():Dynamic {
		var field = new TextField();
		field.text = "abcdef";
		var format = new TextFormat("_sans", 18, 0x123456, true, true, true);
		field.setTextFormat(format, 1, 4);
		var readBack = field.getTextFormat(1, 4);
		return {
			font: readBack.font,
			size: readBack.size,
			color: readBack.color,
			bold: readBack.bold,
			italic: readBack.italic,
			underline: readBack.underline
		};
	}

	private static function testAppendText():Dynamic {
		var field = new TextField();
		field.text = "Hello";
		field.appendText(" world");
		return {
			text: field.text,
			length: field.length
		};
	}

	private static function testFormatRanges():Dynamic {
		var field = new TextField();
		var base = new TextFormat("_sans", 12, 0x123456);
		base.tabStops = [40, 80];
		field.defaultTextFormat = base;
		field.text = "abcdef";
		var middle = new TextFormat(null, 24, null, true);
		middle.tabStops = [40, 80];
		field.setTextFormat(middle, 1, 4);
		var queries = [[-1, -1], [0, 2], [1, 4], [1, -1], [4, 4], [6, 6], [3, 1]];

		var unicode = new TextField();
		unicode.text = "A🙂B";
		unicode.setTextFormat(new TextFormat(null, 18, null, true), 1, unicode.text.indexOf("B"));
		unicode.appendText("é");
		return {
			queries: [for (pair in queries) captureFormatRange(field, pair[0], pair[1])],
			emptyDefault: captureFormatRange(new TextField(), -1, -1),
			emptyExplicit: captureFormatRange(new TextField(), 0, 0),
			editAfterSupplementary: {
				text: unicode.text,
				supplementary: captureFormatRange(unicode, 1, unicode.text.indexOf("B")),
				after: captureFormatRange(unicode, unicode.text.indexOf("B"), unicode.length)
			}
		};
	}

	private static function captureFormatRange(field:TextField, start:Int, end:Int):Dynamic {
		try {
			var format = field.getTextFormat(start, end);
			return {font: format.font, size: format.size, color: format.color, bold: format.bold, tabs: format.tabStops};
		} catch (error:openfl.errors.RangeError) {
			return {rangeError: error.message};
		}
	}

	private static function testScrolling():Dynamic {
		var field = new TextField();
		field.multiline = true;
		field.height = 19;
		field.text = "one\ntwo\nthree";
		var initial = {
			scrollV: field.scrollV,
			maxScrollV: field.maxScrollV,
			bottomScrollV: field.bottomScrollV
		};
		field.scrollV = field.maxScrollV;
		var atBottom = {
			scrollV: field.scrollV,
			maxScrollV: field.maxScrollV,
			bottomScrollV: field.bottomScrollV
		};
		field.appendText("\nfour\nfive");
		var appended = {
			scrollV: field.scrollV,
			maxScrollV: field.maxScrollV,
			bottomScrollV: field.bottomScrollV,
			caretIndex: field.caretIndex,
			selectionBeginIndex: field.selectionBeginIndex,
			selectionEndIndex: field.selectionEndIndex
		};
		return {initial: initial, atBottom: atBottom, appended: appended};
	}

	private static function testReplaceText():Dynamic {
		var middle = new TextField();
		middle.text = "abcdef";
		middle.replaceText(2, 4, "XYZ");

		var empty = new TextField();
		empty.text = "abcdef";
		empty.replaceText(1, 5, "");
		return {
			middle: {
				text: middle.text,
				length: middle.length
			},
			empty: {
				text: empty.text,
				length: empty.length
			}
		};
	}

	private static function testScrolledQueries():Dynamic {
		var field = new TextField();
		field.multiline = true;
		field.height = 19;
		field.text = "one\ntwo\nthree";
		var before = field.getCharBoundaries(4);
		field.scrollV = 2;
		var after = field.getCharBoundaries(4);
		var scrolledLine = field.getLineIndexAtPoint(3, 6);
		var scrollEvents = 0;
		field.addEventListener(Event.SCROLL, _ -> scrollEvents++);
		field.text = "short";
		var newLineCount = field.numLines;
		return {
			boundsStable: before != null && before.equals(after),
			scrolledLine: scrolledLine,
			newLineCount: newLineCount,
			updatedScrollV: field.scrollV,
			scrollEvents: scrollEvents
		};
	}
}
