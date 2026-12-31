package lime._internal.backend.flight;

#if (js && html5 && flight_esm)
import flight.esm.Signals;
import flight.esm.types.input.Types.InputKeyboardData;
import lime._internal.flight.HostRenderContext as RenderContext;
import lime.graphics.RenderContextAttributes;
import lime._internal.flight.WebWindowHost;
import lime._internal.flight.WindowHost;
import lime._internal.flight.WindowHost.WindowMetrics;
import js.Browser;
import js.html.CanvasElement;
import lime.ui.Window;
import lime.ui.WindowAttributes;

/** Binds a Lime-owned canvas to the shared Flight browser window. **/
@:noCompletion
class LimeWebWindow
{
	public static function open(attributes:WindowAttributes):WindowHost
	{
		final element = attributes.element;
		final container = element ?? Browser.document.body;
		final doc = container.ownerDocument;
		final existing = Std.downcast(element, CanvasElement);
		final canvas = existing ?? doc.createCanvasElement();
		final fullscreenTarget = element ?? canvas;
		final automaticSize = (attributes.width ?? 0) == 0 && (attributes.height ?? 0) == 0;
		final width = automaticSize ? (element == null ? doc.defaultView.innerWidth : element.clientWidth) : attributes.width ?? 0;
		final height = automaticSize ? (element == null ? doc.defaultView.innerHeight : element.clientHeight) : attributes.height ?? 0;
		final allowHighDPI = attributes.allowHighDPI == true;
		final ratio = allowHighDPI ? doc.defaultView.devicePixelRatio : 1;
		var renderContext:RenderContext = null;
		final web = new WebWindowHost(canvas, width, height, ratio > 0 ? ratio : 1, attributes.title, () -> {
			renderContext = createContext(canvas, cast attributes.context);
			return null;
		}, element);
		canvas.tabIndex = 0;
		// Focusable for keyboard input, but drawn as Lime's canvas is: the browser's focus outline would frame the stage.
		canvas.style.outline = "none";
		if (existing == null) container.appendChild(canvas);
		final cursor = flight.esm.HostWeb.allocateWebCursorBackend(element ?? canvas);
		final window = web.window;
		web.setVisible(attributes.hidden != true);
		var textEnabled = false;
		var running = false;
		var lost = false;
		var frameRate = Window.browserHostFrameRate(attributes.frameRate ?? 60);
		var host:WindowHost = null;
		function measure():WindowMetrics return {width: Std.int(window.width), height: Std.int(window.height), scale: window.devicePixelRatio};
		function render(delta:Float):Void
		{
			if (web.syncBrowserZoom(allowHighDPI) && allowHighDPI) host.resized.dispatch(measure());
			host.update.dispatch(delta);
			if (!lost && !host.events.closed) host.render.dispatch(renderContext);
		}

		host = new WindowHost(web.input.events, {
			measure: measure,
			context: () -> lost ? null : renderContext,
			getFrameRate: () -> frameRate,
			setFrameRate: value -> {
				if (running && frameRate != value) web.start(render, value);
				return frameRate = value;
			},
			getTitle: () -> window.title,
			setTitle: value -> {
				if (value == null) return window.title = null;
				return web.setTitle(value);
			},
			getVisible: () -> window.visible,
			setVisible: web.setVisible,
			getFullscreen: () -> web.isElementFullscreen(fullscreenTarget),
			setFullscreen: value -> web.setElementFullscreen(fullscreenTarget, value),
			setCursor: value -> {
				cursor.setCursor(value.webStyle());
				return true;
			},
			alert: (message, _) -> { if (message != null) doc.defaultView.alert(message); },
			resize: (width, height) -> {
				if (window.width == width && window.height == height) return;
				web.resize(width, height);
				host.resized.dispatch(measure());
			},
			close: () -> { web.close(); },
			exec: () -> {
				if (!running)
				{
					running = true;
					web.start(render, frameRate);
				}
				return 0;
			},
			textInputEnabled: () -> textEnabled,
			setTextInputEnabled: value -> textEnabled = web.input.setTextInputEnabled(value),
			setTextInputRect: web.input.setTextInputRect,
			setTextInputType: web.input.setTextInputType,
			exitCode: () -> 0
		}, LimeWindowAttributes.host(attributes));
		web.observeElementFullscreen(fullscreenTarget, value -> host.fullscreenChanged.dispatch(value));
		web.input.window = host;
		if (automaticSize && element != canvas)
		{
			if (element == null) web.fitToPage(allowHighDPI);
			else web.fitTo(container, allowHighDPI);
			Signals.connectSignal(window.onResize, cast function():Void {
				host.resized.dispatch(measure());
			});
			host.webSetTopInset = value -> {
				final width = window.width;
				final height = window.height;
				web.setTopInset(value);
				if (window.width != width || window.height != height) host.resized.dispatch(measure());
			};
		}

		final manager = web.input.manager;
		function keyboard(down:Bool, data:InputKeyboardData):Void
		{
			final event = web.input.takeKeyboardEvent();
			host.dispatchKey(down, Std.int(data.keyCode), data.ctrlKey, data.altKey, data.shiftKey, data.metaKey, event == null ? null : event.preventDefault);
		}
		final downSlot = Signals.connectSignal(manager.onKeyDown, data -> keyboard(true, data));
		final upSlot = Signals.connectSignal(manager.onKeyUp, data -> keyboard(false, data));
		final textSlot = Signals.connectSignal(manager.onTextInput, data -> {
			if (!data.isComposing && data.text != "") host.textInput.dispatch(data.text);
		});
		final onLost = (event:js.html.Event) -> {
			event.preventDefault();
			lost = true;
			host.renderContextChanged.dispatch(null);
		};
		final onRestored = (_:js.html.Event) -> {
			lost = false;
			host.renderContextChanged.dispatch(renderContext);
		};
		if (renderContext.webgl != null)
		{
			canvas.addEventListener("webglcontextlost", onLost);
			canvas.addEventListener("webglcontextrestored", onRestored);
		}
		host.events.subscribeClose(() -> {
			Signals.disconnectSignal(manager.onKeyDown, downSlot);
			Signals.disconnectSignal(manager.onKeyUp, upSlot);
			Signals.disconnectSignal(manager.onTextInput, textSlot);
			canvas.removeEventListener("webglcontextlost", onLost);
			canvas.removeEventListener("webglcontextrestored", onRestored);
			if (existing == null) canvas.remove();
		});
		return host;
	}

