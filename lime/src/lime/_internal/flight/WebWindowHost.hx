package lime._internal.flight;

import lime.app.Promise;

#if (js && flight_esm)
import flight.esm.App;
import flight.esm.HostWeb;
import flight.esm.Signals;
import flight.esm.types.app.Types.AppLoop;
import flight.esm.types.app.Types.AppWindow;
import js.Syntax;
import js.html.CanvasElement;
import js.html.Element;
import js.html.Window as BrowserWindow;
import js.lib.Promise;
import js.lib.Proxy;

/** Owns the browser window, frame loop and input used by either facade. **/
@:noCompletion
class WebWindowHost
{
	public final canvas:CanvasElement;
	public final window:AppWindow;
	public final input:WebInput;
	public var browserZoomFactor(default, null):Float = 1.0;

	private final host:BrowserWindow;
	private final initialPixelRatio:Float;
	private final loop:AppLoop;
	private final disposeSurface:Null<Void->Void>;
	private var onFrame:Float->Void;
	private var inFrame:Bool;
	private var closed:Bool;

	public function new(canvas:CanvasElement, width:Int, height:Int, pixelRatio:Float, title:String, createSurface:Void->Null<Void->Void>,
		?eventElement:Element)
	{
		if (WebInput.forCanvas(canvas) != null) throw new haxe.Exception("The canvas already has a Flight input source.");
		this.canvas = canvas;
		host = canvas.ownerDocument.defaultView;
		initialPixelRatio = host.devicePixelRatio > 0 ? host.devicePixelRatio : 1.0;
		window = App.createAppWindow();
		window.devicePixelRatio = pixelRatio;
		// Flight keys attachments by handle identity. Each canvas borrows the page's operations through its own handle.
		final handle = new Proxy(host, {get: (page, name, _) -> {
			final value:Dynamic = Syntax.code("{0}[{1}]", page, name);
			return Reflect.isFunction(value) ? Syntax.code("{0}.bind({1})", value, page) : value;
		}});
		if (!App.attachWindow(HostWeb.webHostWindowAttach, HostWeb.webHostWindowLifecycle, window, handle, "host"))
			throw new haxe.Exception("Flight could not attach the browser window.");
		try
		{
			if (title != null) setTitle(title);
			resize(width, height);
			disposeSurface = createSurface();
		}
		catch (error:Dynamic)
		{
			App.closeWindow(HostWeb.webHostWindowLifecycle, window);
			throw error;
		}

		input = new WebInput(canvas, eventElement);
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

	public function setTitle(value:String):String
	{
		App.setWindowTitle(HostWeb.webHostWindowAppearance, window, value);
		return window.title;
	}

	public function setVisible(value:Bool):Bool
	{
		canvas.hidden = !value;
		return window.visible = value;
	}

	public function isElementFullscreen(target:Element):Bool
	{
		return !closed && target.ownerDocument.fullscreenElement == target;
	}

	public function setElementFullscreen(target:Element, value:Bool):Bool
	{
		final fullscreen = isElementFullscreen(target);
		if (closed || fullscreen == value) return fullscreen;
		if (value)
			HostWeb.webHostFullscreen.request(HostWeb.createWebFullscreenTargetHandle(target));
		else if (target.ownerDocument == js.Browser.document)
			HostWeb.webHostFullscreen.exit();
		else if (Reflect.isFunction(Reflect.field(target.ownerDocument, "exitFullscreen")))
			target.ownerDocument.exitFullscreen().catchError(_ -> null);
		return isElementFullscreen(target);
	}

	public function observeElementFullscreen(target:Element, changed:Bool->Void):Void
	{
		final document = target.ownerDocument;
		var fullscreen = isElementFullscreen(target);
		final listener = (_:js.html.Event) -> {
			final next = isElementFullscreen(target);
			if (next != fullscreen)
			{
				fullscreen = next;
				changed(next);
			}
		};
		document.addEventListener("fullscreenchange", listener);
		input.events.subscribeClose(() -> document.removeEventListener("fullscreenchange", listener));
	}

	// The size the window is fitted to, before the space kept above the content is taken from it
	private var fitWidth = -1;
	private var fitHeight = -1;
	private var topInset = 0;

	/**
		Keeps `value` pixels above the content of a window fitted to its element, as a frontend's menu bar drawn in
		the element takes them; the canvas is fitted to the rest
	**/
	public function setTopInset(value:Int):Void
	{
		if (value < 0) value = 0;
		if (topInset == value) return;
		topInset = value;
		if (fitHeight >= 0) resize(fitWidth, Std.int(Math.max(0, fitHeight - topInset)));
	}

	public function fitTo(element:Element, allowHighDPI:Bool):Void
	{
		followResize(allowHighDPI);
		App.attachWindowResize(HostWeb.webHostWindowGeometry, window, HostWeb.createWebWindowResizeTargetHandle(element));
	}

	/**
		Fits the canvas to the browser's viewport and follows it as the browser window resizes, as a Lime HTML5
		window that fills the page does. The viewport has no element to observe, so the page's resize events are
		reported through Flight's window resize path, which sets the window's size and emits its onResize.
	**/
	public function fitToPage(allowHighDPI:Bool):Void
	{
		followResize(allowHighDPI);
		final geometry:Dynamic = {
			subscribeResize: (_:Dynamic, listener:(Int, Int, Float) -> Void) -> {
				final report = (_:Dynamic) -> listener(host.innerWidth, host.innerHeight, host.devicePixelRatio > 0 ? host.devicePixelRatio : 1);
				host.addEventListener("resize", report);
				return () -> host.removeEventListener("resize", report);
			}
		};
		App.attachWindowResize(geometry, window, HostWeb.createWebWindowResizeTargetHandle(canvas.ownerDocument.documentElement));
	}

	private function followResize(allowHighDPI:Bool):Void
	{
		fitWidth = Std.int(window.width);
		fitHeight = Std.int(window.height);
		Signals.connectSignal(window.onResize, cast function():Void {
			if (!allowHighDPI) window.devicePixelRatio = 1;
			fitWidth = Std.int(window.width);
			fitHeight = Std.int(window.height);
			resize(fitWidth, Std.int(Math.max(0, fitHeight - topInset)));
		});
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

	public function start(onFrame:Float->Void, frameRate:Float):Void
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

	private function renderFrame():Void
	{
		if (closed) return;
		inFrame = true;
		try onFrame(loop.deltaTime) catch (error:Dynamic)
		{
			inFrame = false;
			throw error;
		}
		inFrame = false;
	}

	private function release():Void
	{
		if (closed) return;
		closed = true;
		input.detach();
		if (inFrame)
		{
			// Flight schedules the next tick after returning from onRender.
			Promise.resolve(null).then(_ -> {
				freeResources();
				return null;
			});
		}
		else freeResources();
		input.events.close();
	}

	private function freeResources():Void
	{
		onFrame = null;
		App.disposeAppLoop(loop);
		if (disposeSurface != null) disposeSurface();
	}
}
#end
