package lime.ui;

import lime._internal.flight.WindowHost;
import lime._internal.flight.WindowCursor;
import lime._internal.flight.WindowHost.WindowMouse;
import lime._internal.flight.WindowHost.WindowPlacement;
import lime._internal.flight.WindowHost.WindowTouch;
import lime._internal.flight.WindowHost.WindowWheelMode;
import lime.app.Application;
import lime.app.Event;
#if (lime >= "8.4.0")
import lime.app.Future;
#end
import lime.graphics.Image;
import lime.graphics.RenderContext;
import lime.math.Rectangle;
import lime.system.Display;
import lime.system.DisplayMode;
import lime.system.System;
#if (js && html5)
import js.html.Element;
#end
#if (openfl_flight_native_host && (hl || cpp))
import haxe.io.Bytes;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;
#end
#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
import lime.graphics.opengl.GL;
#end

// As stock Lime: the Stage is OpenFL's where OpenFL is compiled in
#if openfl
import openfl.display.Stage;
#elseif flash
import flash.display.Stage;
#else
typedef Stage = Dynamic;
#end

@:allow(lime.app.Application)
@:access(lime.system.DisplayMode)
#if (lime >= "8.4.0")
@:access(lime.ui.DragData)
@:access(lime.ui.Menu)
#end
class Window
{
	#if (lime >= "8.4.0")
	/**
	 * Whether windows have their own menu bar, set using `menu`.
	 *
	 * This is `true` on Windows, and on HTML5, where the menu bar is drawn
	 * across the top of the window's element. On macOS, the menu bar belongs
	 * to the application instead (see `Application.supportsMenu`).
	**/
	public static var supportsMenu(get, never):Bool;
	#end

	public var application(default, null):Application;
	public var borderless(get, set):Bool;
	#if (lime >= "8.4.0")
	/**
		Whether the window stays above other windows. It is kept on desktop
		native targets and AIR; elsewhere it stays `false`.
	**/
	public var alwaysOnTop(get, set):Bool;

	/**
		Whether the window was made transparent, where pixels drawn with alpha
		below 1 show what is behind it. It is asked for with the `transparent`
		window attribute, and the window is made opaque where that cannot be
		done: with Vulkan, without a compositing window manager on Linux, and
		on AIR. In a browser, the canvas is transparent.
	**/
	public var transparent(default, null):Bool = false;

	/**
		Preferred appearance of the window decorations. Defaults to `SYSTEM`.
		An omitted creation attribute preserves the platform's existing default behavior.
		Assigning `SYSTEM` explicitly follows system appearance where supported.
		Windows desktop applies the preference to the frame and Lime menus; high contrast
		takes precedence. macOS 10.14+ applies a per-window Aqua or Dark Aqua appearance.
		X11 sets a decoration hint that window managers may ignore; GTK context menus request
		the current theme's light or dark variant when available. HTML5 sets `color-scheme`.
		This does not recolor application content or change global toolkit settings.
		Unsupported platforms retain the requested preference without changing their UI.
	**/
	public var appearance(get, set):WindowAppearance;

	/**
		The applied window appearance, or `SYSTEM` when the backend cannot determine it.
		On X11 this reports the decoration hint, which the window manager may ignore.
	**/
	public var effectiveAppearance(get, never):WindowAppearance;

	/**
		Whether keys the system would otherwise take, such as Alt+Tab or the
		Windows key, go to this window while it has the focus.

		Supported on native desktop targets.
	**/
	public var keyboardGrab(get, set):Bool;

	/**
		Keeps the mouse cursor within this area of the window, in window
		coordinates, while the window has the focus. `null` lets it move freely.

		Supported on native desktop targets.
	**/
	public var mouseRect(get, set):Rectangle;

	/**
		The system's own window behind this one, for native code that works with
		it directly, or `null` where there is none: on web targets, and once the
		window has closed.

		Read it on the main thread when it is needed, and do not keep it. On
		Android the window changes whenever the surface is recreated.
	**/
	public var nativeHandle(get, never):WindowHandle;
	#end
	public var context(default, null):RenderContext;
	public var cursor(get, set):MouseCursor;
	public var display(get, null):Display;
	public var displayMode(get, set):DisplayMode;
	#if (lime >= "8.4.0")
	/**
		Whether the window takes drags from other windows and applications,
		dispatching `onDragEnter`, `onDragOver`, `onDragLeave` and `onDrop`.

		Off by default, when files dropped on the window still go to
		`onDropFile` as before. While on, a drop is taken only when the
		listeners set `dropAction`, and it is then also dispatched with
		`onDropStart`, `onDropFile` or `onDropText`, and `onDropEnd`.

		Supported where `DragData.isSupported` is `true`: Windows, macOS and
		Linux on X11, and HTML5. Setting it elsewhere leaves it `false`.
	**/
	public var dropTarget(get, set):Bool;

	/**
		The action a drop on the window takes. Listeners of `onDragEnter` and
		`onDragOver` set it to one of the drag's `allowedActions` to accept the
		drag, or to `NONE` to refuse it, and the system shows the pointer for
		it. It is reset to `NONE` as each drag enters, and `onDrop` listeners
		can read it.
	**/
	public var dropAction:DropAction = NONE;
	#end
	public var element(default, null):#if (js && html5) Element #else Dynamic #end;
	public var frameRate(get, set):Float;
	public var fullscreen(get, set):Bool;
	public var hidden(get, null):Bool;
	public var id(default, null):Int;
	public var maxHeight(get, set):Int;
	public var maximized(get, set):Bool;
	public var maxWidth(get, set):Int;
	#if (lime >= "8.4.0")
	/**
	 * The menu displayed as this window's menu bar, or `null` for none.
	 *
	 * Changes to the menu are applied to the menu bar immediately. Adding or
	 * removing the menu bar keeps the size of the window content the same,
	 * except on HTML5, where the content of a window that fills its element
	 * makes room for the menu bar.
	 * Menu bar key equivalents are handled before `onKeyDown`, which is not
	 * dispatched for them.
	 *
	 * Has no visible effect where `Window.supportsMenu` is `false`.
	**/
	public var menu(get, set):Menu;
	#end
	public var minHeight(get, set):Int;
	public var minimized(get, set):Bool;
	public var minWidth(get, set):Int;
	#if (lime >= "8.4.0")
	/**
		Whether the window minimizes when it loses focus while it is in exclusive fullscreen, at a
		display mode set with `displayMode`, which gives the display back its own mode. `true` by
		default. Set it to `false` to keep the window in fullscreen while another window, perhaps on
		another display, has focus. Borderless fullscreen windows never minimize when they lose
		focus. Desktop native targets only.
	**/
	public var minimizeOnFocusLoss(get, set):Bool;
	#end
	public var mouseLock(get, set):Bool;
	public var parameters:Dynamic;
	#if (lime >= "8.4.0")
	/**
		Whether `onMouseWheel` gives the fractions of a step that touchpads and
		smooth wheels scroll by, for smooth scrolling. Otherwise, on native
		targets, it gives whole steps, adding fractions up until they make one.

		Off by default, as code that takes the steps as whole numbers would then
		not scroll on touchpads. Has no effect on HTML5, where the browser gives
		its own deltas.
	**/
	public var preciseMouseWheel:Bool = false;

	// The fractions of a step the wheel scrolled by, carried until they make one
	private var wheelRemainderX = 0.0;
	private var wheelRemainderY = 0.0;
	#end
	public var resizable(get, set):Bool;
	public var title(get, set):String;
	public var visible(get, set):Bool;
	#if (lime >= "8.4.0")
	/**
		The requested vertical-sync behavior for this window. On native targets, this is a convenience alias for the
		shared application vertical-sync setting.
	**/
	public var vsyncMode(get, set):lime.app.VSyncMode;
	#end
	public var width(get, set):Int;
	public var height(get, set):Int;
	public var x(get, set):Int;
	public var y(get, set):Int;
	public var scale(get, null):Float;
	#if (lime >= "8.4.0")
	/**
		Whether the platform shows a keyboard on the screen for text input, as
		SDL says Android and iOS do and desktops don't. On HTML5, whether the
		page's pointer is coarse, as a phone's or a tablet's is.
	**/
	public static var supportsScreenKeyboard(get, never):Bool;

