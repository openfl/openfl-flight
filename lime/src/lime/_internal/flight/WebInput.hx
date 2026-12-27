package lime._internal.flight;

#if (js && flight_esm)
import flight.esm.HostWeb;
import flight.esm.Input;
import flight.esm.Signals;
import flight.esm.types.host.Types.InputIngressSource;
import flight.esm.types.input.Types.InputManager;
import flight.esm.types.input.Types.InputPointerData;
import lime._internal.flight.WindowHost.WindowDrop;
import lime._internal.flight.WindowHost.WindowMouseAction;
import lime._internal.flight.WindowHost.WindowTouchAction;
import js.html.CanvasElement;
import js.html.DragEvent;
import js.html.Element;
import js.html.Event;
import js.html.FocusEvent;
import js.html.InputElement;
import js.html.InputEvent;
import js.html.KeyboardEvent;
import js.html.TouchEvent;
import js.lib.WeakMap;

/** Attaches Flight ingress once for a canvas. Facades subscribe to the manager's signals. **/
@:noCompletion
class WebInput
{
	private static final sources = new WeakMap<WebInput>();
	private static final touchTypes = ["touchstart", "touchmove", "touchend", "touchcancel"];
	private static final dragTypes = ["dragstart", "dragend", "dragenter", "dragleave", "dragover", "drop"];
	// The DOM events Flight's pointer and wheel input listen for on the canvas.
	private static final mouseTypes = ["contextmenu", "pointercancel", "pointerdown", "pointerenter", "pointerleave", "pointermove", "pointerup", "wheel"];

	public final events = new WindowEvents();
	public var window(default, set):WindowHost;
	public final manager:InputManager;
	public final canvas:CanvasElement;
	private final eventElement:Element;
	private final source:InputIngressSource;
	private final mouseSource:InputIngressSource;
	private var activeMouseEvent:Event;
	private var cancelMouseEvent:Bool = false;
	private var mouseX:Float = 0;
	private var mouseY:Float = 0;
	private var editor:InputElement;
	private var editorSource:InputIngressSource;
	private var textBounds:TextInputRectangle;
	// Lime 8.4 Window.textInputType and textInputReturnKey, as their string values
	private var textType:String = "text";
	private var returnKey:String = "default";
	private var browserKey:KeyboardEvent;

	public static function forCanvas(canvas:CanvasElement):Null<WebInput> return sources.get(canvas);

	private function set_window(value:WindowHost):WindowHost
	{
		if (value != null) @:privateAccess value.webCanvas = canvas;
		return window = value;
	}

	public function new(canvas:CanvasElement, ?eventElement:Element)
	{
		if (sources.has(canvas)) throw new haxe.Exception("The canvas already has a Flight input source.");
		this.canvas = canvas;
		this.eventElement = eventElement ?? canvas;
		manager = Input.createInputManager();
		source = HostWeb.createWebInputIngressSource(canvas);
		mouseSource = createMouseSource();
		Input.attachPointerInput(HostWeb.webHostInputIngress, manager, mouseSource, {preventDefault: false});
		Input.attachWheelInput(HostWeb.webHostInputIngress, manager, mouseSource, {preventDefault: false});
		// Added after Flight's own listeners, so it runs once they have dispatched the event.
		for (type in mouseTypes)
			canvas.addEventListener(type, endMouseEvent, {passive: false});
		Signals.connectSignal(manager.onPointerDown, event -> publishPointer(event, true));
		Signals.connectSignal(manager.onPointerUp, event -> publishPointer(event, false));
		Signals.connectSignal(manager.onPointerMove, event -> publishPointer(event, null));
		Signals.connectSignal(manager.onWheel, event -> {
			if (window != null && !window.mouse.isEmpty()) publishMouse(Wheel(event.deltaX, -event.deltaY, event.wheelMode));
		});
		Input.attachKeyboardInput(HostWeb.webHostInputIngress, manager, source, {preventDefault: false});
		Input.attachTextInput(HostWeb.webHostInputIngress, manager, source);
		for (type in touchTypes)
			canvas.addEventListener(type, publishTouch, {passive: false});
		this.eventElement.addEventListener("mouseenter", publishBoundary);
		this.eventElement.addEventListener("mouseleave", publishBoundary);
		for (type in dragTypes)
			this.eventElement.addEventListener(type, onDrag, true);
		watch(canvas);
		sources.set(canvas, this);
	}

