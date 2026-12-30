package lime.app;

import lime.ui.Menu;
import lime._internal.flight.WindowHost;
import lime.graphics.RenderContext;
import lime.media.AudioManager;
import lime.system.Orientation;
import lime.system.System;
#if (js && html5)
import lime.system.Sensor;
import lime.system.SensorType;
#if (flight || flight_esm)
import lime._internal.flight.BrowserAccelerometer;
#end
#end
import lime.ui.Gamepad;
import lime.ui.GamepadAxis;
import lime.ui.GamepadButton;
import lime.ui.Joystick;
import lime.ui.JoystickHatPosition;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import lime.ui.MouseButton;
import lime.ui.MouseWheelMode;
import lime.ui.Touch;
import lime.ui.Window;
import lime.ui.WindowAttributes;
import lime.utils.Preloader;
import lime._internal.backend.flight.FramePacing;
#if (js && html5 && flight_esm)
import lime._internal.backend.flight.LimeWebWindow;
#elseif (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.DesktopWindowCreationError;
import lime._internal.backend.flight.LimeDesktopWindow;
import lime._internal.flight.DesktopLoopWindow;
#end

/** The application and modules associated with the active Flight window. **/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime.ui.Window)
@:access(lime.ui.Menu)
class Application extends Module
{
	public static var current(default, null):Application;

	/**
		Whether the application has its own menu bar, set using `menu`.

		This is `true` on macOS, where the menu bar belongs to the application
		rather than to its windows, and on HTML5, where windows without a menu
		of their own show it. Elsewhere, use `Window.menu` when
		`Window.supportsMenu` is `true`.
	**/
	public static var supportsMenu(get, never):Bool;

	/**
		The menu bar of the application, or `null` for the default menu bar.

		On macOS, the submenu of the first item becomes the application menu,
		which is titled with the application name. Other top-level items should
		have submenus. Changes to the menu are applied immediately.

		On macOS, the menu starts as a copy of the default menu bar, with its
		About, Hide, Services, Quit and Window items, so that items can be added
		to it. Those items still do what they do on the default menu bar, and are
		selected as other items are, although canceling `onSelect` does not stop
		them. Setting `null` restores the default.

		Has no visible effect where `Application.supportsMenu` is `false`.
	**/
	public var menu(get, set):Menu;

	@:noCompletion private var __menu:Menu;

	/** The device's orientation. **/
	public var deviceOrientation(get, never):Orientation;
	public var meta:Map<String, String>;
	public var modules(default, null):Array<IModule>;
	/**
		Advanced frame pacing options for the current application.
		On native targets, these settings apply to the shared
		application main loop.
	**/
	public var frameOptions(get, set):FrameOptions;

	/**
		The current frame pacing profile for this application.
		On native targets, this controls the shared application
		main loop strategy. See `FrameProfile` for how it combines with
		`frameOptions`, `vsyncMode` and `Window.frameRate`.
	**/
	public var frameProfile(get, set):FrameProfile;

	/**
		The requested vertical-sync behavior for this application.
		On native targets, this applies to the shared application
		render loop and active windows.
	**/
	public var vsyncMode(get, set):VSyncMode;
	/** Milliseconds since the preceding update, including fractions. **/
	public var frameDeltaTime(default, null):Float = 0;
	/** Whole milliseconds since the preceding update, with rounding carried to the next update. **/
	public var onUpdate = new Event<Int->Void>();
	public var onCreateWindow = new Event<Window->Void>();

	/**
		Dispatched when the orientation of the display has changed.
	**/
	public var onDisplayOrientationChange = new Event<Int->Orientation->Void>();

	/**
		Dispatched when the orientation of the device has changed. Typically,
		the display and device orientation values are the same. However, if the
		display orientation is locked to portrait or landscape, the display and
		device orientations may be different.
	**/
	public var onDeviceOrientationChange = new Event<Orientation->Void>();

	public var preloader(get, null):Preloader;
	public var window(get, null):Window;
	public var windows(get, null):Array<Window>;

	private final __preloader:Preloader;
	#if !(js && html5)
	// When the timers were paused, as a window was deactivated, in System.__getTimer() milliseconds; -1 while they run
	@:noCompletion private var __timersPausedAt:Float = -1;
	#end
	@:noCompletion private var __frameRate:Float = 60;
	@:noCompletion private var __frameConfigured = false;
	@:noCompletion private var __frameOptions:FrameOptions;
	@:noCompletion private var __frameProfile:FrameProfile = FrameProfile.BALANCED;
	// What the application set before its first window, which the window's attributes then leave alone (Lime 8.4.0)
	@:noCompletion private var __frameOptionsSet:FrameOptions;
	@:noCompletion private var __frameProfileSet = false;
	@:noCompletion private var __vsyncModeSet = false;
	@:noCompletion private var __vsyncMode:VSyncMode = VSyncMode.OFF;
	// What Lime's native backend does with the configuration, for the desktop loop
	@:noCompletion private final __pacing = new FramePacing();
	// What threads hand to the main thread is handed over in each update. Where frames come at
	// an idle rate it is handed over between them as well, with no update or render, by this.
	@:noCompletion private var __onDeliver = new Event<Void->Void>();
	#if (hl || cpp)
	// The shape of Lime's native backend, whose handlers feed the windows' hosts as Flight's events do
	@:noCompletion private var __backend:lime._internal.backend.native.NativeApplication;
	#end
	#if (js && html5)
	private final accelerometer:Sensor;
	#if (flight || flight_esm)
	private var releaseAccelerometer:Void->Void;
	#end
	#end
	@:noCompletion private var __window:Window;
	@:noCompletion private var __windows:Array<Window> = [];
	@:noCompletion private var __windowCreationError:String;
	// The windows by their `id`, as Lime's native backend finds the window an event is for
	@:noCompletion private final __windowByID:Map<Int, Window> = new Map();
	#if (js && html5 && flight_esm)
	private var webRunning = false;
	#elseif (openfl_flight_native_host && (hl || cpp))
	// Every desktop window the loop runs: Lime's own, and OpenFL's, which add themselves (__addDesktopLoopWindow)
	private final desktopWindows:Array<DesktopLoopWindow> = [];
	private var desktopRunning = false;
	// When the loop last ran a frame, as FramePacing.now (Lime 8.4) or haxe.Timer.stamp counts it
	private var desktopLastFrame = 0.0;
	// When the last update ran, which its delta time is measured from; desktopLastFrame is where it was due
	private var desktopLastUpdate = 0.0;
	private var desktopFrameRate = 60.0;
	#end
	#if (openfl_flight_native_host && (hl || cpp))
	private var displayOrientation:lime._internal.flight.DesktopDisplayOrientation;
	#end
	#if (openfl_flight_native_host && (hl || cpp))
	// The desktop services held for what the application uses before or without a window, such as the clipboard and
	// the screen timeout, as Lime starts SDL as the application is made
	private var retainedServices:lime._internal.flight.DesktopServices;
	private var retainedServicesClosed = false;
	// The project's company and file name, which lime's ApplicationMain sets before it makes the application, so the
	// desktop services (and with them the sound device) start as the application is made, as Lime 8.4.0's
	// NativeApplication starts SDL and AudioManager opens its device there. The services' storage and preferences
	// are named after them, so without them (an application made by other code) the services start with the first
	// window or the first use, once the application's meta is set
	@:noCompletion private static var __startupMeta:Map<String, String>;
	private static inline var AUDIO_PUMP_SECONDS:Float = 0.01;
	#end
	#if (openfl_flight_native_host && (hl || cpp))
	private var screenTimeoutAttached = false;
	#end
	private var touchCallbacksAttached = false;
	private var controllerCallbacksAttached = false;
	private var dispatchingExit = false;
	private var frameDeltaRemainder:Float = 0;
	private final gamepadCallbacks = new Map<Gamepad, Void->Void>();
	private final joystickCallbacks = new Map<Joystick, Void->Void>();

