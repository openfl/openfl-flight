package openfl.display._internal;

#if openfl_flight_web
import flight.esm.App;
import flight.esm.HostWeb;
import flight.esm.Input;
import flight.esm.Signals;
import flight.esm.types.app.Types.AppLoop;
import flight.esm.types.app.Types.AppWindow;
import flight.esm.types.host.Types.InputIngressSource;
import flight.esm.types.input.Types.InputManagerRaw;
import js.html.CanvasElement;
import js.html.Element;
import js.html.WheelEvent;
import js.html.Window as BrowserWindow;
import js.lib.Promise;

/** Binds an OpenFL canvas to the Flight browser window, frame loop and input source. **/
@:noCompletion
class FlightWebWindow
{
	public final canvas:CanvasElement;
	public final window:AppWindow;
	public final frame:FlightWebFrame;
	public final input:InputManagerRaw;
	public final inputSource:InputIngressSource;
	public var browserZoomFactor(default, null):Float = 1.0;

	private final host:BrowserWindow;
	private final initialPixelRatio:Float;
	private final loop:AppLoop;
	private final wheelSource:InputIngressSource;
	private var activeWheelEvent:WheelEvent;
	private var onFrame:Int->Void;
	private var inFrame:Bool;
	private var closed:Bool;

	public function new(canvas:CanvasElement, width:Int, height:Int, pixelRatio:Float, ?title:String, ?mode:String, ?domElement:Element)
	{
		this.canvas = canvas;
		host = canvas.ownerDocument.defaultView;
		initialPixelRatio = host.devicePixelRatio > 0 ? host.devicePixelRatio : 1.0;
		window = App.createAppWindow();
		window.devicePixelRatio = pixelRatio;
		if (!App.attachWindow(HostWeb.webHostWindowAttach, HostWeb.webHostWindowLifecycle, window, host, "host"))
			throw new haxe.Exception("Flight could not attach the browser window.");
		try
		{
			if (title != null) App.setWindowTitle(HostWeb.webHostWindowAppearance, window, title);
			resize(width, height);
			frame = new FlightWebFrame(canvas, null, mode, domElement);
		}
		catch (error:Dynamic)
		{
			App.closeWindow(HostWeb.webHostWindowLifecycle, window);
			throw error;
		}

		input = Input.createInputManager();
		inputSource = HostWeb.createWebInputIngressSource(canvas);
		Input.attachPointerInput(HostWeb.webHostInputIngress, input, inputSource, {preventDefault: false});
		wheelSource = createWheelSource();
		Input.attachWheelInput(HostWeb.webHostInputIngress, input, wheelSource, {preventDefault: false});
		loop = App.createAppLoop();
		Signals.connectSignal(loop.onRender, cast renderFrame);
		Signals.connectSignal(window.onClose, cast release);
	}

	public function resize(width:Int, height:Int):Void
	{
		window.width = width;
		window.height = height;
		if (canvas.style.width != '${width}px') canvas.style.width = '${width}px';
		if (canvas.style.height != '${height}px') canvas.style.height = '${height}px';
		var deviceWidth = Math.round(width * window.devicePixelRatio);
		var deviceHeight = Math.round(height * window.devicePixelRatio);
		if (canvas.width != deviceWidth) canvas.width = deviceWidth;
		if (canvas.height != deviceHeight) canvas.height = deviceHeight;
	}

	public function fitTo(element:Element, allowHighDPI:Bool):Void
	{
		Signals.connectSignal(window.onResize, cast function():Void {
			if (!allowHighDPI) window.devicePixelRatio = 1;
			resize(Std.int(window.width), Std.int(window.height));
		});
		App.attachWindowResize(HostWeb.webHostWindowGeometry, window, HostWeb.createWebWindowResizeTargetHandle(element));
	}

	public function syncBrowserZoom(allowHighDPI:Bool):Bool
	{
		final ratio = host.devicePixelRatio;
		if (!Math.isFinite(ratio) || ratio <= 0) return false;
		final zoom = ratio / initialPixelRatio;
		if (zoom == browserZoomFactor) return false;
		browserZoomFactor = zoom;
		if (allowHighDPI)
		{
			window.devicePixelRatio = ratio;
			resize(Std.int(window.width), Std.int(window.height));
		}
		return true;
	}

	public function start(onFrame:Int->Void, frameRate:Float):Void
	{
		if (closed) return;
		if (inFrame)
		{
			// Cancel the old frame request once Flight has returned from the callback.
			Promise.resolve(null).then(_ -> {
				start(onFrame, frameRate);
				return null;
			});
			return;
		}
		this.onFrame = onFrame;
		App.startAppLoop(HostWeb.webHostLoop, HostWeb.webHostLifecycle, loop, {targetFrameRate: frameRate});
	}

	public function close():Bool
	{
		return closed || App.closeWindow(HostWeb.webHostWindowLifecycle, window);
	}

	/** Cancels the browser event while Flight is delivering its wheel signal. **/
	public function cancelWheelDefault():Void
	{
		if (activeWheelEvent != null) activeWheelEvent.preventDefault();
	}

	private function createWheelSource():InputIngressSource
	{
		var listener:WheelEvent->Void = null;
		return HostWeb.createWebInputIngressSource(cast {
			addEventListener: function(type:String, dispatch:WheelEvent->Void):Void {
				// Flight chooses passive listeners when it leaves browser defaults enabled.
				// OpenFL needs the same translation with cancellation decided by its listener.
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

	private function renderFrame():Void
	{
		if (closed) return;
		inFrame = true;
		try onFrame(Std.int(loop.deltaTime)) catch (error:Dynamic)
		{
			inFrame = false;
			throw error;
		}
		inFrame = false;
	}

	private function release():Void
	{
		closed = true;
		Input.detachPointerInput(input, inputSource);
		Input.detachWheelInput(input, wheelSource);
		if (inFrame)
		{
			// Flight schedules the next tick after returning from onRender.
			Promise.resolve(null).then(_ -> {
				freeResources();
				return null;
			});
		}
		else freeResources();
	}

	private function freeResources():Void
	{
		onFrame = null;
		App.disposeAppLoop(loop);
		frame.close();
	}
}
#end
