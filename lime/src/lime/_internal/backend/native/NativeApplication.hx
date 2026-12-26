package lime._internal.backend.native;

#if ((hl || cpp) && !macro)
import lime._internal.flight.WindowHost;
import lime.app.Application;
import lime.app.FrameOptions;
import lime.app.FrameProfile;
import lime.app.VSyncMode;
import lime.system.CFFI;
import lime.system.Display;
import lime.system.Sensor;
import lime.system.System;
import lime.ui.Window;
#if (lime >= "8.4.0-rc.1")
import lime.ui.DragData;
import lime.ui.DropAction;
#end

/**
	The shape of Lime 8.4's native application backend (`Application.__backend`), internal, as Lime's own suite and
	code that reaches past Lime's public API use it: an event is filled into one of the `*EventInfo` records, as
	Lime's native library fills them, and the matching `handle*Event` is called.

	lime-flight has one dispatch path. Flight's SDL and Winit hosts give each window's events to its `WindowHost`
	signals (`keyboard`, `mouse`, `resized`, `notifications`, ...), and `Window` and `Application` handle them from
	there. These handlers turn each record into the same signal record and dispatch it on the window's host, so an
	event given here goes through exactly the code a real one does, and none is dispatched to a Lime event directly.
	The frame timing and the idle callback are those of `FramePacing`, which paces the desktop loop, and
	`updateTimer` runs the main thread's event loop, which runs every timer.

	Carried from Lime 8.4.0-rc.1 (MIT): the event records and their types, as they are. Recorded in
	agents/flight-gaps.md.
**/
@:noCompletion
@:keep
@:access(lime.app.Application)
@:access(lime.system.Sensor)
@:access(lime.ui.Window)
#if (lime >= "8.4.0-rc.1")
@:access(lime.ui.DragData)
@:access(lime.ui.MenuItem)
@:access(lime._internal.backend.native.NativeWindow)
#end
class NativeApplication
{
	private var applicationEventInfo = new ApplicationEventInfo(UPDATE);
	private var clipboardEventInfo = new ClipboardEventInfo();
	private var dragEventInfo = new DragEventInfo();
	private var dropEventInfo = new DropEventInfo();
	private var gamepadEventInfo = new GamepadEventInfo();
	private var geolocationEventInfo = new GeolocationEventInfo();
	private var joystickEventInfo = new JoystickEventInfo();
	private var keyEventInfo = new KeyEventInfo();
	private var localSocketEventInfo = new LocalSocketEventInfo();
	private var menuEventInfo = new MenuEventInfo();
	private var mouseEventInfo = new MouseEventInfo();
	private var orientationEventInfo = new OrientationEventInfo();
	private var renderEventInfo = new RenderEventInfo(RENDER);
	private var sensorEventInfo = new SensorEventInfo();
	private var textEventInfo = new TextEventInfo();
	private var touchEventInfo = new TouchEventInfo();
	private var trayIconEventInfo = new TrayIconEventInfo();
	private var windowEventInfo = new WindowEventInfo();

	// Called in the time left before a frame is due
	@:noCompletion private var __idleCallback:Void->Void;
	// Set by an idle callback that has more to do, to be called again before the frame
	@:noCompletion private var __idleAgain:Bool = false;

	/** Lime's native application handle; lime-flight's is the application itself **/
	public var handle:Dynamic;

	private var parent:Application;

	public function new(parent:Application):Void
	{
		this.parent = parent;
		handle = parent;
		#if (lime >= "8.4.0-rc.1" && openfl_flight_native_host)
		NativeCFFI.lime_geolocation_event_manager_register(handleGeolocationEvent, geolocationEventInfo);
		#end
	}

	public function configureFrameTiming(profile:FrameProfile, frameRate:Float, options:FrameOptions):Void
	{
		#if (lime >= "8.4.0-rc.1")
		parent.__pacing.configure(profile, frameRate, options);
		#end
	}

	#if (lime >= "8.4.0-rc.1")
	// The application menu bar installed natively: none, as no host here has one (NativeMenu.getSupport() is 0)
	public function setMenu(menu:lime.ui.Menu):Void
	{
		menuItems = null;
		NativeMenu.setInstalled(NativeMenu.SOURCE_APPLICATION, 0, null, null);
	}

	private var menuItems:Array<lime.ui.MenuItem>;

	/**
		Dispatches what local servers and connections have waiting, once a frame and between frames; set once there
		is one (NativeLocalSocket), so an application without one polls none
	**/
	@:noCompletion @:allow(lime.app.Application) private static var __updateLocalSockets:Void->Void = null;

	/**
		Reads and writes every WebSocket, once a frame and between frames. Set by NativeWebSocket once there is one, as
		Lime 8.4 sets it
	**/
	@:noCompletion @:allow(lime.app.Application) private static var __updateWebSockets:Void->Void = null;

	/**
		The milliseconds until the WebSockets are next to be polled: 0 while any WebSocket or server is open, or
		infinity once none is. Lime's loop asks it how long it may wait; lime-flight's desktop loop polls on each look
		for events, so only Lime's suite asks it
	**/
	@:noCompletion private static var __webSocketsPollDelay:Void->Float = null;