	private static function __init__():Void
	{
		WindowHost.observeOpened((host, metadata) -> bindHost(host, metadata));
	}

	@:allow(lime._internal.backend.flight.ApplicationBootstrap)
	private static function bindHost(host:WindowHost, metadata:Map<String, String>):Application
	{
		final application = current == null ? new Application() : current;
		if (metadata != null) application.meta = metadata;
		application.bind(host);
		return application;
	}

	public function new()
	{
		super();
		if (current == null) current = this;
		meta = new Map();
		modules = [];
		#if (hl || cpp)
		__backend = new lime._internal.backend.native.NativeApplication(this);
		#end
		#if (openfl_flight_native_host && (hl || cpp))
		__startDesktopServices();
		#end
		AudioManager.init();
		#if (js && html5)
		accelerometer = Sensor.registerSensor(SensorType.ACCELEROMETER, 0);
		#end
		__registerLimeModule(this);
		__preloader = new Preloader();
		__preloader.onProgress.add(onPreloadProgress);
		__preloader.onComplete.add(onPreloadComplete);
		attachTouchCallbacks();
		attachControllerCallbacks();
		onExit.add(_ -> {
			#if (js && html5 && (flight || flight_esm))
			if (releaseAccelerometer != null)
			{
				releaseAccelerometer();
				releaseAccelerometer = null;
			}
			#end
			#if (openfl_flight_native_host && (hl || cpp))
			retainedServicesClosed = true;
			screenTimeoutAttached = false;
			if (retainedServices != null)
			{
				final services = retainedServices;
				retainedServices = null;
				services.release();
			}
			#end
			detachTouchCallbacks();
			detachControllerCallbacks();
			AudioManager.shutdown();
		}, false, -1000);
	}

	public function addModule(module:IModule):Void
	{
		module.__registerLimeModule(this);
		modules.push(module);
	}

	/** Creates a new window, or returns `null` if the native window could not be opened. **/
	public function createWindow(attributes:WindowAttributes):Window
	{
		__windowCreationError = null;
		#if (js && html5 && flight_esm)
		final host = LimeWebWindow.open(attributes ?? {});
		#elseif (openfl_flight_native_host && (hl || cpp))
		final desktop = openDesktopWindow(attributes);
		if (desktop == null) return null;
		final host = desktop.host;
		#end
		#if ((js && html5 && flight_esm) || (openfl_flight_native_host && (hl || cpp)))
		try
		{
			final window = bind(host);
			#if (js && html5 && flight_esm)
			if (webRunning && !host.events.closed) host.operations.exec();
			#else
			desktop.watchClose(() -> window.close());
			#end
			return window;
		}
		catch (error:Dynamic)
		{
			try host.operations.close() catch (_:Dynamic) {}
			throw error;
		}
		#else
		throw new haxe.Exception("Creating a Lime window requires the Flight desktop or browser host.");
		#end
	}

	#if (openfl_flight_native_host && (hl || cpp))
	// As Lime 8.4's native window: the context attributes a window has are what it was given, with the defaults of
	// what it wasn't, and the vertical sync it starts with
	@:noCompletion private function __fillContextAttributes(attributes:WindowAttributes):Void
	{
		final context:lime.graphics.RenderContextAttributes = attributes.context != null ? attributes.context : {};
		attributes.context = context;
		final vsyncMode = __resolveVSyncMode(attributes);
		final transparent = attributes.transparent == true;
		if (!Reflect.hasField(context, "antialiasing")) context.antialiasing = 0;
		if (transparent) context.background = null;
		else if (!Reflect.hasField(context, "background")) context.background = 0;
		if (!Reflect.hasField(context, "colorDepth")) context.colorDepth = transparent ? 32 : 24;
		else if (transparent && context.colorDepth < 32) context.colorDepth = 32;
		if (!Reflect.hasField(context, "depth")) context.depth = true;
		if (!Reflect.hasField(context, "hardware")) context.hardware = true;
		if (!Reflect.hasField(context, "stencil")) context.stencil = true;
		if (!Reflect.hasField(context, "vsyncMode") || context.vsyncMode == null) context.vsyncMode = vsyncMode;
		context.vsync = vsyncMode != VSyncMode.OFF;
		if (context.type == lime.graphics.RenderContextType.CAIRO) context.hardware = false;
	}

	// Opens a desktop window the loop runs, or gives null with the reason in __windowCreationError
	private function openDesktopWindow(attributes:WindowAttributes):LimeDesktopWindow
	{
		attributes = attributes ?? {};
		__fillContextAttributes(attributes);
		__seedFrameConfiguration(attributes);
		final desktop = try new LimeDesktopWindow(attributes ?? {}, meta, () -> runDesktop(),
			value -> desktopFrameRate = __setFrameRateFromWindow(value))
		catch (error:DesktopWindowCreationError)
		{
			var detail = error.detail ?? error.message;
			// The Flight SDL diagnostic prefixes the platform message with its failing stage.
			if (StringTools.startsWith(detail, "flight-host-sdl "))
			{
				final separator = " failed: ";
				final stageEnd = detail.indexOf(separator);
				if (stageEnd >= 0) detail = detail.substr(stageEnd + separator.length);
			}
			__windowCreationError = detail;
			return null;
		};
		desktopWindows.push(desktop);
		desktop.host.events.subscribeClose(() -> desktopWindows.remove(desktop));
		return desktop;
	}

	// The desktop window a window's host belongs to
	@:allow(lime._internal.backend.flight.LimeWindowBackend)
	@:allow(lime._internal.backend.native.NativeApplication)
	private function __desktopWindow(window:Window):LimeDesktopWindow
	{
		for (desktop in desktopWindows) if (desktop.host == window.host) return Std.downcast(desktop, LimeDesktopWindow);
		return null;
	}
	#end