	private static function createContext(canvas:CanvasElement, attributes:RenderContextAttributes):RenderContext
	{
		final options:RenderContextAttributes = attributes == null ? {} : Reflect.copy(attributes);
		if (options.type == DOM) throw new haxe.Exception("A standalone Lime Flight window requires a canvas render context.");
		final forceWebGL = options.type == WEBGL || options.type == OPENGL || options.type == OPENGLES;
		if (forceWebGL || (options.type != CANVAS && options.hardware != false))
		{
			final contextAttributes = {
				alpha: options.colorDepth > 16 || (Reflect.hasField(options, "background") && options.background == null),
				antialias: options.antialiasing > 0,
				depth: options.depth ?? true,
				stencil: options.stencil ?? false,
				preserveDrawingBuffer: options.preserveDrawingBuffer ?? false
			};
			var gl:js.html.webgl.WebGL2RenderingContext = null;
			if (options.version != "1") gl = cast canvas.getContext("webgl2", contextAttributes);
			options.version = gl != null ? "2" : "1";
			if (gl == null) gl = cast canvas.getContext("webgl", contextAttributes);
			if (gl != null)
			{
				options.hardware = true;
				return new RenderContext(WEBGL, options, gl);
			}
		}

		final context = canvas.getContext2d();
		if (context == null) throw new haxe.Exception("Flight could not create the canvas context.");
		options.hardware = false;
		options.version = "";
		return new RenderContext(CANVAS, options, null, context);
	}
}
#end