	/**
		Runs the web engines' own work and dispatches what the views reported, once a frame and between frames. Set by
		NativeWebView once there is a view, as Lime 8.4 sets it
	**/
	@:noCompletion @:allow(lime.app.Application) private static var __updateWebViews:Void->Void = null;

	/**
		The milliseconds until the web views are next to be updated, or infinity once there are none. As for the
		WebSockets, lime-flight's desktop loop updates them on each look for events, so only Lime's suite asks it
	**/
	@:noCompletion private static var __webViewsPollDelay:Void->Float = null;

	/**
		Asks for a delivery between frames once a file watcher heard something, as Lime's watcher asks its application.
		Set by FileWatcher once one watches a folder
	**/
	@:noCompletion @:allow(lime.app.Application) @:allow(lime.system.FileWatcher) private static var __pollFileWatchers:Void->Void = null;

	/**
		Dispatches what the location reported, queued in NativeCFFI. Set once something is queued
	**/
	@:noCompletion @:allow(lime.app.Application) @:allow(lime._internal.backend.native.NativeCFFI) private static var __updateGeolocation:Void->Void = null;

	#if (lime >= "8.4.0-rc.1")
	private function handleGeolocationEvent():Void
	{
		switch (geolocationEventInfo.type)
		{
			case GEOLOCATION_ERROR:
				NativeGeolocation.handleError(geolocationEventInfo.code);

			case GEOLOCATION_UPDATE:
				var info = geolocationEventInfo;
				NativeGeolocation.handleUpdate(new lime.system.GeolocationPosition(info.latitude, info.longitude, info.altitude,
					info.horizontalAccuracy, info.verticalAccuracy, info.speed, info.heading, info.timestamp));
		}
	}
	#end

	// Lime 8.4's, which dispatches each local socket event as it is polled (NativeLocalSocket.update). What a handler
	// throws is thrown from the frame loop instead, as for menus and drags, so later events are still dispatched
	private function handleLocalSocketEvent():Void
	{
		try
		{
			dispatchLocalSocketEvent();
		}
		catch (exception:Dynamic)
		{
			deferException(exception);
		}
	}

	private function dispatchLocalSocketEvent():Void
	{
		switch (localSocketEventInfo.type)
		{
			case LOCAL_SOCKET_ACCEPT:
				var server = NativeLocalServer.getServer(localSocketEventInfo.id);
				if (server != null) server.handleAccept();

			case LOCAL_SOCKET_CLOSE:
				var socket = NativeLocalSocket.getSocket(localSocketEventInfo.id);
				if (socket != null) socket.handleClose();

			case LOCAL_SOCKET_CONNECT:
				var socket = NativeLocalSocket.getSocket(localSocketEventInfo.id);
				if (socket != null) socket.handleConnect();

			case LOCAL_SOCKET_DATA:
				var socket = NativeLocalSocket.getSocket(localSocketEventInfo.id);
				if (socket != null) socket.handleData(localSocketEventInfo.length);

			case LOCAL_SOCKET_ERROR:
				var socket = NativeLocalSocket.getSocket(localSocketEventInfo.id);
				if (socket != null) socket.handleError(localSocketEventInfo.error);
		}
	}

	// Lime 8.4's, which native menus call as an item is selected or a menu closes; Lime's MenuOpenCloseTest drives it
	private function handleMenuEvent():Void
	{
		switch (menuEventInfo.type)
		{
			case MENU_DOCK_SELECT:
				NativeDockIcon.handleMenuSelect(menuEventInfo.id);

			case MENU_CLOSE_WINDOW:
				NativeMenu.handleClose(NativeMenu.SOURCE_WINDOW, menuEventInfo.windowID, menuEventInfo.id);

			case MENU_CLOSE_TRAY_ICON:
				NativeMenu.handleClose(NativeMenu.SOURCE_TRAY_ICON, menuEventInfo.windowID, menuEventInfo.id);

			case MENU_CLOSE_APPLICATION:
				NativeMenu.handleClose(NativeMenu.SOURCE_APPLICATION, menuEventInfo.windowID, menuEventInfo.id);

			case MENU_CLOSE_DOCK:
				NativeMenu.handleClose(NativeMenu.SOURCE_DOCK, menuEventInfo.windowID, menuEventInfo.id);

			case MENU_SELECT:
				if (menuEventInfo.windowID == 0)
				{
					// Application menu
					var item = NativeMenu.getItem(menuItems, menuEventInfo.id);
					if (item != null) item.__select();
				}
				else
				{
					var window = parent.__windowByID.get(menuEventInfo.windowID);
					if (window != null) window.__backend.handleMenuSelect(menuEventInfo.id);
				}
		}
	}