	#if (openfl_flight_native_host && (hl || cpp))
	// A window the loop runs that Lime did not open itself, as OpenFL's are; the loop stops running it once its host
	// closes
	@:noCompletion private function __addDesktopLoopWindow(desktop:DesktopLoopWindow):Void
	{
		if (desktopWindows.contains(desktop)) return;
		desktopWindows.push(desktop);
		desktop.host.events.subscribeClose(() -> desktopWindows.remove(desktop));
	}

	@:noCompletion private function __removeDesktopLoopWindow(desktop:DesktopLoopWindow):Void
	{
		desktopWindows.remove(desktop);
	}

	// Whether the loop keeps running with no window open; OpenFL keeps it running, as AIR's applications do, while an
	// exit with no windows was refused
	@:noCompletion private function __desktopLoopContinues():Bool
	{
		return false;
	}

	// The exit code that ends the loop, or null while it runs; OpenFL ends it with NativeApplication.exit's code
	@:noCompletion private function __desktopLoopExitCode():Null<Int>
	{
		return null;
	}

	// Runs a frame now, outside the loop's pacing, and paces the next one from it: one update, then every window's
	// render, as the loop's own frames. OpenFL runs one where a press and its release came in the same turn
	@:noCompletion private function __runDesktopFrameNow():Void
	{
		if (desktopWindows.length == 0) return;
		final now = __pacing.now();
		desktopWindows[0].host.update.dispatch(now - desktopLastUpdate);
		for (desktop in desktopWindows.copy()) desktop.render();
		desktopLastFrame = now;
		desktopLastUpdate = now;
	}

	// The host of a window made with `new Window(application, attributes)`, as OpenFL's Window is made; as Lime's
	// native window, one that cannot be opened ends the constructor
	@:allow(lime.ui.Window)
	private function __openWindowHost(attributes:WindowAttributes):WindowHost
	{
		__windowCreationError = null;
		final desktop = openDesktopWindow(attributes);
		if (desktop == null) throw new haxe.Exception('Could not create a window: $__windowCreationError');
		return desktop.host;
	}
	#end

	/** Executes the application through the Flight host. **/
	public function exec():Int
	{
		current = this;
		// Lime polls controllers from its main loop, however its windows were made: stock OpenFL makes
		// its own, which do not pass through bind().
		Gamepad.__start();
		#if (openfl_flight_native_host && (hl || cpp))
		if (__windows.length == 0 && __windowCreationError != null)
		{
			try Sys.stderr().writeString('Could not create a window: $__windowCreationError\n') catch (_:haxe.Exception) {}
			System.exit(1);
			return 1;
		}
		#end
		#if (js && html5 && (flight || flight_esm))
		if (releaseAccelerometer == null && Reflect.hasField(js.Browser.window, "Accelerometer"))
			releaseAccelerometer = BrowserAccelerometer.subscribe((x, y, z) -> {
				@:privateAccess accelerometer.__update(x, y, z);
			});
		#end
		#if (js && html5 && flight_esm)
		webRunning = true;
		for (window in __windows.copy()) if (!window.host.events.closed) window.host.operations.exec();
		return 0;
		#else
		#if (openfl_flight_native_host && (hl || cpp))
		if (desktopWindows.length > 0) return runDesktop();
		#end
		return __window == null ? 0 : __window.host.operations.exec();
		#end
	}

	#if (openfl_flight_native_host && (hl || cpp))
	private function runDesktop():Int
	{
		if (desktopRunning) return 0;
		desktopRunning = true;
		try
		{
			final events = sys.thread.Thread.current().events;
			// Paced as Lime 8.4's native loop is, by the frame profile, options and frame rate (FramePacing)
			desktopLastFrame = __pacing.now();
			desktopLastUpdate = desktopLastFrame;
			// The idle callback runs once in each wait for a frame, and again while it asks to
			var idleDue = true;
			// Where the host can wait for its events, the loop waits for them as Lime's does, and other threads end
			// the wait when they ask for a frame or a delivery, or add an event for the main thread
			final waits = desktopWindows[0].waitsForEvents();
			if (waits)
			{
				FramePacing.waitForEvents = milliseconds -> {
					if (desktopWindows.length > 0) desktopWindows[0].waitForEvents(milliseconds);
				};
				FramePacing.wake = () -> lime._internal.flight.DesktopWindow.wakeEvents();
			}
			while (__desktopLoopExitCode() == null && (desktopWindows.length > 0 || __desktopLoopContinues()))
			{
				if (desktopWindows.length == 0)
				{
					// No window is open and the loop continues (__desktopLoopContinues): the main thread's events run,
					// and the loop waits for the next. Started services are pumped here, as a window pumps them, and
					// while a voice is fed on each pump the wait is short enough to keep it fed
					if (retainedServices != null && retainedServices.isStarted()) retainedServices.pump();
					final next = events.progress();
					if (__desktopLoopExitCode() != null || desktopWindows.length > 0) continue;
					final feeding = lime._internal.flight.AudioDevice.desktop?.needsPump() == true;
					switch (next)
					{
						case Now:
						case Never | AnyTime(null): if (feeding) events.wait(AUDIO_PUMP_SECONDS) else events.wait();
						case At(time) | AnyTime(time):
							final wait = Math.max(0, time - Sys.time());
							events.wait(feeding ? Math.min(wait, AUDIO_PUMP_SECONDS) : wait);
					}
					continue;
				}
				final primary = desktopWindows[0];
				for (desktop in desktopWindows.copy()) desktop.pump(desktop == primary);
				// Drags over and out of windows, which X11 gives on a connection of their own
				lime._internal.backend.flight.WindowDragDrop.pump(this);
				// Local servers and connections, read and written on threads of their own, are polled each pass
				if (lime._internal.backend.native.NativeApplication.__updateLocalSockets != null)
					lime._internal.backend.native.NativeApplication.__updateLocalSockets();
				// WebSockets are read and written on each pass too, once there are any
				if (lime._internal.backend.native.NativeApplication.__updateWebSockets != null)
					lime._internal.backend.native.NativeApplication.__updateWebSockets();
				// Web views' engines run, and what the views reported is dispatched, on each pass too, once there are any
				if (lime._internal.backend.native.NativeApplication.__updateWebViews != null)
					lime._internal.backend.native.NativeApplication.__updateWebViews();
				// What file watchers heard is delivered between frames, as they ask
				if (lime._internal.backend.native.NativeApplication.__pollFileWatchers != null)
					lime._internal.backend.native.NativeApplication.__pollFileWatchers();
				// What the location reported is dispatched on each pass, as Lime's loop updates it
				if (lime._internal.backend.native.NativeApplication.__updateGeolocation != null)
					lime._internal.backend.native.NativeApplication.__updateGeolocation();
				if (desktopWindows.length == 0) continue;
				var seen = false;
				for (desktop in desktopWindows) if (desktop.seen) seen = true;
				// As Lime's loop runs them: timers and the main thread's events run with each update, and between
				// updates only where frames come at an idle or background rate, where the next update may be far off
				var timerDue = Math.POSITIVE_INFINITY;
				if (__pacing.timedBetweenFrames(seen)) timerDue = runEvents(events);
				if (desktopWindows.length == 0) continue;
				final due = __pacing.nextFrame(desktopLastFrame, seen);
				final now = __pacing.now();
				// What threads handed over is delivered as soon as it is asked for, between frames as well
				if (__pacing.takeDelivery()) __onDeliver.dispatch();
				if (now >= due)
				{
					__pacing.takeRequest();
					// What a listener threw where the system would have dropped it comes out of the next update
					lime._internal.backend.native.NativeApplication.throwDeferredException();
					runEvents(events);
					if (desktopWindows.length == 0) continue;
					desktopWindows[0].host.update.dispatch(now - desktopLastUpdate);
					for (desktop in desktopWindows.copy()) desktop.render();
					// As Lime's SDLApplication::AdvanceNextUpdate: a frame keeps the place it was due at, so frames that
					// start a little late (a wait ends on a whole millisecond, after the wake) stay evenly apart. One
					// that starts a whole period late, or with no rate, starts the count afresh: nothing is made up
					// for with a burst, and the next is a whole period away.
					final period = __pacing.rate(seen);
					desktopLastFrame = period > 0 && now - due < 1000 / period ? due : now;
					desktopLastUpdate = now;
					idleDue = true;
				}
				else if (desktopWindows.length > 0)
				{
					#if (hl || cpp)
					if (idleDue)
					{
						idleDue = __backend.__idle(due - now);
						continue;
					}
					#end
					// An event added for the main thread only cuts a wait short where events run between frames. Elsewhere
					// they run with the next frame, so the event watcher's word that one was added (started once a frame
					// rate is idle, and kept) is answered then; left set, it would end every wait until that frame and
					// spin the loop
					if (!__pacing.timedBetweenFrames(seen)) FramePacing.takeEventsAdded();
					__pacing.wait(Math.min(due, timerDue), waitCap());
				}
			}
			if (waits)
			{
				FramePacing.waitForEvents = null;
				FramePacing.wake = null;
			}
		}
		catch (error:haxe.Exception)
		{
			desktopRunning = false;
			for (desktop in desktopWindows.copy()) try desktop.close() catch (_:haxe.Exception) {}
			throw error;
		}
		desktopRunning = false;
		return __desktopLoopExitCode() ?? 0;
	}

