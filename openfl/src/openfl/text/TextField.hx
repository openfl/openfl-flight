package openfl.text;

#if !flash
#if (js && flight_esm)
import flight.esm.Geometry.*;
import flight.esm.HostWeb as FlightHostWeb;
import flight.esm.Node.*;
import flight.esm.Scene2DGl as FlightScene2DGl;
import flight.esm.Text.*;
import flight.esm.Textinput.*;
import flight.esm.Textlayout.*;
import flight.esm.signals.Contract as FlightSignals;
import flight.esm.text.Contract as FlightTextMetrics;
import flight.esm.types.input.Types.InputKeyboardData;
import flight.esm.types.text.Types.RichText as FlightRichText;
import flight.esm.types.text.Types.TextFieldChangeEvent as FlightTextFieldChangeEvent;
import flight.esm.types.text.Types.TextFieldLinkEvent as FlightTextFieldLinkEvent;
import flight.esm.types.textformat.Types.TextFormat as FlightTextFormat;
import flight.esm.types.textinput_contract.Types.HandleTextInputKeyboardOptions;
import flight.esm.types.textlayout.Types.TextLayoutResult as FlightTextLayoutResult;
import flight.esm.types.textshaper.Types.TextMeasureFunction;
import openfl.display.Stage;
import openfl.events.FocusEvent;
import openfl.events.MouseEvent;
import openfl.geom.Point;
#elseif openfl_flight_native_host
import flight.FlightNode as FlightRichText;
import flight.Geometry.createRectangle;
import flight.Geometry.freeRectangle;
import flight.Node.addNodeChild;
import flight.Text.getRichTextLineCount;
import flight.Text.getRichTextMaxScrollH;
import flight.Text.getRichTextTextHeight;
import flight.Text.getRichTextTextWidth;
import flight.Text.setRichTextBackground;
import flight.Text.setRichTextBackgroundColor;
import flight.Text.setRichTextBorder;
import flight.Text.setRichTextBorderColor;
import flight.Text.setRichTextCondenseWhite;
import flight.Text.setRichTextHeight;
import flight.Text.setRichTextMaxChars;
import flight.Text.setRichTextMouseWheelEnabled;
import flight.Text.setRichTextMultiline;
import flight.Text.setRichTextScrollH;
import flight.Text.setRichTextScrollV;
import flight.Text.setRichTextSelectable;
import flight.Text.setRichTextTextColor;
import flight.Text.setRichTextWidth;
import flight.Text.setRichTextWordWrap;
import flight.Text.setRichTextWrappedTrailingWhitespace;
import flight.TextWrappedTrailingWhitespace;
import flight.Textinput.getTextInputCaretIndex;
import flight.Textinput.getTextInputCharacterIndexAtPoint;
import flight.Textinput.getTextInputSelectionBeginIndex;
import flight.Textinput.getTextInputSelectionEndIndex;
import flight.Textinput.scrollTextInputCaretIntoView;
import flight.Textinput.selectLineAtTextInputIndex;
import flight.Textinput.selectWordAtTextInputIndex;
import flight.Textinput.setTextInputSelection;
import flight.Textlayout.computeRichTextCharIndexAtPoint;
import flight.Textlayout.computeRichTextLineMetrics;
import flight.Textlayout.freeTextLineMetrics;
import flight.Textlayout.getRichTextCharBoundaries;
import flight.Textlayout.getRichTextLineIndexOfChar;
import flight.Textlayout.getRichTextLineOffset;
import lime._internal.flight.FlightDesktopKeyboardInput.FlightDesktopKey;
import openfl.display._internal.FlightDesktopNodeOwner;
import openfl.display.Stage;
import openfl.events.MouseEvent;
import openfl.geom.Point;
import openfl.text._internal.FlightDesktopText;
import openfl.text._internal.FlightDesktopText.DesktopTextLayout as FlightTextLayoutResult;
#end
import openfl.display.InteractiveObject;
import openfl.errors.RangeError;
import openfl.errors.TypeError;
import openfl.events.Event;
import openfl.events.TextEvent;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;
import openfl.text._internal.HTMLParser;
import openfl.text._internal.TextFormatRange;
import openfl.text._internal.UTF8String;
import openfl.ui.MouseCursor;
import openfl.Vector;

#if openfl_flight_native_host
private typedef FlightTextFormat = Dynamic;
#end