	// Lime 8.4's, which native tray icons call; Lime's TrayIconTest drives it
	private function handleTrayIconEvent():Void
	{
		var trayIcon = NativeTrayIcon.getTrayIcon(trayIconEventInfo.id);

		if (trayIcon != null)
		{
			switch (trayIconEventInfo.type)
			{
				case TRAY_ICON_CLICK:
					trayIcon.handleClick(trayIconEventInfo.x, trayIconEventInfo.y);
				case TRAY_ICON_MENU_SELECT:
					trayIcon.handleMenuSelect(trayIconEventInfo.itemID);
				case TRAY_ICON_RIGHT_CLICK:
					trayIcon.handleRightClick(trayIconEventInfo.x, trayIconEventInfo.y);
				case TRAY_ICON_MOUSE_DOWN:
					trayIcon.handleMouseDown(trayIconEventInfo.x, trayIconEventInfo.y, trayIconEventInfo.itemID);
				case TRAY_ICON_MOUSE_UP:
					trayIcon.handleMouseUp(trayIconEventInfo.x, trayIconEventInfo.y, trayIconEventInfo.itemID);
				case TRAY_ICON_DOUBLE_CLICK:
					trayIcon.handleDoubleClick(trayIconEventInfo.x, trayIconEventInfo.y, trayIconEventInfo.itemID);
			}
		}
	}
	#end

	public function setVSyncMode(mode:VSyncMode):Void
	{
		#if (lime >= "8.4.0-rc.1")
		parent.__pacing.setVSyncMode(mode);
		#end
	}

	public function requestFrame():Void
	{
		#if (lime >= "8.4.0-rc.1")
		parent.__pacing.request();
		#end
	}

	public function requestDelivery():Void
	{
		#if (lime >= "8.4.0-rc.1")
		parent.__pacing.requestDelivery();
		#end
	}

	private function __setIdleCallback(callback:Void->Void):Void
	{
		__idleCallback = callback;
	}

	/**
		Runs the idle callback in the `remaining` milliseconds before a frame, as the desktop loop does while it waits
		for one. Returns whether the callback asked to be called again before the frame.
	**/
	@:allow(lime.app.Application)
	private function __idle(remaining:Float):Bool
	{
		if (__idleCallback == null) return false;
		applicationEventInfo.type = IDLE;
		applicationEventInfo.deltaTime = Std.int(Math.max(0, remaining));
		handleApplicationEvent();
		return applicationEventInfo.deltaTime < 0;
	}

	private static var deferredException:Dynamic;
	private static var deferredExceptionPending = false;

	private static function deferException(exception:Dynamic):Void
	{
		// The first one thrown explains the rest
		if (deferredExceptionPending) return;

		deferredException = exception;
		deferredExceptionPending = true;
	}

	/**
		Throws what a listener threw where the system would have dropped it, such as while it waits on a drag, from
		the application's next update, as Lime 8.4 does; the desktop loop calls it before each frame
	**/
	@:allow(lime.app.Application)
	private static function throwDeferredException():Void
	{
		if (!deferredExceptionPending) return;

		var exception = deferredException;
		deferredException = null;
		deferredExceptionPending = false;
		throw exception;
	}

	#if (lime >= "8.4.0-rc.1")
	// What the system lends of the drag being dispatched, as native-desktop's handler is given it
	private var dragSource:lime._internal.backend.flight.DragSource;

	// Dispatched while the system waits for the action a drop would take, which is read back from dragEventInfo
	private function handleDragEvent():Void
	{
		// The system's drag and drop calls this, and native code there drops what is thrown
		try
		{
			dispatchDragEvent();
		}
		catch (exception:Dynamic)
		{
			deferException(exception);
		}
	}

	private function dispatchDragEvent():Void
	{
		var info = dragEventInfo;

		if (info.type == DRAG_COMPLETE)
		{
			// A drag out ended, with the ID it started with
			var promise = NativeWindow.dragPromises.get(info.windowID);

			if (promise != null)
			{
				NativeWindow.dragPromises.remove(info.windowID);
				promise.complete(info.action);
			}

			return;
		}

		var window = parent.__windowByID.get(info.windowID);
		var allowedActions:DropAction = info.allowedActions;
		info.action = DropAction.NONE;
		if (window == null) return;

		switch (info.type)
		{
			case DRAG_ENTER:
				window.dropAction = DropAction.NONE;

				var data = DragData.__fromSystem(allowedActions, dragSource);
				window.onDragEnter.dispatch(data, info.x, info.y);
				data.__active = false;

			case DRAG_OVER:
				window.onDragOver.dispatch(info.x, info.y);

			case DRAG_LEAVE:
				window.onDragLeave.dispatch();
				return;

			case DRAG_DROP:
				var data = DragData.__fromSystem(allowedActions, dragSource);
				window.onDrop.dispatch(data, info.x, info.y);

				if ((window.dropAction : Int) & (allowedActions : Int) != 0)
				{
					// The window takes drops in place of SDL, so its file and text drops are dispatched from here
					var files:Array<String> = data.getData(FILE_LIST);
					var text:String = files == null || files.length == 0 ? data.getData(TEXT) : null;

					if ((files != null && files.length > 0) || text != null)
					{
						window.onDropStart.dispatch();

						if (files != null && files.length > 0)
						{
							for (file in files)
							{
								window.onDropFile.dispatch(file);
							}
						}
						else
						{
							window.onDropText.dispatch(text);
						}

						window.onDropEnd.dispatch();
					}
				}

				data.__active = false;

			default:
		}

		info.action = (window.dropAction : Int) & (allowedActions : Int);
	}
	#end