	/**
		Runs the main thread's event loop, which runs every timer that is due, and returns when the next is due, in
		the milliseconds of `FramePacing.now`
	**/
	private function runEvents(events:sys.thread.EventLoop):Float
	{
		FramePacing.takeEventsAdded();
		// The loop is run only when something is due: running it blocks the thread an instant, even with nothing due
		var next = lime._internal.flight.NativeWorkerLoop.hasDueEvents(events) ? events.progress() : lime._internal.flight.NativeWorkerLoop.nextEventTime(events);
		// What the events added as they ran is run now, as the event loop's answer missed it. A timer that is always
		// due still runs once a turn
		if (FramePacing.takeEventsAdded() && !next.match(Now)) next = events.progress();
		final now = __pacing.now();
		// The event loop reports an event due now once it has run one; when the next is really due is read from its
		// timers, so the loop doesn't turn again only to find nothing due
		if (next.match(Now)) next = lime._internal.flight.NativeWorkerLoop.nextEventTime(events);
		return switch (next)
		{
			case Now: now;
			case At(time): now + Math.max(0, (time - Sys.time()) * 1000);
			case AnyTime(time) if (time != null): now + Math.max(0, (time - Sys.time()) * 1000);
			default: Math.POSITIVE_INFINITY;
		}
	}

	/**
		The longest the loop waits for its host's events before it polls what has no host event to end the wait:
		local sockets and file watchers each turn while there are any, WebSockets and web views as often as their poll
		delays ask (each turn while a WebSocket is open, as Lime's loop does), and drags over windows, which X11 gives
		on a connection of its own, at least 20 times a second
	**/
	private function waitCap():Float
	{
		final poll = __pacing.pollInterval * 1000;
		if (lime._internal.backend.native.NativeApplication.__updateLocalSockets != null
			|| lime._internal.backend.native.NativeApplication.__pollFileWatchers != null) return poll;
		var cap = 50.0;
		final webSockets = @:privateAccess lime._internal.backend.native.NativeApplication.__webSocketsPollDelay;
		if (webSockets != null) cap = Math.min(cap, Math.max(webSockets(), poll));
		final webViews = @:privateAccess lime._internal.backend.native.NativeApplication.__webViewsPollDelay;
		if (webViews != null) cap = Math.min(cap, Math.max(webViews(), poll));
		return cap;
	}
	#end

	public function removeModule(module:IModule):Void
	{
		if (module == null) return;
		module.__unregisterLimeModule(this);
		modules.remove(module);
	}