/**
	The TextField class is used to create display objects for text display and
	input. This compatibility implementation preserves the OpenFL 9.5.2 public
	API while Flight's renderer-facing text bridge is being completed.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.text.TextFormat)
@:access(openfl.text.StyleSheet)
@:access(openfl.display.DisplayObject)
@:access(openfl.geom.Rectangle)
class TextField extends InteractiveObject
{
	@:noCompletion private static var __missingFontWarning:Map<String, Bool> = new Map();

	public var antiAliasType(get, set):AntiAliasType;
	public var autoSize(get, set):TextFieldAutoSize;
	public var background(get, set):Bool;
	public var backgroundColor(get, set):Int;
	public var border(get, set):Bool;
	public var borderColor(get, set):Int;
	public var bottomScrollV(get, never):Int;
	public var caretIndex(get, never):Int;
	public var condenseWhite:Bool = false;
	public var defaultTextFormat(get, set):TextFormat;
	public var displayAsPassword(get, set):Bool;
	public var embedFonts(get, set):Bool;
	public var gridFitType(get, set):GridFitType;
	public var htmlText(get, set):UTF8String;
	public var length(get, never):Int;
	public var maxChars(get, set):Int;
	public var maxScrollH(get, never):Int;
	public var maxScrollV(get, never):Int;
	public var mouseWheelEnabled(get, set):Bool;
	public var multiline(get, set):Bool;
	public var numLines(get, never):Int;
	public var restrict(get, set):UTF8String;
	public var scrollH(get, set):Int;
	public var scrollV(get, set):Int;
	public var selectable(get, set):Bool;
	public var selectionBeginIndex(get, never):Int;
	public var selectionEndIndex(get, never):Int;
	#if !openfljs
	// OpenFL 9.6.0; the npm route keeps the published 9.5.2 API
	public var selectionHighlightColor(get, set):Int;
	public var selectionTextColor(get, set):Int;
	#end
	public var sharpness(get, set):Float;
	public var styleSheet(get, set):StyleSheet;
	public var text(get, set):UTF8String;
	public var textColor(get, set):Int;
	public var textHeight(get, never):Float;
	public var textWidth(get, never):Float;
	#if !openfljs
	public var thickness(get, set):Float;
	#end
	public var type(get, set):TextFieldType;
	public var wordWrap(get, set):Bool;
	public var passwordChar(get, set):String;

	@:noCompletion private var __antiAliasType:AntiAliasType;
	@:noCompletion private var __autoSize:TextFieldAutoSize;
	@:noCompletion private var __followAppendPending:Bool = false;
	@:noCompletion private var __autoSizeDirty:Bool;
	@:noCompletion private var __background:Bool;
	@:noCompletion private var __backgroundColor:Int;
	@:noCompletion private var __border:Bool;
	@:noCompletion private var __borderColor:Int;
	@:noCompletion private var __caretIndex:Int;
	@:noCompletion private var __displayAsPassword:Bool;
	@:noCompletion private var __embedFonts:Bool;
	@:noCompletion private var __fieldHeight:Float;
	@:noCompletion private var __fieldWidth:Float;
	@:noCompletion private var __formatByCharacter:Array<TextFormat>;
	@:noCompletion private var __hasTextLinks = false;
	@:noCompletion private var __fontRegistryRevision:Int;
	#if openfl_flight_native_host
	// The formats last given to the native text node, as sent; cleared by any native edit of its text, which may move
	// the node's format ranges
	@:noCompletion private var __flightFormatsSent:String;
	#end
	#if openfl_flight_native_host
	private final __desktopTextOwner:FlightDesktopNodeOwner;
	@:noCompletion @:unreflective private var __flightText(get, never):FlightRichText;
	// Any read of the node first sends the formats a change left pending (see __syncFlightFormats)
	@:unreflective private inline function get___flightText():FlightRichText
	{
		if (__flightFormatsPending) __flushFlightFormats();
		return __desktopTextOwner.node;
	}
	// Formats changed since they were last sent to the node. A field takes several format and text changes in a row
	// (HaxeFlixel sets the default format, then each range, then the text), and each sent all its formats and laid the
	// text out again; now they go once, when the node is next read or the stage renders. The list below keeps each
	// changed field until then: a program with no stage that changes many fields and never reads them grows it
	@:noCompletion private var __flightFormatsPending = false;
	@:noCompletion private static var __pendingFlightFormats:Array<TextField> = [];

	// Sends every field's pending formats; the stage calls it before it renders, as rendering reads the nodes natively
	@:noCompletion private static function __flushPendingFlightFormats():Void
	{
		if (__pendingFlightFormats.length == 0) return;
		final fields = __pendingFlightFormats;
		__pendingFlightFormats = [];
		for (field in fields)
			if (field.__flightFormatsPending) field.__flushFlightFormats();
	}
	#else
	@:noCompletion private var __flightText:FlightRichText;
	#end
	@:noCompletion private var __gridFitType:GridFitType;
	@:noCompletion private var __htmlText:String;
	@:noCompletion private var __isHTML:Bool;
	@:noCompletion private var __maxChars:Int;
	@:noCompletion private var __mouseWheelEnabled:Bool;
	@:noCompletion private var __multiline:Bool;
	@:noCompletion private var __offsetX:Float;
	@:noCompletion private var __offsetY:Float;
	@:noCompletion private var __passwordChar:String;
	@:noCompletion private var __restrict:String;
	@:noCompletion private var __scrollH:Int;
	@:noCompletion private var __scrollV:Int;
	@:noCompletion private var __selectable:Bool;
	@:noCompletion private var __selectionIndex:Int;
	@:noCompletion private var __sharpness:Float;
	@:noCompletion private var __styleSheet:StyleSheet;
	@:noCompletion private var __text:String;
	@:noCompletion private var __textFormat:TextFormat;
	@:noCompletion private var __type:TextFieldType;
	@:noCompletion private var __wordWrap:Bool;
	#if (openfl_flight_native_host || (js && flight_esm))
	@:noCompletion private var __selectionStage:Stage;
	#end
	#if openfl_flight_native_host
	@:noCompletion private var __desktopCaretActive:Bool = false;
	@:noCompletion private var __desktopCaretVisible:Bool = false;
	@:noCompletion private var __desktopCaretDeadline:Float = 0;
	private var __desktopBitmapTextRaster:{
		final revision:Int;
		final appearance:Int;
		final fonts:Int;
		final ratio:Float;
		final monochrome:Bool;
		final image:lime._internal.flight.CairoImageContext;
	};
	#end

	public function new()
	{
		super();

		__antiAliasType = null;
		__autoSize = TextFieldAutoSize.NONE;
		__autoSizeDirty = false;
		__background = false;
		__backgroundColor = 0xFFFFFF;
		__border = false;
		__borderColor = 0x000000;
		__caretIndex = 0;
		__displayAsPassword = false;
		__embedFonts = false;
		__fieldHeight = 100;
		__fieldWidth = 100;
		__formatByCharacter = [];
		__gridFitType = GridFitType.PIXEL;
		__htmlText = "";
		__isHTML = false;
		__maxChars = 0;
		__mouseWheelEnabled = true;
		__multiline = false;
		__offsetX = 0;
		__offsetY = 0;
		__passwordChar = "*";
		__restrict = null;
		__scrollH = 0;
		__scrollV = 1;
		__selectable = true;
		__selectionIndex = 0;
		__sharpness = 0;
		__styleSheet = null;
		__text = "";
		__textFormat = new TextFormat("Times New Roman", 12, 0x000000, false, false, false, "", "", TextFormatAlign.LEFT, 0, 0, 0, 0);
		__textFormat.blockIndent = 0;
		__textFormat.bullet = false;
		__textFormat.letterSpacing = 0;
		__textFormat.kerning = false;
		__type = TextFieldType.DYNAMIC;
		__wordWrap = false;

		#if openfl_flight_native_host
		__desktopTextOwner = FlightDesktopNodeOwner.adopt(FlightDesktopText.create());
		addNodeChild(__flightNode, __flightText);
		addEventListener(MouseEvent.MOUSE_DOWN, __selectTextAtMouse);
		addEventListener(MouseEvent.MOUSE_UP, __desktopActivateTextLink);
		addEventListener(MouseEvent.MOUSE_WHEEL, event -> {
			if (__mouseWheelEnabled && !event.isDefaultPrevented()) scrollV -= event.delta;
		});
		addEventListener(Event.REMOVED_FROM_STAGE, _ -> __stopSelectingText());
		#else
		__flightText = createRichText();
		#if openfl_flight_web
		// OpenFL samples TextField rasters smoothly at every Stage quality.
		Reflect.setField(__flightText.data, "smoothing", true);
		// Aligned lines start on whole pixels, as OpenFL's TextEngine and Flash place them (Flight patch
		// lime/native/flight/text-alignment, which __createTextLayout's buildRichTextLayoutParams also reads)
		Reflect.setField(__flightText.data, "alignmentPixelSnap", true);
		#end
		addNodeChild(cast __flightNode, cast __flightText);
		var signals = enableTextFieldSignals(__flightText);
		FlightSignals.connectSignal(signals.onTextFieldChange, cast __flight_onTextFieldChange);
		FlightSignals.connectSignal(signals.onTextFieldLink, cast __flight_onTextFieldLink);
		FlightSignals.connectSignal(signals.onTextFieldScroll, cast __flight_onTextFieldScroll);
		enableTextInput(__flightText, {
			displayAsPassword: __displayAsPassword,
			passwordCharacter: __passwordChar,
			restrict: __toFlightRestrict(__restrict)
		});
		#end
		#if (js && flight_esm)
		FlightScene2DGl.enableGlTextInput();
		addEventListener(FocusEvent.FOCUS_IN, _ -> __setFlightInputFocus(true));
		addEventListener(FocusEvent.FOCUS_OUT, _ -> __setFlightInputFocus(false));
		addEventListener(MouseEvent.MOUSE_DOWN, __selectTextAtMouse);
		addEventListener(Event.REMOVED_FROM_STAGE, _ -> __stopSelectingText());
		#end
		__syncFlightText();
	}

	@:noCompletion private override function __enterFrame(deltaTime:Int):Void
	{
		__resolveAutoSize();
		#if openfl_flight_native_host
		if (__flightText.node2dX != __offsetX) __flightText.node2dX = __offsetX;
		if (__flightText.node2dY != __offsetY) __flightText.node2dY = __offsetY;
		if (__desktopCaretActive && haxe.Timer.stamp() >= __desktopCaretDeadline)
			__setDesktopCaretVisible(!__desktopCaretVisible);
		#else
		__syncFlightTextOffset();
		#end
		super.__enterFrame(deltaTime);
	}

	#if !openfl_flight_native_host
	// Places the text node at the offset of SWF text. BitmapData.draw calls it too, since a draw can
	// come before the next frame.
	@:noCompletion private function __syncFlightTextOffset():Void
	{
		if (__flightText.x != __offsetX || __flightText.y != __offsetY)
		{
			__flightText.x = __offsetX;
			__flightText.y = __offsetY;
			invalidateNodeLocalTransform(cast __flightText);
		}
	}
	#end

	public function appendText(text:String):Void
	{
		if (text == null || text == "") return;
		var value = __text + text;
		var added = value.length - __text.length;
		for (_ in 0...added) __formatByCharacter.push(__textFormat.clone());
		__text = value;
		__htmlText = value;
		__isHTML = false;
		__selectionIndex = __caretIndex = __text.length;
		__syncFlightContent();
		__invalidateAutoSize();
		__followAppendPending = true;
	}

	// As OpenFL 9.6.0: a field that text is appended to, such as a log, shows the end of it from its next
	// layout on (a query of its lines or metrics, or the next frame), and scrollV then reports the line it
	// scrolled to. Flash only scrolls when the program does.
	@:noCompletion private function __followAppendedText():Void
	{
		#if (openfl_flight_native_host || (js && flight_esm))
		__updateFlightLayout(layout -> __setMeasuredScrollV(layout, maxScrollV));
		#else
		__updateFlightLayout(layout -> setRichTextScrollV(__flightText, maxScrollV, layout));
		#end
	}

	public function getCharBoundaries(charIndex:Int):Rectangle
	{
		if (charIndex < 0 || charIndex >= __text.length) return null;
		return __withFlightLayout(layout -> __layoutCharBoundaries(layout, charIndex));
	}

	public function getCharIndexAtPoint(x:Float, y:Float):Int
	{
		__resolveAutoSize();
		if (x <= 2 || y <= 0 || x > __fieldWidth + 4 || y > __fieldHeight + 4) return -1;
		return __withFlightLayout(layout -> {
			final layoutX = x + __scrollH;
			final layoutY = y + __scrollYOffset(layout);
			final index = Std.int(computeRichTextCharIndexAtPoint(layout, layoutX, layoutY));
			// Flight chooses the closest insertion point. OpenFL hits the full glyph.
			for (candidate in Std.int(Math.max(0, index - 1))...Std.int(Math.min(__text.length, index + 1)))
			{
				final bounds = __layoutCharBoundaries(layout, candidate);
				if (bounds != null && layoutX >= bounds.x && layoutX <= bounds.right && layoutY >= bounds.y && layoutY <= bounds.bottom)
					return candidate;
			}
			return -1;
		});
	}

	@:noCompletion private override function __getCursor():MouseCursor
	{
		if (__hasTextLinks)
		{
			final index = getCharIndexAtPoint(mouseX, mouseY);
			if (index >= 0 && index < __formatByCharacter.length)
			{
				final url = __formatByCharacter[index].url;
				if (url != null && url != "") return MouseCursor.BUTTON;
			}
		}
		return __selectable ? MouseCursor.IBEAM : null;
	}

	public function getFirstCharInParagraph(charIndex:Int):Int
	{
		if (charIndex < 0 || charIndex > __text.length) return -1;
		if (charIndex == 0) return 0;
		final cr = __text.lastIndexOf("\r", charIndex - 1);
		final lf = __text.lastIndexOf("\n", charIndex - 1);
		return Std.int(Math.max(cr, lf)) + 1;
	}

	public function getLineIndexAtPoint(x:Float, y:Float):Int
	{
		__resolveAutoSize();
		if (x <= 2 || y < 2 || x > __fieldWidth + 4 || y > __fieldHeight + 4 || __text.length == 0) return -1;
		return __withFlightLayout(layout -> {
			var count = __queryLineCount(__measuredLineCount(layout));
			if (__type != TextFieldType.INPUT && __isParagraphBreak(__text.length - 1)) count++;
			var bottom = 2.0;
			for (line in (__scrollV - 1)...count)
			{
				bottom += __layoutLineHeight(layout, line);
				if (y <= bottom) return line;
			}
			return -1;
		});
	}

	public function getLineIndexOfChar(charIndex:Int):Int
	{
		if (charIndex < 0 || charIndex > __text.length || __text.length == 0) return -1;
		return __withFlightLayout(layout -> __layoutLineIndex(layout, charIndex));
	}

	@:noCompletion private function __layoutLineIndex(layout:FlightTextLayoutResult, charIndex:Int):Int
	{
		final count = __queryLineCount(__measuredLineCount(layout));
		if (charIndex == __text.length && __type != TextFieldType.INPUT && __isParagraphBreak(charIndex - 1)) return count;

		var first = 0;
		var last = count;
		while (first + 1 < last)
		{
			final middle = (first + last) >> 1;
			if (__layoutLineOffset(layout, middle) <= charIndex) first = middle;
			else last = middle;
		}
		return first;
	}

	public function getLineLength(lineIndex:Int):Int
	{
		if (lineIndex < 0) return 0;
		return __withFlightLayout(layout -> {
			final count = __queryLineCount(__measuredLineCount(layout));
			if (lineIndex >= count) return 0;
			if (__text.length == 0) return 1;
			final start = __layoutLineOffset(layout, lineIndex);
			final end = lineIndex + 1 < count ? __layoutLineOffset(layout, lineIndex + 1) : __text.length;
			return end - start;
		});
	}

	public function getLineMetrics(lineIndex:Int):TextLineMetrics
	{
		if (lineIndex < 0) throw new RangeError();
		return __withFlightLayout(layout -> {
			if (lineIndex >= __queryLineCount(__measuredLineCount(layout))) throw new RangeError();
			return __layoutLineMetrics(layout, lineIndex);
		});
	}

	@:noCompletion private function __layoutLineMetrics(layout:FlightTextLayoutResult, lineIndex:Int):TextLineMetrics
	{
		final metrics = computeRichTextLineMetrics(layout, lineIndex);
		if (metrics == null) return __emptyLineMetrics(layout, lineIndex);
		final result = new TextLineMetrics(metrics.x, metrics.width, metrics.height, metrics.ascent, metrics.descent, metrics.leading);
		#if openfl_flight_native_host
		freeTextLineMetrics(metrics);
		#end
		return result;
	}

	public function getLineOffset(lineIndex:Int):Int
	{
		if (lineIndex < 0) throw new RangeError();
		return __withFlightLayout(layout -> lineIndex < __queryLineCount(__measuredLineCount(layout)) ? __layoutLineOffset(layout, lineIndex) : -1);
	}

	public function getLineText(lineIndex:Int):String
	{
		if (lineIndex < 0) throw new RangeError();
		return __withFlightLayout(layout -> {
			final count = __queryLineCount(__measuredLineCount(layout));
			if (lineIndex >= count) return null;
			final start = __layoutLineOffset(layout, lineIndex);
			final end = lineIndex + 1 < count ? __layoutLineOffset(layout, lineIndex + 1) : __text.length;
			return __text.substring(start, end);
		});
	}

	public function getParagraphLength(charIndex:Int):Int
	{
		if (charIndex < 0 || charIndex > __text.length) return -1;
		final start = getFirstCharInParagraph(charIndex);
		if (charIndex == __text.length) return __text.length - start + 1;
		final next = __nextParagraphBreak(charIndex);
		return (next == -1 ? __text.length : next + 1) - start;
	}

	public function getTextFormat(beginIndex:Int = -1, endIndex:Int = -1):TextFormat
	{
		if (beginIndex < -1 || endIndex < -1 || beginIndex >= __text.length || endIndex > __text.length) throw new RangeError("The supplied index is out of bounds");
		if (beginIndex == -1) beginIndex = 0;
		if (endIndex == -1) endIndex = __text.length;
		if (beginIndex >= endIndex || __formatByCharacter.length == 0) return new TextFormat();

		// OpenFL 9.5.2 compares the runs containing the two range boundaries.
		var result = __formatByCharacter[beginIndex].clone();
		var other = __formatByCharacter[endIndex - 1];
		if (other.font != result.font) result.font = null;
		if (other.size != result.size) result.size = null;
		if (other.color != result.color) result.color = null;
		if (other.bold != result.bold) result.bold = null;
		if (other.italic != result.italic) result.italic = null;
		if (other.underline != result.underline) result.underline = null;
		if (other.url != result.url) result.url = null;
		if (other.target != result.target) result.target = null;
		if (other.align != result.align) result.align = null;
		if (other.leftMargin != result.leftMargin) result.leftMargin = null;
		if (other.rightMargin != result.rightMargin) result.rightMargin = null;
		if (other.indent != result.indent) result.indent = null;
		if (other.leading != result.leading) result.leading = null;
		if (other.blockIndent != result.blockIndent) result.blockIndent = null;
		if (other.bullet != result.bullet) result.bullet = null;
		if (other.kerning != result.kerning) result.kerning = null;
		if (other.letterSpacing != result.letterSpacing) result.letterSpacing = null;
		if (other.tabStops != result.tabStops) result.tabStops = null;
		if (other.strikethrough != result.strikethrough) result.strikethrough = null;
		return result;
	}

	public function replaceSelectedText(value:String):Void
	{
		replaceText(selectionBeginIndex, selectionEndIndex, value);
	}

	public function replaceText(beginIndex:Int, endIndex:Int, newText:String):Void
	{
		if (__styleSheet != null) throw new openfl.errors.Error("This method cannot be used on a text field with a style sheet");
		if (beginIndex < 0) beginIndex = 0;
		if (endIndex < beginIndex) endIndex = beginIndex;
		if (beginIndex > __text.length) beginIndex = __text.length;
		if (endIndex > __text.length) endIndex = __text.length;
		if (newText == null) newText = "";

		var before = __formatByCharacter.slice(0, beginIndex);
		var after = __formatByCharacter.slice(endIndex);
		var inserted = [for (_ in 0...newText.length) __textFormat.clone()];
		__text = __text.substring(0, beginIndex) + newText + __text.substring(endIndex);
		__formatByCharacter = before.concat(inserted).concat(after).slice(0, __text.length);
		__htmlText = __text;
		__isHTML = false;
		__selectionIndex = __caretIndex = Std.int(Math.min(beginIndex + newText.length, __text.length));
		__syncFlightContent();
		__invalidateAutoSize();
	}

	public function setSelection(beginIndex:Int, endIndex:Int):Void
	{
		__selectionIndex = beginIndex;
		__caretIndex = endIndex;
		// The public indices retain the requested values while Flight bounds its editor selection.
		setTextInputSelection(__flightText, __selectionIndex, __caretIndex);
		#if (openfl_flight_native_host || (js && flight_esm))
		__updateFlightLayout(layout -> __scrollProgrammaticCaret(layout));
		#else
		__updateFlightLayout(layout -> scrollTextInputCaretIntoView(__flightText, layout, __fieldWidth, __fieldHeight));
		#end
		#if openfl_flight_native_host
		if (__desktopCaretActive) __setDesktopCaretVisible(true);
		#end
	}

	#if (openfl_flight_native_host || (js && flight_esm))
	@:noCompletion private function __scrollProgrammaticCaret(layout:FlightTextLayoutResult):Void
	{
		final text = __text;
		final caretIndex = __caretIndex;
		final caret = Std.int(Math.min(Math.max(caretIndex, 0), text.length));
		final line = __layoutLineIndex(layout, caret);
		final lineCount = __queryLineCount(__measuredLineCount(layout));
		if (line + 1 < __scrollV)
			__setMeasuredScrollV(layout, line + 1);
		else if (line + 1 > __bottomMeasuredLine(layout, lineCount))
			__setMeasuredScrollV(layout, __scrollTopLine(layout, Std.int(Math.min(line, lineCount - 1))));

		if (__text != text || __caretIndex != caretIndex) return;
		final viewportWidth = __fieldWidth - 4;
		final measuredWidth = #if openfl_flight_native_host layout.toNative().textWidth #else layout.textWidth #end;
		final lineStart = __layoutLineOffset(layout, line);
		var horizontal = 0;
		if (caret > 0 && lineStart != caret && Math.ceil(measuredWidth) > viewportWidth)
		{
			final current = caret < text.length ? __layoutCharBoundaries(layout, caret) : null;
			final previous = current == null ? __layoutCharBoundaries(layout, caret - 1) : null;
			final x = current != null ? current.x : previous != null ? previous.right : 0;
			horizontal = __scrollH;
			// OpenFL advances horizontal caret scrolling in 24-pixel steps.
			if (x < horizontal)
				horizontal -= 24 * Math.ceil((horizontal - x) / 24);
			else if (x > horizontal + viewportWidth)
				horizontal += 24 * Math.ceil((x - horizontal - viewportWidth) / 24);

			if (horizontal > 0 && __type != TextFieldType.INPUT)
			{
				// The dynamic field briefly clamps by source line length before applying the pixel scroll.
				final lineEnd = line + 1 < lineCount ? __layoutLineOffset(layout, line + 1) : text.length;
				final lineLength = lineEnd - lineStart;
				if (__scrollH + viewportWidth > lineLength)
					__setMeasuredScrollH(layout, Math.ceil(lineLength - viewportWidth));
			}
		}
		if (__text == text && __caretIndex == caretIndex) __setMeasuredScrollH(layout, horizontal);
	}

	@:noCompletion private function __scrollTopLine(layout:FlightTextLayoutResult, last:Int):Int
	{
		if (last <= 0) return 1;
		var line = last;
		var height = 0.0;
		while (line >= 0)
		{
			height += __layoutLineHeight(layout, line);
			if (height > __fieldHeight - 4)
				return Std.int(Math.max(1, line + (height < __fieldHeight ? 1 : 2)));
			line--;
		}
		return 1;
	}

	@:noCompletion private function __bottomMeasuredLine(layout:FlightTextLayoutResult, count:Int):Int
	{
		if (count <= 1) return 1;
		final top = #if openfl_flight_native_host FlightDesktopText.scroll(__flightText, true) #else Std.int(__flightText.data.scrollV) #end;
		var height = -__layoutLineMetrics(layout, count - 1).leading;
		for (line in (top - 1)...count)
		{
			height += __layoutLineHeight(layout, line);
			if (height > __fieldHeight - 4)
				return Std.int(Math.max(top, line + (height < __fieldHeight ? 1 : 0)));
		}
		return Std.int(Math.max(top, count));
	}

	@:noCompletion private function __setMeasuredScrollH(layout:FlightTextLayoutResult, value:Int):Void
	{
		setRichTextScrollH(__flightText, value, layout);
		#if openfl_flight_native_host
		__syncDesktopScroll();
		#end
	}

	@:noCompletion private function __setMeasuredScrollV(layout:FlightTextLayoutResult, value:Int):Void
	{
		final max = __scrollTopLine(layout, __queryLineCount(__measuredLineCount(layout)) - 1);
		setRichTextScrollV(__flightText, Math.min(value, max), null);
		#if openfl_flight_native_host
		__syncDesktopScroll();
		#end
	}
	#end

	public function setTextFormat(format:TextFormat, beginIndex:Int = -1, endIndex:Int = -1):Void
	{
		var max = __text.length;
		if (beginIndex == -1)
		{
			beginIndex = 0;
			if (endIndex == -1) endIndex = max;
		}
		else if (endIndex == -1)
		{
			endIndex = beginIndex + 1;
		}
		if (beginIndex == endIndex) return;
		if (beginIndex < 0 || endIndex <= 0 || endIndex < beginIndex || beginIndex >= max || endIndex > max) throw new RangeError();
		for (i in beginIndex...endIndex) __formatByCharacter[i].__merge(format);
		__syncFlightFormats();
		__invalidateAutoSize();
	}

	#if (openfl_flight_web || openfl_flight_native_host)
	@:noCompletion private override function __allowsStageClipboardShortcuts():Bool return __type != TextFieldType.INPUT;
	#end

	@:noCompletion private function __dispatchTextInput(value:String):Bool
	{
		final event = new TextEvent(TextEvent.TEXT_INPUT, true, true, value);
		dispatchEvent(event);
		return !event.isDefaultPrevented();
	}

	#if (js && flight_esm)
	@:noCompletion private function __setFlightInputFocus(focused:Bool):Void
	{
		getTextInputState(__flightText).focused = focused && __type == TextFieldType.INPUT;
		__setRenderDirty();
	}

	@:noCompletion private #if openfl_flight_web override #end function __insertFlightText(value:String):Void
	{
		if (__type != TextFieldType.INPUT) return;
		value = ~/\r\n?/g.replace(value ?? "", "\n");
		if (!__multiline) value = StringTools.replace(value, "\n", "");
		final replacing = selectionEndIndex - selectionBeginIndex;
		final insertion = applyTextInputRestriction(__flightText, value, replacing);

		if (insertion != "" || replacing > 0) replaceSelectedTextInput(__flightText, insertion);
		__flight_onTextFieldChange(null, false, true);
	}

	@:noCompletion private #if openfl_flight_web override #end function __editFlightText(data:InputKeyboardData):Bool
	{
		if (__type != TextFieldType.INPUT) return false;
		if (data.key == "Enter")
		{
			if (!__multiline) return false;
			if (__dispatchTextInput("\n")) __insertFlightText("\n");
			return true;
		}
		if ((data.ctrlKey || data.metaKey) && data.key.toLowerCase() == "v")
		{
			FlightHostWeb.webHostClipboardText.readText().then(value -> {
				if (value != null && stage != null && stage.focus == this && __dispatchTextInput(value)) __insertFlightText(value);
				return null;
			}, _ -> null);
			return true;
		}

		final options:HandleTextInputKeyboardOptions = {
			onCopy: value -> {
				FlightHostWeb.webHostClipboardText.writeText(value).catchError(_ -> false);
			}
		};
		switch (data.key)
		{
			case "Home", "End", "ArrowUp", "ArrowDown": options.layout = __createTextLayout();
			default:
		}
		final handled = handleTextInputKeyboard(__flightText, data, options);
		if (handled)
		{
			__syncFlightSelection();
			__flight_onTextFieldChange(null, false);
			scrollTextInputCaretIntoView(__flightText, __createTextLayout(), __fieldWidth, __fieldHeight);
			__setRenderDirty();
		}
		return handled;
	}
	#elseif openfl_flight_native_host
	@:noCompletion private override function __setDesktopInputFocus(focused:Bool):Void
	{
		FlightDesktopText.focus(__flightText, focused && (__type == TextFieldType.INPUT || __selectable));
		__desktopCaretActive = focused && __type == TextFieldType.INPUT;
		__setDesktopCaretVisible(__desktopCaretActive);
		if (!focused && __selectionIndex != __caretIndex)
		{
			__selectionIndex = __caretIndex;
			setTextInputSelection(__flightText, __caretIndex, __caretIndex);
		}
		__setRenderDirty();
	}

	@:noCompletion private function __setDesktopCaretVisible(visible:Bool):Void
	{
		__desktopCaretVisible = visible;
		__desktopCaretDeadline = haxe.Timer.stamp() + 0.6;
		FlightDesktopText.setCaretColor(__flightText, visible ? __nodeColor(textColor) : 0);
		__setRenderDirty();
	}

	@:noCompletion private override function __allowMouseFocus():Bool
	{
		return mouseEnabled && (__selectable || __type == TextFieldType.INPUT);
	}

	@:noCompletion private function __desktopActivateTextLink(event:MouseEvent):Void
	{
		if (event.target != this) return;
		final index = getCharIndexAtPoint(event.localX, event.localY);
		if (index < 0 || index >= __formatByCharacter.length) return;
		final url = __formatByCharacter[index].url;
		if (url == null || url == "") return;
		if (StringTools.startsWith(url, "event:"))
			dispatchEvent(new TextEvent(TextEvent.LINK, true, false, url.substr(6)));
		else
			openfl.Lib.getURL(new openfl.net.URLRequest(url));
	}

	@:noCompletion private override function __insertDesktopText(value:String):Void
	{
		if (__type != TextFieldType.INPUT) return;
		value = ~/\r\n?/g.replace(value ?? "", "\n");
		if (!__multiline) value = StringTools.replace(value, "\n", "");
		final begin = selectionBeginIndex;
		final end = selectionEndIndex;
		final insertion = FlightDesktopText.filter(__flightText, value, end - begin);
		if (insertion != "" || begin != end)
		{
			FlightDesktopText.insert(__flightText, insertion);
			__flightFormatsSent = null;
		}
		__syncDesktopEdit(begin, end, true);
	}

	@:noCompletion private override function __editDesktopText(key:FlightDesktopKey):Bool
	{
		if (__type != TextFieldType.INPUT) return false;
		if (key.key == "Enter")
		{
			if (!__multiline) return false;
			if (__dispatchTextInput("\n")) __insertDesktopText("\n");
			return true;
		}
		final begin = selectionBeginIndex;
		final end = selectionEndIndex;
		if (key.command || (key.control && !key.alt))
		{
			switch (key.key.toLowerCase())
			{
				case "c", "x":
					if (!__displayAsPassword && begin != end && lime._internal.flight.ClipboardText.write(__text.substring(begin, end)) && key.key.toLowerCase() == "x")
					{
						FlightDesktopText.insert(__flightText, "");
						__flightFormatsSent = null;
						__syncDesktopEdit(begin, end);
					}
					return true;
				case "v":
					final value = lime._internal.flight.ClipboardText.read();
					if (value != null && __dispatchTextInput(value)) __insertDesktopText(value);
					return true;
				default:
			}
		}
		__flightFormatsSent = null;
		if (!FlightDesktopText.key(__flightText, key)) return false;
		__syncDesktopEdit(begin, end);
		return true;
	}

	@:noCompletion private function __syncDesktopEdit(begin:Int, end:Int, notifyChange:Bool = false):Void
	{
		final value = FlightDesktopText.read(__flightText);
		__caretIndex = getTextInputCaretIndex(__flightText);
		final selectionStart = getTextInputSelectionBeginIndex(__flightText);
		final selectionEnd = getTextInputSelectionEndIndex(__flightText);
		__selectionIndex = __caretIndex == selectionStart ? selectionEnd : selectionStart;
		final changed = __text != value;
		if (changed)
		{
			if (begin == end && value.length < __text.length)
			{
				begin = __caretIndex;
				end = begin + __text.length - value.length;
			}
			final added = value.length - __text.length + end - begin;
			final inserted = [for (_ in 0...added) __textFormat.clone()];
			__formatByCharacter = __formatByCharacter.slice(0, begin).concat(inserted).concat(__formatByCharacter.slice(end));
			__text = __htmlText = value;
			__isHTML = false;
			setRichTextMultiline(__flightText, __effectiveMultiline());
			__syncFlightFormats();
			__invalidateAutoSize();
		}
		__updateFlightLayout(layout -> scrollTextInputCaretIntoView(__flightText, layout, __fieldWidth, __fieldHeight));
		__syncDesktopScroll();
		if (__desktopCaretActive) __setDesktopCaretVisible(true);
		__setRenderDirty();
		if (changed || notifyChange) dispatchEvent(new Event(Event.CHANGE, true));
	}

	@:noCompletion private function __syncDesktopScroll():Void
	{
		final horizontal = FlightDesktopText.scroll(__flightText, false);
		final vertical = FlightDesktopText.scroll(__flightText, true);
		if (__scrollH == horizontal && __scrollV == vertical) return;
		__scrollH = horizontal;
		__scrollV = vertical;
		dispatchEvent(new Event(Event.SCROLL));
	}
	#end

	#if (openfl_flight_native_host || (js && flight_esm))
	// Mouse selection follows OpenFL 9.5.2 TextField: mouse down places the caret (shift extends,
	// double and triple clicks select a word or line) and stage mouse moves drag the caret until mouse up.
	@:noCompletion private function __selectTextAtMouse(event:MouseEvent):Void
	{
		if ((!__selectable && __type != TextFieldType.INPUT) || event.isDefaultPrevented()) return;
		final index = __textIndexAtMouse(event);
		switch (event.clickCount)
		{
			case 2: selectWordAtTextInputIndex(__flightText, index);
			case 3: selectLineAtTextInputIndex(__flightText, index);
			default: setSelection(event.shiftKey ? __selectionIndex : index, index);
		}
		#if openfl_flight_native_host
		__syncDesktopEdit(__selectionIndex, __caretIndex);
		#else
		if (event.clickCount == 2 || event.clickCount == 3) __syncFlightSelection();
		__setRenderDirty();
		#end
		__stopSelectingText();
		__selectionStage = stage;
		if (__selectionStage != null)
		{
			__selectionStage.addEventListener(MouseEvent.MOUSE_MOVE, __dragTextSelection);
			__selectionStage.addEventListener(MouseEvent.MOUSE_UP, __stopSelectingText);
		}
	}

	@:noCompletion private function __dragTextSelection(event:MouseEvent):Void
	{
		setSelection(__selectionIndex, __textIndexAtMouse(event));
		__setRenderDirty();
	}

	@:noCompletion private function __stopSelectingText(?event:MouseEvent):Void
	{
		if (__selectionStage == null) return;
		__selectionStage.removeEventListener(MouseEvent.MOUSE_MOVE, __dragTextSelection);
		__selectionStage.removeEventListener(MouseEvent.MOUSE_UP, __stopSelectingText);
		__selectionStage = null;
	}

	@:noCompletion private function __textIndexAtMouse(event:MouseEvent):Int
	{
		final point = globalToLocal(new Point(event.stageX, event.stageY));
		return Std.int(__withFlightLayout(layout -> getTextInputCharacterIndexAtPoint(__flightText, layout, point.x + __scrollH, point.y + __scrollYOffset(layout))));
	}
	#end

	#if !openfl_flight_native_host
	@:noCompletion private function __flight_onTextFieldChange(event:FlightTextFieldChangeEvent, sendInputEvent:Bool = true, notifyChange:Bool = false):Void
	{
		var value = getRichTextString(__flightText);
		if (value == __text)
		{
			if (notifyChange)
			{
				__syncFlightSelection();
				dispatchEvent(new Event(Event.CHANGE, true));
			}
			return;
		}
		if (sendInputEvent)
		{
			var inserted = __insertedText(event == null ? __text : event.previousText, value);
			if (inserted != "" && !__dispatchTextInput(inserted))
			{
				setRichTextString(__flightText, __text);
				return;
			}
		}
		__text = value;
		#if (js && flight_esm)
		setRichTextMultiline(__flightText, __effectiveMultiline());
		#end
		__htmlText = __text;
		__isHTML = false;
		__formatByCharacter = [];
		__hasTextLinks = false;
		for (i in 0...__text.length)
		{
			var flightFormat:FlightTextFormat = {};
			getRichTextFormatRangeAt(flightFormat, __flightText, i);
			final format = __fromFlightTextFormat(flightFormat);
			__formatByCharacter.push(format);
			if (format.url != null && format.url != "") __hasTextLinks = true;
		}
		__syncFlightSelection();
		__invalidateAutoSize();
		dispatchEvent(new Event(Event.CHANGE, true));
	}

	@:noCompletion private function __syncFlightSelection():Void
	{
		var input = getTextInputState(__flightText);
		if (input != null)
		{
			__selectionIndex = Std.int(input.selectionIndex);
			__caretIndex = Std.int(input.caretIndex);
		}
	}

	@:noCompletion private function __flight_onTextFieldLink(event:FlightTextFieldLinkEvent):Void
	{
		if (event == null || event.url == null) return;
		var value = StringTools.startsWith(event.url, "event:") ? event.url.substr(6) : event.url;
		dispatchEvent(new TextEvent(TextEvent.LINK, true, false, value));
	}

	@:noCompletion private function __insertedText(previous:String, current:String):String
	{
		if (previous == null) previous = "";
		var prefix = 0;
		var limit = Std.int(Math.min(previous.length, current.length));
		while (prefix < limit && previous.charCodeAt(prefix) == current.charCodeAt(prefix)) prefix++;
		var suffix = 0;
		while (suffix < previous.length - prefix && suffix < current.length - prefix
			&& previous.charCodeAt(previous.length - suffix - 1) == current.charCodeAt(current.length - suffix - 1)) suffix++;
		return current.substring(prefix, current.length - suffix);
	}

	@:noCompletion private function __flight_onTextFieldScroll():Void
	{
		final horizontal = Std.int(__flightText.data.scrollH);
		final vertical = Std.int(__flightText.data.scrollV);
		if (__scrollH == horizontal && __scrollV == vertical) return;
		__scrollH = horizontal;
		__scrollV = vertical;
		dispatchEvent(new Event(Event.SCROLL));
	}
	#end

	@:noCompletion private function __syncFlightText():Void
	{
		setRichTextBackground(__flightText, __background);
		setRichTextBackgroundColor(__flightText, __nodeColor(__backgroundColor));
		setRichTextBorder(__flightText, __border);
		setRichTextBorderColor(__flightText, __nodeColor(__borderColor));
		setRichTextCondenseWhite(__flightText, condenseWhite);
		setRichTextMaxChars(__flightText, __maxChars == 0 ? -1 : __maxChars);
		setRichTextMouseWheelEnabled(__flightText, __mouseWheelEnabled);
		setRichTextMultiline(__flightText, __effectiveMultiline());
		setRichTextSelectable(__flightText, __selectable);
		setRichTextTextColor(__flightText, __nodeColor(textColor));
		setRichTextWordWrap(__flightText, __wordWrap);
		__setFieldSize(__fieldWidth, __fieldHeight);
		__syncFlightInputOptions();
		__syncFlightContent();
	}

	@:noCompletion private function __syncFlightContent():Void
	{
		#if openfl_flight_native_host
		// The formats are sent again for the new text below, so none are sent for the old
		__flightFormatsPending = false;
		#end
		setRichTextMultiline(__flightText, __effectiveMultiline());
		#if openfl_flight_native_host
		FlightDesktopText.write(__flightText, __text);
		__flightFormatsSent = null;
		#else
		setRichTextString(__flightText, __text);
		#end
		__syncFlightFormats();
		setTextInputSelection(__flightText, __selectionIndex, __caretIndex);
		__setRenderDirty();
	}

	@:noCompletion private function __syncFlightFormats():Void
	{
		__hasTextLinks = Lambda.exists(__formatByCharacter, format -> format.url != null && format.url != "");
		#if openfl_flight_native_host
		if (!__flightFormatsPending)
		{
			__flightFormatsPending = true;
			__pendingFlightFormats.push(this);
		}
		__fontRegistryRevision = Font.__registryRevision;
		__setRenderDirty();
		#else
		setRichTextDefaultTextFormat(__flightText, __toFlightTextFormat(__textFormat));
		clearRichTextFormatRanges(__flightText);
		__forEachFormatRun((start, end, format) -> setRichTextFormatRange(__flightText, __toFlightTextFormat(format), start, end));
		__syncFlightWrappedTrailingWhitespace();
		__fontRegistryRevision = Font.__registryRevision;
		__setRenderDirty();
		#end
	}

	#if openfl_flight_native_host
	@:noCompletion private function __flushFlightFormats():Void
	{
		__flightFormatsPending = false;
		final node = __desktopTextOwner.node;
		final ranges:Array<Array<Dynamic>> = [];
		__forEachFormatRun((start, end, format) -> ranges.push([start, end, __toFlightTextFormat(format)]));
		// HaxeFlixel sets a field's properties one at a time, and about half the syncs then repeat the formats the node
		// already has; those skip Flight's relayout
		final formats = FlightDesktopText.encodeFormats(__toFlightTextFormat(__textFormat), ranges);
		if (formats != __flightFormatsSent)
		{
			FlightDesktopText.setEncodedFormats(node, formats);
			__flightFormatsSent = formats;
		}
		__syncFlightWrappedTrailingWhitespace();
		__fontRegistryRevision = Font.__registryRevision;
	}
	#end

	// Flash keeps the space at an automatic wrap in justified text and hangs it elsewhere. Flight holds
	// the choice per node, so a field with any justified run keeps the space on every line.
	@:noCompletion private function __syncFlightWrappedTrailingWhitespace():Void
	{
		var justified = false;
		__forEachFormatRun((start, end, format) -> if (format.align == TextFormatAlign.JUSTIFY) justified = true);
		#if (js && flight_esm)
		setRichTextWrappedTrailingWhitespace(__flightText, justified ? "preserve" : "hang");
		#elseif openfl_flight_native_host
		setRichTextWrappedTrailingWhitespace(__flightText, justified ? TextWrappedTrailingWhitespace.Preserve : TextWrappedTrailingWhitespace.Hang);
		#end
	}

	@:noCompletion private function __forEachFormatRun(consume:(Int, Int, TextFormat)->Void):Void
	{
		var start = 0;
		while (start < __text.length)
		{
			final format = __formatByCharacter[start] ?? __textFormat;
			var end = __nextFormatCharacter(start);
			while (end < __text.length && __sameFormat(format, __formatByCharacter[end] ?? __textFormat))
				end = __nextFormatCharacter(end);
			consume(start, end, format);
			start = end;
		}
	}

	@:noCompletion private inline function __nextFormatCharacter(index:Int):Int
	{
		return __isTrailingSurrogate(__text, index + 1) ? index + 2 : index + 1;
	}

	@:noCompletion private static function __isTrailingSurrogate(text:String, index:Int):Bool
	{
		if (index <= 0 || index >= text.length) return false;
		final high = text.charCodeAt(index - 1);
		final low = text.charCodeAt(index);
		return high >= 0xD800 && high <= 0xDBFF && low >= 0xDC00 && low <= 0xDFFF;
	}

	@:noCompletion private static function __sameFormat(first:TextFormat, second:TextFormat):Bool
	{
		return first == second || (first.font == second.font && first.size == second.size && first.color == second.color
			&& first.bold == second.bold && first.italic == second.italic && first.underline == second.underline
			&& first.url == second.url && first.target == second.target && first.align == second.align
			&& first.leftMargin == second.leftMargin && first.rightMargin == second.rightMargin && first.indent == second.indent
			&& first.leading == second.leading && first.blockIndent == second.blockIndent && first.bullet == second.bullet
			&& first.kerning == second.kerning && first.letterSpacing == second.letterSpacing && first.tabStops == second.tabStops
			&& first.strikethrough == second.strikethrough && first.__ascent == second.__ascent && first.__descent == second.__descent);
	}

	@:noCompletion private function __syncFlightInputOptions():Void
	{
		#if openfl_flight_native_host
		FlightDesktopText.setOptions(__flightText, __displayAsPassword, __passwordChar, __toFlightRestrict(__restrict));
		#else
		enableTextInput(__flightText, {
			displayAsPassword: __displayAsPassword,
			passwordCharacter: __passwordChar,
			restrict: __toFlightRestrict(__restrict)
		});
		#end
	}

	// The restrict filter typed and pasted input passes through, applied to text replacing nothing.
	@:noCompletion private function __restrictText(value:String):String
	{
		#if openfl_flight_native_host
		return FlightDesktopText.filter(__flightText, value ?? "", 0);
		#elseif js
		return applyTextInputRestriction(__flightText, value ?? "", 0);
		#else
		return flight.Textinput.applyTextInputRestriction(__flightText, value ?? "", 0);
		#end
	}

	@:noCompletion private function __scrollYOffset(layout:FlightTextLayoutResult):Float
	{
		var result = 0.0;
		for (i in 0...(__scrollV - 1)) result += __layoutLineHeight(layout, i);
		return result;
	}

	@:noCompletion private inline function __isParagraphBreak(index:Int):Bool
	{
		final code = __text.charCodeAt(index);
		return code == 10 || code == 13;
	}

	@:noCompletion private function __nextParagraphBreak(index:Int):Int
	{
		final cr = __text.indexOf("\r", index);
		final lf = __text.indexOf("\n", index);
		return cr < 0 ? lf : lf < 0 ? cr : Std.int(Math.min(cr, lf));
	}

	@:noCompletion private function __toFlightColor(value:Int):Float
	{
		return (value & 0xFFFFFF) * 256.0 + 0xFF;
	}

	@:noCompletion private inline function __nodeColor(value:Int):#if openfl_flight_native_host Int #else Float #end
	{
		return #if openfl_flight_native_host (value << 8) | 0xFF #else __toFlightColor(value) #end;
	}

	@:noCompletion private function __toFlightRestrict(value:String):String
	{
		if (value == null) return "";
		if (value == "") return "^\u0000-\uFFFF";
		return value;
	}

	@:noCompletion private inline function __withFlightLayout<T>(read:FlightTextLayoutResult->T):T
	{
		__resolveAutoSize();
		return #if openfl_flight_native_host FlightDesktopText.withLayout(__flightText, read) #else read(__createTextLayout()) #end;
	}

	@:noCompletion private inline function __measuredLineCount(layout:FlightTextLayoutResult):Int
	{
		return #if openfl_flight_native_host layout.toNative().numLines #else Std.int(layout.numLines) #end;
	}

	@:noCompletion private function __queryLineCount(measured:Int):Int
	{
		var index = __text.length;
		while (index > 0 && __isParagraphBreak(index - 1)) index--;
		final trailingBreaks = __text.length - index;
		// The measured layout drops the empty groups following a final break.
		if (trailingBreaks == 0) return measured;
		return measured + trailingBreaks - (__type == TextFieldType.INPUT ? 0 : 1);
	}

	@:noCompletion private function __layoutLineOffset(layout:FlightTextLayoutResult, lineIndex:Int):Int
	{
		final measured = __measuredLineCount(layout);
		if (lineIndex >= measured)
		{
			final count = __queryLineCount(measured);
			return __text.length + lineIndex - count + (__type == TextFieldType.INPUT ? 1 : 0);
		}

		var measuredLine = lineIndex;
		var offset = Std.int(getRichTextLineOffset(layout, measuredLine));
		// Flight reports zero when a line has no glyph group. Continue from the
		// preceding measured line and find the hard breaks in the source text.
		while (offset == 0 && measuredLine > 0)
		{
			measuredLine--;
			offset = Std.int(getRichTextLineOffset(layout, measuredLine));
		}
		for (_ in measuredLine...lineIndex)
		{
			final next = __nextParagraphBreak(offset);
			offset = next < 0 ? __text.length : next + 1;
		}
		return offset;
	}

	@:noCompletion private function __emptyLineMetrics(layout:FlightTextLayoutResult, lineIndex:Int):TextLineMetrics
	{
		final x = switch (__textFormat.align)
		{
			case RIGHT, END: __fieldWidth - 2;
			case CENTER: __fieldWidth / 2;
			default: 2;
		};
		if (__text.length == 0) return new TextLineMetrics(x, 0, 0, 0, 0, 0);
		final start = __layoutLineOffset(layout, lineIndex);
		final format = __formatByCharacter[Std.int(Math.min(start, __text.length - 1))] ?? __textFormat;
		#if openfl_flight_native_host
		final nativeMetrics = FlightDesktopText.emptyLineMetrics(__toFlightTextFormat(format), x);
		if (nativeMetrics != null) return nativeMetrics;
		#end
		final ascent:Float = format.size ?? 12;
		final descent = ascent * 0.185;
		final leading:Float = format.leading ?? 0;
		return new TextLineMetrics(x, 0, Math.ceil(ascent + descent + leading), ascent, descent, leading);
	}

	@:noCompletion private function __layoutLineHeight(layout:FlightTextLayoutResult, lineIndex:Int):Float
	{
		final height = #if openfl_flight_native_host FlightDesktopText.lineHeight(layout, lineIndex) #else layout.lineHeights[lineIndex] #end;
		return height > 0 ? height : __emptyLineMetrics(layout, lineIndex).height;
	}

	@:noCompletion private function __layoutCharBoundaries(layout:FlightTextLayoutResult, charIndex:Int):Rectangle
	{
		final bounds = createRectangle(#if openfl_flight_native_host 0, 0, 0, 0 #end);
		final found = getRichTextCharBoundaries(bounds, layout, charIndex);
		final result = found ? new Rectangle(bounds.x, bounds.y, bounds.width, bounds.height) : null;
		#if openfl_flight_native_host
		freeRectangle(bounds);
		#end
		if (!found) return null;

		final lineIndex = Std.int(getRichTextLineIndexOfChar(layout, charIndex));
		#if openfl_flight_native_host
		final metrics = computeRichTextLineMetrics(layout, lineIndex);
		if (metrics != null)
		{
			result.height = metrics.ascent + metrics.descent;
			freeTextLineMetrics(metrics);
		}
		#else
		if (lineIndex >= 0 && lineIndex < layout.lineAscents.length)
		{
			result.height = layout.lineAscents[lineIndex] + layout.lineDescents[lineIndex];
		}
		#end
		return result;
	}

	@:noCompletion private inline function __updateFlightLayout(update:FlightTextLayoutResult->Void):Void
	{
		__withFlightLayout(layout -> {
			update(layout);
			return true;
		});
	}

	#if !openfl_flight_native_host
	@:noCompletion private function __createTextLayout():FlightTextLayoutResult
	{
		var layout = createTextLayoutResult();
		var measure = __getFlightTextMeasure();
		if (measure == null)
		{
			measure = function(value:String, format:FlightTextFormat):Float return 0;
		}

		#if (js && flight_esm)
		final params = buildRichTextLayoutParams(cast __flightText, measure);
		computeTextLayout(layout, params);
		for (group in layout.groups)
		{
			final start = Std.int(group.startIndex);
			final end = Std.int(group.endIndex);
			var advances:Array<Float> = null;
			var next = 0;
			for (index in start...end)
			{
				if (__isTrailingSurrogate(params.text, index) && index > start)
				{
					if (advances == null) advances = group.positions.slice(0, next);
					advances.push(0);
				}
				else
				{
					if (advances != null) advances.push(group.positions[next] ?? 0);
					next++;
				}
			}
			if (advances != null) group.positions = advances;
		}
		#else
		var ranges = [];
		__forEachFormatRun((start, end, format) -> ranges.push(createTextFormatRange(__toFlightTextFormat(format), start, end)));

		computeTextLayout(layout, {
			text: __text,
			formatRanges: ranges,
			width: __fieldWidth,
			height: __fieldHeight,
			measure: measure,
			multiline: __effectiveMultiline(),
			wordWrap: __wordWrap
		});
		#end
		return layout;
	}

	@:noCompletion private static function __getFlightTextMeasure():TextMeasureFunction
	{
		#if (js && flight_esm)
		return getTextLayoutMeasureProvider(FlightHostWeb.webHostTextShaper);
		#else
		return cast getTextLayoutMeasureProvider();
		#end
	}
	#end

	@:noCompletion private inline function __effectiveMultiline():Bool
	{
		return __multiline || __text.indexOf("\n") >= 0 || __text.indexOf("\r") >= 0;
	}

	#if js
	// Flight writes a format's font into the canvas font string as it is; the browser knows the device font names by
	// their CSS generic families, as OpenFL's HTML5 TextEngine maps them. Each is written as a two-entry family list
	// (the same family twice, which CSS reads as that family), so __fromCssDeviceFamily can tell it from a font set
	// to "serif" itself.
	@:noCompletion private static function __toCssDeviceFamily(font:String):String
	{
		return switch (font)
		{
			case "_sans": "sans-serif, sans-serif";
			case "_serif": "serif, serif";
			case "_typewriter": "monospace, monospace";
			default: font;
		};
	}

	// The device font name a Flight format's CSS family list came from (__toCssDeviceFamily), for getTextFormat
	@:noCompletion private static function __fromCssDeviceFamily(font:String):String
	{
		return switch (font)
		{
			case "sans-serif, sans-serif": "_sans";
			case "serif, serif": "_serif";
			case "monospace, monospace": "_typewriter";
			default: font;
		};
	}
	#end

	@:noCompletion private function __toFlightTextFormat(format:TextFormat):FlightTextFormat
	{
		var result:FlightTextFormat = {};
		if (format.align != null)
		{
			result.align = switch (format.align)
			{
				case TextFormatAlign.CENTER: "center";
				case TextFormatAlign.END: "end";
				case TextFormatAlign.JUSTIFY: "justify";
				case TextFormatAlign.RIGHT: "right";
				case TextFormatAlign.START: "start";
				default: "left";
			};
		}
		if (format.blockIndent != null) result.blockIndent = format.blockIndent;
		if (format.bold != null) result.bold = format.bold;
		if (format.bullet != null) result.bullet = format.bullet;
		if (format.color != null) result.color = __toFlightColor(format.color);
		if (format.font != null) result.font = #if js __toCssDeviceFamily(format.font) #else format.font #end;
		if (format.indent != null) result.indent = format.indent;
		if (format.italic != null) result.italic = format.italic;
		if (format.kerning != null) result.kerning = format.kerning;
		if (format.leading != null) result.leading = format.leading;
		if (format.leftMargin != null) result.leftMargin = format.leftMargin;
		if (format.letterSpacing != null) result.letterSpacing = format.letterSpacing;
		if (format.rightMargin != null) result.rightMargin = format.rightMargin;
		if (format.size != null) result.size = format.size;
		if (format.strikethrough != null) result.strikethrough = format.strikethrough;
		if (format.tabStops != null) result.tabStops = [for (stop in format.tabStops) stop * 1.0];
		if (format.target != null) result.target = format.target;
		if (format.underline != null) result.underline = format.underline;
		if (format.url != null) result.url = format.url;
		final face = Font.__findTextFace(format, __embedFonts);
		if (face != null)
		{
			result.font = face.family;
			// Desktop embedded text uses the registered face as supplied, including a regular fallback.
			if (face.namedStyle #if openfl_flight_native_host || __embedFonts #end)
			{
				result.bold = false;
				result.italic = false;
			}
		}
		else if (__embedFonts) result.color = ((format.color ?? textColor) & 0xFFFFFF) * 256.0;
		#if openfl_flight_native_host
		if (!__embedFonts)
			result.font = Font.__desktopTextFamily(result.font ?? __textFormat.font, result.bold == true, result.italic == true);
		#end
		return result;
	}

	#if !openfl_flight_native_host
	@:noCompletion private function __fromFlightTextFormat(format:FlightTextFormat):TextFormat
	{
		var result = new TextFormat();
		var value:Dynamic = format;
		if (Reflect.field(value, "align") != null)
		{
			result.align = switch (Reflect.field(value, "align"))
			{
				case "center": TextFormatAlign.CENTER;
				case "end": TextFormatAlign.END;
				case "justify": TextFormatAlign.JUSTIFY;
				case "right": TextFormatAlign.RIGHT;
				case "start": TextFormatAlign.START;
				default: TextFormatAlign.LEFT;
			};
		}
		if (Reflect.field(value, "blockIndent") != null) result.blockIndent = Std.int(Reflect.field(value, "blockIndent"));
		if (Reflect.field(value, "bold") != null) result.bold = Reflect.field(value, "bold");
		if (Reflect.field(value, "bullet") != null) result.bullet = Reflect.field(value, "bullet");
		if (Reflect.field(value, "color") != null) result.color = Std.int(Reflect.field(value, "color") / 256) & 0xFFFFFF;
		if (Reflect.field(value, "font") != null) result.font = #if js __fromCssDeviceFamily(Reflect.field(value, "font")) #else Reflect.field(value, "font") #end;
		if (Reflect.field(value, "indent") != null) result.indent = Std.int(Reflect.field(value, "indent"));
		if (Reflect.field(value, "italic") != null) result.italic = Reflect.field(value, "italic");
		if (Reflect.field(value, "kerning") != null) result.kerning = Reflect.field(value, "kerning");
		if (Reflect.field(value, "leading") != null) result.leading = Std.int(Reflect.field(value, "leading"));
		if (Reflect.field(value, "leftMargin") != null) result.leftMargin = Std.int(Reflect.field(value, "leftMargin"));
		if (Reflect.field(value, "letterSpacing") != null) result.letterSpacing = Reflect.field(value, "letterSpacing");
		if (Reflect.field(value, "rightMargin") != null) result.rightMargin = Std.int(Reflect.field(value, "rightMargin"));
		if (Reflect.field(value, "size") != null) result.size = Std.int(Reflect.field(value, "size"));
		if (Reflect.field(value, "strikethrough") != null) result.strikethrough = Reflect.field(value, "strikethrough");
		if (Reflect.field(value, "tabStops") != null) result.tabStops = [for (stop in (cast Reflect.field(value, "tabStops") : Array<Float>)) Std.int(stop)];
		if (Reflect.field(value, "target") != null) result.target = Reflect.field(value, "target");
		if (Reflect.field(value, "underline") != null) result.underline = Reflect.field(value, "underline");
		if (Reflect.field(value, "url") != null) result.url = Reflect.field(value, "url");
		return result;
	}
	#end

	// Flash sizes an autoSize field, and moves it for RIGHT and CENTER, as soon as its text, format or size
	// changes, so x is current without reading width first
	@:noCompletion private function __invalidateAutoSize():Void
	{
		__autoSizeDirty = __autoSize != TextFieldAutoSize.NONE;
		__resolveAutoSize();
	}

	@:noCompletion private function __resolveAutoSize():Void
	{
		__resolveAutoSizeNow();
		if (__followAppendPending)
		{
			__followAppendPending = false;
			__followAppendedText();
		}
	}

	@:noCompletion private function __resolveAutoSizeNow():Void
	{
		if (__textFormat != null && __fontRegistryRevision != Font.__registryRevision)
		{
			__syncFlightFormats();
			__autoSizeDirty = __autoSize != TextFieldAutoSize.NONE;
		}
		if (!__autoSizeDirty) return;
		__autoSizeDirty = false;
		if (__autoSize == TextFieldAutoSize.NONE) return;
		final previousWidth = __fieldWidth;
		final width = __wordWrap ? previousWidth : __measureTextWidth(true) + 4;
		final height = textHeight + 4;
		if (width != previousWidth) switch (__autoSize)
		{
			case RIGHT: x += previousWidth - width;
			case CENTER: x += (previousWidth - width) * 0.5;
			default:
		}
		__setFieldSize(width, height);
	}

	@:noCompletion private function __setFieldSize(width:Float, height:Float):Void
	{
		__fieldWidth = width;
		__fieldHeight = height;
		__localBounds.setTo(0, 0, width, height);
		setRichTextWidth(__flightText, width);
		setRichTextHeight(__flightText, height);
		__setRenderDirty();
	}

	@:noCompletion private override function __getBounds(rect:Rectangle, matrix:Matrix):Void
	{
		__resolveAutoSize();
		// SWF text keeps the offset of its text bounds, where it is drawn (as in OpenFL)
		var bounds = new Rectangle(__offsetX, __offsetY, __fieldWidth, __fieldHeight);
		bounds.__transform(bounds, matrix);
		rect.copyFrom(bounds);
	}

	@:noCompletion private override function __hasBoundsContent():Bool
	{
		__resolveAutoSize();
		return __fieldWidth > 0 && __fieldHeight > 0;
	}

	@:noCompletion private override function __hitTest(x:Float, y:Float, shapeFlag:Bool):Bool
	{
		__resolveAutoSize();
		return super.__hitTest(x, y, shapeFlag);
	}

	@:noCompletion private function get_antiAliasType():AntiAliasType return __antiAliasType;
	@:noCompletion private function set_antiAliasType(value:AntiAliasType):AntiAliasType return __antiAliasType = value;
	@:noCompletion private function get_autoSize():TextFieldAutoSize return __autoSize;
	@:noCompletion private function set_autoSize(value:TextFieldAutoSize):TextFieldAutoSize
	{
		if (value != __autoSize)
		{
			__autoSize = value;
			__invalidateAutoSize();
			__setRenderDirty();
		}
		return value;
	}
	@:noCompletion private function get_background():Bool return __background;
	@:noCompletion private function set_background(value:Bool):Bool
	{
		setRichTextBackground(__flightText, value);
		__setRenderDirty();
		return __background = value;
	}
	@:noCompletion private function get_backgroundColor():Int return __backgroundColor;
	@:noCompletion private function set_backgroundColor(value:Int):Int
	{
		setRichTextBackgroundColor(__flightText, __nodeColor(value));
		__setRenderDirty();
		return __backgroundColor = value;
	}
	@:noCompletion private function get_border():Bool return __border;
	@:noCompletion private function set_border(value:Bool):Bool
	{
		setRichTextBorder(__flightText, value);
		__setRenderDirty();
		return __border = value;
	}
	@:noCompletion private function get_borderColor():Int return __borderColor;
	@:noCompletion private function set_borderColor(value:Int):Int
	{
		setRichTextBorderColor(__flightText, __nodeColor(value));
		__setRenderDirty();
		return __borderColor = value;
	}
	@:noCompletion private function get_bottomScrollV():Int
	{
		#if (openfl_flight_native_host || (js && flight_esm))
		return __withFlightLayout(layout -> __bottomMeasuredLine(layout, __queryLineCount(__measuredLineCount(layout))));
		#else
		__resolveAutoSize();
		return Std.int(FlightTextMetrics.computeRichTextBottomScrollV(__flightText.data, __createTextLayout()));
		#end
	}
	@:noCompletion private function get_caretIndex():Int return __caretIndex;
	@:noCompletion private function get_defaultTextFormat():TextFormat return __textFormat.clone();
	@:noCompletion private function set_defaultTextFormat(value:TextFormat):TextFormat
	{
		if (value != null) __textFormat.__merge(value);
		__syncFlightFormats();
		__invalidateAutoSize();
		return value;
	}
	@:noCompletion private function get_displayAsPassword():Bool return __displayAsPassword;
	@:noCompletion private function set_displayAsPassword(value:Bool):Bool
	{
		if (__displayAsPassword != value)
		{
			__displayAsPassword = value;
			__syncFlightInputOptions();
			__invalidateAutoSize();
			__setRenderDirty();
		}
		return value;
	}
	@:noCompletion private function get_embedFonts():Bool return __embedFonts;
	@:noCompletion private function set_embedFonts(value:Bool):Bool
	{
		if (__embedFonts != value)
		{
			__embedFonts = value;
			__syncFlightFormats();
			__invalidateAutoSize();
		}
		return value;
	}
	@:noCompletion private function get_gridFitType():GridFitType return __gridFitType;
	@:noCompletion private function set_gridFitType(value:GridFitType):GridFitType return __gridFitType = value;
	@:noCompletion private function get_htmlText():String return __isHTML ? __htmlText : __text;
	@:noCompletion private function set_htmlText(value:String):String
	{
		if (value == null) throw new TypeError("Error #2007: Parameter text must be non-null.");
		if (condenseWhite) value = ~/\s+/g.replace(value, " ");
		var previousText = __text;
		__htmlText = value;
		__isHTML = true;
		var ranges = Vector.ofValues(new TextFormatRange(__textFormat, 0, 0));
		__text = HTMLParser.parse(value, __multiline, __styleSheet, __textFormat, ranges);
		__formatByCharacter = [for (_ in 0...__text.length) new TextFormat()];
		for (range in ranges)
		{
			for (index in range.start...range.end) __formatByCharacter[index] = range.format.clone();
		}
		__selectionIndex = __caretIndex = __text.length;
		setRichTextCondenseWhite(__flightText, condenseWhite);
		__syncFlightContent();
		__invalidateAutoSize();
		// A log that grows by htmlText += follows what is appended, as with appendText() (OpenFL 9.6.0);
		// another text keeps the scroll
		__followAppendPending = previousText.length > 0 && __text.length > previousText.length
			&& StringTools.startsWith(__text, previousText);
		return __text;
	}
	@:noCompletion private function get_length():Int return __text.length;
	@:noCompletion private function get_maxChars():Int return __maxChars;
	@:noCompletion private function set_maxChars(value:Int):Int
	{
		__maxChars = value;
		setRichTextMaxChars(__flightText, value == 0 ? -1 : value);
		return value;
	}
	@:noCompletion private function get_maxScrollH():Int
	{
		__resolveAutoSize();
		return Std.int(#if openfl_flight_native_host getRichTextMaxScrollH(__flightText)
			#else FlightTextMetrics.computeRichTextMaxScrollH(__flightText.data, __createTextLayout()) #end);
	}
	@:noCompletion private function get_maxScrollV():Int
	{
		#if (openfl_flight_native_host || (js && flight_esm))
		return __withFlightLayout(layout -> __scrollTopLine(layout, __queryLineCount(__measuredLineCount(layout)) - 1));
		#else
		__resolveAutoSize();
		return Std.int(FlightTextMetrics.computeRichTextMaxScrollV(__flightText.data, __createTextLayout()));
		#end
	}
	@:noCompletion private function get_mouseWheelEnabled():Bool return __mouseWheelEnabled;
	@:noCompletion private function set_mouseWheelEnabled(value:Bool):Bool
	{
		setRichTextMouseWheelEnabled(__flightText, value);
		return __mouseWheelEnabled = value;
	}
	@:noCompletion private function get_multiline():Bool return __multiline;
	@:noCompletion private function set_multiline(value:Bool):Bool
	{
		__multiline = value;
		setRichTextMultiline(__flightText, __effectiveMultiline());
		__setRenderDirty();
		return value;
	}
	@:noCompletion private function get_numLines():Int
	{
		__resolveAutoSize();
		final measured = #if openfl_flight_native_host getRichTextLineCount(__flightText)
			#else Std.int(FlightTextMetrics.computeRichTextLineCount(__createTextLayout())) #end;
		return __queryLineCount(measured);
	}
	@:noCompletion private function get_restrict():String return __restrict;
	@:noCompletion private function set_restrict(value:String):String
	{
		__restrict = value;
		__syncFlightInputOptions();
		return value;
	}
	@:noCompletion private function get_scrollH():Int return __scrollH;
	@:noCompletion private function set_scrollH(value:Int):Int
	{
		#if (openfl_flight_native_host || (js && flight_esm))
		__updateFlightLayout(layout -> __setMeasuredScrollH(layout, value));
		#else
		__updateFlightLayout(layout -> setRichTextScrollH(__flightText, value, layout));
		#end
		return __scrollH;
	}
	@:noCompletion private function get_scrollV():Int return __scrollV;
	@:noCompletion private function set_scrollV(value:Int):Int
	{
		#if (openfl_flight_native_host || (js && flight_esm))
		__updateFlightLayout(layout -> __setMeasuredScrollV(layout, value));
		#else
		__updateFlightLayout(layout -> setRichTextScrollV(__flightText, value, layout));
		#end
		return __scrollV;
	}
	@:noCompletion private function get_selectable():Bool return __selectable;
	@:noCompletion private function set_selectable(value:Bool):Bool
	{
		setRichTextSelectable(__flightText, value);
		__setRenderDirty();
		return __selectable = value;
	}
	@:noCompletion private function get_selectionBeginIndex():Int return Std.int(Math.min(__caretIndex, __selectionIndex));
	@:noCompletion private function get_selectionEndIndex():Int return Std.int(Math.max(__caretIndex, __selectionIndex));
	@:noCompletion private function get_sharpness():Float return __sharpness;
	@:noCompletion private function set_sharpness(value:Float):Float return __sharpness = value;
	@:noCompletion private function get_styleSheet():StyleSheet return __styleSheet;
	@:noCompletion private function set_styleSheet(value:StyleSheet):StyleSheet
	{
		var changed = value != __styleSheet;
		__styleSheet = value;
		if (value != null) type = TextFieldType.DYNAMIC;
		if (changed && __isHTML) set_htmlText(__htmlText);
		return value;
	}
	@:noCompletion private override function get_tabEnabled():Bool return __tabEnabled == null ? __type == TextFieldType.INPUT : __tabEnabled;
	@:noCompletion private function get_text():String return __text;
	@:noCompletion private function set_text(value:String):String
	{
		if (value == null) throw new TypeError("Error #2007: Parameter text must be non-null.");
		if (__styleSheet != null) return set_htmlText(value);
		__text = value;
		__htmlText = __text;
		__isHTML = false;
		__followAppendPending = false;
		__formatByCharacter = [for (_ in 0...__text.length) __textFormat.clone()];
		__selectionIndex = __caretIndex = 0;
		__syncFlightContent();
		__invalidateAutoSize();
		final vertical = #if openfl_flight_native_host FlightDesktopText.scroll(__flightText, true) #else __scrollV #end;
		if (vertical > 1 && numLines == 1)
		{
			// OpenFL clamps the effective scroll to line one without a scroll event.
			__scrollV = 1;
			setRichTextScrollV(__flightText, 1, null);
		}
		return value;
	}
	@:noCompletion private function get_textColor():Int return __textFormat.color == null ? 0 : __textFormat.color;
	@:noCompletion private function set_textColor(value:Int):Int
	{
		__textFormat.color = value;
		for (format in __formatByCharacter) format.color = value;
		setRichTextTextColor(__flightText, __nodeColor(value));
		__syncFlightFormats();
		return value;
	}
	@:noCompletion private function get_textHeight():Float
	{
		__resolveAutoSize();
		if (__text == "" && __type != TextFieldType.INPUT) return 0;
		#if openfl_flight_native_host
		final result = getRichTextTextHeight(__flightText) + __trailingLinesHeight();
		if (__text == "" || numLines != 1) return result;
		return result + Math.max(0, getLineMetrics(0).leading);
		#else
		var layout = __createTextLayout();
		var result = FlightTextMetrics.computeRichTextTextHeight(layout) + __trailingLinesHeight();
		if (__queryLineCount(Std.int(layout.numLines)) == 1 && layout.lineLeadings.length > 0 && layout.lineLeadings[0] > 0) result += layout.lineLeadings[0];
		return result;
		#end
	}

	// The measured layout drops the lines after a final break that numLines still counts:
	// every one for an input field, all but the last otherwise.
	@:noCompletion private function __trailingLinesHeight():Float
	{
		return __withFlightLayout(layout -> {
			final measured = __measuredLineCount(layout);
			var height = 0.0;
			for (index in measured...__queryLineCount(measured))
				height += __layoutLineMetrics(layout, index).height;
			height;
		});
	}
	@:noCompletion private function get_textWidth():Float
	{
		__resolveAutoSize();
		return __measureTextWidth(false);
	}

	// Flight's text width reaches the right edge of the widest line, so it counts the paragraph's left inset.
	// In Flash, textWidth leaves out leftMargin, blockIndent and indent, and an auto-sized field is as wide as
	// its widest line with both insets and its right margin (as OpenFL's TextEngine measures it).
	@:noCompletion private function __measureTextWidth(autoSizeWidth:Bool):Float
	{
		#if openfl_flight_native_host
		final measured:Float = __withFlightLayout(layout -> layout.toNative().textWidth);
		#else
		if (__getFlightTextMeasure() == null) return 0;
		#if (js && flight_esm)
		final measured:Float = __createTextLayout().textWidth;
		#else
		final measured:Float = FlightTextMetrics.computeRichTextTextWidth(__createTextLayout());
		#end
		#end
		if (!__hasParagraphInsets()) return measured;
		return __withFlightLayout(layout -> {
			var textWidth = 0.0;
			var fieldWidth = 0.0;
			for (line in 0...__measuredLineCount(layout))
			{
				final metrics = __layoutLineMetrics(layout, line);
				if (metrics.width <= 0) continue;
				if (metrics.width > textWidth) textWidth = metrics.width;
				final start = __layoutLineOffset(layout, line);
				final format = start < __formatByCharacter.length ? __formatByCharacter[start] : null;
				final rightMargin:Float = format != null && format.rightMargin != null ? format.rightMargin : __textFormat.rightMargin != null ? __textFormat.rightMargin : 0;
				final right = metrics.x - 2 + metrics.width + rightMargin;
				if (right > fieldWidth) fieldWidth = right;
			}
			final width = autoSizeWidth ? fieldWidth : textWidth;
			// rounded as the measured width is on each text backend
			return #if (js && flight_esm && !openfl_flight_native_host) width #else Math.ceil(width) #end;
		});
	}

	@:noCompletion private function __hasParagraphInsets():Bool
	{
		inline function inset(format:TextFormat):Bool
		{
			return format != null
				&& ((format.leftMargin != null && format.leftMargin != 0) || (format.rightMargin != null && format.rightMargin != 0)
					|| (format.blockIndent != null && format.blockIndent != 0) || (format.indent != null && format.indent != 0));
		}
		if (inset(__textFormat)) return true;
		if (__formatByCharacter != null) for (format in __formatByCharacter)
			if (inset(format)) return true;
		return false;
	}
	#if !openfljs
	// Stored as OpenFL 9.6.0 stores them. Drawing the selection in these colors is open work
	// (agents/flight-gaps.md, TextField selection colors); thickness has no effect, as in OpenFL.
	@:noCompletion private var __selectionHighlightColor:Int = 0x000000;
	@:noCompletion private var __selectionTextColor:Int = 0xffffff;
	@:noCompletion private var __thickness:Float = 0.0;

	@:noCompletion private function get_selectionHighlightColor():Int return __selectionHighlightColor;
	@:noCompletion private function set_selectionHighlightColor(value:Int):Int
	{
		if (value != __selectionHighlightColor) __setRenderDirty();
		return __selectionHighlightColor = value;
	}
	@:noCompletion private function get_selectionTextColor():Int return __selectionTextColor;
	@:noCompletion private function set_selectionTextColor(value:Int):Int
	{
		if (value != __selectionTextColor) __setRenderDirty();
		return __selectionTextColor = value;
	}
	@:noCompletion private function get_thickness():Float return __thickness;
	@:noCompletion private function set_thickness(value:Float):Float
	{
		return __thickness = value < -200 ? -200 : (value > 200 ? 200 : value);
	}
	#end

	@:noCompletion private function get_type():TextFieldType return __type;
	@:noCompletion private function set_type(value:TextFieldType):TextFieldType
	{
		var type = __styleSheet == null ? value : TextFieldType.DYNAMIC;
		if (__type != type)
		{
			__type = type;
			#if (js && flight_esm)
			__setFlightInputFocus(stage != null && stage.focus == this);
			#elseif openfl_flight_native_host
			__setDesktopInputFocus(stage != null && stage.focus == this);
			#end
			if (__tabEnabled == null) __syncFlightFocusable();
			__invalidateAutoSize();
		}
		return __type;
	}
	@:noCompletion private override function get_height():Float
	{
		__resolveAutoSize();
		return __fieldHeight * Math.abs(scaleY);
	}
	@:noCompletion private override function set_height(value:Float):Float
	{
		if (__fieldHeight != value)
		{
			__setFieldSize(__fieldWidth, value);
			__invalidateAutoSize();
		}
		return value * Math.abs(scaleY);
	}
	@:noCompletion private override function get_width():Float
	{
		__resolveAutoSize();
		return __fieldWidth * Math.abs(scaleX);
	}
	@:noCompletion private override function set_width(value:Float):Float
	{
		if (__fieldWidth != value)
		{
			__setFieldSize(value, __fieldHeight);
			__invalidateAutoSize();
		}
		return value * Math.abs(scaleX);
	}
	@:noCompletion private override function get_x():Float return __transform.tx + __offsetX;
	@:noCompletion private override function set_x(value:Float):Float
	{
		__transform.tx = value - __offsetX;
		__syncFlightNode();
		return value;
	}
	@:noCompletion private override function get_y():Float return __transform.ty + __offsetY;
	@:noCompletion private override function set_y(value:Float):Float
	{
		__transform.ty = value - __offsetY;
		__syncFlightNode();
		return value;
	}
	@:noCompletion private function get_wordWrap():Bool return __wordWrap;
	@:noCompletion private function set_wordWrap(value:Bool):Bool
	{
		if (__wordWrap != value)
		{
			__wordWrap = value;
			setRichTextWordWrap(__flightText, value);
			__invalidateAutoSize();
			__setRenderDirty();
		}
		return value;
	}
	@:noCompletion private function get_passwordChar():String return __passwordChar;
	@:noCompletion private function set_passwordChar(value:String):String
	{
		if (__passwordChar != value)
		{
			__passwordChar = value;
			__syncFlightInputOptions();
			__invalidateAutoSize();
			__setRenderDirty();
		}
		return value;
	}
}
#else
typedef TextField = flash.text.TextField;
#end
