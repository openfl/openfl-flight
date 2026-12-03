import openfl.Lib;
import openfl.display.Application;
import openfl.events.Event;
import openfl.events.FocusEvent;
import openfl.events.MouseEvent;
import openfl.events.TextEvent;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;

class PublicDesktopTextProbe
{
	static function main():Void
	{
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		final window = app.createWindow({title: "OpenFL desktop text", width: 240, height: 130,
			storageRoot: Sys.args()[1], flightBackend: backend});
		final root = Lib.current;
		final font = Font.fromFile(Sys.args()[0]);
		if (font == null) throw "Could not load the fixture font.";
		Font.registerFont(font);
		TextFieldAutoSizeProbe.check(font.fontName, true);
		TextFieldQueryProbe.check(font.fontName, true);
		final field = new TextField();
		field.x = field.y = 20;
		field.width = 180;
		field.height = 36;
		field.type = TextFieldType.INPUT;
		field.defaultTextFormat = new TextFormat(font.fontName, 24);
		root.addChild(field);

		final link = new TextField();
		link.x = 20;
		link.y = 70;
		link.width = 190;
		link.height = 36;
		link.selectable = false;
		link.embedFonts = true;
		link.defaultTextFormat = new TextFormat(font.fontName, 24);
		link.htmlText = '<a href="https://example.invalid/open?note=%E2%98%83&next=2">External</a>   <a href="event:opened">Link</a>';
		root.addChild(link);
		final firstGlyph = link.getCharBoundaries(0);
		final eventGlyph = link.getCharBoundaries(link.text.indexOf("Link"));
		if (firstGlyph == null || eventGlyph == null || firstGlyph.width < 3 || eventGlyph.width < 3)
			throw "Could not lay out the anchor glyphs.";
		final externalX = Std.int(link.x + firstGlyph.x + firstGlyph.width / 3);
		final eventX = Std.int(link.x + eventGlyph.x + eventGlyph.width / 3);
		final linkY = Std.int(link.y + firstGlyph.y + firstGlyph.height / 2);

		var focused = false;
		var wordSelected = false;
		var lineSelected = false;
		var clicked = false;
		var ready = false;
		var frames = 0;
		var renders = 0;
		final order:Array<String> = [];
		field.addEventListener(FocusEvent.FOCUS_IN, _ -> focused = window.stage.focus == field);
		field.addEventListener(MouseEvent.MOUSE_UP, event -> {
			if (event.clickCount == 2) wordSelected = field.selectionBeginIndex == 0 && field.selectionEndIndex == 6;
			if (event.clickCount == 3) lineSelected = field.selectionBeginIndex == 0 && field.selectionEndIndex == field.length;
		});
		root.addEventListener(TextEvent.TEXT_INPUT, event -> {
			if (event.target != field || !event.cancelable || !event.bubbles) throw "Unexpected desktop text input event.";
			order.push(event.text);
			if (event.text == "x") event.preventDefault();
		});
		root.addEventListener(Event.CHANGE, event -> {
			if (event.target != field || !event.bubbles) throw "Unexpected desktop change event.";
			order.push('changed:${field.text}');
		});
		root.addEventListener(TextEvent.LINK, event -> {
			if (event.target != link || event.text != "opened" || !event.bubbles || event.cancelable)
				throw "Unexpected desktop text link event.";
			clicked = true;
			window.close();
		});
		root.addEventListener(Event.RENDER, _ -> renders++);
		final deadline = Sys.time() + 12;
		root.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() > deadline) throw 'Timed out waiting for native text, events=$order and focus=$focused.';
			switch (++frames)
			{
				case 1:
					field.text = "before after";
				case 2:
					if (renders != 0) throw "Assigning TextField text broadcast Event.RENDER.";
					window.stage.invalidate();
				case 3:
					if (renders != 1) throw "Stage.invalidate did not broadcast exactly one Event.RENDER.";
					ready = true;
					Sys.println('OPENFL_PUBLIC_TEXT_READY $externalX $eventX $linkY');
				default:
			}
		});

		if (app.exec() != 0 || !ready || renders != 1 || !focused || !wordSelected || !lineSelected || !clicked || field.text != "bb"
			|| order.join(",") != "b,changed:b,x,b,changed:bb")
			throw 'Native text did not match: focus=$focused word=$wordSelected line=$lineSelected link=$clicked text=${field.text} events=$order';
		Sys.println('PASS public desktop TextField pointer, focus, and typing on $backend');
	}
}