	/**
		The area of the window the keyboard on the screen covers while it is
		shown, in window coordinates, or an empty rectangle while it is not.

		It can reach past the edges of the window, as where the system made the
		window smaller or moved it up to keep it clear of the keyboard. Android
		gives a keyboard that floats over the window no area, so it is shown
		with an empty one. A copy is returned, which changing leaves the
		window's as it was.

		It changes only as `onScreenKeyboardShow`, sent again for a new area
		while the keyboard is shown, and `onScreenKeyboardHide` are dispatched,
		so those are where to read it.
	**/
	public var screenKeyboardRect(get, never):Rectangle;

	/**
		Whether the keyboard on the screen is shown over the window.

		On HTML5 it is read from the browser's VirtualKeyboard API, where the
		browser has it, and otherwise from a visual viewport that is cut short
		while text input is on.
	**/
	public var screenKeyboardShown(get, never):Bool;

	@:noCompletion private var __screenKeyboardRect:Rectangle = new Rectangle();
	@:noCompletion private var __screenKeyboardShown:Bool = false;
	#if (js && html5)
	@:noCompletion private var __webScreenKeyboard:lime._internal.backend.flight.WebScreenKeyboard;
	#else
	// The window with the keyboard focus, which a screen keyboard pushed for no window goes to, as SDL's
	// keyboard focus takes it
	@:noCompletion private static var __keyboardFocus:Window;
	#end
	#end
	#if (!lime_doc_gen || flash || openfl)
	public var stage(default, null):Stage;
	#end
	public var textInputEnabled(get, set):Bool;

	/**
		What the return key says on the keyboard on the screen, on Android,
		iOS and HTML5. Elsewhere it is only kept.

		On Android, a return key that says anything but `DEFAULT` takes the
		place of the one that begins a new line.
	**/
	public var textInputReturnKey(get, set):TextInputReturnKey;

	/**
		What kind of text the window takes, which the keyboard on the screen
		is told on Android, iOS and HTML5, so it offers no words for a
		password, nor learns it. Elsewhere it is only kept.

		Set it before turning on `textInputEnabled`, as the keyboard is then
		shown for it. Set while text input is on, the keyboard changes as it
		is shown.
	**/
	public var textInputType(get, set):TextInputType;
	public var onActivate(default, null) = new Event<Void->Void>();
	public var onClose(default, null) = new Event<Void->Void>();
	public var onDeactivate(default, null) = new Event<Void->Void>();
	#if (lime >= "8.4.0")
	/**
		Dispatched as a drag enters the window, with its data and the position
		in the window, while `dropTarget` is on. Set `dropAction` to accept it.
		The data can only be read while the listener runs.
	**/
	public var onDragEnter(default, null) = new Event<DragData->Float->Float->Void>();

	/**
		Dispatched as a drag leaves the window without dropping, or is
		canceled.
	**/
	public var onDragLeave(default, null) = new Event<Void->Void>();

	/**
		Dispatched as a drag moves over the window, with its position. Setting
		`dropAction` changes the action, such as for the part of the window
		under the pointer.
	**/
	public var onDragOver(default, null) = new Event<Float->Float->Void>();

	/**
		Dispatched as a drag the window accepted is dropped on it, with its
		data and position. `dropAction` holds the action the drop takes, and
		the data can only be read while the listener runs.
	**/
	public var onDrop(default, null) = new Event<DragData->Float->Float->Void>();
	#end
	public var onDropFile(default, null) = new Event<String->Void>();
	#if (lime >= "8.4.0")

	/**
		Dispatched after everything dropped on the window at once has been
		dispatched, so files dropped together can be handled as one group.

		Dispatched on native desktop targets and HTML5.
	**/
	public var onDropEnd(default, null) = new Event<Void->Void>();

	/**
		Dispatched when something is dropped on the window, before the files
		or text it holds are dispatched with `onDropFile` and `onDropText`.

		Dispatched on native desktop targets and HTML5.
	**/
	public var onDropStart(default, null) = new Event<Void->Void>();

	/**
		Dispatched with text dropped on the window, such as a selection dragged
		from another application.

		Dispatched on macOS, Linux and HTML5. SDL only takes files dropped on a
		window on Windows.
	**/
	public var onDropText(default, null) = new Event<String->Void>();
	#end
	public var onEnter(default, null) = new Event<Void->Void>();
	public var onExpose(default, null) = new Event<Void->Void>();
	public var onFocusIn(default, null) = new Event<Void->Void>();
	public var onFocusOut(default, null) = new Event<Void->Void>();
	public var onFullscreen(default, null) = new Event<Void->Void>();
	public var onHide(default, null) = new Event<Void->Void>();
	public var onResize(default, null) = new Event<Int->Int->Void>();
	#if (lime >= "8.4.0" && !lime_disable_window_scale_change)
	/**
		Fired when `scale` changes, as when the window moves to a display with
		another scale, or the display's scale is changed. It is left out with
		`lime_disable_window_scale_change`, which the tools define for projects that
		use OpenFL 9.5.2 or earlier, unless `lime_window_scale_change` is defined.
	**/
	public var onDisplayScaleChange(default, null) = new Event<Void->Void>();
	#end
	public var onKeyDown(default, null) = new Event<KeyCode->KeyModifier->Void>();
	public var onKeyUp(default, null) = new Event<KeyCode->KeyModifier->Void>();
	public var onLeave(default, null) = new Event<Void->Void>();
	public var onMaximize(default, null) = new Event<Void->Void>();
	public var onMinimize(default, null) = new Event<Void->Void>();

	/**
		Fired when the user pressed a mouse button down.
	**/
	public var onMouseDown(default, null) = new Event<Float->Float->MouseButton->Void>();

	/**
		Fired when the mouse is moved over the window.
	**/
	public var onMouseMove(default, null) = new Event<Float->Float->Void>();
	public var onMouseMoveRelative(default, null) = new Event<Float->Float->Void>();

	/**
		Fired when the user releases a mouse button that was pressed down.
	**/
	public var onMouseUp(default, null) = new Event<Float->Float->Int->Void>();

	/**
		Fired when the user interacts with the mouse wheel.
	**/
	public var onMouseWheel(default, null) = new Event<Float->Float->MouseWheelMode->Void>();

	public var onMove(default, null) = new Event<Float->Float->Void>();
	public var onRender(default, null) = new Event<RenderContext->Void>();
	public var onRenderContextLost(default, null) = new Event<Void->Void>();
	public var onRenderContextRestored(default, null) = new Event<RenderContext->Void>();
	public var onRestore(default, null) = new Event<Void->Void>();
	#if (lime >= "8.4.0")
	/**
		Dispatched as the keyboard on the screen over the window is hidden, when
		`screenKeyboardShown` is `false` and `screenKeyboardRect` is empty again.
	**/
	public var onScreenKeyboardHide(default, null) = new Event<Void->Void>();

	/**
		Dispatched as the keyboard on the screen is shown over the window, and
		again as the area it covers changes while it is shown, as when the
		system switches to another keyboard. `screenKeyboardRect` holds the
		area.

		Dispatched on Android, iOS and HTML5.
	**/
	public var onScreenKeyboardShow(default, null) = new Event<Void->Void>();
	#end
	public var onShow(default, null) = new Event<Void->Void>();
	public var onTextEdit(default, null) = new Event<String->Int->Int->Void>();
	public var onTextInput(default, null) = new Event<String->Void>();
	public var opacity(get, set):Float;

	private final host:WindowHost;
	// Lime keeps its platform backend here, and frameworks reach it with @:privateAccess.
	@:noCompletion private var __backend(get, never):lime._internal.backend.flight.LimeWindowBackend;
	@:noCompletion private var __backendShim:lime._internal.backend.flight.LimeWindowBackend;
	#if (lime_stock_openfl || lime >= "8.4.0")
	@:noCompletion private var clickCount:Int = 0;
	#end
	#if (lime >= "8.4.0")
	// The frames still to dispatch onExpose in, after the window entered or left fullscreen, and whether it was
	// fullscreen, as Lime's native window keeps them
	@:noCompletion private var __exposeFrames = 0;
	private var wasFullscreen = false;
	// The display scale the window last had, as Lime keeps it: a resize or move to another scale changes it and
	// dispatches onDisplayScaleChange
	@:noCompletion private var __scale:Float = 1;
	@:noCompletion private var __textInputReturnKey:TextInputReturnKey = DEFAULT;
	@:noCompletion private var __textInputType:TextInputType = TEXT;
	#end
	#if (openfl_flight_native_host && (hl || cpp))
	private final windowDisplayMode = new DisplayMode(0, 0, 0, RGBA32);
	#end
	private static var nextId = #if (js && html5) 0 #else 1 #end;
	private var requestingClose = false;
	private var logicalX = 0;
	private var logicalY = 0;
	private final touches = new Map<String, Touch>();
	private final touchPool:Array<Touch> = [];
	#if (js && html5)
	private static var nextTouchWindowId = 0;
	private final touchWindowId = nextTouchWindowId++;
	private var primaryTouch:Touch;
	#end