	public function detach():Void
	{
		if (sources.get(canvas) != this) return;
		sources.delete(canvas);
		removeEditor(false);
		unwatch(canvas);
		browserKey = null;
		Input.detachPointerInput(manager, mouseSource);
		Input.detachWheelInput(manager, mouseSource);
		for (type in mouseTypes)
		{
			canvas.removeEventListener(type, beginMouseEvent, true);
			canvas.removeEventListener(type, endMouseEvent);
		}
		activeMouseEvent = null;
		Input.detachKeyboardInput(manager, source);
		Input.detachTextInput(manager, source);
		for (type in touchTypes)
			canvas.removeEventListener(type, publishTouch);
		eventElement.removeEventListener("mouseenter", publishBoundary);
		eventElement.removeEventListener("mouseleave", publishBoundary);
		for (type in dragTypes)
			eventElement.removeEventListener(type, onDrag, true);
		window = null;
	}

	public function cancelWheelDefault():Void preventMouseDefault();

	// Flight's wheel listener is passive, so a listener's cancel is noted here and applied by endMouseEvent.
	private function preventMouseDefault():Void
	{
		if (activeMouseEvent != null) cancelMouseEvent = true;
	}

	private function beginMouseEvent(event:Event):Void
	{
		activeMouseEvent = event;
		cancelMouseEvent = false;
	}

	private function endMouseEvent(event:Event):Void
	{
		if (event != activeMouseEvent) return;
		if (cancelMouseEvent && event.cancelable) event.preventDefault();
		activeMouseEvent = null;
		cancelMouseEvent = false;
	}

	private function publishPointer(event:InputPointerData, down:Null<Bool>):Void
	{
		if (window == null || window.mouse.isEmpty() || event.pointerType != "mouse") return;
		// Flight gives the position on the canvas in its backing pixels (the source's pixel ratio is 1), having taken
		// out the page offset, CSS scale, border, padding and object-fit; the window measures in its own units.
		if (canvas.width == 0 || canvas.height == 0) return;
		final metrics = window.operations.measure();
		final x = event.x * metrics.width / canvas.width;
		final y = event.y * metrics.height / canvas.height;
		final dx = x - mouseX;
		final dy = y - mouseY;
		mouseX = x;
		mouseY = y;
		if (down != null) publishMouse(Button(down, Std.int(event.button), x, y));
		else if (dx != 0 || dy != 0)
		{
			publishMouse(Move(x, y));
			publishMouse(MoveRelative(dx, dy));
		}
	}

	private function publishMouse(action:WindowMouseAction):Void
	{
		if (window != null)
		{
			final count = switch (action)
			{
				case Button(_, _, _, _): Std.downcast(activeMouseEvent, js.html.MouseEvent)?.detail ?? 0;
				default: 0;
			};
			window.mouse.dispatch({action: action, preventDefault: preventMouseDefault, clickCount: count});
		}
	}

	private function publishBoundary(event:Event):Void
	{
		if (window != null && event.target == eventElement)
			window.mouse.dispatch({action: Boundary(event.type == "mouseenter"), preventDefault: event.cancelable ? event.preventDefault : null});
	}

	private function onDrag(event:DragEvent):Void
	{
		final handler = window?.webDragHandler;
		if (handler != null && handler(event)) return;
		switch (event.type)
		{
			case "dragstart":
				final target = Std.downcast(event.target, Element);
				if (target?.nodeName.toLowerCase() == "img" && event.cancelable) event.preventDefault();
			case "dragover":
				event.preventDefault();
			case "drop":
				final transfer = event.dataTransfer;
				if (transfer == null) return;
				final hasFiles = transfer.files != null && transfer.files.length > 0;
				final text = hasFiles ? "" : transfer.getData("text/plain");
				if (hasFiles || (text != null && text != ""))
				{
					// Between the start and the end, as Lime 8.4 dispatches a drop
					window?.drops.dispatch(Start);
					// Stock HTML5 Lime sends a FileList through its String event.
					if (hasFiles) window?.fileDropped.dispatch(cast transfer.files) else window?.drops.dispatch(Text(text));
					window?.drops.dispatch(End);
					event.preventDefault();
				}
		}
	}

	private function publishTouch(event:TouchEvent):Void
	{
		final target = window;
		if (target == null || target.touch.isEmpty()) return;
		if (event.cancelable) event.preventDefault();
		final bounds = canvas.getBoundingClientRect();
		if (bounds.width == 0 || bounds.height == 0) return;
		final action:WindowTouchAction = switch (event.type)
		{
			case "touchstart": START;
			case "touchmove": MOVE;
			case "touchend": END;
			default: CANCEL;
		};
		// DOM Touch identifiers and force are distinct from the pointer metadata used by OpenFL.
		for (index in 0...event.changedTouches.length)
		{
			if (window != target) break;
			final touch = event.changedTouches[index];
			target.touch.dispatch({action: action, id: touch.identifier, device: null,
				x: (touch.clientX - bounds.left) / bounds.width, y: (touch.clientY - bounds.top) / bounds.height,
				dx: null, dy: null, pressure: touch.force});
		}
	}