	private function handleApplicationEvent():Void
	{
		switch (applicationEventInfo.type)
		{
			case UPDATE:
				throwDeferredException();
				updateTimer();
				final window = parent.__window;
				if (window != null && !window.host.events.closed) window.host.update.dispatch(applicationEventInfo.deltaTime);
			case TIMER:
				throwDeferredException();
				updateTimer();
				#if (lime >= "8.4.0-rc.1")
				parent.__onDeliver.dispatch();
				#end
			case IDLE:
				if (__idleCallback != null) __idleCallback();
				// The loop reads the answer from deltaTime: below zero asks for another idle event before the frame
				if (__idleAgain)
				{
					__idleAgain = false;
					applicationEventInfo.deltaTime = -1;
				}
			default:
		}
	}

	private function handleDropEvent():Void
	{
		final text = CFFI.stringValue(dropEventInfo.file);
		final window = parent.__windowByID.get(dropEventInfo.windowID);
		if (window != null)
		{
			if (!window.host.events.closed) window.host.dispatchDrop(cast dropEventInfo.type, text);
			return;
		}
		// SDL doesn't always know the window, as for a file dropped on the application's icon
		for (window in parent.windows)
		{
			if (!window.host.events.closed) window.host.dispatchDrop(cast dropEventInfo.type, text);
		}
	}

	private function handleGamepadEvent():Void
	{
		// Through the gamepad host's signal, which Flight's controllers reach Lime's Gamepad and OpenFL's GameInput by
		final info = gamepadEventInfo;
		final events = lime._internal.flight.GamepadHost.events;
		switch (info.type)
		{
			case AXIS_MOVE: events.dispatch(Axis(info.id, info.axis, info.axisValue));
			case BUTTON_DOWN: events.dispatch(Button(info.id, info.button, true));
			case BUTTON_UP: events.dispatch(Button(info.id, info.button, false));
			// A connection the host made has its device there; one given here has only its id, as in Lime
			case CONNECT: @:privateAccess lime.ui.Gamepad.__connect(info.id);
			case DISCONNECT: events.dispatch(Disconnect(info.id));
			// The sensor comes in axis, and its readings in x, y and z
			case SENSOR_UPDATE: events.dispatch(Sensor(info.id, info.axis, info.x, info.y, info.z));
			// The finger comes in button, and where it is in x and y
			case TOUCHPAD_DOWN: events.dispatch(Touchpad(info.id, 0, info.button, info.x, info.y));
			case TOUCHPAD_MOVE: events.dispatch(Touchpad(info.id, 1, info.button, info.x, info.y));
			case TOUCHPAD_UP: events.dispatch(Touchpad(info.id, 2, info.button, info.x, info.y));
			default:
		}
	}

	private function handleKeyEvent():Void
	{
		final window = parent.__windowByID.get(keyEventInfo.windowID);
		if (window == null || window.host.events.closed) return;
		final int32:Float = keyEventInfo.keyCode;
		window.host.keyboard.dispatch({
			down: keyEventInfo.type == KEY_DOWN,
			code: Std.int(int32),
			modifier: keyEventInfo.modifier,
			timestamp: keyEventInfo.timestamp
		});
	}

	private function handleMouseEvent():Void
	{
		final window = parent.__windowByID.get(mouseEventInfo.windowID);
		if (window == null || window.host.events.closed) return;
		final info = mouseEventInfo;
		function send(action:WindowMouseAction, ?steps:{x:Float, y:Float}):Void
		{
			window.host.mouse.dispatch({action: action, preventDefault: () -> {}, clickCount: info.clickCount, timestamp: info.timestamp,
				wheelSteps: steps});
		}
		switch (info.type)
		{
			case MOUSE_DOWN:
				send(Button(true, info.button, info.x, info.y));
			case MOUSE_UP:
				send(Button(false, info.button, info.x, info.y));
			case MOUSE_MOVE:
				send(Move(info.x, info.y));
				send(MoveRelative(info.movementX, info.movementY));
			case MOUSE_WHEEL:
				// Lime's native library gives SDL's whole steps in x and y and the wheel's own fractions in movementX and
				// movementY: the window takes the fractions where preciseMouseWheel is set, and the steps otherwise
				final precise = info.movementX != 0 || info.movementY != 0;
				send(Wheel(precise ? info.movementX : info.x, precise ? info.movementY : info.y, UNKNOWN), {x: info.x, y: info.y});
			default:
		}
	}

	private function handleOrientationEvent():Void
	{
		parent.__handleDisplayEvent(cast orientationEventInfo.type, orientationEventInfo.display, orientationEventInfo.orientation);
	}

	private function handleRenderEvent():Void
	{
		// Over a copy, as a listener can close a window
		for (window in parent.__windows.copy())
		{
			if (window == null || parent.__windows.indexOf(window) == -1 || window.host.events.closed) continue;
			switch (renderEventInfo.type)
			{
				case RENDER:
					final context = window.host.operations.context();
					if (context != null) window.host.render.dispatch(context);
				case RENDER_CONTEXT_LOST:
					if (window.context != null) window.host.renderContextChanged.dispatch(null);
				case RENDER_CONTEXT_RESTORED:
					final context = window.host.operations.context();
					if (context != null) window.host.renderContextChanged.dispatch(context);
			}
		}
	}

