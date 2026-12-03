import haxe.Timer;
import openfl.display.DisplayObjectContainer;
import openfl.events.Event;
import openfl.events.FocusEvent;
import openfl.events.MouseEvent;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;

@:access(openfl.text.TextField)
class DesktopTextInteraction
{
	public final dragStart:Int;
	public final dragEnd:Int;
	public final dragY:Int;
	public var passed(default, null) = false;

	final input:TextField;
	var blinkPhase = 0;
	var blinkStamp = 0.0;
	var collapse = false;
	var dragged = false;
	var wheelEvents = 0;
	var scrollEvents = 0;
	var scrolledV = 1;

	public function new(root:DisplayObjectContainer, input:TextField, fontName:String)
	{
		this.input = input;

		final field = new TextField();
		field.x = 20;
		field.y = 72;
		field.width = 180;
		field.height = 38;
		field.type = TextFieldType.INPUT;
		field.multiline = true;
		field.defaultTextFormat = new TextFormat(fontName, 20);
		field.text = "ABCDE\nsecond\nthird\nfourth";
		root.addChild(field);
		final start = field.getCharBoundaries(0);
		final end = field.getCharBoundaries(4);
		dragStart = Math.floor(field.x + start.x + start.width / 4);
		dragEnd = Math.floor(field.x + end.x + end.width / 4);
		dragY = Math.floor(field.y + start.y + start.height / 2);

		input.addEventListener(FocusEvent.FOCUS_OUT, _ -> {
			collapse = blinkPhase == 3 && input.selectionBeginIndex == input.caretIndex && input.selectionEndIndex == input.caretIndex
				&& !input.__desktopCaretVisible;
		});
		field.addEventListener(MouseEvent.MOUSE_UP, _ -> {
			dragged = field.selectionBeginIndex == 0 && field.selectionEndIndex == 4 && field.caretIndex == 4;
			if (!dragged) throw 'Unexpected native drag selection ${field.selectionBeginIndex}..${field.selectionEndIndex}.';
		});
		field.addEventListener(Event.SCROLL, _ -> scrollEvents++);
		field.addEventListener(MouseEvent.MOUSE_WHEEL, event -> {
			if (event.delta >= 0) throw "Scrolling down produced the wrong wheel direction.";
			if (++wheelEvents == 1)
			{
				if (!collapse || !dragged || field.scrollV <= 1 || scrollEvents != 1)
					throw 'Native drag, blur, or scroll failed (dragged=$dragged collapsed=$collapse scroll=${field.scrollV} events=$scrollEvents).';
				scrolledV = field.scrollV;
				field.mouseWheelEnabled = false;
			}
			else
			{
				if (field.scrollV != scrolledV || scrollEvents != 1) throw "A disabled wheel still scrolled the TextField.";
				if (!passed)
				{
					passed = true;
					Sys.println("OPENFL_PUBLIC_TEXT_INTERACTION");
				}
			}
		});
	}

	public function checkBlink():Void
	{
		if (blinkPhase == 3) return;
		final visible = input.__desktopCaretVisible;
		final now = Timer.stamp();
		switch (blinkPhase)
		{
			case 0 if (visible):
				blinkPhase = 1;
				blinkStamp = now;
			case 1 if (!visible):
				checkInterval(now);
				blinkPhase = 2;
			case 2 if (visible):
				checkInterval(now);
				blinkPhase = 3;
				input.setSelection(0, input.length);
				Sys.println("OPENFL_PUBLIC_TEXT_BLINK");
			default:
		}
	}

	function checkInterval(now:Float):Void
	{
		final elapsed = now - blinkStamp;
		if (elapsed < 0.45 || elapsed > 1.15) throw 'Unexpected native caret blink interval: $elapsed seconds.';
		blinkStamp = now;
	}
}
