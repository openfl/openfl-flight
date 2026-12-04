package flighthost;

#if (js && flight_esm)
import flight.esm.HostWeb;
import flight.esm.Input;
import flight.esm.types.host.Types.InputIngressSource;
import flight.esm.types.input.Types.InputManagerRaw;
import js.html.CanvasElement;
import js.html.Event;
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
	private final canvas:CanvasElement;
	private final source:InputIngressSource;
	private final wheelSource:InputIngressSource;
	private var activeWheelEvent:WheelEvent;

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
		canvas.addEventListener("focus", onFocus);
		canvas.addEventListener("blur", onBlur);
		sources.set(canvas, this);
	}

	public function detach():Void
	{
		if (sources.get(canvas) != this) return;
		sources.delete(canvas);
		canvas.removeEventListener("focus", onFocus);
		canvas.removeEventListener("blur", onBlur);
		Input.detachPointerInput(manager, source);
		Input.detachWheelInput(manager, wheelSource);
		Input.detachKeyboardInput(manager, source);
		Input.detachTextInput(manager, source);
	}

	public function cancelWheelDefault():Void
	{
		if (activeWheelEvent != null) activeWheelEvent.preventDefault();
	}

	private function onFocus(_:Event):Void events.updateFocus(true);
	private function onBlur(_:Event):Void events.updateFocus(false);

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