	// The attributes the window was made with, as Lime keeps them; OpenFL's NativeWindow reads them
	@:noCompletion private var __attributes:WindowAttributes;

	// The host Application.bind hands the window it makes for a host that is already open
	private static var bindingHost:WindowHost;

	@:noCompletion private function new(application:Application, attributes:WindowAttributes)
	{
		__attributes = attributes ?? {};
		this.application = application;
		final createsHost = bindingHost == null;
		final host = createsHost ? __openHost(__attributes) : bindingHost;
		bindingHost = null;
		this.host = host;
		id = nextId++;
		parameters = host.parameters;
		element = host.element;
		// The Stage is made after this constructor, by OpenFL's Window, as on Lime
		context = wrapContext(host.operations.context());
		#if ((lime >= "8.4.0") && openfl_flight_native_host && (hl || cpp))
		// As Lime: what SDL made, as transparency can be refused
		transparent = lime._internal.backend.native.NativeCFFI.lime_window_get_transparent(this);
		#end
		#if (openfl_flight_native_host && (hl || cpp))
		if (context != null && context.cairo == null) host.operations.capture?.enable();
		#end
		#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
		if (GL.context == null && GL.supports(context)) GL.use(context);
		#end
		host.events.subscribeFocus(focused -> {
			#if (lime >= "8.4.0")
			// The window that gains focus sets SDL's hint for whether it minimizes on focus loss
			if (focused && host.operations.minimizeOnFocusLoss != null) host.operations.minimizeOnFocusLoss(null);
			#end
			#if (lime >= "8.4.0" && !(js && html5))
			if (focused) __keyboardFocus = this; else if (__keyboardFocus == this) __keyboardFocus = null;
			if (focused && __keyboardGrab && host.operations.setKeyboardGrab != null) host.operations.setKeyboardGrab(true);
			#end
			if (focused) onFocusIn.dispatch() else onFocusOut.dispatch();
		});
		#if (lime >= "8.4.0")
		wasFullscreen = !host.events.closed && host.operations.getFullscreen != null && host.operations.getFullscreen();
		#end
		host.notifications.subscribe(notification -> {
			#if (lime >= "8.4.0")
			// As Lime: a fullscreen window that is restored, as one that comes back after it was minimized or left
			// for another, or one that leaves fullscreen, is exposed in the next frames
			if (notification == Restore)
			{
				if (wasFullscreen) __exposeFrames = 2;
				wasFullscreen = !host.events.closed && host.operations.getFullscreen != null && host.operations.getFullscreen();
			}
			#end
			#if (lime >= "8.4.0" && !(js && html5))
			// As Lime's native application: audio and the timers pause while a window is deactivated
			switch (notification)
			{
				case Activate:
					@:privateAccess application.__resumeTimers();
					lime.media.AudioManager.resume();
				case Deactivate:
					lime.media.AudioManager.suspend();
					@:privateAccess application.__pauseTimers();
				default:
			}
			#end
			final event = switch (notification)
			{
				case Activate: onActivate;
				case Deactivate: onDeactivate;
				case Show: onShow;
				case Hide: onHide;
				case Expose: onExpose;
				case Minimize: onMinimize;
				case Maximize: onMaximize;
				case Restore: onRestore;
				case FocusIn, FocusOut: null;
			};
			event?.dispatch();
		});
		#if (lime >= "8.4.0" && !lime_disable_window_scale_change)
		// The scale comes with the window's metrics, which change as it moves to a display with another scale
		__scale = host.events.closed ? 1.0 : host.operations.measure().scale;
		function checkScale(current:Float):Void
		{
			if (current == __scale) return;
			__scale = current;
			onDisplayScaleChange.dispatch();
		}
		host.resized.subscribe(metrics -> {
			// As Lime's loop does, a window that changes size is drawn at its new size by the next frame, without
			// waiting out an idle frame
			lime.app.Application.current?.requestFrame();
			onResize.dispatch(metrics.width, metrics.height);
			checkScale(metrics.scale);
		});
		host.moved.subscribe(position -> {
			onMove.dispatch(position.x, position.y);
			if (!host.events.closed) checkScale(host.operations.measure().scale);
		});
		#else
		host.resized.subscribe(metrics -> onResize.dispatch(metrics.width, metrics.height));
		host.moved.subscribe(position -> onMove.dispatch(position.x, position.y));
		#end
		host.fullscreenChanged.subscribe(fullscreen -> {
			#if (lime >= "8.4.0")
			// A window that enters or leaves fullscreen is exposed in the next frames
			if (fullscreen != wasFullscreen) __exposeFrames = 2;
			wasFullscreen = fullscreen;
			#end
			if (fullscreen) onFullscreen.dispatch();
		});
		host.keyboard.subscribe(key -> {
			#if (lime >= "8.4.0")
			@:privateAccess System.__noteUserInput();
			// Key equivalents of the menu bar take priority, like native accelerators
			if (key.down && __backend.handleMenuKeyEquivalent(key.code, key.modifier)) return;
			#end
			final signal = key.down ? onKeyDown : onKeyUp;
			#if (lime >= "8.4.0")
			// With the time the platform took the key, where it says
			if (key.timestamp != null) signal.__dispatchWithTimestamp(key.timestamp, key.code, key.modifier) else
			#end
			signal.dispatch(key.code, key.modifier);
			if (signal.canceled && key.preventDefault != null) key.preventDefault();
			#if !(js && html5)
			__handleFullscreenShortcut(key.down, key.code, key.modifier, signal.canceled);
			#end
		});
		host.mouse.subscribe(dispatchMouse);
		host.touch.subscribe(dispatchTouch);
		host.fileDropped.subscribe(path -> onDropFile.dispatch(path));
		#if (lime >= "8.4.0")
		// The files go to onDropFile from fileDropped, between the start and the end
		host.drops.subscribe(drop -> switch (drop)
		{
			case Start: onDropStart.dispatch();
			case Text(text): onDropText.dispatch(text);
			case End: onDropEnd.dispatch();
			case File(_):
		});
		#end
		host.render.subscribe(value -> {
			final current = wrapContext(value);
			#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
			if (GL.supports(current)) GL.use(current);
			#end
			#if (lime >= "8.4.0")
			if (__exposeFrames > 0)
			{
				__exposeFrames--;
				onExpose.dispatch();
			}
			#end
			onRender.dispatch(current);
		});
		host.renderContextChanged.subscribe(value -> {
			final current = wrapContext(value);
			#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
			updateGL(current);
			#end
			context = current;
			if (current == null) onRenderContextLost.dispatch(); else onRenderContextRestored.dispatch(current);
		});
		host.textInput.subscribe(text -> onTextInput.dispatch(text));
		host.textEdit.subscribe(record -> onTextEdit.dispatch(record.text, record.start, record.length));
		host.events.subscribeClose(() -> {
			#if (lime >= "8.4.0" && js && html5)
			if (__webScreenKeyboard != null)
			{
				__webScreenKeyboard.dispose();
				__webScreenKeyboard = null;
			}
			#elseif (lime >= "8.4.0")
			if (__keyboardFocus == this) __keyboardFocus = null;
			#end
			#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
			updateGL(null);
			#end
			context = null;
			#if (!lime_doc_gen || flash || openfl)
			stage = null;
			#end
			touches.clear();
			touchPool.resize(0);
			#if (js && html5)
			primaryTouch = null;
			#end
			if (!requestingClose) onClose.dispatch();
		});
		#if (lime >= "8.4.0" && js && html5)
		// The keyboard on the screen, from the browser's VirtualKeyboard API and visual viewport
		__webScreenKeyboard = new lime._internal.backend.flight.WebScreenKeyboard(this);
		#end
		if (createsHost) application.__attachWindowHost(this);
	}

	/**
		Opens the host a new window runs on: the browser's, or a desktop window the application's loop runs.
		OpenFL's Window opens its own, which draws its Stage, by overriding this.
	**/
	@:noCompletion private function __openHost(attributes:WindowAttributes):WindowHost
	{
		#if (js && html5 && (flight || flight_esm))
		return lime._internal.backend.flight.LimeWebWindow.open(attributes);
		#elseif (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
		return application.__openWindowHost(attributes);
		#else
		throw new haxe.Exception("Creating a Lime window requires the Flight desktop or browser host.");
		#end
	}

