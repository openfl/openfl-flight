package lime._internal.backend.flight;

#if (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.DesktopServices;
import lime._internal.flight.DesktopWindow;
import lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopWindowBounds;
import lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;
import lime._internal.flight.HostRenderContext as RenderContext;
import lime.graphics.RenderContextType;
import lime._internal.flight.SystemPaths;
import lime._internal.flight.WindowHost;
import lime._internal.flight.WindowHost.WindowPlacement;
import lime._internal.flight.WindowHost.WindowPosition;
import lime._internal.backend.native.NativeCFFI;
import lime.ui.WindowAttributes;

/** Adapts an owned Flight desktop window to the Lime application event loop. **/
@:noCompletion
@:access(lime._internal.flight.HostRenderContext)
class LimeDesktopWindow implements lime._internal.flight.DesktopLoopWindow
{
	public final host:WindowHost;
	private final desktop:DesktopWindow;
	// As Lime 8.4 (#2578): one mouse lock for the process. Locking through a window moves it there, and unlocking
	// through any window releases it, as SDL's relative mouse mode was one for the process.
	private static var mouseLockWindow:Null<DesktopWindow>;

	private static function getProcessMouseLock():Bool
		return mouseLockWindow != null && mouseLockWindow.getMouseLock();

	private static function setProcessMouseLock(window:DesktopWindow, value:Bool):Void
	{
		final held = mouseLockWindow;
		if (held != null && (!value || held != window))
		{
			held.setMouseLock(false);
			mouseLockWindow = null;
		}
		if (value)
		{
			window.setMouseLock(true);
			if (window.getMouseLock()) mouseLockWindow = window;
		}
	}
	private final services:DesktopServices;
	private var renderContext:RenderContext;
	/** The software surface of a window whose context is a `CAIRO` one **/
	private var cairoSurface:LimeCairoWindowSurface;
	#if lime_vulkan
	// The native window Lime's Vulkan calls take, for a Vulkan window; null for an OpenGL one
	private var vulkanWindow:lime.system.CFFIPointer;
	#end
	private final contextAttributes:Dynamic;
	// When to try restoring the SDL context after a loss, or null while it is not lost
	private var restoreAfter:Null<Float>;
	// The group of contexts its OpenGL context shares with (GLShareGroups), while it has one
	private var shareGroup:Null<Int>;
	private var bounds:FlightDesktopWindowBounds;
	// The size the window system last reported. A resize takes its size at once, as Lime's window does, and the
	// window system's report of the size, whenever it comes, is still the window's resize event
	private var reportedWidth = 0;
	private var reportedHeight = 0;
	private var requestedPosition:WindowPosition;
	private var fullscreen:Bool;
	private var placement:WindowPlacement = Normal;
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
		lime._internal.flight.DesktopScreenTimeout.attach(services);
		try
		{
			final transparent = attributes.transparent == true;
			final width = attributes.width ?? 800;
			final height = attributes.height ?? 600;
			// The pixel format Lime tries first has the samples its antialiasing asks for
			final asked:Dynamic = attributes.context;
			final antialias = asked != null && asked.antialiasing != null && asked.antialiasing > 0;
			#if lime_vulkan
			// A Vulkan window is one Flight neither draws nor presents to, so its own surface is the window's only one
			final requestedContext:Dynamic = attributes.context ?? (transparent ? {} : null);
			final vulkan = isVulkanContext(requestedContext);
			desktop = new DesktopWindow(title, width, height, visible, null, transparent, !vulkan, antialias, true);
			if (vulkan)
			{
				vulkanWindow = createVulkanWindow(transparent);
				// As Lime opens an OpenGL window where it can't open a Vulkan one
				if (vulkanWindow == null && !desktop.hasRenderer)
				{
					desktop.destroy();
					desktop = new DesktopWindow(title, width, height, visible, null, transparent, true, antialias, true);
				}
			}
			#else
			desktop = new DesktopWindow(title, width, height, visible, null, transparent, true, antialias, true);
			#end
			// The group of contexts this window's shares with, which SDL makes current, for video's texture frames
			if (desktop.backend == SDL && desktop.hasRenderer) shareGroup = lime._internal.flight.GLShareGroups.contextMade();
			bounds = desktop.getBounds();
			reportSize();
			fullscreen = desktop.isFullscreen();
			desktop.windowCommand(RESIZABLE, attributes.resizable == true ? 1 : 0);
			if (attributes.borderless == true) desktop.windowCommand(DECORATED, 0);
			// SDL 3 centers each coordinate not given on the display (SDL_CreateWindow), as Lime 8.4 leaves them
			// undefined; Winit leaves it to the window manager, so the window is put there on every backend
			placeOnDisplay(attributes.display ?? 0, attributes.x, attributes.y);
			// The mode for exclusive fullscreen, as setting Window.displayMode gives it: with fullscreen, the window
			// opens at it, and without, it is the mode the window takes when it goes fullscreen
			if (attributes.displayMode != null)
			{
				final mode = attributes.displayMode;
				desktop.displayOperations()?.setMode({
					width: mode.width,
					height: mode.height,
					refreshRate: mode.refreshRate,
					pixelFormat: cast mode.pixelFormat
				});
			}
			// After the display, so a fullscreen window fills the display it was put on
			if (attributes.fullscreen == true) desktop.windowCommand(FULLSCREEN, 1);
			if (attributes.alwaysOnTop == true) desktop.setAlwaysOnTop(true);
			// An omitted appearance leaves the platform's default; one given is applied at once, as Lime's is
			// As SDL does for stock Lime: an opaque window asks an X11 compositor to bypass it, unless the application
			// keeps the compositor with lime-keep-compositor; a transparent window needs the compositor and never asks
			desktop.setBypassCompositor(!transparent #if lime_keep_compositor && false #end);
			if (attributes.appearance != null) desktop.setAppearance(attributes.appearance == lime.ui.WindowAppearance.DARK ? 2 : attributes.appearance == lime.ui.WindowAppearance.LIGHT ? 1 : 0);
			if (attributes.maximized == true) setPlacement(Maximized);
			if (attributes.minimized == true) setPlacement(Minimized);
			final gl = desktop.backend == SDL;
			// As Lime: a transparent window clears to nothing and draws with an alpha channel
			final context:Dynamic = attributes.context ?? (transparent ? {} : null);
			if (transparent)
			{
				context.background = null;
				if (context.colorDepth == null || context.colorDepth < 32) context.colorDepth = 32;
			}
			// A window drawn in software after Lime's fallback has a Cairo context even where none was described
			contextAttributes = context ?? (desktop.software ? {} : null);
			// As Lime: a context that asks for Cairo, or for no hardware, draws in software into a Cairo image the size
			// of the window. Only an SDL window has the OpenGL context that shows it; Winit's stays a custom one
			if (desktop.software)
			{
				// As Lime where no OpenGL window can be made: the window draws in software, its image shown through SDL's
				// window surface, and its context is a Cairo one whatever was asked for
				cairoSurface = new LimeCairoWindowSurface(selectGl, (pixels, width, height) -> desktop.presentPixels(pixels, width, height));
			}
			else if (gl && context != null && (context.type == RenderContextType.CAIRO || context.hardware == false))
				cairoSurface = new LimeCairoWindowSurface(selectGl);
			#if lime_vulkan
			if (vulkanWindow != null)
			{
				renderContext = new LimeVulkanContext(cast contextAttributes, vulkanWindow);
				updateVulkanWindow();
			}
			else
			#end
			renderContext = cairoSurface != null ? cairoContext() : new RenderContext(gl ? RenderContextType.OPENGL : RenderContextType.CUSTOM,
				cast contextAttributes, gl ? selectGl : null);
			host = new WindowHost(desktop.input.events, {
				measure: () -> {
					// The size the window's events last gave, as Lime keeps it, which resizing and fullscreen read again
					final current = bounds;
					// The display's scale, as SDL reports it for the window; 1 where it can't be read
					final scale = desktop.isOpen() ? desktop.query(2) : null;
					return {width: current.width, height: current.height, scale: scale == null ? 1.0 : scale[0]};
				},
				context: () -> renderContext,
				shownPixels: () -> cairoSurface?.shownPixels(),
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
					return {x: bounds.x, y: bounds.y};
				},
				move: (x, y) -> move(x, y),
				focus: () -> desktop.windowCommand(FOCUS),
				setSizeLimit: (minimum, width, height) -> desktop.windowCommand(minimum ? MINIMUM_SIZE : MAXIMUM_SIZE, width, height),
				setBorderless: value -> desktop.windowCommand(DECORATED, value ? 0 : 1),
				setResizable: value -> desktop.windowCommand(RESIZABLE, value ? 1 : 0),
				getFullscreen: () -> desktop.isFullscreen(),
				setFullscreen: value -> {
					if (desktop.isFullscreen() != value) desktop.windowCommand(FULLSCREEN, value ? 1 : 0);
					if (desktop.isOpen())
					{
						bounds = desktop.getBounds();
						reportSize();
					}
					final now = desktop.isFullscreen();
					// As Lime's window, which dispatches as it sets: entering is onFullscreen, and leaving restores the
					// window. The pump sees the state already set, and does not dispatch it again.
					if (now != fullscreen)
					{
						if (now)
						{
							fullscreen = true;
							host.fullscreenChanged.dispatch(true);
						}
						else
						{
							fullscreen = false;
							host.notifications.dispatch(Restore);
						}
					}
					return now;
				},
				getPlacement: () -> placement,
				setPlacement: setPlacement,
				setCursor: value -> desktop.windowCommand(CURSOR, value.desktopStyle()),
				displays: desktop.displayOperations(),
				setIcon: (pixels, width, height) -> desktop.setIcon(pixels, width, height),
				capture: desktop.captureOperations(),
				getMouseLock: () -> getProcessMouseLock(),
				setMouseLock: value -> setProcessMouseLock(desktop, value),
				alert: (message, title) -> desktop.alert(message, title),
				getOpacity: () -> desktop.getOpacity(),
				setOpacity: value -> desktop.setOpacity(value),
				warpMouse: (x, y) -> desktop.windowCommand(WARP_MOUSE, x, y),
				setAlwaysOnTop: value -> desktop.setAlwaysOnTop(value),
				flash: mode -> desktop.flash(mode),
				identity: desktop,
				order: (other, above) -> desktop.isOpen() && desktop.order(Std.downcast(other, DesktopWindow), above),
				startMoveResize: edges -> desktop.isOpen() && desktop.moveResize(edges),
				setMouseRect: (x, y, width, height) -> desktop.isOpen() && desktop.setMouseRect(x, y, width, height),
				setKeyboardGrab: value -> desktop.isOpen() && desktop.setKeyboardGrab(value),
				setCustomCursor: (pixels, offset, width, height, stride, hotX, hotY) ->
					desktop.isOpen() && desktop.setCustomCursor(pixels, offset, width, height, stride, hotX, hotY),
				minimizeOnFocusLoss: value -> desktop.minimizeOnFocusLoss(value == null ? -1 : value ? 1 : 0),
				setAppearance: value -> desktop.isOpen() && desktop.setAppearance(value),
				getAppearance: () -> {
					final value = desktop.isOpen() ? desktop.query(3) : null;
					return value == null ? 0 : Std.int(value[0]);
				},
				nativeHandle: () -> {
					final value = desktop.isOpen() ? desktop.query(0) : null;
					return value == null || value[2] == 0 ? null : {handle: value[0], display: value[1], kind: Std.int(value[2])};
				},
				#if openfl_flight_test_context_loss
				forceContextLoss: () -> desktop.forceContextLoss(),
				#end
				setTextInputRect: bounds -> desktop.setTextInputRect(bounds),
				resize: (width, height) -> {
					desktop.resize(width, height);
					// As Lime's window, which takes the size it asks for at once: the window system's event, which
					// can come later, gives the size it settles on
					if (desktop.isOpen()) bounds = {x: bounds.x, y: bounds.y, width: width, height: height};
				},
				close: () -> close(),
				exec: exec,
				textInputEnabled: () -> textInput,
				setTextInputEnabled: value -> {
					textInput = value;
					// The host takes text, starting its text input or IME, only while it is on, as Lime turns SDL's on
					// and off; it is off until asked for, as Lime's window stops the text input SDL starts with
					desktop.input.setTextInput(value);
					value;
				},
				exitCode: () -> 0
			}, LimeWindowAttributes.host(attributes));
			host.notifications.subscribe(notification -> {
				switch (notification)
				{
					// As Lime, which reads whether the window is still fullscreen as its state changes
					case Minimize:
						placement = Minimized;
						fullscreen = desktop.isOpen() && desktop.isFullscreen();
					case Maximize:
						placement = Maximized;
						fullscreen = desktop.isOpen() && desktop.isFullscreen();
					case Restore:
						// A restored window is neither minimized nor maximized
						placement = Normal;
						fullscreen = desktop.isOpen() && desktop.isFullscreen();
					default:
				}
			});
			// The window's position and size are those its events last gave, however they came
			host.moved.subscribe(position -> {
				requestedPosition = null;
				bounds = {x: position.x, y: position.y, width: bounds.width, height: bounds.height};
			});
			host.resized.subscribe(metrics -> bounds = {x: bounds.x, y: bounds.y, width: metrics.width, height: metrics.height});
			desktop.input.window = host;
			desktop.input.setTextInput(textInput);
			desktop.input.subscribeKeyboard(event -> {
				switch (event)
				{
					case KeyDown(key):
						suppressText = false;
						host.dispatchKey(true, key.keyCode, key.control, key.alt, key.shift, key.command, () -> suppressText = true);
					case KeyUp(key): host.dispatchKey(false, key.keyCode, key.control, key.alt, key.shift, key.command);
					// The host gives text only while text input is on, and what it gives is dispatched, as Lime dispatches
					// what SDL gives; without the switch, text that arrives while it is off is dropped instead
					case TextInput(text):
						if ( !suppressText) host.textInput.dispatch(text);
						suppressText = false;
					case TextEdit(text, start, length):
						host.textEdit.dispatch({text: text, start: start, length: length});
				}
			});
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

	/** Whether the window can be seen: shown and not minimised **/
	public var seen(get, never):Bool;

	private function get_seen():Bool return visible && placement != Minimized;

	/** Whether the loop can wait for this window's events (`DesktopWindow.waitForEvents`) **/
	public function waitsForEvents():Bool return desktop.waitsForEvents();

	private inline function reportSize():Void
	{
		reportedWidth = bounds.width;
		reportedHeight = bounds.height;
	}

	/** Waits up to `milliseconds` for this window's next event (`DesktopWindow.waitForEvents`) **/
	public function waitForEvents(milliseconds:Float):Void desktop.waitForEvents(milliseconds);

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
		if (bounds.width != reportedWidth || bounds.height != reportedHeight)
		{
			reportSize();
			host.resized.dispatch({width: bounds.width, height: bounds.height, scale: 1});
		}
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
		// As Lime's native loop: no frame is drawn once the application has been sent to the background, which Flight's
		// host reports from the moment the event is sent, so the frame under way as it goes is not drawn either
		if (inBackground()) return;
		if (!pollRenderContext()) return;
		#if lime_vulkan
		// A Vulkan window draws and presents through Lime's Vulkan calls; the window's OpenGL context is not used
		if (vulkanWindow != null)
		{
			updateVulkanWindow();
			host.render.dispatch(renderContext);
			return;
		}
		#end
		final gl = desktop.backend == SDL;
		// The window's own context is current for its frame, as in Lime's loop
		lime._internal.backend.native.NativeOpenGLRenderContext.selected = null;
		if (gl && !selectGl()) throw new haxe.Exception("Flight could not select the SDL render context.");
		// A Cairo window's image follows the window's size in pixels, as Lime's window surface does
		if (cairoSurface != null) renderContext.cairo = cairoSurface.resize(pixelWidth(), pixelHeight());
		host.renderCanceled = false;
		host.render.dispatch(renderContext);
		// As Lime's loop, which flips a window's context only when its onRender was not canceled
		if (host.renderCanceled) return;
		if (cairoSurface != null && desktop.isOpen()) cairoSurface.present();
		if (gl && desktop.isOpen() && !desktop.presentGl()) throw new haxe.Exception("Flight could not present the SDL frame.");
	}