	public function onGamepadAxisMove(gamepad:Gamepad, axis:GamepadAxis, value:Float):Void {}
	public function onGamepadButtonDown(gamepad:Gamepad, button:GamepadButton):Void {}
	public function onGamepadButtonUp(gamepad:Gamepad, button:GamepadButton):Void {}
	public function onGamepadConnect(gamepad:Gamepad):Void {}
	public function onGamepadDisconnect(gamepad:Gamepad):Void {}
	public function onJoystickAxisMove(joystick:Joystick, axis:Int, value:Float):Void {}
	public function onJoystickButtonDown(joystick:Joystick, button:Int):Void {}
	public function onJoystickButtonUp(joystick:Joystick, button:Int):Void {}
	public function onJoystickConnect(joystick:Joystick):Void {}
	public function onJoystickDisconnect(joystick:Joystick):Void {}
	public function onJoystickHatMove(joystick:Joystick, hat:Int, position:JoystickHatPosition):Void {}
	public function onKeyDown(keyCode:KeyCode, modifier:KeyModifier):Void {}
	public function onKeyUp(keyCode:KeyCode, modifier:KeyModifier):Void {}
	public function onModuleExit(code:Int):Void {}
	public function onMouseDown(x:Float, y:Float, button:MouseButton):Void {}
	public function onMouseMove(x:Float, y:Float):Void {}
	public function onMouseMoveRelative(x:Float, y:Float):Void {}
	public function onMouseUp(x:Float, y:Float, button:MouseButton):Void {}
	public function onMouseWheel(deltaX:Float, deltaY:Float, deltaMode:MouseWheelMode):Void {}
	public function onPreloadComplete():Void {}
	public function onPreloadProgress(loaded:Int, total:Int):Void {}
	public function onRenderContextLost():Void {}
	public function onRenderContextRestored(context:RenderContext):Void {}
	/** Called when the primary window receives a text composition update. **/
	public function onTextEdit(text:String, start:Int, length:Int):Void {}
	public function onTextInput(text:String):Void {}
	public function onTouchCancel(touch:Touch):Void {}
	public function onTouchEnd(touch:Touch):Void {}
	public function onTouchMove(touch:Touch):Void {}
	public function onTouchStart(touch:Touch):Void {}
	/** Called when the primary window is activated. **/
	public function onWindowActivate():Void {}
	public function onWindowClose():Void {}
	public function onWindowCreate():Void {}
	/** Called when the primary window is deactivated. **/
	public function onWindowDeactivate():Void {}
	/** Called when a file is dropped on the primary window. **/
	public function onWindowDropFile(file:String):Void {}
	/** Called when the mouse enters the primary window. **/
	public function onWindowEnter():Void {}
	/** Called when the primary window is exposed. **/
	public function onWindowExpose():Void {}
	public function onWindowFocusIn():Void {}
	public function onWindowFocusOut():Void {}
	public function onWindowFullscreen():Void {}
	/** Called when the mouse leaves the primary window. **/
	public function onWindowLeave():Void {}
	/** Called when the primary window is minimized. **/
	public function onWindowMinimize():Void {}
	public function onWindowMove(x:Float, y:Float):Void {}
	public function onWindowResize(width:Int, height:Int):Void {}
	/** Called when the primary window is restored. **/
	public function onWindowRestore():Void {}
	public function render(context:RenderContext):Void {}
	public function update(deltaTime:Int):Void {}

	@:noCompletion private override function __registerLimeModule(application:Application):Void
	{
		application.onUpdate.add(update);
		application.onExit.add(onModuleExit);
		#if lime_stock_openfl
		application.onExit.add(__onModuleExit, false, -1000);
		#end
	}

	@:noCompletion private override function __unregisterLimeModule(application:Application):Void
	{
		application.onUpdate.remove(update);
		application.onExit.remove(onModuleExit);
		#if lime_stock_openfl
		application.onExit.remove(__onModuleExit);
		#end
	}

	#if lime_stock_openfl
	@:noCompletion private function __onModuleExit(code:Int):Void
	{
		if (onExit.canceled) return;
		__unregisterLimeModule(this);
		if (current == this) current = null;
	}

	#end

	@:noCompletion private function __checkForAllWindowsClosed():Void
	{
		if (__windows.length == 0) __exit(0);
	}

	@:noCompletion private function __onWindowClose(window:Window):Void
	{
		if (__window == window && !window.onClose.canceled) onWindowClose();
	}

	// Attaches a window made with `new Window(application, attributes)`, as OpenFL's are; OpenFL's createWindow
	// lists it and binds the primary window's events, as stock OpenFL's does
	@:allow(lime.ui.Window)
	private function __attachWindowHost(window:Window):Void
	{
		final host = window.host;
		#if (openfl_flight_native_host && (hl || cpp))
		if (displayOrientation == null) displayOrientation = lime._internal.flight.DesktopDisplayOrientation.watch();
		#end
		host.update.subscribe(deltaTime -> {
			#if (openfl_flight_native_host && (hl || cpp))
			if (__window == window) displayOrientation?.drain((kind, index, orientation) -> __handleDisplayEvent(kind, index, orientation));
			#end
			dispatchFrameUpdate(deltaTime);
		});
		host.events.subscribeClose(() -> {
			__windows.remove(window);
			__windowByID.remove(window.id);
			if (__window == window) __window = null;
			if (window.__menu != null) window.__menu.__windows.remove(window);
			if (__windows.length == 0)
			{
				#if (openfl_flight_native_host && (hl || cpp))
				displayOrientation?.close();
				displayOrientation = null;
				#end
				// As stock Lime: OpenFL's override asks NativeApplication whether to exit
				__checkForAllWindowsClosed();
			}
		});
		#if (js && html5)
		if (webRunning && !host.events.closed) host.operations.exec();
		#elseif (openfl_flight_native_host && (hl || cpp))
		// As bind does for the windows it makes: the services, touches, controllers and, with the first window, sound
		retainedServicesClosed = false;
		attachTouchCallbacks();
		attachControllerCallbacks();
		if (__window == null)
		{
			AudioManager.init();
			AudioManager.openDefaultDevice();
		}
		__desktopWindow(window)?.watchClose(() -> window.close());
		#end
	}

	#if !(js && html5)
	@:noCompletion private function __pauseTimers():Void
	{
		// In whole milliseconds, as Lime's timer counts them
		__timersPausedAt = Math.ffloor(@:privateAccess System.__getTimer());
	}

	// The timers keep their periods across the pause: each is put off by the time it lasted, as Lime does
	@:noCompletion private function __resumeTimers():Void
	{
		if (__timersPausedAt < 0) return;
		final offset = Math.ffloor(@:privateAccess System.__getTimer()) - __timersPausedAt;
		__timersPausedAt = -1;
		// Only lime-flight's own haxe.Timer (lime_cffi, outside macros) keeps the running timers; the tools build uses Haxe's
		#if (lime_cffi && !macro)
		for (timer in @:privateAccess haxe.Timer.sRunningTimers) if (@:privateAccess timer.mRunning) @:privateAccess timer.mFireAt += offset;
		#end
	}
	#end

	/**
		A display's event, as Lime's native library gives them: 0 a display's orientation changed, 1 the device's, 2 a
		display was connected, 3 disconnected, 4 moved. The platform's events and Lime's native handler both come here.
	**/
	@:noCompletion private function __handleDisplayEvent(type:Int, display:Int, orientation:Int):Void
	{
		switch (type)
		{
			case 0:
				onDisplayOrientationChange.dispatch(display, cast orientation);
			case 1:
				onDeviceOrientationChange.dispatch(cast orientation);
			case 2:
				// The index is the connected display's as its event is read (DesktopDisplayOrientation): the display
				// overlay keeps a connect's SDL ID and finds its index then, and drops one that has gone again, as stock's
				// SDLApplication finds the display by what it is, so a display leaving in the same pump moves nothing
				final connected = lime.system.System.getDisplay(display);
				if (connected != null) lime.system.Display.onConnect.dispatch(connected);
			case 3:
				lime.system.Display.onDisconnect.dispatch(display);
			case 4:
				lime.system.Display.onMove.dispatch(display);
			default:
		}
	}

	private function dispatchFrameUpdate(deltaTime:Float):Void
	{
		frameDeltaTime = deltaTime;
		final elapsed = deltaTime + frameDeltaRemainder;
		final rounded = Math.round(elapsed);
		frameDeltaRemainder = elapsed - rounded;
		onUpdate.dispatch(rounded);
	}