	private function wrapContext(value:lime._internal.flight.HostRenderContext):RenderContext
	{
		return RenderContext.fromHost(value, this);
	}

	#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
	private function updateGL(next:RenderContext):Void
	{
		if (GL.currentRender != null && GL.currentRender == context)
		{
			if (!GL.supports(next))
			{
				for (window in application.windows)
				{
					if (window != this && GL.supports(window.context))
					{
						next = window.context;
						break;
					}
				}
			}
			GL.use(next);
		}
		else if (GL.context == null && GL.supports(next))
		{
			GL.use(next);
		}
	}
	#end

	private function dispatchTouch(record:WindowTouch):Void
	{
		final device = record.device ?? #if (js && html5) touchWindowId #else 0 #end;
		final key = '$device:${record.id}';
		var touch = touches.get(key);
		if (record.action == START)
		{
			if (touch != null) return;
			touch = touchPool.pop() ?? new Touch(0, 0, 0, 0, 0, 0, 0);
			touch.device = device;
			touch.id = record.id;
			touches.set(key, touch);
		}
		else if (touch == null) return;
		touch.dx = record.dx ?? (record.action == START ? 0 : record.x - touch.x);
		touch.dy = record.dy ?? (record.action == START ? 0 : record.y - touch.y);
		touch.x = record.x;
		touch.y = record.y;
		touch.pressure = record.pressure;

		#if (lime >= "8.4.0")
		@:privateAccess System.__noteUserInput();
		#end
		switch (record.action)
		{
			case START: dispatchTouchEvent(Touch.onStart, touch, record.timestamp);
			case MOVE: dispatchTouchEvent(Touch.onMove, touch, record.timestamp);
			case END: dispatchTouchEvent(Touch.onEnd, touch, record.timestamp);
			case CANCEL: dispatchTouchEvent(Touch.onCancel, touch, record.timestamp);
		}
		if (host.events.closed) return;
		#if (js && html5)
		if (record.action == START && primaryTouch == null) primaryTouch = touch;
		if (primaryTouch == touch)
		{
			final metrics = host.operations.measure();
			final x = record.x * metrics.width;
			final y = record.y * metrics.height;
			// The emulated mouse events come from the host, like those dispatchMouse sends
			final previous = __dispatchingHostMouse;
			__dispatchingHostMouse = true;
			try
			{
				switch (record.action)
				{
					case START: onMouseDown.dispatch(x, y, 0);
					case MOVE: onMouseMove.dispatch(x, y);
					case END: onMouseUp.dispatch(x, y, 0);
					case CANCEL:
				}
			}
			catch (error:haxe.Exception)
			{
				__dispatchingHostMouse = previous;
				throw error;
			}
			__dispatchingHostMouse = previous;
			if (record.action == END || record.action == CANCEL) primaryTouch = null;
		}
		#end
		if ((record.action == END || record.action == CANCEL) && !host.events.closed)
		{
			touches.remove(key);
			touchPool.push(touch);
		}
	}

	private static inline function dispatchTouchEvent(event:Event<Touch->Void>, touch:Touch, timestamp:Null<Int>):Void
	{
		#if (lime >= "8.4.0")
		if (timestamp != null)
		{
			event.__dispatchWithTimestamp(timestamp, touch);
			return;
		}
		#end
		event.dispatch(touch);
	}

	// Whether a mouse event from the host is being dispatched, which OpenFL's Window tells from one an application
	// dispatches on onMouseMove, onMouseDown or onMouseUp itself
	@:noCompletion private var __dispatchingHostMouse = false;

	private function dispatchMouse(mouse:WindowMouse):Void
	{
		final previous = __dispatchingHostMouse;
		__dispatchingHostMouse = true;
		try dispatchHostMouse(mouse) catch (error:haxe.Exception)
		{
			__dispatchingHostMouse = previous;
			throw error;
		}
		__dispatchingHostMouse = previous;
	}

	private function dispatchHostMouse(mouse:WindowMouse):Void
	{
		#if (lime >= "8.4.0")
		@:privateAccess System.__noteUserInput();
		#end
		#if (lime_stock_openfl || lime >= "8.4.0")
		// The count of the press or release being dispatched, as Lime's native application gives it, and 0 otherwise
		clickCount = switch (mouse.action)
		{
			case Button(_, _, _, _): mouse.clickCount ?? 0;
			default: 0;
		}
		#end
		#if (js && html5 && lime >= "8.4.0")
		switch (mouse.action)
		{
			case Button(_, _, x, y), Move(x, y): __backend.cacheMouse(x, y);
			default:
		}
		#end
		final canceled = switch (mouse.action)
		{
			case Boundary(entered):
				final signal = entered ? onEnter : onLeave;
				signal.dispatch();
				signal.canceled;
			case Button(true, button, x, y):
				#if (lime >= "8.4.0")
				if (mouse.timestamp != null) onMouseDown.__dispatchWithTimestamp(mouse.timestamp, x, y, button) else
				#end
				onMouseDown.dispatch(x, y, button);
				onMouseDown.canceled;
			case Button(false, button, x, y):
				#if (lime >= "8.4.0")
				if (mouse.timestamp != null) onMouseUp.__dispatchWithTimestamp(mouse.timestamp, x, y, button) else
				#end
				onMouseUp.dispatch(x, y, button);
				onMouseUp.canceled;
			case Move(x, y):
				#if (lime >= "8.4.0")
				if (mouse.timestamp != null) onMouseMove.__dispatchWithTimestamp(mouse.timestamp, x, y) else
				#end
				onMouseMove.dispatch(x, y);
				onMouseMove.canceled;
			case MoveRelative(x, y):
				#if (lime >= "8.4.0")
				if (mouse.timestamp != null) onMouseMoveRelative.__dispatchWithTimestamp(mouse.timestamp, x, y) else
				#end
				onMouseMoveRelative.dispatch(x, y);
				onMouseMoveRelative.canceled;
			case Wheel(x, y, mode):
				final wheelMode:MouseWheelMode = switch (mode)
				{
					case WindowWheelMode.PIXELS: PIXELS;
					case WindowWheelMode.LINES: LINES;
					case WindowWheelMode.PAGES: PAGES;
					default: UNKNOWN;
				};
				#if (lime >= "8.4.0" && !(js && html5))
				// Whole steps, adding the fractions touchpads and smooth wheels give up until they make one, unless the
				// application takes the fractions
				if (!preciseMouseWheel && mouse.wheelSteps != null)
				{
					// The platform's own whole steps
					x = mouse.wheelSteps.x;
					y = mouse.wheelSteps.y;
				}
				else if (!preciseMouseWheel)
				{
					wheelRemainderX += x;
					wheelRemainderY += y;
					x = wheelRemainderX < 0 ? Math.fceil(wheelRemainderX) : Math.ffloor(wheelRemainderX);
					y = wheelRemainderY < 0 ? Math.fceil(wheelRemainderY) : Math.ffloor(wheelRemainderY);
					wheelRemainderX -= x;
					wheelRemainderY -= y;
				}
				#end
				#if (lime >= "8.4.0")
				if (mouse.timestamp != null) onMouseWheel.__dispatchWithTimestamp(mouse.timestamp, x, y, wheelMode) else
				#end
				onMouseWheel.dispatch(x, y, wheelMode);
				onMouseWheel.canceled;
		}
		#if (lime_stock_openfl || lime >= "8.4.0")
		clickCount = 0;
		#end
		if (canceled && mouse.preventDefault != null) mouse.preventDefault();
	}

	public function close():Void
	{
		if (host.events.closed || requestingClose) return;
		requestingClose = true;
		try
		{
			onClose.dispatch();
			if (!onClose.canceled) host.operations.close();
		}
		catch (error:haxe.Exception)
		{
			requestingClose = false;
			throw error;
		}
		requestingClose = false;
	}

	public function alert(message:String = null, title:String = null):Void
	{
		if (!host.events.closed && host.operations.alert != null) host.operations.alert(message, title);
	}

	public function warpMouse(x:Int, y:Int):Void
	{
		if (!host.events.closed && host.operations.warpMouse != null) host.operations.warpMouse(x, y);
	}