	#if lime_stock_openfl
	// Stock OpenFL's Stage draws a frame itself after an event, between Lime's NativeWindow.render, which selects the
	// window's context, and contextFlip, which presents it
	public function makeContextCurrent():Void
	{
		if (desktop.isOpen() && desktop.backend == SDL) selectGl();
	}

	public function presentContext():Void
	{
		if (cairoSurface != null && desktop.isOpen()) cairoSurface.present();
		if (desktop.isOpen() && desktop.backend == SDL) desktop.presentGl();
	}
	#end

	/** A `CAIRO` context over the window's software surface; its attributes say it draws without hardware, as Lime's **/
	private function cairoContext():RenderContext
	{
		contextAttributes.hardware = false;
		final context = new RenderContext(RenderContextType.CAIRO, cast contextAttributes);
		context.cairo = cairoSurface.resize(pixelWidth(), pixelHeight());
		return context;
	}

	private function pixelWidth():Int
	{
		final scale = desktop.isOpen() ? desktop.query(2) : null;
		return Math.round(bounds.width * (scale == null ? 1.0 : scale[0]));
	}

	private function pixelHeight():Int
	{
		final scale = desktop.isOpen() ? desktop.query(2) : null;
		return Math.round(bounds.height * (scale == null ? 1.0 : scale[0]));
	}

