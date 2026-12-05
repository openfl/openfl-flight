import openfl.display.Application;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.TextEvent;
import openfl.text.TextField;
import openfl.text.TextFieldType;

class TextFieldCommitProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		final app = new Application();
		final attributes:Dynamic = {width: 200, height: 100, title: "TextField commit events"};
		#if js
		final canvas = js.Browser.document.createCanvasElement();
		js.Browser.document.body.appendChild(canvas);
		attributes.element = canvas;
		#elseif !harness_capture
		attributes.storageRoot = Sys.args()[0];
		attributes.flightBackend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		#end
		final window = app.createWindow(attributes);
		final stage = window.stage;
		final parent = new Sprite();
		final field = new TextField();
		field.name = "field";
		field.type = TextFieldType.INPUT;
		field.restrict = "A-Za-z";
		field.maxChars = 3;
		final other = new TextField();
		other.name = "other";
		other.type = TextFieldType.INPUT;
		parent.addChild(field);
		parent.addChild(other);
		stage.addChild(parent);
		final events:Array<String> = [];
		function capture(event:TextEvent):Void
		{
			final target:TextField = cast event.target;
			if (!event.bubbles || !event.cancelable) throw "Unexpected TEXT_INPUT flags.";
			events.push('capture:${target.name}:${event.text}:${target.text}');
		}
		stage.addEventListener(TextEvent.TEXT_INPUT, capture, true);
		stage.addEventListener(TextEvent.TEXT_INPUT, event -> {
			if (event.target == stage) events.push('input:stage:${event.text}');
		});
		parent.addEventListener(TextEvent.TEXT_INPUT, event -> {
			final target:TextField = cast event.target;
			events.push('input:${target.name}:${event.text}:${target.text}');
			if (event.text == "x9") event.preventDefault();
			if (event.text == "focus") stage.focus = other;
		});
		parent.addEventListener(Event.CHANGE, event -> {
			final target:TextField = cast event.target;
			if (!event.bubbles || event.cancelable) throw "Unexpected CHANGE flags.";
			events.push('change:${target.name}:${target.text}');
		});
		function commit(value:String):Void
		{
			#if harness_capture
			window.onTextInput.dispatch(value);
			#else
			@:privateAccess window.__dispatchCommittedWindowText(value);
			#end
			events.push('after:${field.text}:${field.selectionBeginIndex}:${field.selectionEndIndex}:${other.text}');
		}
		var ran = false;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			if (ran) return;
			ran = true;
			stage.focus = field;
			field.text = "Q";
			field.setSelection(1, 1);
			commit("x9");
			commit("a1bc");
			commit("MORE");
			field.setSelection(1, 2);
			commit("123");
			commit("123");
			commit("focus");
			commit("z");
			stage.focus = null;
			window.textInputEnabled = true;
			if (!window.textInputEnabled) throw "The window did not enable text input.";
			commit("stage");
			final expected = [
				"capture:field:x9:Q", "input:field:x9:Q", "after:Q:1:1:",
				"capture:field:a1bc:Q", "input:field:a1bc:Q", "change:field:Qab", "after:Qab:3:3:",
				"capture:field:MORE:Qab", "input:field:MORE:Qab", "change:field:Qab", "after:Qab:3:3:",
				"capture:field:123:Qab", "input:field:123:Qab", "change:field:Qb", "after:Qb:1:1:",
				"capture:field:123:Qb", "input:field:123:Qb", "change:field:Qb", "after:Qb:1:1:",
				"capture:field:focus:Qb", "input:field:focus:Qb", "change:other:focus", "after:Qb:1:1:focus",
				"capture:other:z:focus", "input:other:z:focus", "change:other:focusz", "after:Qb:1:1:focusz",
				"input:stage:stage", "after:Qb:1:1:focusz"
			];
			for (event in events) trace('text-commit $event');
			if (events.join("\n") != expected.join("\n")) throw 'Unexpected committed text events\n${events.join("\n")}';
			trace("PASS committed TextField input order");
			#if js
			js.Browser.document.body.dataset.textCommit = haxe.Json.stringify(events);
			#else
			haxe.Timer.delay(window.close, 0);
			#end
		});
		#if (!js || harness_capture)
		app.exec();
		#end
	}
}
