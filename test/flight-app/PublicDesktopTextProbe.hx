import openfl.Lib;
import openfl.display.Application;
import openfl.events.Event;
import openfl.events.FocusEvent;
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
		final field = new TextField();
		field.x = field.y = 20;
		field.width = 180;
		field.height = 36;
		field.type = TextFieldType.INPUT;
		field.defaultTextFormat = new TextFormat(font.fontName, 24);
		field.text = "before";
		root.addChild(field);

		final link = new TextField();
		link.x = 20;
		link.y = 70;
		link.height = 36;
		link.selectable = false;
		link.defaultTextFormat = new TextFormat(font.fontName, 24);
		link.htmlText = '<a href="event:opened">Link</a>';
		root.addChild(link);
		final firstGlyph = link.getCharBoundaries(0);
		if (firstGlyph == null || firstGlyph.width < 3) throw "Could not lay out the anchor glyph.";
		final linkX = Std.int(link.x + firstGlyph.x + firstGlyph.width / 3);
		final linkY = Std.int(link.y + firstGlyph.y + firstGlyph.height / 2);

		var focused = false;
		var clicked = false;
		var ready = false;
		final order:Array<String> = [];
		field.addEventListener(FocusEvent.FOCUS_IN, _ -> focused = window.stage.focus == field);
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
		final deadline = Sys.time() + 12;
		root.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() > deadline) throw 'Timed out waiting for native text, events=$order and focus=$focused.';
			if (!ready)
			{
				ready = true;
				Sys.println('OPENFL_PUBLIC_TEXT_READY $linkX $linkY');
			}
		});

		if (app.exec() != 0 || !focused || !clicked || field.text != "b" || order.join(",") != "b,changed:b,x")
			throw 'Native TextField focus, edits, and link did not match: focused=$focused clicked=$clicked text=${field.text} events=$order';
		Sys.println('PASS public desktop TextField pointer, focus, and typing on $backend');
	}
}