	private function inBackground():Bool
	{
		final value = desktop.query(6);
		return value != null && value[0] == 1;
	}

	/**
		As openfl-flight's window: a lost context is retired and announced as null, which Lime's Window dispatches as
		onRenderContextLost, and an SDL context is made again shortly after and announced, as onRenderContextRestored.
		False while the window has no context to render with.
	**/
	private function pollRenderContext():Bool
	{
		#if lime_vulkan
		// A Vulkan window's device is lost and remade through Lime's Vulkan calls, not as an OpenGL context
		if (vulkanWindow != null) return true;
		#end
		if (renderContext != null)
		{
			if (!desktop.pollContextLoss()) return true;
			final previous = renderContext;
			renderContext = null;
			previous.closeNativeGL();
			cairoSurface?.contextLost();
			releaseShareGroup();
			if (desktop.backend == SDL) restoreAfter = haxe.Timer.stamp();
			host.renderContextChanged.dispatch(null);
			return false;
		}
		if (restoreAfter == null) return false;
		final now = haxe.Timer.stamp();
		if (now < restoreAfter) return false;
		if (!desktop.restoreGl())
		{
			restoreAfter = now + 0.25;
			return false;
		}
		restoreAfter = null;
		if (desktop.backend == SDL) shareGroup = lime._internal.flight.GLShareGroups.contextMade();
		renderContext = cairoSurface != null ? cairoContext() : new RenderContext(RenderContextType.OPENGL, cast contextAttributes,
			selectGl);
		host.renderContextChanged.dispatch(renderContext);
		return renderContext != null && desktop.isOpen();
	}