	private function get_preloader():Preloader return __preloader;

	@:allow(lime.system.System)
	private function __exit(code:Int, ?complete:Void->Void):Void
	{
		if (dispatchingExit) return;
		dispatchingExit = true;
		try
		{
			onExit.dispatch(code);
			if (!onExit.canceled && complete != null) complete();
		}
		catch (error:Dynamic)
		{
			dispatchingExit = false;
			throw error;
		}
		dispatchingExit = false;
	}

	#if (openfl_flight_native_host && (hl || cpp))
	private function __startDesktopServices():Void
	{
		final startup = __startupMeta;
		if (startup == null || current != this || retainedServices != null) return;
		final storage = lime._internal.flight.SystemPaths.applicationStorageDirectory(startup);
		retainedServices = lime._internal.flight.DesktopServices.acquire(sys.FileSystem.absolutePath(storage), startup.get("file") ?? "MyApplication");
		retainedServices.start();
	}

	/** The desktop services, held until the application exits, or null once it is exiting **/
	@:allow(lime.system)
	private function __retainDesktopServices():lime._internal.flight.DesktopServices
	{
		if (retainedServicesClosed) return null;
		if (retainedServices == null)
		{
			final storage = lime._internal.flight.SystemPaths.applicationStorageDirectory(meta);
			retainedServices = lime._internal.flight.DesktopServices.acquire(sys.FileSystem.absolutePath(storage), meta?.get("file") ?? "MyApplication");
		}
		return retainedServices;
	}
	#end

	#if (openfl_flight_native_host && (hl || cpp))
	@:allow(lime.system.System)
	private function __retainScreenTimeoutVideo():Void
	{
		if (screenTimeoutAttached) return;
		final services = __retainDesktopServices();
		if (services == null) return;
		screenTimeoutAttached = true;
		lime._internal.flight.DesktopScreenTimeout.attach(services);
	}
	#end

	private function bind(host:WindowHost):Window
	{
		for (window in __windows) if (window.host == host) return window;
		#if (openfl_flight_native_host && (hl || cpp))
		retainedServicesClosed = false;
		#end
		attachTouchCallbacks();
		attachControllerCallbacks();
		@:privateAccess Window.bindingHost = host;
		final window = new Window(this, null);
		__windows.push(window);
		__windowByID.set(window.id, window);
		final primary = __window == null;
		if (primary)
		{
			AudioManager.init();
			AudioManager.openDefaultDevice();
			bindPrimary(window);
		}
		window.onClose.add(() -> {
			if (__window == window) onWindowClose();
		}, false, -10000);
		#if (openfl_flight_native_host && (hl || cpp))
		if (displayOrientation == null) displayOrientation = lime._internal.flight.DesktopDisplayOrientation.watch();
		#end
		host.update.subscribe(deltaTime -> {
			#if (openfl_flight_native_host && (hl || cpp))
			if (__window == window) displayOrientation?.drain((kind, index, orientation) -> __handleDisplayEvent(kind, index, orientation));
			#end
			dispatchFrameUpdate(deltaTime);
		});
		host.events.subscribeClose(() -> {
			__windows.remove(window);
			__windowByID.remove(window.id);
			if (__window == window) bindPrimary(__windows[0]);
			if (__windows.length == 0)
			{
				#if (openfl_flight_native_host && (hl || cpp))
				displayOrientation?.close();
				displayOrientation = null;
				#end
				__exit(host.operations.exitCode());
			}
		});
		if (primary) onWindowCreate();
		onCreateWindow.dispatch(window);
		Gamepad.__start();
		return window;
	}

	private function attachControllerCallbacks():Void
	{
		if (controllerCallbacksAttached) return;
		controllerCallbacksAttached = true;
		Gamepad.onConnect.add(handleGamepadConnect);
		for (gamepad in Gamepad.devices) handleGamepadConnect(gamepad);
		Joystick.onConnect.add(handleJoystickConnect);
		for (joystick in Joystick.devices) handleJoystickConnect(joystick);
	}

	private function detachControllerCallbacks():Void
	{
		controllerCallbacksAttached = false;
		Gamepad.onConnect.remove(handleGamepadConnect);
		Joystick.onConnect.remove(handleJoystickConnect);
		for (release in gamepadCallbacks) release();
		gamepadCallbacks.clear();
		for (release in joystickCallbacks) release();
		joystickCallbacks.clear();
	}

	private function handleGamepadConnect(gamepad:Gamepad):Void
	{
		onGamepadConnect(gamepad);
		if (!gamepad.connected || !controllerCallbacksAttached) return;
		final axisMove = onGamepadAxisMove.bind(gamepad);
		final buttonDown = onGamepadButtonDown.bind(gamepad);
		final buttonUp = onGamepadButtonUp.bind(gamepad);
		final releaseControls = () -> {
			gamepad.onAxisMove.remove(axisMove);
			gamepad.onButtonDown.remove(buttonDown);
			gamepad.onButtonUp.remove(buttonUp);
		};
		final disconnect = () -> {
			gamepadCallbacks.remove(gamepad);
			releaseControls();
			onGamepadDisconnect(gamepad);
		};
		gamepad.onAxisMove.add(axisMove);
		gamepad.onButtonDown.add(buttonDown);
		gamepad.onButtonUp.add(buttonUp);
		gamepad.onDisconnect.add(disconnect, true);
		gamepadCallbacks.set(gamepad, () -> {
			releaseControls();
			gamepad.onDisconnect.remove(disconnect);
		});
	}

	private function handleJoystickConnect(joystick:Joystick):Void
	{
		onJoystickConnect(joystick);
		if (!joystick.connected || !controllerCallbacksAttached) return;
		final axisMove = onJoystickAxisMove.bind(joystick);
		final buttonDown = onJoystickButtonDown.bind(joystick);
		final buttonUp = onJoystickButtonUp.bind(joystick);
		final hatMove = onJoystickHatMove.bind(joystick);
		final releaseControls = () -> {
			joystick.onAxisMove.remove(axisMove);
			joystick.onButtonDown.remove(buttonDown);
			joystick.onButtonUp.remove(buttonUp);
			joystick.onHatMove.remove(hatMove);
		};
		final disconnect = () -> {
			joystickCallbacks.remove(joystick);
			releaseControls();
			onJoystickDisconnect(joystick);
		};
		joystick.onAxisMove.add(axisMove);
		joystick.onButtonDown.add(buttonDown);
		joystick.onButtonUp.add(buttonUp);
		joystick.onHatMove.add(hatMove);
		joystick.onDisconnect.add(disconnect, true);
		joystickCallbacks.set(joystick, () -> {
			releaseControls();
			joystick.onDisconnect.remove(disconnect);
		});
	}

