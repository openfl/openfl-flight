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
import openfl.ui._internal.FlightKeyCodes;

@:access(openfl.ui.Keyboard)
@:noCompletion class FlightWebTextInput
{
	private final manager:InputManagerRaw;
	private final source:InputIngressSource;
	private final target:Element;
	private final onKey:(Bool, Int, Int, KeyLocation, Bool, Bool, Bool, Bool) -> Bool;
	private final onText:String -> Void;
	private final onEdit:InputKeyboardData -> Bool;
	private final keyDown:SlotId;
	private final keyUp:SlotId;
	private final textInput:SlotId;
	private final captureKey:KeyboardEvent -> Void;
	private var browserKey:KeyboardEvent;
	private var disposed:Bool;

	public function new(manager:InputManagerRaw, source:InputIngressSource, target:Element,
			onKey:(Bool, Int, Int, KeyLocation, Bool, Bool, Bool, Bool) -> Bool, onText:String -> Void, ?onEdit:InputKeyboardData -> Bool)
	{
		this.manager = manager;
		this.source = source;
		this.target = target;
		this.onKey = onKey;
		this.onText = onText;
		this.onEdit = onEdit;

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
		final location:KeyLocation = Std.int(data.location);
		final layoutCode = event == null ? 0 : (event.keyCode > 0 ? event.keyCode : event.which);
		final keyCode = FlightKeyCodes.fromBrowser(layoutCode, Std.int(data.keyCode), location);
		final charCode = Keyboard.__getCharCode(keyCode, data.shiftKey, data.capsLock);
		final key = data.key;
		final letters = new StringIteratorUnicode(key);
		final character = letters.hasNext() ? letters.next() : 0;
		final printable = character >= 32 && !letters.hasNext();

		if (onKey(down, charCode, keyCode, location, data.ctrlKey, data.altKey, data.shiftKey, data.metaKey))
		{
			if (event != null) event.preventDefault();
			return;
		}
		if (down && !disposed && onEdit != null && (event == null || (!event.isComposing && !event.getModifierState("AltGraph"))) && onEdit(data))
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
}
#end