	public function takeKeyboardEvent():KeyboardEvent
	{
		final event = browserKey;
		browserKey = null;
		return event;
	}

	public function setTextInputEnabled(enabled:Bool):Bool
	{
		if (enabled && editor == null)
		{
			editor = canvas.ownerDocument.createInputElement();
			editor.autocomplete = "off";
			updateEditorType();
			editor.tabIndex = -1;
			editor.style.cssText = "position:fixed;opacity:0;pointer-events:none;";
			positionEditor();
			editorSource = HostWeb.createWebInputIngressSource(editor);
			watch(editor);
			editor.addEventListener("input", clearEditor);
			Input.attachKeyboardInput(HostWeb.webHostInputIngress, manager, editorSource, {preventDefault: false});
			Input.attachTextInput(HostWeb.webHostInputIngress, manager, editorSource);
			canvas.ownerDocument.body.appendChild(editor);
			editor.focus();
		}
		else if (!enabled) removeEditor(true);
		return enabled;
	}

	public function setTextInputType(type:String, returnKey:String):Void
	{
		textType = type;
		this.returnKey = returnKey;
		if (editor != null)
		{
			updateEditorType();
			editor.select();
		}
	}

	// As Lime 8.4's HTML5Window: tells a keyboard on the screen what the text is and what its return key says
	private function updateEditorType():Void
	{
		// Only for a keyboard on the screen. Without one there is nothing to tell, and the browser would offer to
		// fill a password in, or to save the one it saw
		final type = textType == "password" && lime._internal.backend.flight.WebScreenKeyboard.supported() ? "password" : "text";
		if (editor.type != type) editor.type = type;
		// Not the type "email", as the browser keeps what it thinks isn't an address from its value
		if (textType == "email") editor.setAttribute("inputmode", "email");
		else editor.removeAttribute("inputmode");
		if (returnKey != "default") editor.setAttribute("enterkeyhint", returnKey);
		else editor.removeAttribute("enterkeyhint");
	}

	public function setTextInputRect(bounds:TextInputRectangle):Void
	{
		textBounds = bounds;
		if (editor != null) positionEditor();
	}

	private function positionEditor():Void
	{
		final bounds = canvas.getBoundingClientRect();
		final scaleX = canvas.width > 0 ? bounds.width / canvas.width : 1;
		final scaleY = canvas.height > 0 ? bounds.height / canvas.height : 1;
		editor.style.left = (bounds.left + (textBounds == null ? 0 : textBounds.x * scaleX)) + "px";
		editor.style.top = (bounds.top + (textBounds == null ? 0 : textBounds.y * scaleY)) + "px";
		editor.style.width = Math.max(1, textBounds == null ? 1 : textBounds.width * scaleX) + "px";
		editor.style.height = Math.max(1, textBounds == null ? 1 : textBounds.height * scaleY) + "px";
	}

	private function removeEditor(returnFocus:Bool):Void
	{
		if (editor == null) return;
		if (returnFocus && canvas.ownerDocument.activeElement == editor) canvas.focus();
		unwatch(editor);
		editor.removeEventListener("input", clearEditor);
		Input.detachKeyboardInput(manager, editorSource);
		Input.detachTextInput(manager, editorSource);
		editor.remove();
		editorSource = null;
		editor = null;
	}

	private function clearEditor(event:InputEvent):Void
	{
		if (!event.isComposing && editor != null) editor.value = "";
	}

	private function watch(element:js.html.Element):Void
	{
		element.addEventListener("focus", onFocus);
		element.addEventListener("blur", onBlur);
		element.addEventListener("keydown", captureKey, true);
		element.addEventListener("keyup", captureKey, true);
	}

	private function unwatch(element:js.html.Element):Void
	{
		element.removeEventListener("focus", onFocus);
		element.removeEventListener("blur", onBlur);
		element.removeEventListener("keydown", captureKey, true);
		element.removeEventListener("keyup", captureKey, true);
	}

	private function captureKey(event:KeyboardEvent):Void
	{
		if (manager.enabled) browserKey = event;
	}

	private function onFocus(_:FocusEvent):Void events.updateFocus(true);

	private function onBlur(event:FocusEvent):Void
	{
		if (event.relatedTarget == canvas || (editor != null && event.relatedTarget == editor)) return;
		events.updateFocus(false);
	}

	private function createMouseSource():InputIngressSource
	{
		// Flight listens on the canvas itself, which makes its pointer positions local to the canvas. This capture
		// listener notes each DOM event before Flight's dispatches it, so a listener can still cancel it.
		for (type in mouseTypes)
			canvas.addEventListener(type, beginMouseEvent, {capture: true, passive: false});
		return HostWeb.createWebInputIngressSource(canvas);
	}
}
#end