	private function handleSensorEvent():Void
	{
		#if (lime >= "8.4.0-rc.1")
		final sensor = Sensor.sensorByID.get(sensorEventInfo.id);
		if (sensor != null) sensor.__update(sensorEventInfo.x, sensorEventInfo.y, sensorEventInfo.z);
		#else
		// Lime 8.3.2 dispatches every reading to the sensor with the event's ID
		for (sensor in Sensor.sensors)
			if (sensor.id == sensorEventInfo.id) sensor.onUpdate.dispatch(sensorEventInfo.x, sensorEventInfo.y, sensorEventInfo.z);
		#end
	}

	private function handleTextEvent():Void
	{
		final window = parent.__windowByID.get(textEventInfo.windowID);
		if (window == null || window.host.events.closed) return;
		switch (textEventInfo.type)
		{
			case TEXT_INPUT:
				window.host.textInput.dispatch(CFFI.stringValue(textEventInfo.text));
			case TEXT_EDIT:
				window.host.textEdit.dispatch({text: CFFI.stringValue(textEventInfo.text), start: textEventInfo.start, length: textEventInfo.length});
			default:
		}
	}

	private function handleTouchEvent():Void
	{
		// Touches belong to the application in Lime; the primary window's host gives them out
		final window = parent.__window;
		if (window == null || window.host.events.closed) return;
		final info = touchEventInfo;
		window.host.touch.dispatch({
			action: switch (info.type)
			{
				case TOUCH_START: WindowTouchAction.START;
				case TOUCH_END: WindowTouchAction.END;
				default: WindowTouchAction.MOVE;
			},
			id: info.id,
			device: info.device,
			x: info.x,
			y: info.y,
			dx: info.dx,
			dy: info.dy,
			pressure: info.pressure,
			timestamp: info.timestamp
		});
	}