	#if (lime >= "8.4.0")
	/**
		Shows an image as the mouse cursor. On native targets the cursor is one
		for the application, shown over each of its windows, whichever window
		set it. `cursor` is then `CUSTOM`, until it is set to another cursor;
		setting it back to `CUSTOM` shows the last image set again.

		Supported on native desktop targets and HTML5. Most platforms show a
		cursor up to 32×32 pixels as it is, and may scale a larger one.
		@param image The cursor's pixels.
		@param hotSpotX The horizontal position, in the image, of the point that
		clicks.
		@param hotSpotY The vertical position, in the image, of the point that
		clicks.
		@return Whether the cursor could be made.
	**/
	public function setCustomCursor(image:Image, hotSpotX:Int = 0, hotSpotY:Int = 0):Bool
	{
		if (image == null || image.buffer == null || hotSpotX < 0 || hotSpotY < 0 || hotSpotX >= image.width || hotSpotY >= image.height)
		{
			return false;
		}
		if (host.events.closed || host.operations.setCustomCursor == null) return false;
		// The image alone, in R, G, B, A bytes, where it is part of a larger buffer or in another format
		final pixels:haxe.io.Bytes = image.getPixels(image.rect, lime.graphics.PixelFormat.RGBA32);
		if (pixels == null) return false;
		if (!host.operations.setCustomCursor(pixels, 0, image.width, image.height, image.width * 4, hotSpotX, hotSpotY)) return false;
		host.setCursor(Custom);
		return true;
	}

	private function get_minimizeOnFocusLoss():Bool
	{
		return host.operations.minimizeOnFocusLoss == null || host.operations.minimizeOnFocusLoss(null);
	}

	private function set_minimizeOnFocusLoss(value:Bool):Bool
	{
		if (!host.events.closed && host.operations.minimizeOnFocusLoss != null) host.operations.minimizeOnFocusLoss(value);
		return get_minimizeOnFocusLoss();
	}
	#end

	public function setIcon(image:Image):Void
	{
		if (image?.buffer == null) return;
		#if (js && html5)
		lime._internal.graphics.ImageCanvasUtil.convertToCanvas(image);
		final canvas:js.html.CanvasElement = cast image.buffer.src;
		if (canvas == null) return;
		final document = js.Browser.document;
		final link:js.html.LinkElement = cast (document.querySelector("link[rel*='icon']") ?? document.createLinkElement());
		link.type = "image/x-icon";
		link.rel = "shortcut icon";
		link.href = canvas.toDataURL("image/x-icon");
		document.head.appendChild(link);
		#elseif openfl_flight_desktop_window_icon
		if (host.events.closed || host.operations.setIcon == null) return;
		// Lime gives the window the full backing image, including pixels outside a view.
		final source = new Image(image.buffer);
		if (source.width <= 0 || source.height <= 0 || source.width > Std.int(0x1FFFFFFF / source.height)) return;
		if (source.buffer.data == null || source.buffer.data.length < source.width * source.height * 4) return;
		host.operations.setIcon(source.getPixels(source.rect, RGBA32), source.width, source.height);
		#end
	}

	public function resize(width:Int, height:Int):Void
	{
		if (host.events.closed) return;
		host.operations.resize(clampSize(width, minWidth, maxWidth), clampSize(height, minHeight, maxHeight));
	}

	public function readPixels(rect:Rectangle = null):Image
	{
		if (context == null) return null;
		#if (js && html5)
		final webgl:js.html.webgl.RenderingContext = cast context.webgl;
		final canvas:js.html.CanvasElement = cast (context.canvas2D?.canvas ?? webgl?.canvas);
		if (canvas == null) return null;
		final bounds = new Rectangle(0, 0, canvas.width, canvas.height);
		rect = rect == null ? bounds : rect.intersection(bounds, rect);
		if (Std.int(rect.width) <= 0 || Std.int(rect.height) <= 0) return null;
		final copy = canvas.ownerDocument.createCanvasElement();
		copy.width = Std.int(rect.width);
		copy.height = Std.int(rect.height);
		copy.getContext2d().drawImage(canvas, -rect.x, -rect.y);
		return Image.fromCanvas(copy);
		#elseif (openfl_flight_native_host && (hl || cpp))
		#if (lime_vulkan && lime >= "8.4.0")
		if (context.vulkan != null) return readVulkanPixels(rect);
		#end
		final cairo = host.operations.context()?.cairo;
		final gl = cairo == null ? context.gl : null;
		if (cairo == null && gl == null) return readCapturedPixels(rect);
		final fullWidth = cairo?.width ?? Std.int(width * scale);
		final fullHeight = cairo?.height ?? Std.int(height * scale);
		final bounds = new Rectangle(0, 0, fullWidth, fullHeight);
		if (cairo != null && rect != null) rect = rect.intersection(bounds);
		final view = rect ?? bounds;
		final columns = Std.int(view.width);
		final rows = Std.int(view.height);
		if (columns <= 0 || rows <= 0 || 4.0 * columns * rows > 0x7FFFFFFF) return null;
		final pixels = Bytes.alloc(columns * rows * 4);
		if (cairo != null)
		{
			if (4.0 * fullWidth * fullHeight > 0x7FFFFFFF) return null;
			final source = Bytes.alloc(fullWidth * fullHeight * 4);
			cairo.copyPixels(source);
			for (row in 0...rows)
			{
				final offset = ((Std.int(view.y) + row) * fullWidth + Std.int(view.x)) * 4;
				pixels.blit(row * columns * 4, source, offset, columns * 4);
			}
		}
		else
		{
			if (!readGL(gl, Std.int(view.x), Std.int(fullHeight - view.y - view.height), columns, rows, pixels)) return null;
		}
		final buffer = new ImageBuffer(UInt8Array.fromBytes(pixels), columns, rows, 32, RGBA32);
		buffer.premultiplied = cairo != null;
		return new Image(buffer);
		#else
		return null;
		#end
	}

	#if (openfl_flight_native_host && (hl || cpp) && lime_vulkan && lime >= "8.4.0")
	/**
		As Lime reads a Vulkan window: the last frame a VKRenderer presented to it, as RGBA, or, where nothing has been
		presented, an empty image.
	**/
	private function readVulkanPixels(rect:Rectangle):Image
	{
		final handle = @:privateAccess context.vulkan.__windowHandle;
		final size = Bytes.alloc(8);
		var buffer:ImageBuffer = null;
		if (@:privateAccess lime._internal.backend.native.NativeCFFI.lime_flight_vulkan_window_read_pixels(handle, rect == null ? 0 : rect.x,
			rect == null ? 0 : rect.y, rect == null ? 0 : rect.width, rect == null ? 0 : rect.height, rect != null, size))
		{
			final columns = size.getInt32(0);
			final rows = size.getInt32(4);
			final pixels = Bytes.alloc(columns * rows * 4);
			if (@:privateAccess lime._internal.backend.native.NativeCFFI.lime_flight_vulkan_window_take_pixels(handle, pixels))
				buffer = new ImageBuffer(UInt8Array.fromBytes(pixels), columns, rows, 32, RGBA32);
		}
		if (buffer == null) buffer = new ImageBuffer(new UInt8Array(Bytes.alloc(0)));
		buffer.format = RGBA32;
		return new Image(buffer);
	}
	#end

	#if (openfl_flight_native_host && (hl || cpp))
	private function readCapturedPixels(rect:Rectangle):Image
	{
		final capture = host.operations.capture;
		final size = capture?.size();
		if (size == null) return null;
		final width = rect == null ? size.width : Std.int(rect.width);
		final height = rect == null ? size.height : Std.int(rect.height);
		if (width <= 0 || height <= 0 || 4.0 * width * height > 0x7FFFFFFF) return null;
		final x = rect == null ? 0 : Std.int(rect.x);
		final y = rect == null ? 0 : size.height - Std.int(size.height - rect.y - rect.height) - height;
		final view = new Rectangle(x, y, width, height).intersection(new Rectangle(0, 0, size.width, size.height));
		final pixels = Bytes.alloc(width * height * 4);
		if (!view.isEmpty())
		{
			final columns = Std.int(view.width);
			final rows = Std.int(view.height);
			final crop = columns == width && rows == height ? pixels : Bytes.alloc(columns * rows * 4);
			if (!capture.read(Std.int(view.x), Std.int(view.y), columns, rows, crop)) return null;
			if (crop != pixels)
			{
				final left = Std.int(view.x) - x;
				final top = Std.int(view.y) - y;
				for (row in 0...rows)
					pixels.blit(((top + row) * width + left) * 4, crop, row * columns * 4, columns * 4);
			}
		}
		final buffer = new ImageBuffer(UInt8Array.fromBytes(pixels), width, height, 32, RGBA32);
		buffer.premultiplied = true;
		return new Image(buffer);
	}

