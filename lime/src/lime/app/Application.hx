package lime.app;

import flighthost.WindowHost;
import lime.graphics.RenderContext;
import lime.media.AudioManager;
import lime.system.Orientation;
import lime.system.System;
#if (js && html5)
import lime.system.Sensor;
import lime.system.SensorType;
#if (flight || flight_esm)
import flighthost.BrowserAccelerometer;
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
#if (js && html5 && flight_esm)
import lime._internal.backend.flight.LimeWebWindow;
#elseif (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
import flighthost.DesktopWindowCreationError;
import lime._internal.backend.flight.LimeDesktopWindow;
#end

/** The application and modules associated with the active Flight window. **/
#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime.ui.Window)
class Application extends Module
{
	public static var current(default, null):Application;

	/** The device's orientation. **/
	public var deviceOrientation(get, never):Orientation;
	public var meta:Map<String, String>;
	public var modules(default, null):Array<IModule>;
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
	#if (js && html5)
	private final accelerometer:Sensor;
	#if (flight || flight_esm)
	private var releaseAccelerometer:Void->Void;
	#end
	#end
	@:noCompletion private var __window:Window;
	@:noCompletion private final __windows:Array<Window> = [];
	@:noCompletion private var __windowCreationError:String;
	#if lime_stock_openfl
	@:noCompletion private final __windowByID:Map<Int, Window> = new Map();
	#end
	#if (js && html5 && flight_esm)
	private var webRunning = false;
	#elseif (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
	private final desktopWindows:Array<LimeDesktopWindow> = [];
	private var desktopRunning = false;
	private var desktopFrameRate = 60.0;
	#end
	#if (openfl_flight_desktop_display_orientation && (hl || cpp))
	private var displayOrientation:flighthost.DesktopDisplayOrientation;
	#end
	#if (openfl_flight_desktop_screen_timeout && (hl || cpp))
	private var screenTimeoutServices:flighthost.DesktopServices;
	private var screenTimeoutVideoClosed = false;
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
			#if (openfl_flight_desktop_screen_timeout && (hl || cpp))
			screenTimeoutVideoClosed = true;
			if (screenTimeoutServices != null)
			{
				final services = screenTimeoutServices;
				screenTimeoutServices = null;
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
		#elseif (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
		final desktop = try new LimeDesktopWindow(attributes ?? {}, meta, () -> runDesktop(), value -> desktopFrameRate = value)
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
		final host = desktop.host;
		desktopWindows.push(desktop);
		host.events.subscribeClose(() -> desktopWindows.remove(desktop));
		#end
		#if ((js && html5 && flight_esm) || (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp)))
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

	/** Executes the application through the Flight host. **/
	public function exec():Int
	{
		current = this;
		// Lime polls controllers from its main loop, however its windows were made: stock OpenFL makes
		// its own, which do not pass through bind().
		Gamepad.__start();
		#if (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
		if (__windows.length == 0 && __windowCreationError != null)
		{
			try Sys.stderr().writeString('Could not create a window: $__windowCreationError\n') catch (_:haxe.Exception) {}
			System.exit(1);
			return 1;
		}
		#end
		#if (js && html5 && (flight || flight_esm))
		if (releaseAccelerometer == null && Reflect.hasField(js.Browser.window, "Accelerometer"))
			releaseAccelerometer = BrowserAccelerometer.subscribe((x, y, z) -> accelerometer.onUpdate.dispatch(x, y, z));
		#end
		#if (js && html5 && flight_esm)
		webRunning = true;
		for (window in __windows.copy()) if (!window.host.events.closed) window.host.operations.exec();
		return 0;
		#else
		#if (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
		if (desktopWindows.length > 0) return runDesktop();
		#end
		return __window == null ? 0 : __window.host.operations.exec();
		#end
	}

	#if (openfl_flight_native_host && openfl_flight_desktop_window && (hl || cpp))
	private function runDesktop():Int
	{
		if (desktopRunning) return 0;
		desktopRunning = true;
		try
		{
			final events = sys.thread.Thread.current().events;
			var lastFrame = haxe.Timer.stamp();
			var nextFrame = lastFrame;
			while (desktopWindows.length > 0)
			{
				final primary = desktopWindows[0];
				for (desktop in desktopWindows.copy()) desktop.pump(desktop == primary);
				events.progress();
				final now = haxe.Timer.stamp();
				if (desktopWindows.length == 0) break;
				if (now >= nextFrame)
				{
					desktopWindows[0].host.update.dispatch((now - lastFrame) * 1000);
					for (desktop in desktopWindows.copy()) desktop.render();
					lastFrame = now;
					nextFrame = desktopFrameRate > 0 ? now + 1 / desktopFrameRate : now;
				}
				final remaining = nextFrame - haxe.Timer.stamp();
				if (remaining > 0 && desktopWindows.length > 0) Sys.sleep(Math.min(remaining, 0.008));
			}
		}
		catch (error:haxe.Exception)
		{
			desktopRunning = false;
			for (desktop in desktopWindows.copy()) try desktop.close() catch (_:haxe.Exception) {}
			throw error;
		}
		desktopRunning = false;
		return 0;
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

	@:noCompletion private function __checkForAllWindowsClosed():Void
	{
		if (__windows.length == 0) __exit(0);
	}

	@:noCompletion private function __onWindowClose(window:Window):Void
	{
		if (__window == window && !window.onClose.canceled) onWindowClose();
	}

	@:allow(lime.ui.Window)
	private function __attachStockWindowHost(window:Window):Void
	{
		final host = window.host;
		host.update.subscribe(dispatchFrameUpdate);
		host.events.subscribeClose(() -> {
			__windows.remove(window);
			__windowByID.remove(window.id);
			if (__window == window) __window = null;
			__checkForAllWindowsClosed();
		});
		if (webRunning && !host.events.closed) host.operations.exec();
	}
	#end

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

	#if (openfl_flight_desktop_screen_timeout && (hl || cpp))
	@:allow(lime.system.System)
	private function __retainScreenTimeoutVideo():Void
	{
		if (screenTimeoutVideoClosed || screenTimeoutServices != null) return;
		final storage = flighthost.SystemPaths.applicationStorageDirectory(meta);
		screenTimeoutServices = flighthost.DesktopServices.acquire(sys.FileSystem.absolutePath(storage), meta?.get("file") ?? "MyApplication");
		flighthost.DesktopScreenTimeout.attach(screenTimeoutServices);
	}
	#end

	private function bind(host:WindowHost):Window
	{
		for (window in __windows) if (window.host == host) return window;
		#if (openfl_flight_desktop_screen_timeout && (hl || cpp))
		screenTimeoutVideoClosed = false;
		#end
		attachTouchCallbacks();
		attachControllerCallbacks();
		final window = new Window(this, #if lime_stock_openfl null, #end host);
		__windows.push(window);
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
		#if (openfl_flight_desktop_display_orientation && (hl || cpp))
		if (displayOrientation == null) displayOrientation = flighthost.DesktopDisplayOrientation.watch();
		#end
		host.update.subscribe(deltaTime -> {
			#if (openfl_flight_desktop_display_orientation && (hl || cpp))
			if (__window == window) displayOrientation?.drain((index, orientation) -> onDisplayOrientationChange.dispatch(index, cast orientation));
			#end
			dispatchFrameUpdate(deltaTime);
		});
		host.events.subscribeClose(() -> {
			__windows.remove(window);
			if (__window == window) bindPrimary(__windows[0]);
			if (__windows.length == 0)
			{
				#if (openfl_flight_desktop_display_orientation && (hl || cpp))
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
