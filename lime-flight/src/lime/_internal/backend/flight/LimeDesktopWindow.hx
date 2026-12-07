package lime._internal.backend.flight;

#if (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
import flighthost.DesktopServices;
import flighthost.DesktopWindow;
import flighthost.FlightDesktopWindowGeometry.FlightDesktopWindowBounds;
import flighthost.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;
import flighthost.RenderContext;
import flighthost.RenderContextType;
import flighthost.SystemPaths;
import flighthost.WindowHost;
import flighthost.WindowHost.WindowPosition;
import lime.ui.WindowAttributes;

/** Adapts an owned Flight desktop window to the Lime application event loop. **/
@:noCompletion
class LimeDesktopWindow
{
	public final host:WindowHost;
	private final desktop:DesktopWindow;
	private final services:DesktopServices;
	private final renderContext:RenderContext;
	private var bounds:FlightDesktopWindowBounds;
	private var requestedPosition:WindowPosition;
	private var fullscreen:Bool;
	private var title:String;
	private var visible:Bool;
	private var frameRate:Float;
	private var textInput = false;
	private var suppressText = false;
	private var closing = false;

	public function new(attributes:WindowAttributes, meta:Map<String, String>, exec:Void->Int, setAppFrameRate:Float->Void)
	{
		title = attributes.title ?? "Lime Application";
		visible = attributes.hidden != true;
		frameRate = attributes.frameRate ?? 60.0;
		final storage = SystemPaths.applicationStorageDirectory(meta);
		services = DesktopServices.acquire(sys.FileSystem.absolutePath(storage), meta?.get("file") ?? "MyApplication");
		try
		{
			desktop = new DesktopWindow(title, attributes.width ?? 800, attributes.height ?? 600, visible);
			bounds = desktop.getBounds();
			fullscreen = desktop.isFullscreen();
			desktop.windowCommand(RESIZABLE, attributes.resizable == true ? 1 : 0);
			if (attributes.borderless == true) desktop.windowCommand(DECORATED, 0);
			if (attributes.x != null || attributes.y != null) move(attributes.x ?? bounds.x, attributes.y ?? bounds.y);
			if (attributes.fullscreen == true) desktop.windowCommand(FULLSCREEN, 1);
			if (attributes.maximized == true) desktop.windowCommand(MAXIMIZE);
			if (attributes.minimized == true) desktop.windowCommand(MINIMIZE);
			final gl = desktop.backend == SDL;
			renderContext = new RenderContext(gl ? RenderContextType.OPENGL : RenderContextType.CUSTOM, attributes.context,
				gl ? () -> desktop.makeGlContextCurrent() : null);
			host = new WindowHost(desktop.input.events, {
				measure: () -> {
					final current = desktop.isOpen() ? desktop.getBounds() : bounds;
					return {width: current.width, height: current.height, scale: 1.0};
				},
				context: () -> renderContext,
				getFrameRate: () -> frameRate,
				setFrameRate: value -> {
					setAppFrameRate(value);
					return frameRate = value;
				},
				getTitle: () -> title,
				setTitle: value -> {
					if (desktop.setTitle(value)) title = value;
					return title;
				},
				getVisible: () -> visible,
				setVisible: value -> {
					if (desktop.windowCommand(VISIBLE, value ? 1 : 0)) visible = value;
					return visible;
				},
				position: () -> {
					if (requestedPosition != null) return requestedPosition;
					final current = desktop.isOpen() ? desktop.getBounds() : bounds;
					return {x: current.x, y: current.y};
				},
				move: (x, y) -> move(x, y),
				focus: () -> desktop.windowCommand(FOCUS),
				setSizeLimit: (minimum, width, height) -> desktop.windowCommand(minimum ? MINIMUM_SIZE : MAXIMUM_SIZE, width, height),
				setBorderless: value -> desktop.windowCommand(DECORATED, value ? 0 : 1),
				setResizable: value -> desktop.windowCommand(RESIZABLE, value ? 1 : 0),
				getFullscreen: () -> desktop.isFullscreen(),
				setFullscreen: value -> {
					if (desktop.isFullscreen() != value) desktop.windowCommand(FULLSCREEN, value ? 1 : 0);
					return desktop.isFullscreen();
				},
				resize: (width, height) -> desktop.resize(width, height),
				close: () -> close(),
				exec: exec,
				textInputEnabled: () -> textInput,
				setTextInputEnabled: value -> textInput = value,
				exitCode: () -> 0
			}, attributes);
			desktop.input.window = host;
			#if openfl_flight_desktop_keyboard
			desktop.input.subscribeKeyboard(event -> {
				switch (event)
				{
					case KeyDown(key):
						suppressText = false;
						host.dispatchKey(true, key.keyCode, key.control, key.alt, key.shift, key.command, () -> suppressText = true);
					case KeyUp(key): host.dispatchKey(false, key.keyCode, key.control, key.alt, key.shift, key.command);
					case TextInput(text):
						if (textInput && !suppressText) host.textInput.dispatch(text);
						suppressText = false;
					case TextEdit(_):
				}
			});
			#end
			services.start();
			setAppFrameRate(frameRate);
		}
		catch (error:haxe.Exception)
		{
			try close() catch (cleanupError:haxe.Exception) throw new haxe.Exception(cleanupError.message, error);
			throw error;
		}
	}

	public function watchClose(request:Void->Void):Void
	{
		if (!desktop.isOpen()) return;
		desktop.listenForCloseRequests(() -> {
			request();
			return host.events.closed;
		});
	}

	public function pump(primary:Bool):Void
	{
		if (!desktop.pump(visible, () -> {
			if (primary) services.pump();
		}))
		{
			close();
			return;
		}
		final previous = bounds;
		bounds = desktop.getBounds();
		requestedPosition = null;
		if (bounds.width != previous.width || bounds.height != previous.height)
			host.resized.dispatch({width: bounds.width, height: bounds.height, scale: 1});
		if (bounds.x != previous.x || bounds.y != previous.y)
			host.moved.dispatch({x: bounds.x, y: bounds.y});
		final nextFullscreen = desktop.isFullscreen();
		if (nextFullscreen != fullscreen)
		{
			fullscreen = nextFullscreen;
			host.fullscreenChanged.dispatch(fullscreen);
		}
	}

	public function render():Void
	{
		if (!desktop.isOpen()) return;
		final gl = desktop.backend == SDL;
		if (gl && !desktop.makeGlContextCurrent()) throw new haxe.Exception("Flight could not select the SDL render context.");
		host.render.dispatch(renderContext);
		if (gl && desktop.isOpen() && !desktop.presentGl()) throw new haxe.Exception("Flight could not present the SDL frame.");
	}

	public function close():Void
	{
		if (closing) return;
		closing = true;
		renderContext?.closeNativeGL();
		try desktop?.destroy() catch (error:haxe.Exception)
		{
			closing = false;
			throw error;
		}
		var failure:haxe.Exception = null;
		try services.release() catch (error:haxe.Exception) failure = error;
		try desktop?.input?.close() catch (error:haxe.Exception)
		{
			if (failure == null) failure = error;
		}
		if (failure != null) throw failure;
	}

	private function move(x:Int, y:Int):Void
	{
		if (desktop.windowCommand(MOVE, x, y)) requestedPosition = {x: x, y: y};
	}
}
#end