	private static function readGL(gl:lime._internal.flight.NativeGLCommands, x:Int, y:Int, columns:Int, rows:Int, output:Bytes):Bool
	{
		// As Lime 8.4 (#2649): the window's own context, and its own frame, whichever context is current and whatever
		// framebuffer its context has bound
		gl.makeCurrent();
		final readFramebuffer = gl.getInteger(0x8CAA); // GL_READ_FRAMEBUFFER_BINDING
		if (readFramebuffer != 0) gl.bindFramebuffer(0x8CA8, 0); // GL_READ_FRAMEBUFFER
		var read = false;
		try
		{
			read = readGLFrame(gl, x, y, columns, rows, output);
		}
		catch (error:Dynamic)
		{
			if (readFramebuffer != 0) gl.bindFramebuffer(0x8CA8, readFramebuffer);
			throw error;
		}
		if (readFramebuffer != 0) gl.bindFramebuffer(0x8CA8, readFramebuffer);
		return read;
	}

	private static function readGLFrame(gl:lime._internal.flight.NativeGLCommands, x:Int, y:Int, columns:Int, rows:Int, output:Bytes):Bool
	{
		final pixelBytes = columns * 4;
		final alignment = gl.getInteger(0x0D05); // GL_PACK_ALIGNMENT
		final rowLength = gl.getInteger(0x0D02); // GL_PACK_ROW_LENGTH
		final skipRows = gl.getInteger(0x0D03); // GL_PACK_SKIP_ROWS
		final skipPixels = gl.getInteger(0x0D04); // GL_PACK_SKIP_PIXELS
		final packBuffer = gl.getInteger(0x88ED); // GL_PIXEL_PACK_BUFFER_BINDING
		if (alignment <= 0 || rowLength < 0 || skipRows < 0 || skipPixels < 0) return false;
		final stride = Math.fceil(4.0 * (rowLength == 0 ? columns : rowLength) / alignment) * alignment;
		final offset = skipRows * stride + 4.0 * skipPixels;
		final singleRow = stride < pixelBytes;
		final size = offset + (singleRow ? 0 : (rows - 1) * stride) + pixelBytes;
		if (size > 0x7FFFFFFF) return false;
		final source = Bytes.alloc(Std.int(size));
		if (packBuffer != 0) gl.bindBuffer(0x88EB, null); // GL_PIXEL_PACK_BUFFER
		try
		{
			if (!singleRow) gl.readPixels(x, y, columns, rows, gl.RGBA, gl.UNSIGNED_BYTE, source);
			for (row in 0...rows)
			{
				if (singleRow) gl.readPixels(x, y + row, columns, 1, gl.RGBA, gl.UNSIGNED_BYTE, source);
				final start = Std.int(offset + (singleRow ? 0 : row * stride));
				output.blit((rows - row - 1) * pixelBytes, source, start, pixelBytes);
			}
		}
		catch (error:Dynamic)
		{
			if (packBuffer != 0) gl.bindBuffer(0x88EB, packBuffer);
			throw error;
		}
		if (packBuffer != 0) gl.bindBuffer(0x88EB, packBuffer);
		return true;
	}
	#end

	public function setMinSize(width:Int, height:Int):Void
	{
		if (host.setSizeLimit(true, width, height))
		{
			final size = host.operations.measure();
			if (size.width < width || size.height < height) resize(size.width, size.height);
		}
	}

	public function setMaxSize(width:Int, height:Int):Void
	{
		if (host.setSizeLimit(false, width, height))
		{
			final size = host.operations.measure();
			if (size.width > width || size.height > height) resize(size.width, size.height);
		}
	}

	private static function clampSize(value:Int, minimum:Int, maximum:Int):Int
	{
		if (value < minimum) return minimum;
		if (value > maximum) return maximum;
		return value;
	}

	public function toString():String return "[object Window]";

	public function focus():Void
	{
		if (!host.events.closed && host.operations.focus != null) host.operations.focus();
	}

	#if (lime >= "8.4.0")
	/**
		Asks for the user's attention, by flashing the window's taskbar button or
		bouncing its Dock icon. Where the window is already in front, this does
		nothing.

		Supported on native desktop targets and AIR.

		@param mode How long to flash, or `CANCEL` to stop.
		@return Whether the window could be flashed.
	**/
	public function flash(mode:WindowFlashMode = BRIEFLY):Bool
	{
		return !host.events.closed && host.operations.flash != null && host.operations.flash(mode);
	}

	/**
		Puts this window just above `window`, without activating it. Returns
		whether the system moved it.

		Supported on Windows, macOS and X11. On X11 the window manager decides,
		and may not do it. On macOS a window that is hidden or minimised is not
		ordered, nor ordered against one that is, as the system would show it.
	**/
	public function orderAbove(window:Window):Bool
	{
		return __order(window, true);
	}

	/**
		Puts this window just below `window`, without activating it. Returns
		whether the system moved it.

		Supported on Windows, macOS and X11, as `orderAbove` describes.
	**/
	public function orderBelow(window:Window):Bool
	{
		return __order(window, false);
	}

	/**
		Puts this window behind the application's other windows and those of
		other applications. Returns whether the system moved it.

		Supported on Windows, macOS and X11. On macOS a window that is hidden or
		minimised is not ordered, as `orderAbove` describes.
	**/
	public function orderToBack():Bool
	{
		return !host.events.closed && host.operations.order != null && host.operations.order(null, false);
	}

	/**
		Moves the window with the pointer until the left button is released, as
		dragging its title bar does, for a window without one or a custom title
		bar. Call it from `onMouseDown`, while the button is down; it returns
		`false` when the button is already up.

		On Windows and macOS this returns once the button is released, and the
		release is still dispatched. On X11 the window manager moves the window
		after this returns.

		Supported on Windows, macOS and X11.
	**/
	public function startMove():Bool
	{
		return !host.events.closed && host.operations.startMoveResize != null && host.operations.startMoveResize(0);
	}

	/**
		Resizes the window from `edge` with the pointer until the left button
		is released, as dragging that edge or corner does. Call it from
		`onMouseDown`, as `startMove` describes. macOS keeps the window within
		its minimum and maximum size.

		Supported on Windows, macOS and X11.
	**/
	public function startResize(edge:WindowEdge):Bool
	{
		if ((edge : Int) <= 0) return false;
		return !host.events.closed && host.operations.startMoveResize != null && host.operations.startMoveResize(edge);
	}

	private function __order(window:Window, above:Bool):Bool
	{
		if (window == null || window == this || host.events.closed || window.host.events.closed || host.operations.order == null) return false;
		final other = window.host.operations.identity;
		return other != null && host.operations.order(other, above);
	}
	#end

	#if (lime >= "8.4.0")
	/**
		Drags `data` out of the window, to another of its windows or another
		application. Call it while the left mouse button is down, as from an
		`onMouseDown` or `onMouseMove` listener.

		Supported where `DragData.isSupported` is `true`. On HTML5 the browser
		starts the drag as the mouse moves, and carries text, HTML and URLs
		only; call it from `onMouseDown` there. `image` and the offsets are used
		where the browser allows.

		On Windows the system runs the drag in a loop of its own, so this call
		returns once the drag has ended. Frames
		and timers go on during the drag, as they do while a window is resized.

		@param data The data to drag, made with `new DragData()`.
		@param image What follows the pointer, or `null` for the system's own.
		@param offsetX Where the pointer is in `image`, from its left.
		@param offsetY Where the pointer is in `image`, from its top.
		@param actions The actions a drop target may take, as `DropAction` flags.
		@return The action the drop took, or `NONE` when the drag was canceled,
		refused, or could not start.
	**/
	public function doDragDrop(data:DragData, image:Image = null, offsetX:Int = 0, offsetY:Int = 0, actions:DropAction = COPY):Future<DropAction>
	{
		if (data == null || data.__items == null) return Future.withValue(DropAction.NONE);
		return __backend.drag.doDragDrop(data, image, offsetX, offsetY, actions);
	}

	#end

	public function move(x:Int, y:Int):Void
	{
		if (host.events.closed) return;
		if (host.operations.move != null) host.operations.move(x, y);
		logicalX = x;
		logicalY = y;
	}

