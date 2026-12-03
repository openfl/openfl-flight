package openfl.display._internal;

#if (js && flight_esm)
import flight.esm.HostWeb;
import flight.esm.Input;
import flight.esm.signals.Contract as Signals;
import flight.esm.types.host.Types.InputIngressSource;
import flight.esm.types.input.Types.InputKeyboardData;
import flight.esm.types.input.Types.InputManagerRaw;
import flight.esm.types.signals_contract.Types.SlotId;
import haxe.iterators.StringIteratorUnicode;
import js.html.Element;
import js.html.KeyboardEvent;
import openfl.ui.Keyboard;
import openfl.ui.KeyLocation;

@:access(openfl.ui.Keyboard)
@:noCompletion class FlightWebTextInput
{
	private final manager:InputManagerRaw;
	private final source:InputIngressSource;
	private final target:Element;
	private final onKey:(Bool, Int, Int, KeyLocation, Bool, Bool, Bool, Bool) -> Bool;
	private final onText:String -> Void;
	private final keyDown:SlotId;
	private final keyUp:SlotId;
	private final textInput:SlotId;
	private final captureKey:KeyboardEvent -> Void;
	private var browserKey:KeyboardEvent;
	private var disposed:Bool;

	public function new(manager:InputManagerRaw, source:InputIngressSource, target:Element,
			onKey:(Bool, Int, Int, KeyLocation, Bool, Bool, Bool, Bool) -> Bool, onText:String -> Void)
	{
		this.manager = manager;
		this.source = source;
		this.target = target;
		this.onKey = onKey;
		this.onText = onText;

		// Flight dispatches synchronously, so the original DOM event is available to cancel.
		captureKey = event -> {
			if (manager.enabled) browserKey = event;
		};
		target.addEventListener("keydown", captureKey, true);
		target.addEventListener("keyup", captureKey, true);
		keyDown = Signals.connectSignal(manager.onKeyDown, data -> dispatchKey(true, data));
		keyUp = Signals.connectSignal(manager.onKeyUp, data -> dispatchKey(false, data));
		textInput = Signals.connectSignal(manager.onTextInput, data -> {
			if (!data.isComposing && data.text != "") onText(data.text);
		});
		Input.attachKeyboardInput(HostWeb.webHostInputIngress, manager, source, {preventDefault: false});
		Input.attachTextInput(HostWeb.webHostInputIngress, manager, source);
	}

	public function dispose():Void
	{
		if (disposed) return;
		disposed = true;
		browserKey = null;
		target.removeEventListener("keydown", captureKey, true);
		target.removeEventListener("keyup", captureKey, true);
		Input.detachKeyboardInput(manager, source);
		Input.detachTextInput(manager, source);
		Signals.disconnectSignal(manager.onKeyDown, keyDown);
		Signals.disconnectSignal(manager.onKeyUp, keyUp);
		Signals.disconnectSignal(manager.onTextInput, textInput);
	}

	private function dispatchKey(down:Bool, data:InputKeyboardData):Void
	{
		final event = browserKey;
		browserKey = null;
		final keyCode = convertKeyCode(data);
		final location:KeyLocation = Std.int(data.location);
		final key = data.key;
		final letters = new StringIteratorUnicode(key);
		final character = letters.hasNext() ? letters.next() : 0;
		final printable = character >= 32 && !letters.hasNext();
		final charCode = printable ? character : Keyboard.__getCharCode(keyCode, data.shiftKey, data.capsLock);

		if (onKey(down, charCode, keyCode, location, data.ctrlKey, data.altKey, data.shiftKey, data.metaKey))
		{
			if (event != null) event.preventDefault();
			return;
		}

		// A focused canvas receives keys but does not produce beforeinput for ordinary typing.
		if (down && !disposed && event != null && !event.defaultPrevented && !event.isComposing
			&& target.tagName == "CANVAS" && printable && !event.metaKey
			&& ((!event.ctrlKey && !event.altKey) || event.getModifierState("AltGraph")))
		{
			onText(key);
		}
	}

	private static function convertKeyCode(data:InputKeyboardData):Int
	{
		final code = data.code;
		if (code.length == 4 && StringTools.startsWith(code, "Key")) return code.charCodeAt(3);
		if (code.length == 6 && StringTools.startsWith(code, "Digit")) return code.charCodeAt(5);
		if (code.length == 7 && StringTools.startsWith(code, "Numpad"))
		{
			final digit = code.charCodeAt(6) - "0".code;
			if (digit >= 0 && digit <= 9) return Keyboard.NUMPAD_0 + digit;
		}
		if (code.charAt(0) == "F")
		{
			final number = Std.parseInt(code.substr(1));
			if (number != null && number >= 1 && number <= 24) return Keyboard.F1 + number - 1;
		}

		return switch (code)
		{
			case "AltLeft", "AltRight": Keyboard.ALTERNATE;
			case "ArrowDown": Keyboard.DOWN;
			case "ArrowLeft": Keyboard.LEFT;
			case "ArrowRight": Keyboard.RIGHT;
			case "ArrowUp": Keyboard.UP;
			case "Backquote": Keyboard.BACKQUOTE;
			case "Backslash", "IntlBackslash": Keyboard.BACKSLASH;
			case "BracketLeft": Keyboard.LEFTBRACKET;
			case "BracketRight": Keyboard.RIGHTBRACKET;
			case "CapsLock": Keyboard.CAPS_LOCK;
			case "Comma": Keyboard.COMMA;
			case "ControlLeft", "ControlRight": Keyboard.CONTROL;
			case "Delete": Keyboard.DELETE;
			case "End": Keyboard.END;
			case "Equal": Keyboard.EQUAL;
			case "Home": Keyboard.HOME;
			case "Insert": Keyboard.INSERT;
			case "MetaLeft", "MetaRight": Keyboard.COMMAND;
			case "Minus": Keyboard.MINUS;
			case "NumLock": Keyboard.NUMLOCK;
			case "NumpadAdd": Keyboard.NUMPAD_ADD;
			case "NumpadDecimal": Keyboard.NUMPAD_DECIMAL;
			case "NumpadDivide": Keyboard.NUMPAD_DIVIDE;
			case "NumpadEnter": #if openfl_numpad_enter Keyboard.NUMPAD_ENTER #else Keyboard.ENTER #end;
			case "NumpadMultiply": Keyboard.NUMPAD_MULTIPLY;
			case "NumpadSubtract": Keyboard.NUMPAD_SUBTRACT;
			case "PageDown": Keyboard.PAGE_DOWN;
			case "PageUp": Keyboard.PAGE_UP;
			case "Pause": Keyboard.BREAK;
			case "Period": Keyboard.PERIOD;
			case "Quote": Keyboard.QUOTE;
			case "Semicolon": Keyboard.SEMICOLON;
			case "ShiftLeft", "ShiftRight": Keyboard.SHIFT;
			case "Slash": Keyboard.SLASH;
			default:
				final key = Std.int(data.keyCode);
				if (key >= "a".code && key <= "z".code) key - "a".code + Keyboard.A else key;
		};
	}
}
#end