	private function attachTouchCallbacks():Void
	{
		if (touchCallbacksAttached) return;
		touchCallbacksAttached = true;
		Touch.onCancel.add(onTouchCancel);
		Touch.onEnd.add(onTouchEnd);
		Touch.onMove.add(onTouchMove);
		Touch.onStart.add(onTouchStart);
	}

	private function detachTouchCallbacks():Void
	{
		touchCallbacksAttached = false;
		Touch.onCancel.remove(onTouchCancel);
		Touch.onEnd.remove(onTouchEnd);
		Touch.onMove.remove(onTouchMove);
		Touch.onStart.remove(onTouchStart);
	}

	private function bindPrimary(window:Window):Void
	{
		final previous = __window;
		if (previous != null)
		{
			previous.onActivate.remove(onWindowActivate);
			previous.onDeactivate.remove(onWindowDeactivate);
			previous.onDropFile.remove(onWindowDropFile);
			previous.onEnter.remove(onWindowEnter);
			previous.onExpose.remove(onWindowExpose);
			previous.onFocusIn.remove(onWindowFocusIn);
			previous.onFocusOut.remove(onWindowFocusOut);
			previous.onFullscreen.remove(onWindowFullscreen);
			previous.onKeyDown.remove(onKeyDown);
			previous.onKeyUp.remove(onKeyUp);
			previous.onLeave.remove(onWindowLeave);
			previous.onMinimize.remove(onWindowMinimize);
			previous.onMouseDown.remove(onMouseDown);
			previous.onMouseMove.remove(onMouseMove);
			previous.onMouseMoveRelative.remove(onMouseMoveRelative);
			previous.onMouseUp.remove(onMouseUp);
			previous.onMouseWheel.remove(onMouseWheel);
			previous.onMove.remove(onWindowMove);
			previous.onRender.remove(render);
			previous.onRenderContextLost.remove(onRenderContextLost);
			previous.onRenderContextRestored.remove(onRenderContextRestored);
			previous.onResize.remove(onWindowResize);
			previous.onRestore.remove(onWindowRestore);
			previous.onTextEdit.remove(onTextEdit);
			previous.onTextInput.remove(onTextInput);
		}
		__window = window;
		if (window == null) return;
		window.onActivate.add(onWindowActivate);
		window.onDeactivate.add(onWindowDeactivate);
		window.onDropFile.add(onWindowDropFile);
		window.onEnter.add(onWindowEnter);
		window.onExpose.add(onWindowExpose);
		window.onFocusIn.add(onWindowFocusIn);
		window.onFocusOut.add(onWindowFocusOut);
		window.onFullscreen.add(onWindowFullscreen);
		window.onKeyDown.add(onKeyDown);
		window.onKeyUp.add(onKeyUp);
		window.onLeave.add(onWindowLeave);
		window.onMinimize.add(onWindowMinimize);
		window.onMouseDown.add(onMouseDown);
		window.onMouseMove.add(onMouseMove);
		window.onMouseMoveRelative.add(onMouseMoveRelative);
		window.onMouseUp.add(onMouseUp);
		window.onMouseWheel.add(onMouseWheel);
		window.onMove.add(onWindowMove);
		window.onRender.add(render);
		window.onRenderContextLost.add(onRenderContextLost);
		window.onRenderContextRestored.add(onRenderContextRestored);
		window.onResize.add(onWindowResize);
		window.onRestore.add(onWindowRestore);
		window.onTextEdit.add(onTextEdit);
		window.onTextInput.add(onTextInput);
	}

	/**
		Configure the frame pacing profile, optional pacing overrides,
		and optional vertical-sync mode at runtime.
	**/
	public function configureFrameTiming(profile:FrameProfile, ?options:FrameOptions, ?vsyncMode:VSyncMode):Void
	{
		__setFrameConfiguration(profile, options, vsyncMode);
	}

	/**
		Asks for a frame: an update, and a render of each window.

		It is for applications that set `FrameOptions.idleFrameRate` to draw only
		when something changes. The frame comes once the events being handled have
		been, and no sooner than the frame rate allows after the last one, so asking
		on every mouse move still draws no more than `Window.frameRate` frames a
		second. Asking several times before the frame comes gives one frame. An
		application that animates asks again from each update, and gets its frames
		at the frame rate.

		It can be called from any thread, which wakes an application that is
		waiting, as when work on another thread ends with something to show.

		Without an idle frame rate, frames already come as often as the frame rate
		allows, and this changes nothing. While every window is minimised or
		hidden, frames keep to `FrameOptions.backgroundFrameRate`. On HTML5 the
		frame comes with the browser's next animation frame. Flash and AIR frames
		follow the stage frame rate, where this does nothing.
	**/
	public function requestFrame():Void
	{
		__pacing.request();
	}

	// Asks for `__onDeliver`, for something that waits to be handed over on the main thread.
	// From any thread. It brings no frame: a listener that changes what is drawn asks for one.
	@:noCompletion private function __requestDelivery():Void
	{
		__pacing.requestDelivery();
	}

	@:noCompletion private inline function get_frameOptions():FrameOptions return __copyFrameOptions(__frameOptions);
	@:noCompletion private inline function get_frameProfile():FrameProfile return __frameProfile;
	@:noCompletion private inline function get_vsyncMode():VSyncMode return __vsyncMode;

	@:noCompletion private function set_frameOptions(value:FrameOptions):FrameOptions
	{
		__setFrameConfiguration(null, value, null);
		return __copyFrameOptions(__frameOptions);
	}

	@:noCompletion private function set_frameProfile(value:FrameProfile):FrameProfile
	{
		__setFrameConfiguration(value, null, null);
		return __frameProfile;
	}

	@:noCompletion private function set_vsyncMode(value:VSyncMode):VSyncMode
	{
		__setFrameConfiguration(null, null, value);
		return __vsyncMode;
	}

	// Sets those that aren't null. Before the first window this leaves the frame rate, and what else isn't set, to
	// the window's attributes
	@:noCompletion private function __setFrameConfiguration(profile:FrameProfile, options:FrameOptions, vsyncMode:VSyncMode):Void
	{
		if (!__frameConfigured)
		{
			if (profile != null) __frameProfileSet = true;
			if (vsyncMode != null) __vsyncModeSet = true;
			if (options != null)
			{
				if (__frameOptionsSet == null) __frameOptionsSet = {};
				for (field in Reflect.fields(options))
				{
					Reflect.setField(__frameOptionsSet, field, Reflect.field(options, field));
				}
			}
		}

		__applyFrameConfiguration(profile, options, vsyncMode, false);
	}