	private function handleWindowEvent():Void
	{
		final window = parent.__windowByID.get(windowEventInfo.windowID);
		if (window == null || window.host.events.closed) return;
		final host = window.host;
		switch (windowEventInfo.type)
		{
			case WINDOW_ACTIVATE: host.notifications.dispatch(Activate);
			case WINDOW_CLOSE: window.close();
			case WINDOW_DEACTIVATE: host.notifications.dispatch(Deactivate);
			case WINDOW_ENTER: host.mouse.dispatch({action: Boundary(true), preventDefault: () -> {}});
			case WINDOW_EXPOSE: host.notifications.dispatch(Expose);
			case WINDOW_FOCUS_IN: host.events.updateFocus(true);
			case WINDOW_FOCUS_OUT: host.events.updateFocus(false);
			case WINDOW_LEAVE: host.mouse.dispatch({action: Boundary(false), preventDefault: () -> {}});
			case WINDOW_MAXIMIZE: host.notifications.dispatch(Maximize);
			case WINDOW_MINIMIZE: host.notifications.dispatch(Minimize);
			case WINDOW_MOVE: host.moved.dispatch({x: windowEventInfo.x, y: windowEventInfo.y});
			case WINDOW_RESIZE:
				host.resized.dispatch({width: windowEventInfo.width, height: windowEventInfo.height, scale: host.operations.measure().scale});
			case WINDOW_RESTORE: host.notifications.dispatch(Restore);
			case WINDOW_SHOW: host.notifications.dispatch(Show);
			case WINDOW_HIDE: host.notifications.dispatch(Hide);
			#if (lime >= "8.4.0-rc.1")
			case WINDOW_SCREEN_KEYBOARD_SHOW:
				window.__setScreenKeyboard(true, windowEventInfo.x, windowEventInfo.y, windowEventInfo.width, windowEventInfo.height);
			case WINDOW_SCREEN_KEYBOARD_HIDE:
				window.__setScreenKeyboard(false, 0, 0, 0, 0);
			#end
			default:
		}
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		The keyboard on the screen, pushed as Lime's Android and UIKit code pushes it, for the window with the ID given,
		or with 0, the window with the keyboard focus. It reaches the window on the loop's next pass, as SDL's queue
		gives Lime's event to it; a window that is not open then ignores it. Lime's own test hook pushes it here.
	**/
	public static function pushScreenKeyboard(windowID:Int, shown:Bool, x:Int, y:Int, width:Int, height:Int):Bool
	{
		#if target.threaded
		sys.thread.Thread.current().events.run(function()
		{
			final application = Application.current;
			if (application == null) return;
			var id = windowID;
			if (id == 0)
			{
				final focus = Window.__keyboardFocus;
				if (focus == null) return;
				id = focus.id;
			}
			final backend = application.__backend;
			final info = backend.windowEventInfo;
			info.type = shown ? WINDOW_SCREEN_KEYBOARD_SHOW : WINDOW_SCREEN_KEYBOARD_HIDE;
			info.windowID = id;
			info.x = x;
			info.y = y;
			info.width = width;
			info.height = height;
			backend.handleWindowEvent();
		});
		return true;
		#else
		return false;
		#end
	}
	#end

	/** Runs the main thread's event loop, which runs every timer, as the desktop loop does each pass **/
	private function updateTimer():Void
	{
		#if target.threaded
		sys.thread.Thread.current().events.progress();
		#end
	}
}

@:keep /*private*/ class ApplicationEventInfo
{
	public var deltaTime:Int;
	public var type:ApplicationEventType;

	public function new(type:ApplicationEventType = null, deltaTime:Int = 0)
	{
		this.type = type;
		this.deltaTime = deltaTime;
	}

	public function clone():ApplicationEventInfo
	{
		return new ApplicationEventInfo(type, deltaTime);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract ApplicationEventType(Int)
{
	var UPDATE = 0;
	var EXIT = 1;
	var IDLE = 2;
	var TIMER = 3;
}

@:keep /*private*/ class ClipboardEventInfo
{
	public var type:ClipboardEventType;

	public function new(type:ClipboardEventType = null)
	{
		this.type = type;
	}

	public function clone():ClipboardEventInfo
	{
		return new ClipboardEventInfo(type);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract ClipboardEventType(Int)
{
	var UPDATE = 0;
}

@:keep /*private*/ class DragEventInfo
{
	// In the order of lime::DragEvent, for HashLink
	public var action:Int;
	public var allowedActions:Int;
	public var type:DragEventType;
	public var windowID:Int;
	public var x:Float;
	public var y:Float;

	public function new(type:DragEventType = null, windowID:Int = 0, x:Float = 0, y:Float = 0, allowedActions:Int = 0, action:Int = 0)
	{
		this.type = type;
		this.windowID = windowID;
		this.x = x;
		this.y = y;
		this.allowedActions = allowedActions;
		this.action = action;
	}

	public function clone():DragEventInfo
	{
		return new DragEventInfo(type, windowID, x, y, allowedActions, action);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract DragEventType(Int)
{
	var DRAG_ENTER = 1;
	var DRAG_OVER = 2;
	var DRAG_LEAVE = 3;
	var DRAG_DROP = 4;
	var DRAG_COMPLETE = 5;
}

@:keep /*private*/ class DropEventInfo
{
	public var file:#if hl hl.Bytes #else String #end;
	public var type:DropEventType;
	public var windowID:Int;

	public function new(type:DropEventType = null, file = null, windowID:Int = 0)
	{
		this.type = type;
		this.file = file;
		this.windowID = windowID;
	}

	public function clone():DropEventInfo
	{
		return new DropEventInfo(type, file, windowID);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract DropEventType(Int)
{
	var DROP_FILE = 0;
	var DROP_TEXT = 1;
	var DROP_BEGIN = 2;
	var DROP_COMPLETE = 3;
}

@:keep /*private*/ class GamepadEventInfo
{
	public var axis:Int;
	public var button:Int;
	public var id:Int;
	public var type:GamepadEventType;
	public var axisValue:Float;
	public var timestamp:Int;
	public var x:Float;
	public var y:Float;
	public var z:Float;

	public function new(type:GamepadEventType = null, id:Int = 0, button:Int = 0, axis:Int = 0, value:Float = 0, timestamp:Int = 0, x:Float = 0, y:Float = 0,
			z:Float = 0)
	{
		this.type = type;
		this.id = id;
		this.button = button;
		this.axis = axis;
		this.axisValue = value;
		this.timestamp = timestamp;
		this.x = x;
		this.y = y;
		this.z = z;
	}

	public function clone():GamepadEventInfo
	{
		return new GamepadEventInfo(type, id, button, axis, axisValue, timestamp, x, y, z);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract GamepadEventType(Int)
{
	var AXIS_MOVE = 0;
	var BUTTON_DOWN = 1;
	var BUTTON_UP = 2;
	var CONNECT = 3;
	var DISCONNECT = 4;
	var SENSOR_UPDATE = 5;
	var TOUCHPAD_DOWN = 6;
	var TOUCHPAD_MOVE = 7;
	var TOUCHPAD_UP = 8;
}

// HashLink copies the native GeolocationEvent over this, so its fields are in the same order
@:keep /*private*/ class GeolocationEventInfo
{
	public var altitude:Float;
	public var code:Int;
	public var heading:Float;
	public var horizontalAccuracy:Float;
	public var latitude:Float;
	public var longitude:Float;
	public var speed:Float;
	public var timestamp:Float;
	public var type:GeolocationEventType;
	public var verticalAccuracy:Float;

	public function new(type:GeolocationEventType = null, code:Int = 0)
	{
		this.type = type;
		this.code = code;
		altitude = 0;
		heading = 0;
		horizontalAccuracy = 0;
		latitude = 0;
		longitude = 0;
		speed = 0;
		timestamp = 0;
		verticalAccuracy = 0;
	}

	public function clone():GeolocationEventInfo
	{
		var event = new GeolocationEventInfo(type, code);
		event.altitude = altitude;
		event.heading = heading;
		event.horizontalAccuracy = horizontalAccuracy;
		event.latitude = latitude;
		event.longitude = longitude;
		event.speed = speed;
		event.timestamp = timestamp;
		event.verticalAccuracy = verticalAccuracy;
		return event;
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract GeolocationEventType(Int)
{
	var GEOLOCATION_ERROR = 0;
	var GEOLOCATION_UPDATE = 1;
}

@:keep /*private*/ class JoystickEventInfo
{
	public var id:Int;
	public var index:Int;
	public var type:JoystickEventType;
	public var eventValue:Int;
	public var x:Float;
	public var y:Float;

	public function new(type:JoystickEventType = null, id:Int = 0, index:Int = 0, value:Int = 0, x:Float = 0, y:Float = 0)
	{
		this.type = type;
		this.id = id;
		this.index = index;

		this.eventValue = value;
		this.x = x;
		this.y = y;
	}

	public function clone():JoystickEventInfo
	{
		return new JoystickEventInfo(type, id, index, eventValue, x, y);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract JoystickEventType(Int)
{
	var AXIS_MOVE = 0;
	var HAT_MOVE = 1;
	var BUTTON_DOWN = 3;
	var BUTTON_UP = 4;
	var CONNECT = 5;
	var DISCONNECT = 6;
}

@:keep /*private*/ class KeyEventInfo
{
	public var keyCode:Float;
	public var modifier:Int;
	public var type:KeyEventType;
	public var windowID:Int;
	public var timestamp:Int;

	public function new(type:KeyEventType = null, windowID:Int = 0, keyCode:Float = 0, modifier:Int = 0, timestamp:Int = 0)
	{
		this.type = type;
		this.windowID = windowID;
		this.keyCode = keyCode;
		this.modifier = modifier;
		this.timestamp = timestamp;
	}

	public function clone():KeyEventInfo
	{
		return new KeyEventInfo(type, windowID, keyCode, modifier, timestamp);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract KeyEventType(Int)
{
	var KEY_DOWN = 0;
	var KEY_UP = 1;
}

@:keep /*private*/ class LocalSocketEventInfo
{
	public var error:Int;
	public var id:Int;
	public var length:Int;
	public var type:LocalSocketEventType;

	public function new(type:LocalSocketEventType = null, id:Int = 0, length:Int = 0, error:Int = 0)
	{
		this.type = type;
		this.id = id;
		this.length = length;
		this.error = error;
	}

	public function clone():LocalSocketEventInfo
	{
		return new LocalSocketEventInfo(type, id, length, error);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract LocalSocketEventType(Int)
{
	var LOCAL_SOCKET_ACCEPT = 0;
	var LOCAL_SOCKET_CLOSE = 1;
	var LOCAL_SOCKET_CONNECT = 2;
	var LOCAL_SOCKET_DATA = 3;
	var LOCAL_SOCKET_ERROR = 4;
}

@:keep /*private*/ class MenuEventInfo
{
	public var id:Int;
	public var type:MenuEventType;
	public var windowID:Int;

	public function new(type:MenuEventType = null, windowID:Int = 0, id:Int = 0)
	{
		this.type = type;
		this.windowID = windowID;
		this.id = id;
	}

	public function clone():MenuEventInfo
	{
		return new MenuEventInfo(type, windowID, id);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract MenuEventType(Int)
{
	var MENU_SELECT = 0;
	var MENU_DOCK_SELECT = 1;
	var MENU_CLOSE_WINDOW = 2;
	var MENU_CLOSE_TRAY_ICON = 3;
	var MENU_CLOSE_APPLICATION = 4;
	var MENU_CLOSE_DOCK = 5;
}

@:keep /*private*/ class MouseEventInfo
{
	public var button:Int;
	public var movementX:Float;
	public var movementY:Float;
	public var type:MouseEventType;
	public var windowID:Int;
	public var x:Float;
	public var y:Float;
	public var clickCount:Int;
	public var timestamp:Int;

	public function new(type:MouseEventType = null, windowID:Int = 0, x:Float = 0, y:Float = 0, button:Int = 0, movementX:Float = 0, movementY:Float = 0,
			clickCount:Int = 0, timestamp:Int = 0)
	{
		this.type = type;
		this.windowID = windowID;

		this.x = x;
		this.y = y;
		this.button = button;
		this.movementX = movementX;
		this.movementY = movementY;
		this.clickCount = clickCount;
		this.timestamp = timestamp;
	}

	public function clone():MouseEventInfo
	{
		return new MouseEventInfo(type, windowID, x, y, button, movementX, movementY, clickCount, timestamp);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract MouseEventType(Int)
{
	var MOUSE_DOWN = 0;
	var MOUSE_UP = 1;
	var MOUSE_MOVE = 2;
	var MOUSE_WHEEL = 3;
}

@:keep /*private*/ class RenderEventInfo
{
	public var type:RenderEventType;

	public function new(type:RenderEventType = null)
	{
		this.type = type;
	}

	public function clone():RenderEventInfo
	{
		return new RenderEventInfo(type);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract RenderEventType(Int)
{
	var RENDER = 0;
	var RENDER_CONTEXT_LOST = 1;
	var RENDER_CONTEXT_RESTORED = 2;
}

@:keep /*private*/ class SensorEventInfo
{
	public var id:Int;
	public var x:Float;
	public var y:Float;
	public var z:Float;
	public var type:SensorEventType;

	public function new(type:SensorEventType = null, id:Int = 0, x:Float = 0, y:Float = 0, z:Float = 0)
	{
		this.type = type;
		this.id = id;
		this.x = x;

		this.y = y;
		this.z = z;
	}

	public function clone():SensorEventInfo
	{
		return new SensorEventInfo(type, id, x, y, z);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract SensorEventType(Int)
{
	var ACCELEROMETER = 0;
	var GYROSCOPE = 1;
}

@:keep /*private*/ class TextEventInfo
{
	public var id:Int;
	public var length:Int;
	public var start:Int;
	public var text:#if hl hl.Bytes #else String #end;
	public var type:TextEventType;
	public var windowID:Int;

	public function new(type:TextEventType = null, windowID:Int = 0, text = null, start:Int = 0, length:Int = 0)
	{
		this.type = type;
		this.windowID = windowID;
		this.text = text;
		this.start = start;
		this.length = length;
	}

	public function clone():TextEventInfo
	{
		return new TextEventInfo(type, windowID, text, start, length);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract TextEventType(Int)
{
	var TEXT_INPUT = 0;
	var TEXT_EDIT = 1;
}

@:keep /*private*/ class TouchEventInfo
{
	public var device:Int;
	public var dx:Float;
	public var dy:Float;
	public var id:Int;
	public var pressure:Float;
	public var type:TouchEventType;
	public var x:Float;
	public var y:Float;
	public var timestamp:Int;

	public function new(type:TouchEventType = null, x:Float = 0, y:Float = 0, id:Int = 0, dx:Float = 0, dy:Float = 0, pressure:Float = 0, device:Int = 0,
			timestamp:Int = 0)
	{
		this.type = type;
		this.x = x;

		this.y = y;
		this.id = id;
		this.dx = dx;
		this.dy = dy;
		this.pressure = pressure;
		this.device = device;
		this.timestamp = timestamp;
	}

	public function clone():TouchEventInfo
	{
		return new TouchEventInfo(type, x, y, id, dx, dy, pressure, device, timestamp);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract TouchEventType(Int)
{
	var TOUCH_START = 0;
	var TOUCH_END = 1;
	var TOUCH_MOVE = 2;
}

@:keep /*private*/ class TrayIconEventInfo
{
	public var id:Int;
	public var itemID:Int;
	public var type:TrayIconEventType;
	public var x:Int;
	public var y:Int;

	public function new(type:TrayIconEventType = null, id:Int = 0, itemID:Int = 0, x:Int = 0, y:Int = 0)
	{
		this.type = type;
		this.id = id;
		this.itemID = itemID;
		this.x = x;
		this.y = y;
	}

	public function clone():TrayIconEventInfo
	{
		return new TrayIconEventInfo(type, id, itemID, x, y);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract TrayIconEventType(Int)
{
	var TRAY_ICON_CLICK = 0;
	var TRAY_ICON_MENU_SELECT = 1;
	var TRAY_ICON_RIGHT_CLICK = 2;
	var TRAY_ICON_MOUSE_DOWN = 3;
	var TRAY_ICON_MOUSE_UP = 4;
	var TRAY_ICON_DOUBLE_CLICK = 5;
}

@:keep /*private*/ class WindowEventInfo
{
	public var height:Int;
	public var type:WindowEventType;
	public var width:Int;
	public var windowID:Int;
	public var x:Int;
	public var y:Int;

	public function new(type:WindowEventType = null, windowID:Int = 0, width:Int = 0, height:Int = 0, x:Int = 0, y:Int = 0)
	{
		this.type = type;
		this.windowID = windowID;
		this.width = width;
		this.height = height;
		this.x = x;
		this.y = y;
	}

	public function clone():WindowEventInfo
	{
		return new WindowEventInfo(type, windowID, width, height, x, y);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract WindowEventType(Int)
{
	var WINDOW_ACTIVATE = 0;
	var WINDOW_CLOSE = 1;
	var WINDOW_DEACTIVATE = 2;
	var WINDOW_ENTER = 3;
	var WINDOW_EXPOSE = 4;
	var WINDOW_FOCUS_IN = 5;
	var WINDOW_FOCUS_OUT = 6;
	var WINDOW_LEAVE = 7;
	var WINDOW_MAXIMIZE = 8;
	var WINDOW_MINIMIZE = 9;
	var WINDOW_MOVE = 10;
	var WINDOW_RESIZE = 11;
	var WINDOW_RESTORE = 12;
	var WINDOW_SHOW = 13;
	var WINDOW_HIDE = 14;
	var WINDOW_SCREEN_KEYBOARD_SHOW = 15;
	var WINDOW_SCREEN_KEYBOARD_HIDE = 16;
}

@:keep /*private*/ class OrientationEventInfo
{
	public var orientation:Int;
	public var display:Int;
	public var type:OrientationEventType;

	public function new(type:OrientationEventType = null, orientation:Int = 0, display:Int = -1)
	{
		this.type = type;
		this.orientation = orientation;
		this.display = display;
	}

	public function clone():OrientationEventInfo
	{
		return new OrientationEventInfo(type, orientation, display);
	}
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract OrientationEventType(Int)
{
	var DISPLAY_ORIENTATION_CHANGE = 0;
	var DEVICE_ORIENTATION_CHANGE = 1;
	var DISPLAY_CONNECT = 2;
	var DISPLAY_DISCONNECT = 3;
	var DISPLAY_MOVE = 4;
}

#end