	private function get_cursor():MouseCursor
	{
		return switch (host.cursor)
		{
			case Auto: DEFAULT;
			case Arrow: ARROW;
			case Hidden: null;
			case Text: TEXT;
			case Wait: WAIT;
			case Crosshair: CROSSHAIR;
			case Progress, WaitArrow: WAIT_ARROW;
			case ResizeNorthWestSouthEast: RESIZE_NWSE;
			case ResizeNorthEastSouthWest: RESIZE_NESW;
			case ResizeHorizontal: RESIZE_WE;
			case ResizeVertical: RESIZE_NS;
			case Move: MOVE;
			case Pointer: POINTER;
			#if (lime >= "8.4.0")
			case NotAllowed: NOT_ALLOWED;
			#else
			case NotAllowed: ARROW;
			#end
			case Custom: CUSTOM;
		};
	}

	private function set_cursor(value:MouseCursor):MouseCursor
	{
		final style:WindowCursor = switch (value)
		{
			case DEFAULT: Auto;
			case ARROW: Arrow;
			case null: Hidden;
			case TEXT: Text;
			case WAIT: Wait;
			case CROSSHAIR: Crosshair;
			case WAIT_ARROW: WaitArrow;
			case RESIZE_NWSE: ResizeNorthWestSouthEast;
			case RESIZE_NESW: ResizeNorthEastSouthWest;
			case RESIZE_WE: ResizeHorizontal;
			case RESIZE_NS: ResizeVertical;
			case MOVE: Move;
			case POINTER: Pointer;
			#if (lime >= "8.4.0")
			case NOT_ALLOWED: NotAllowed;
			#end
			case CUSTOM: Custom;
		};
		host.setCursor(style);
		return cursor;
	}

	private function get_x():Int
	{
		return host.operations.position == null ? logicalX : host.operations.position().x;
	}

	private function set_x(value:Int):Int
	{
		move(value, y);
		return x;
	}

	private function get_y():Int
	{
		return host.operations.position == null ? logicalY : host.operations.position().y;
	}

	private function set_y(value:Int):Int
	{
		move(x, value);
		return y;
	}

	private function get_frameRate():Float
	{
		#if (js && html5)
		final active = application.window ?? this;
		final rate = active.host.operations.getFrameRate();
		if (rate <= 0) return 60;
		return rate == 1 ? 0 : Math.min(rate, 60);
		#else
		return host.operations.getFrameRate();
		#end
	}

	private function set_frameRate(value:Float):Float
	{
		#if (js && html5)
		if (application.window == this) host.operations.setFrameRate(browserHostFrameRate(value));
		return value;
		#else
		return host.operations.setFrameRate(value);
		#end
	}

	#if (js && html5)
	@:allow(lime._internal.backend.flight.LimeWebWindow)
	private static function browserHostFrameRate(rate:Float):Float
	{
		// Lime uses the browser cadence at 60 and one update per second at zero.
		if (rate >= 60) return 0;
		return rate > 0 ? rate : 1;
	}
	#end

	private inline function get_hidden():Bool return !host.operations.getVisible();
	private function get_display():Display
	{
		#if (js && html5)
		return System.getDisplay(0);
		#elseif (openfl_flight_desktop_display_modes && (hl || cpp))
		return host.events.closed ? null : @:privateAccess System.makeDisplay(host.operations.displays?.get(-1));
		#else
		return null;
		#end
	}

	private function get_displayMode():DisplayMode
	{
		#if (js && html5)
		return System.getDisplay(0)?.currentMode;
		#elseif (openfl_flight_native_host && (hl || cpp))
		if (!host.events.closed) updateDisplayMode(windowDisplayMode, host.operations.displays?.getMode());
		return windowDisplayMode;
		#else
		return null;
		#end
	}

	private function set_displayMode(value:DisplayMode):DisplayMode
	{
		#if (openfl_flight_native_host && (hl || cpp))
		final displays = host.operations.displays;
		if (!host.events.closed && displays != null && value != null && displays.setMode({
			width: value.width,
			height: value.height,
			refreshRate: value.refreshRate,
			pixelFormat: cast value.pixelFormat
		}))
		{
			final mode = displays.getMode();
			updateDisplayMode(windowDisplayMode, mode);
			#if hl
			updateDisplayMode(value, mode);
			#end
		}
		return windowDisplayMode;
		#else
		return value;
		#end
	}

	#if (openfl_flight_native_host && (hl || cpp))
	private function updateDisplayMode(target:DisplayMode, mode:lime._internal.flight.DisplayInfo.DisplayModeInfo):Void
	{
		if (mode == null) return;
		target.width = mode.width;
		target.height = mode.height;
		target.refreshRate = mode.refreshRate;
		target.pixelFormat = cast mode.pixelFormat;
	}
	#end

	private function get_mouseLock():Bool
		return !host.events.closed && host.operations.getMouseLock != null && host.operations.getMouseLock();

	private function set_mouseLock(value:Bool):Bool
	{
		if (!host.events.closed && host.operations.setMouseLock != null) host.operations.setMouseLock(value);
		return value;
	}

	#if (lime >= "8.4.0")
	private var __appearance:WindowAppearance = null;
	private var __keyboardGrab = false;
	private var __mouseRect:Rectangle = null;

	private function get_appearance():WindowAppearance
	{
		if (__appearance == null) __appearance = switch (host.appearance)
		{
			case "light": LIGHT;
			case "dark": DARK;
			default: SYSTEM;
		}
		return __appearance;
	}

	private function set_appearance(value:WindowAppearance):WindowAppearance
	{
		if (value != SYSTEM && value != LIGHT && value != DARK) return __appearance;
		__appearance = value;
		if (!host.events.closed && host.operations.setAppearance != null)
			host.operations.setAppearance(value == DARK ? 2 : value == LIGHT ? 1 : 0);
		#if (js && html5 && lime >= "8.4.0")
		__backend.setAppearance();
		#end
		return value;
	}

	private function get_effectiveAppearance():WindowAppearance
	{
		if (host.events.closed || host.operations.getAppearance == null) return SYSTEM;
		return switch (host.operations.getAppearance())
		{
			case 1: LIGHT;
			case 2: DARK;
			default: SYSTEM;
		}
	}

	private inline function get_keyboardGrab():Bool return __keyboardGrab;

	private function set_keyboardGrab(value:Bool):Bool
	{
		// Kept where the window system grabbed the keyboard; elsewhere it stays false
		if (host.events.closed || host.operations.setKeyboardGrab == null) return __keyboardGrab = false;
		if (host.operations.setKeyboardGrab(value)) return __keyboardGrab = value;
		#if (lime >= "8.4.0" && !(js && html5))
		// SDL 3 keeps a grab asked for while the window hasn't the focus, and takes the keys when it gains it
		// (SDL_SetWindowKeyboardGrab); Flight's Winit host can only grab for a focused window, so it is asked again then
		if (value && __keyboardFocus != this) return __keyboardGrab = true;
		#end
		return __keyboardGrab = false;
	}

	private inline function get_mouseRect():Rectangle return __mouseRect == null ? null : __mouseRect.clone();

	private function set_mouseRect(value:Rectangle):Rectangle
	{
		if (host.events.closed || host.operations.setMouseRect == null) return value;
		final applied = value == null || value.width <= 0 || value.height <= 0 ? host.operations.setMouseRect(0, 0, 0, 0)
			: host.operations.setMouseRect(Std.int(value.x), Std.int(value.y), Std.int(value.width), Std.int(value.height));
		__mouseRect = value == null || value.width <= 0 || value.height <= 0 || !applied ? null : value.clone();
		return value;
	}

	private function get_nativeHandle():WindowHandle
	{
		if (host.events.closed || host.operations.nativeHandle == null) return null;
		final value = host.operations.nativeHandle();
		if (value == null) return null;
		return @:privateAccess new WindowHandle(value.kind, haxe.Int64.fromFloat(value.handle), haxe.Int64.fromFloat(value.display));
	}

	private var __alwaysOnTop:Null<Bool> = null;

	private inline function get_alwaysOnTop():Bool return __alwaysOnTop ?? host.alwaysOnTop;

	private function set_alwaysOnTop(value:Bool):Bool
	{
		// Kept where the window system can keep it; elsewhere it stays false, as Lime's does
		if (host.events.closed || host.operations.setAlwaysOnTop == null) return __alwaysOnTop = false;
		host.operations.setAlwaysOnTop(value);
		return __alwaysOnTop = value;
	}
	#end