	@:noCompletion private function __applyFrameConfiguration(profile:FrameProfile, ?options:FrameOptions, ?vsyncMode:VSyncMode, lock:Bool):Void
	{
		__frameProfile = (profile != null) ? profile : __frameProfile;
		__frameOptions = __normalizeFrameOptions(options, __frameOptions);
		__vsyncMode = (vsyncMode != null) ? vsyncMode : __vsyncMode;
		if (lock) __frameConfigured = true;
		// An application made without its constructor has no pacing, as stock's has no backend
		if (__pacing == null) return;
		__pacing.configure(__frameProfile, __frameRate, __copyFrameOptions(__frameOptions));
		__pacing.setVSyncMode(__vsyncMode);
		#if (openfl_flight_native_host && (hl || cpp) && lime_vulkan)
		// As Lime's lime_application_set_vsync_mode: every Vulkan window's next swapchain takes it at once
		@:privateAccess lime._internal.backend.native.NativeCFFI.lime_flight_vulkan_set_vsync_mode(switch (__vsyncMode)
		{
			case ON: 1;
			case ADAPTIVE: 2;
			case AUTO: 3;
			default: 0;
		});
		#end
	}

	@:noCompletion private function __copyFrameOptions(value:FrameOptions):FrameOptions
	{
		if (value == null)
		{
			return {
				timePrecision: TimePrecision.AUTO,
				busyWait: BusyWaitMode.AUTO,
				uncapMode: UncapMode.OFF,
				backgroundFrameRate: 30,
				idleFrameRate: 0
			};
		}

		return {
			timePrecision: value.timePrecision,
			busyWait: value.busyWait,
			uncapMode: value.uncapMode,
			backgroundFrameRate: Reflect.hasField(value, "backgroundFrameRate") ? value.backgroundFrameRate : 30,
			idleFrameRate: Reflect.hasField(value, "idleFrameRate") ? value.idleFrameRate : 0
		};
	}

	@:noCompletion private function __normalizeFrameOptions(value:FrameOptions, fallback:FrameOptions):FrameOptions
	{
		var base = __copyFrameOptions(fallback);
		if (value == null) return base;
		if (Reflect.hasField(value, "timePrecision")) base.timePrecision = value.timePrecision;
		if (Reflect.hasField(value, "busyWait")) base.busyWait = value.busyWait;
		if (Reflect.hasField(value, "uncapMode")) base.uncapMode = value.uncapMode;
		if (Reflect.hasField(value, "backgroundFrameRate")) base.backgroundFrameRate = value.backgroundFrameRate;
		if (Reflect.hasField(value, "idleFrameRate")) base.idleFrameRate = value.idleFrameRate;
		return base;
	}

	// The first window seeds the configuration, unless the application configured it already
	@:noCompletion private function __seedFrameConfiguration(attributes:WindowAttributes):Void
	{
		if (__frameConfigured || attributes == null) return;
		if (Reflect.hasField(attributes, "frameRate") && attributes.frameRate != null) __frameRate = __normalizeFrameRate(attributes.frameRate);
		var vsyncMode:VSyncMode = null;
		final context = attributes.context;
		if (context != null)
		{
			if (Reflect.hasField(context, "vsyncMode") && context.vsyncMode != null) vsyncMode = context.vsyncMode;
			else if (Reflect.hasField(context, "vsync") && context.vsync) vsyncMode = VSyncMode.ON;
		}
		// What the application set before this window keeps its value; the window's attributes fill in the rest
		final options = attributes.frameOptions == null ? __frameOptionsSet : __normalizeFrameOptions(__frameOptionsSet,
			__normalizeFrameOptions(attributes.frameOptions, __frameOptions));
		__applyFrameConfiguration(__frameProfileSet ? null : attributes.frameProfile, options, __vsyncModeSet ? null : vsyncMode, true);
	}

	@:noCompletion private function __setFrameRateFromWindow(value:Float):Float
	{
		final frameRate = __normalizeFrameRate(value);
		// Setting the frame rate it has, as applications that set it often do, changes nothing
		if (frameRate == __frameRate && __frameConfigured) return __frameRate;
		__frameRate = frameRate;
		__applyFrameConfiguration(__frameProfile, __frameOptions, __vsyncMode, true);
		return __frameRate;
	}

	@:noCompletion private inline function __normalizeFrameRate(value:Float):Float
	{
		return (value > 10000) ? 10000 : value;
	}

	// Lime 8.4's own readings of the frame timing a window's attributes would give, which its tests ask for
	@:noCompletion private function __resolveFrameRate(attributes:WindowAttributes):Float
	{
		if (__frameConfigured) return __frameRate;
		if (attributes != null && Reflect.hasField(attributes, "frameRate")) return __normalizeFrameRate(attributes.frameRate);
		return __frameRate;
	}

	@:noCompletion private function __resolveVSyncMode(attributes:WindowAttributes):VSyncMode
	{
		if (__frameConfigured || __vsyncModeSet) return __vsyncMode;
		if (attributes != null && Reflect.hasField(attributes, "context") && attributes.context != null)
		{
			final context = attributes.context;
			if (Reflect.hasField(context, "vsyncMode") && context.vsyncMode != null) return context.vsyncMode;
			if (Reflect.hasField(context, "vsync") && context.vsync) return VSyncMode.ON;
		}
		return __vsyncMode;
	}

	@:noCompletion private inline function __getFrameRate():Float
	{
		return __frameRate;
	}

	// No native host here has an application menu bar (macOS is not carried), so it is kept as a model only there;
	// the browser shows it in the windows without a menu of their own, as Lime's HTML5 application does
	@:noCompletion private function get_menu():Menu
	{
		return __menu;
	}

	@:noCompletion private static function get_supportsMenu():Bool
	{
		#if (lime_cffi && !macro)
		return (lime._internal.backend.native.NativeMenu.getSupport() & lime._internal.backend.native.NativeMenu.SUPPORT_APPLICATION) != 0;
		#elseif (js && html5)
		return true;
		#else
		return false;
		#end
	}

	// Lime's application backend's setMenu, which Menu calls as an installed menu changes
	@:noCompletion private function __setMenu(menu:lime.ui.Menu):Void
	{
		#if ((hl || cpp) && !macro)
		__backend.setMenu(menu);
		#elseif (js && html5)
		// Shown by the windows without a menu of their own
		for (window in __windows)
		{
			if (window.__menu == null) window.__backend.setMenu(null);
		}
		#end
	}

	@:noCompletion private function set_menu(value:lime.ui.Menu):lime.ui.Menu
	{
		if (value != __menu)
		{
			if (__menu != null) __menu.__application = null;
			__menu = value;
			if (value != null) value.__application = this;

			__setMenu(value);
		}

		return value;
	}

	@:noCompletion private inline function get_window():Window return __window;
	@:noCompletion private inline function get_windows():Array<Window> return __windows;

	@:noCompletion private function get_deviceOrientation():Orientation
	{
		#if (js && html5 && !macro)
		return System.getDisplay(0).orientation;
		#else
		return UNKNOWN;
		#end
	}
}
