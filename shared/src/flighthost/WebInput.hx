package flighthost;

#if (js && flight_esm)
import flight.esm.HostWeb;
import flight.esm.Input;
import flight.esm.types.host.Types.InputIngressSource;
import flight.esm.types.input.Types.InputManagerRaw;
import js.html.CanvasElement;
import js.html.FocusEvent;
import js.html.InputElement;
import js.html.InputEvent;
import js.html.KeyboardEvent;
import js.html.WheelEvent;
import js.lib.WeakMap;

/** Attaches Flight ingress once for a canvas. Facades subscribe to the manager's signals. **/
@:noCompletion
class WebInput
{
	private static final sources = new WeakMap<WebInput>();

	public final events = new WindowEvents();
	public var window:WindowHost;
	public final manager:InputManagerRaw;
	public final canvas:CanvasElement;
	private final source:InputIngressSource;
	private final wheelSource:InputIngressSource;
	private var activeWheelEvent:WheelEvent;
	private var editor:InputElement;
	private var editorSource:InputIngressSource;
	private var textBounds:TextInputRectangle;
	private var browserKey:KeyboardEvent;

	public static function forCanvas(canvas:CanvasElement):Null<WebInput> return sources.get(canvas);

	public function new(canvas:CanvasElement)
	{
		if (sources.has(canvas)) throw new haxe.Exception("The canvas already has a Flight input source.");
		this.canvas = canvas;
		manager = Input.createInputManager();
		source = HostWeb.createWebInputIngressSource(canvas);
		wheelSource = createWheelSource();
		Input.attachPointerInput(HostWeb.webHostInputIngress, manager, source, {preventDefault: false});
		Input.attachWheelInput(HostWeb.webHostInputIngress, manager, wheelSource, {preventDefault: false});
		Input.attachKeyboardInput(HostWeb.webHostInputIngress, manager, source, {preventDefault: false});
		Input.attachTextInput(HostWeb.webHostInputIngress, manager, source);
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
		Input.detachPointerInput(manager, source);
		Input.detachWheelInput(manager, wheelSource);
		Input.detachKeyboardInput(manager, source);
		Input.detachTextInput(manager, source);
	}

	public function cancelWheelDefault():Void
	{
		if (activeWheelEvent != null) activeWheelEvent.preventDefault();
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
			editor.type = "text";
			editor.autocomplete = "off";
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

	private function createWheelSource():InputIngressSource
	{
		var listener:WheelEvent->Void = null;
		return HostWeb.createWebInputIngressSource(cast {
			addEventListener: function(type:String, dispatch:WheelEvent->Void):Void {
				// Use Flight's translation and let listeners decide whether to cancel the DOM event.
				listener = event -> {
					var previous = activeWheelEvent;
					activeWheelEvent = event;
					try dispatch(event) catch (error:Dynamic)
					{
						activeWheelEvent = previous;
						throw error;
					}
					activeWheelEvent = previous;
				};
				canvas.addEventListener(type, listener, {passive: false});
			},
			removeEventListener: function(type:String, _:WheelEvent->Void):Void {
				canvas.removeEventListener(type, listener);
				listener = null;
			}
		});
	}
}
#end