	// Makes the window's OpenGL context current, for its frames and for every GL call made through it, and says which
	// group of contexts is current (GLShareGroups)
	private function selectGl():Bool
	{
		if (!desktop.makeGlContextCurrent()) return false;
		if (shareGroup != null) lime._internal.flight.GLShareGroups.contextCurrent(shareGroup);
		return true;
	}

	private function releaseShareGroup():Void
	{
		if (shareGroup == null) return;
		lime._internal.flight.GLShareGroups.contextGone(shareGroup);
		shareGroup = null;
	}

	public function close():Void
	{
		if (closing) return;
		closing = true;
		renderContext?.closeNativeGL();
		releaseShareGroup();
		if (cairoSurface != null)
		{
			cairoSurface.close();
			cairoSurface = null;
		}
		#if lime_vulkan
		if (vulkanWindow != null)
		{
			@:privateAccess NativeCFFI.lime_flight_vulkan_window_destroy(vulkanWindow);
			vulkanWindow = null;
		}
		#end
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

	#if lime_vulkan
	/**
		Whether a window's context is a `VULKAN` one, as Lime 8.4 decides it: one that names it, or, in an application
		built with the `vulkan` define, one that names no type and does not ask for software rendering
	**/
	private static function isVulkanContext(context:Dynamic):Bool
	{
		final requested:String = context == null ? null : context.type;
		#if vulkan
		return requested == "vulkan" || (requested == null && (context == null || context.hardware != false));
		#else
		return requested == "vulkan";
		#end
	}

	/**
		The native window Lime's Vulkan calls take, for a Vulkan context. Null where the window has no platform handles
		or the Vulkan loader can't be opened, where the window is an OpenGL one, as Lime's falls back to OpenGL.
	**/
	private function createVulkanWindow(transparent:Bool):lime.system.CFFIPointer
	{
		final handles = desktop.nativeHandles();
		if (handles == null) return null;
		lime._internal.flight.VulkanNatives.link();
		return @:privateAccess NativeCFFI.lime_flight_vulkan_window_create(handles, transparent);
	}

	/** Gives the Vulkan window its size in pixels; lime.app.Application gives the vsync mode **/
	private function updateVulkanWindow():Void
	{
		final scaleValue = desktop.isOpen() ? desktop.query(2) : null;
		final scale = scaleValue == null ? 1.0 : scaleValue[0];
		@:privateAccess NativeCFFI.lime_flight_vulkan_window_update(vulkanWindow, Math.round(bounds.width * scale),
			Math.round(bounds.height * scale));
	}
	#end

	/**
		Opens the window on display `index` of `System.getDisplay()`, centered unless `x` and `y` are given, as
		Lime 8.4's `display` attribute does; a display that isn't connected means the primary one
	**/
	private function placeOnDisplay(index:Int, x:Null<Int>, y:Null<Int>):Void
	{
		final display = lime._internal.flight.FlightDesktopWindowGeometry.systemDisplay(index) ?? lime._internal.flight.FlightDesktopWindowGeometry.systemDisplay(0);
		if (display == null || display.bounds == null)
		{
			if (x != null || y != null) move(x ?? bounds.x, y ?? bounds.y);
			return;
		}
		final area = display.bounds;
		final current = desktop.getBounds();
		move(x ?? area.x + Std.int((area.width - current.width) / 2), y ?? area.y + Std.int((area.height - current.height) / 2));
	}

	private function move(x:Int, y:Int):Void
	{
		if (desktop.windowCommand(MOVE, x, y)) requestedPosition = {x: x, y: y};
	}

	private function setPlacement(value:WindowPlacement):WindowPlacement
	{
		if (placement == value) return placement;
		final command = switch (value)
		{
			case Normal: FlightDesktopWindowCommand.RESTORE;
			case Minimized: FlightDesktopWindowCommand.MINIMIZE;
			case Maximized: FlightDesktopWindowCommand.MAXIMIZE;
		};
		if (desktop.windowCommand(command)) placement = value;
		return placement;
	}
}
#end