	private inline function get_opacity():Float return host.operations.getOpacity == null ? 1.0 : host.operations.getOpacity();
	private function set_opacity(value:Float):Float
	{
		if (!host.events.closed && host.operations.setOpacity != null) host.operations.setOpacity(value);
		return value;
	}
	private inline function get_fullscreen():Bool
		return !host.events.closed && host.operations.getFullscreen != null && host.operations.getFullscreen();
	private inline function set_fullscreen(value:Bool):Bool
		return !host.events.closed && host.operations.setFullscreen != null && host.operations.setFullscreen(value);
	private inline function get_maximized():Bool return host.operations.getPlacement != null && host.operations.getPlacement() == Maximized;
	private inline function get_minimized():Bool return host.operations.getPlacement != null && host.operations.getPlacement() == Minimized;
	private inline function set_maximized(value:Bool):Bool
		return !host.events.closed && host.operations.setPlacement != null && host.operations.setPlacement(value ? Maximized : Normal) == Maximized;
	private inline function set_minimized(value:Bool):Bool
		return !host.events.closed && host.operations.setPlacement != null && host.operations.setPlacement(value ? Minimized : Normal) == Minimized;
	private inline function get_borderless():Bool return host.borderless;
	private inline function set_borderless(value:Bool):Bool return host.setBorderless(value);
	private inline function get_resizable():Bool return host.resizable;
	private inline function set_resizable(value:Bool):Bool return host.setResizable(value);
	private inline function get_minWidth():Int return Std.int(host.minimumSize?.width ?? 0);
	private inline function get_minHeight():Int return Std.int(host.minimumSize?.height ?? 0);
	private inline function get_maxWidth():Int return Std.int(host.maximumSize?.width ?? 0x7FFFFFFF);
	private inline function get_maxHeight():Int return Std.int(host.maximumSize?.height ?? 0x7FFFFFFF);
	private inline function get_title():String return host.operations.getTitle();
	private inline function set_title(value:String):String return host.operations.setTitle(value);
	private inline function get_visible():Bool return host.operations.getVisible();
	private inline function set_visible(value:Bool):Bool return host.operations.setVisible(value);
	#if (lime >= "8.4.0")
	@:noCompletion private function get_vsyncMode():lime.app.VSyncMode
	{
		return (application != null) ? application.vsyncMode : lime.app.VSyncMode.OFF;
	}

	@:noCompletion private function set_vsyncMode(value:lime.app.VSyncMode):lime.app.VSyncMode
	{
		if (application != null)
		{
			application.vsyncMode = value;
			return application.vsyncMode;
		}
		return value;
	}
	#end
	private inline function get_width():Int return host.operations.measure().width;
	private inline function get_height():Int return host.operations.measure().height;
	private inline function get_scale():Float return host.operations.measure().scale;
	#if (lime >= "8.4.0")
	@:noCompletion private var __menu:Menu;

	@:noCompletion private inline function get_menu():Menu
	{
		return __menu;
	}

	// No desktop host here has a window menu bar (Linux has none, by ruling no GTK), so a native window keeps the
	// menu as a model only; the browser draws it in the page (HTML5Menu)
	@:noCompletion private static function get_supportsMenu():Bool
	{
		#if (lime_cffi && !macro)
		return (lime._internal.backend.native.NativeMenu.getSupport() & lime._internal.backend.native.NativeMenu.SUPPORT_WINDOW) != 0;
		#elseif (js && html5)
		return true;
		#else
		return false;
		#end
	}

	@:noCompletion private function set_menu(value:Menu):Menu
	{
		if (value != __menu)
		{
			if (__menu != null) __menu.__windows.remove(this);
			__menu = value;
			if (value != null) value.__windows.push(this);

			__backend.setMenu(value);
		}

		return value;
	}

	@:noCompletion private function get_dropTarget():Bool
	{
		return __backend.drag.getDropTarget();
	}

	@:noCompletion private function set_dropTarget(value:Bool):Bool
	{
		return __backend.drag.setDropTarget(value);
	}
	#end

	#if !(js && html5)
	// Whether the fullscreen shortcut's key was released since it last toggled, as Lime's native application keeps
	// it: a key held down repeats its press, and toggles once
	@:noCompletion private static var __fullscreenShortcutReleased = true;

	@:noCompletion private inline function get_textInputReturnKey():TextInputReturnKey
	{
		return __textInputReturnKey;
	}

	@:noCompletion private function set_textInputReturnKey(value:TextInputReturnKey):TextInputReturnKey
	{
		if (value == null) value = DEFAULT;

		if (__textInputReturnKey != value)
		{
			__textInputReturnKey = value;
			if (host != null && host.operations.setTextInputType != null) host.operations.setTextInputType(__textInputType, __textInputReturnKey);
		}

		return value;
	}

	@:noCompletion private inline function get_textInputType():TextInputType
	{
		return __textInputType;
	}

	@:noCompletion private function set_textInputType(value:TextInputType):TextInputType
	{
		if (value == null) value = TEXT;

		if (__textInputType != value)
		{
			__textInputType = value;
			if (host != null && host.operations.setTextInputType != null) host.operations.setTextInputType(__textInputType, __textInputReturnKey);
		}

		return value;
	}

	/**
		The desktop fullscreen shortcut, as Lime's native application handles it after `onKeyDown`: Alt+Enter on
		Windows and Linux, Ctrl+Cmd+F on macOS, with either side's modifiers and whatever locks are on, unless the key
		press was canceled
	**/
	@:noCompletion private function __handleFullscreenShortcut(down:Bool, keyCode:KeyCode, modifier:KeyModifier, canceled:Bool):Void
	{
		#if mac
		if (keyCode != KeyCode.F) return;
		final shortcut = (modifier.ctrlKey && modifier.metaKey) && (!modifier.altKey && !modifier.shiftKey);
		#else
		if (keyCode != KeyCode.RETURN) return;
		final shortcut = modifier.altKey && (!modifier.ctrlKey && !modifier.shiftKey && !modifier.metaKey);
		#end

		if (!down)
		{
			__fullscreenShortcutReleased = true;
		}
		else if (__fullscreenShortcutReleased && shortcut)
		{
			__fullscreenShortcutReleased = false;
			if (!canceled) fullscreen = !fullscreen;
		}
	}
	#end

	@:noCompletion private function get___backend():lime._internal.backend.flight.LimeWindowBackend
	{
		if (__backendShim == null) __backendShim = new lime._internal.backend.flight.LimeWindowBackend(this);
		return __backendShim;
	}

	#if (lime >= "8.4.0")
	@:noCompletion private static function get_supportsScreenKeyboard():Bool
	{
		#if (js && html5)
		return lime._internal.backend.flight.WebScreenKeyboard.supported();
		#elseif (android || ios)
		return true;
		#elseif linux
		// As SDL 2 on X11, which takes the Steam Deck's on-screen keyboard for one
		return Sys.getEnv("SteamDeck") == "1";
		#else
		return false;
		#end
	}

	@:noCompletion private function get_screenKeyboardRect():Rectangle
	{
		return __screenKeyboardRect.clone();
	}

	@:noCompletion private inline function get_screenKeyboardShown():Bool
	{
		return __screenKeyboardShown;
	}

	// The keyboard on the screen, as the backend reports it, dispatched where it changed
	@:noCompletion private function __setScreenKeyboard(shown:Bool, x:Float, y:Float, width:Float, height:Float):Void
	{
		var rect = __screenKeyboardRect;

		if (shown)
		{
			if (__screenKeyboardShown && rect.x == x && rect.y == y && rect.width == width && rect.height == height) return;

			__screenKeyboardShown = true;
			rect.setTo(x, y, width, height);
			onScreenKeyboardShow.dispatch();
		}
		else if (__screenKeyboardShown)
		{
			__screenKeyboardShown = false;
			rect.setEmpty();
			onScreenKeyboardHide.dispatch();
		}
	}
	#end

	private inline function get_textInputEnabled():Bool return host.operations.textInputEnabled();
	private inline function set_textInputEnabled(value:Bool):Bool return host.operations.setTextInputEnabled(value);

	private function set_minWidth(value:Int):Int
	{
		setMinSize(value, minHeight);
		return minWidth;
	}

	private function set_minHeight(value:Int):Int
	{
		setMinSize(minWidth, value);
		return minHeight;
	}

	private function set_maxWidth(value:Int):Int
	{
		setMaxSize(value, maxHeight);
		return maxWidth;
	}

	private function set_maxHeight(value:Int):Int
	{
		setMaxSize(maxWidth, value);
		return maxHeight;
	}

	public function setTextInputRect(value:Rectangle):Rectangle
	{
		if (!host.events.closed && host.operations.setTextInputRect != null) host.operations.setTextInputRect(value);
		return value;
	}

	private function set_width(value:Int):Int
	{
		resize(value, height);
		return width;
	}

	private function set_height(value:Int):Int
	{
		resize(width, value);
		return height;
	}
}
