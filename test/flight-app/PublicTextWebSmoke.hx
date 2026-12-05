import js.Browser;
import js.html.CanvasElement;
import openfl.Lib;
import openfl.display.Application;
import openfl.events.Event;
import openfl.events.FocusEvent;
import openfl.events.KeyboardEvent;
import openfl.events.TextEvent;
import openfl.text.Font;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;
import openfl.ui.Keyboard;

class PublicTextWebSmoke
{
	static function main():Void
	{
		Font.loadFromFile("assets/NotoSerif-Regular.ttf").onComplete(font -> {
			Font.registerFont(font);
			run(font.fontName);
		}).onError(error -> throw error);
	}

	private static function run(fontName:String):Void
	{
		final app = new Application();
		final window = app.createWindow({width: 160, height: 100, resizable: false, context: {background: 0x102030}});
		final stage = window.stage;
		TextFieldAutoSizeProbe.check(fontName, true);
		TextFieldQueryProbe.check(fontName, true);
		CaretScrollProbe.check(fontName, true);
		final field = new TextField();
		field.x = 10;
		field.y = 8;
		field.width = 116;
		field.height = 34;
		field.background = true;
		field.backgroundColor = 0xFFFFFF;
		field.defaultTextFormat = new TextFormat("sans-serif", 17, 0x142838);
		field.type = TextFieldType.INPUT;
		field.maxChars = 3;
		field.restrict = "A-Za-z";
		Lib.current.addChild(field);

		var focused = false;
		var frames = 0;
		var renders = 0;
		final changes:Array<String> = [];
		final input:Array<String> = [];
		final keys:Array<Int> = [];
		field.addEventListener(FocusEvent.FOCUS_IN, _ -> {
			focused = true;
		});
		field.addEventListener(Event.CHANGE, _ -> {
			changes.push(field.text);
		});
		stage.addEventListener(TextEvent.TEXT_INPUT, event -> {
			if (event.target != field || !event.bubbles || !event.cancelable) throw "Unexpected bubbling text input event";
			input.push(event.text);
			if (field.text != (input.length < 5 ? "Hi" : "Hib")) throw "TEXT_INPUT followed the text mutation";
			if (event.text == "x" || event.text == "x9") event.preventDefault();
		});
		stage.addEventListener(KeyboardEvent.KEY_DOWN, event -> {
			if (event.target != field || event.currentTarget != stage) throw "Keyboard capture missed the focused TextField";
			keys.push(event.keyCode);
		}, true);
		field.addEventListener(KeyboardEvent.KEY_UP, event -> {
			if (event.keyCode != Keyboard.X) return;
			if (renders != 1 || field.text != "Hi" || field.caretIndex != 2 || changes.join(",") != "Hia,Hi" || input.join(",") != "a,x"
				|| keys.join(",") != "65,8,88")
			{
				throw "Unexpected key, text input, or change sequence";
			}
			window.textInputEnabled = true;
			Browser.document.body.dataset.flightApp = "editor";
		});
		stage.addEventListener(Event.CHANGE, event -> {
			if (event.target != field || input.length != 5) return;
			if (field.text != "Hib" || field.caretIndex != 3 || changes.join(",") != "Hia,Hi,Hib,Hib" || input.join(",") != "a,x,x9,1bc,more")
				throw "Unexpected browser editor commit sequence";
			Browser.document.body.dataset.flightApp = "pass";
		});

		final canvas:CanvasElement = cast Browser.document.querySelector("canvas");
		canvas.focus();
		stage.focus = field;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			switch (++frames)
			{
				case 1:
					field.text = "Hi";
					field.setSelection(field.length, field.length);
				case 2:
					if (renders != 0) throw "Assigning TextField text broadcast Event.RENDER.";
					stage.invalidate();
				default:
			}
		});
		stage.addEventListener(Event.RENDER, _ -> {
			renders++;
			if (Browser.document.body.dataset.flightApp != null) return;
			if (frames != 2 || renders != 1) throw "Unexpected render invalidation for the TextField.";
			if (!focused || stage.focus != field || field.textWidth <= 0 || field.getCharBoundaries(0) == null)
			{
				throw "TextField layout or focus is unavailable";
			}
			Browser.document.body.dataset.flightApp = "ready";
		});
	}
}
