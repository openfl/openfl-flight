import haxe.io.Path;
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
		final fontPath = Sys.args()[0];
		final font = Font.fromFile(fontPath);
		if (font == null) throw "Could not load the fixture font.";
		Font.registerFont(font);
		final app = new Application();
		final window = app.createWindow(cast {title: "OpenFL desktop text", width: 240, height: 182,
			storageRoot: Sys.args()[1], flightBackend: backend});
		// lime.ui.Window.setTextInputRect, which openfl.display.Window inherits, as in stock OpenFL
		final composition = new lime.math.Rectangle(20.5, 20.5, 180.0, 36.0);
		if (window.setTextInputRect(composition) != composition || window.setTextInputRect(null) != null)
			throw "The native window did not preserve the supplied composition rectangle.";
		final root = Lib.current;
		TextFieldAutoSizeProbe.check(font.fontName, true);
		TextFieldQueryProbe.check(font.fontName, true);
		CaretScrollProbe.check(font.fontName, true);
		checkFontRegistration(font, fontPath);
		final field = new TextField();
		field.x = field.y = 20;
		field.width = 180;
		field.height = 36;
		field.type = TextFieldType.INPUT;
		field.defaultTextFormat = new TextFormat(font.fontName, 24);
		root.addChild(field);

		final interaction = new DesktopTextInteraction(root, field, font.fontName);
		final link = new TextField();
		link.x = 20;
		link.y = 126;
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
					Sys.println('OPENFL_PUBLIC_TEXT_READY $externalX $eventX $linkY ${interaction.dragStart} ${interaction.dragEnd} ${interaction.dragY}');
				default:
					if (field.text == "bb") interaction.checkBlink();
			}
		});

		if (app.exec() != 0 || !ready || renders != 1 || !focused || !wordSelected || !lineSelected || !clicked || !interaction.passed || field.text != "bb"
			|| order.join(",") != "b,changed:b,x,b,changed:bb")
			throw 'Native text did not match: focus=$focused word=$wordSelected line=$lineSelected link=$clicked text=${field.text} events=$order';
		Sys.println('PASS public desktop TextField pointer, focus, and typing on $backend');
	}

	private static function checkFontRegistration(font:Font, path:String):Void
	{
		final monoPath = Path.join([Path.directory(path), "NotoMono-Regular.ttf"]);
		final mono = Font.fromFile(monoPath);
		if (mono == null) throw "Could not load the fixture monospace font.";
		Font.registerFont(mono);
		final serifWidth = measureFont(font.fontName);
		final monoWidth = measureFont(mono.fontName);
		if (monoWidth <= serifWidth + 1 || Math.abs(measureFont(path) - serifWidth) > 0.01
			|| Math.abs(measureFont(Path.withoutDirectory(path)) - serifWidth) > 0.01)
			throw "An exact path or basename did not resolve to the registered font.";

		final regular = Font.fromFile(path);
		regular.fontName = "Fixture Family";
		Font.registerFont(regular);
		final field = new TextField();
		field.defaultTextFormat = new TextFormat(regular.fontName, 24, null, true);
		field.embedFonts = true;
		field.text = "iiiii";
		final before = field.textWidth;

		final variant = Font.fromFile(monoPath);
		variant.fontName = "Fixture Family Bold";
		Font.registerFont(variant);
		if (Math.abs(before - serifWidth) > 0.01 || Math.abs(field.textWidth - monoWidth) > 0.01
			|| field.getTextFormat().font != "Fixture Family")
			throw "A live field did not pick up the registered style variant.";

		final duplicate = Font.fromFile(monoPath);
		duplicate.fontName = regular.fontName;
		Font.registerFont(duplicate);
		if (Math.abs(measureFont(regular.fontName) - serifWidth) > 0.01)
			throw "The second native registration replaced the first loaded name.";
	}

	private static function measureFont(name:String):Float
	{
		final field = new TextField();
		field.defaultTextFormat = new TextFormat(name, 24);
		field.embedFonts = true;
		field.text = "iiiii";
		return field.textWidth;
	}
}
