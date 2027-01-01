package openfl.display;

#if (!flash && sys && (!flash_doc_gen || air_doc_gen))
#if openfl_flight_native_host
import lime._internal.flight.FlightDesktopWindowGeometry.FlightDesktopWindowCommand;
#end
import openfl.desktop.NativeApplication;
import openfl.display.Stage;
import openfl.display.Window;
import openfl.errors.Error;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.events.NativeWindowBoundsEvent;
import openfl.events.NativeWindowDisplayStateEvent;
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
	The NativeWindow class provides an interface for creating and controlling
	native desktop windows.

	You can test for support at run time on desktop devices using the
	`NativeWindow.isSupported` property.

	_OpenFL target support:_ This feature is supported on all desktop operating
	systems, but is not supported on mobile operating systems, including iOS and
	Android.

	_Adobe AIR profile support:_ This feature is supported on all desktop
	operating systems, but is not supported on mobile devices or AIR for TV
	devices. See
	[AIR Profile Support](http://help.adobe.com/en_US/air/build/WS144092a96ffef7cc16ddeea2126bb46b82f-8000.html)
	for more information regarding API support across multiple profiles.

	A reference to the NativeWindow instance is returned by the window
	constructor. A reference to a NativeWindow instance can also be accessed
	using the `stage.nativeWindow `property of any display object on that
	window's stage:

	```haxe
	var window:NativeWindow = displayObject.stage.nativeWindow;
	```

	The properties of a NativeWindow instance can only be accessed by
	application content. If non-application content attempts to access the
	NativeWindow object, a security error will be thrown.

	Content can be added to a window using the DisplayObjectContainer methods of
	the Stage object such as `addChild()`.

	The following operations on NativeWindow objects are asynchronous:
	`close()`, `maximize()`, `minimize()`, `restore()`, and bounds changes. An
	application can detect when these operations have completed by listening for
	the appropriate events.

	If the `NativeApplication.autoExit` property is `true`, which is the
	default, the application will close when its last window is closed (and all
	close event handlers have returned). If `autoExit` is false, then
	`NativeApplication.nativeApplication.exit()` must be called to terminate the
	application.

	NativeWindow objects will not be garbage collected after the window
	constructor has been called and before `close()` has been called. It is the
	responsibility of the application to close its own windows.

	Important: In OpenFL 9.5.1+, only the main application window supports hardware
	acceleration (OpenGL). Additional NativeWindow instances are currently limited
	to software rendering (Cairo) to ensure stability. This limitation applies only
	to non-AIR targets.
**/
@:access(openfl.desktop.NativeApplication)
@:access(openfl.display.NativeWindowInitOptions)
@:access(openfl.display.Stage)
#if openfl_flight_native_host
@:access(openfl.display.Window)
#end
class NativeWindow extends EventDispatcher
{
	@:noCompletion private static var ERROR_CLOSED = "Cannot perform operation on closed window.";

	/**
		Indicates whether native windows are supported on the client system.
	**/
	public static var isSupported(get, never):Bool;

	@:noCompletion private static function get_isSupported():Bool
	{
		#if desktop
		return true;
		#else
		return false;
		#end
	}

	/**
		Indicates whether OpenFL supports native window menus on the current
		computer system.

		When `NativeWindow.supportsMenu` is `true`, a native menu will be
		displayed for a window when a NativeMenu object is assigned to the
		window `menu` property (unless the window `systemChrome` property is
		`NativeWindowSystemChrome.NONE`). Be sure to use the
		`NativeWindow.supportsMenu` property to determine whether the operating
		system supports native window menus. Using other means (such as
		`Capabilities.os`) to determine support can lead to programming errors
		(if some possible target operating systems are not considered).

		Note: Assigning a menu to a window when `NativeWindow.supportsMenu` is
		`false` or when the window `systemChrome` property is
		`NativeWindowSystemChrome.NONE` is allowed, but does nothing.
	**/
	public static var supportsMenu(get, never):Bool;

	@:noCompletion private static function get_supportsMenu():Bool
	{
		return false;
	}

	/**
		Indicates whether OpenFL supports native windows with transparent pixels.

		When `NativeWindow.supportsTransparency` is `true`, transparency in
		pixels of a native window will be honored, if the window transparent
		property is set to `true`. Opacity of all pixels will be set to `1` if
		`NativeWindow.supportsTransparency` is `fals`e, regardless of the value
		of the window transparent property. Fully transparent pixels will render
		as black when `NativeWindow.supportsTransparency` is `false`. Be sure to
		use the `NativeWindow.supportsTransparency` property to determine
		whether the operating system supports transparency. Using other means
		(such as `Capabilities.os`) to determine support can lead to programmin
		 errors (if some possible target operating systems are not considered).

		Note: The value of this property might change while an application is
		running, based on user preferences set for the operating system.
	**/
	public static var supportsTransparency(get, never):Bool;

	@:noCompletion private static function get_supportsTransparency():Bool
	{
		return false;
	}

	@:noCompletion private var __initOptions:NativeWindowInitOptions;
	@:noCompletion private var __window:Window;
	#if openfl_flight_native_host
	private var __flightWindow:Window;
	#else
	@:noCompletion private var __flightHost:FlightHost;
	@:noCompletion private var __flightWindow:FlightApplicationWindow;
	#end
	@:noCompletion private var __type:NativeWindowType = NORMAL;
	@:noCompletion private var __closed:Bool = false;
	@:noCompletion private var __mouseButtonDown:Bool = false;
	@:noCompletion private var __moveInProgress:Bool = false;
	@:noCompletion private var __dragOffsetX:Float = 0;
	@:noCompletion private var __dragOffsetY:Float = 0;
	@:noCompletion private var __previousX:Int;
	@:noCompletion private var __previousY:Int;
	@:noCompletion private var __previousWidth:Int;
	@:noCompletion private var __previousHeight:Int;
	@:noCompletion private var __previousDisplayState:NativeWindowDisplayState;
	@:noCompletion private var __active:Bool = false;
	@:noCompletion private var __ownedWindows:Vector<NativeWindow> = new Vector();
	@:noCompletion private var __skipClosingEvent:Bool = false;
	#if openfl_flight_native_host
	private var __dispatchingClosing:Bool = false;
	#end

	/**
		Creates a new NativeWindow instance and a corresponding operating system
		window.

		The settings defined in the `initOptions` parameter cannot be changed
		after the window is created. Invalid `initOptions` settings will cause
		an illegal operation error to be thrown. Settings that are valid but not
		available on the current system will not throw an exception. The window
		capabilities specific to the current operating system can be detected,
		if desired, using the static `NativeWindow` members such as
		`systemMaxSize`.

		The default window size is determined by the operating system, and
		windows are created in an invisible state. To prevent changes to the
		window from being visible, do not change the window `visible` property
		to `true` or call `activate()` until the window changes are finished.

		Note: Only the main application window supports hardware acceleration;
		additional windows are currently limited to software rendering.
	**/
	public function new(initOptions:NativeWindowInitOptions)
	{
		super();
		if (initOptions == null)
		{
			throw new Error("NativeWindow requires initialization options.");
		}
		__initOptions = initOptions;

		var nativeApplication = NativeApplication.nativeApplication;
		#if openfl_flight_native_host
		__window = __initOptions.__window;
		if (__window == null)
		{
			final app = Application.__current() ?? new Application();
			__window = app.__createDesktopWindow({
				width: 400,
				height: 228,
				frameRate: app.window?.frameRate ?? 60,
				resizable: __initOptions.resizable,
				borderless: __initOptions.systemChrome == NONE,
				visible: false,
				context: {hardware: false}
			});
		}
		__flightWindow = __window;
		if (__initOptions.owner != null) __initOptions.owner.__ownedWindows.push(this);
		#else
		__flightHost = nativeApplication.__flightHost;
		__flightWindow = FlightApplication.createApplicationWindow();
		FlightApplication.registerApplicationWindow(nativeApplication.__flightApplication, __flightWindow);
		if (nativeApplication.__openedWindows.length == 0)
		{
			FlightApplication.setApplicationMainWindow(nativeApplication.__flightApplication, __flightWindow);
		}

		var initialWidth = __initOptions.__window == null ? 400 : __initOptions.__window.width;
		var initialHeight = __initOptions.__window == null ? 228 : __initOptions.__window.height;
		FlightApplication.openWindow(cast __flightHost, __flightWindow, {
			title: "",
			width: initialWidth,
			height: initialHeight,
			resizable: __initOptions.resizable,
			visible: false,
			frame: __initOptions.systemChrome != NONE,
			transparent: __initOptions.transparent,
			minimized: false,
			maximized: false
		});

		if (__initOptions.owner != null)
		{
			__initOptions.owner.__ownedWindows.push(this);
			FlightApplication.setWindowParent(cast __flightHost, __flightWindow, __initOptions.owner.__flightWindow);
		}

		__window = __initOptions.__window == null ? __createWindowShell(initialWidth, initialHeight) : __initOptions.__window;
		#end
		__previousX = Std.int(__flightWindow.x);
		__previousY = Std.int(__flightWindow.y);
		__previousWidth = Std.int(__flightWindow.width);
		__previousHeight = Std.int(__flightWindow.height);
		__previousDisplayState = NORMAL;
		__window.stage.nativeWindow = this;
		if (__initOptions.__window != null) nativeApplication.__activeWindow = this;
		nativeApplication.__openedWindows.push(this);

		#if openfl_flight_native_host
		__window.onMouseDown.add(window_onMouseDown);
		__window.onMouseUp.add(window_onMouseUp);
		if (__initOptions.__window == null) (cast __window.application : Application).__addWindow(__window);
		#else
		FlightSignals.connectSignal(__flightWindow.onFocusIn, window_onFocusIn);
		FlightSignals.connectSignal(__flightWindow.onFocusOut, window_onFocusOut);
		FlightSignals.connectSignal(__flightWindow.onMove, __flight_onMove);
		FlightSignals.connectSignal(__flightWindow.onResize, __flight_onResize);
		FlightSignals.connectSignal(__flightWindow.onMinimize, window_onMinimize);
		FlightSignals.connectSignal(__flightWindow.onMaximize, window_onMaximize);
		FlightSignals.connectSignal(__flightWindow.onRestore, window_onRestore);
		FlightSignals.connectSignal(__flightWindow.onCloseRequest, __flight_onCloseRequest);
		FlightSignals.connectSignal(__flightWindow.onClose, window_onClose);
		#end
	}

	/**
		 Reports the window `type` setting used to create this window.

		The values returned by `NativeWindow.type` will be one of the constants
		defined in the `NativeWindowType` class.

		The `type` setting cannot be changed after a window is created.
	**/
	public var type(get, never):NativeWindowType;

	@:noCompletion private function get_type():NativeWindowType
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __type;
	}

	/**
		The Stage object for this window. The Stage object is the root object in
		the display list architecture used in OpenFL.

		The stage is the root of the display list for the window. Add visual
		display objects to a window by adding them to the stage or to another
		object already in the display list of this stage. The stage dimensions
		are those of the window client area when the window uses system chrome.
		The stage dimensions are equal to the dimensions of the window if
		system chrome is not used.
	**/
	public var stage(get, never):Stage;

	@:noCompletion private function get_stage():Stage
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __window.stage;
	}

	/**
		The horizontal axis coordinate of this window's top left corner relative
		to the origin of the operating system desktop.

		On systems with more than one monitor, `x` can be negative. If you save
		the value, perhaps to reposition a window at its previous location, you
		should always verify that the window is placed in a usable location when
		the position is restored. Changes in screen resolution or monitor
		arrangement can can result in a window being placed off screen. Use the
		`Screen` class to obtain information about the desktop geometry.

		Changing the `x` property of a window is equivalent to changing the
		location through the `bounds` property.

		On Linux, setting the `x` property is an asynchronous operation.

		To detect the completion of the position change, listen for the `move`
		event, which is dispatched on all platforms.

		Pixel values are rounded to the nearest integer when the x-coordinate
		of a window is changed.
	**/
	public var x(get, set):Float;

	@:noCompletion private function get_x():Float
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __flightWindow.x;
	}

	@:noCompletion private function set_x(value:Float):Float
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		return __window.x = Std.int(value);
		#else
		FlightApplication.setWindowPosition(cast __flightHost, __flightWindow, Std.int(value), __flightWindow.y);
		return __flightWindow.x;
		#end
	}

	/**
		The vertical axis coordinate of this window's top left corner relative
		to the upper left corner of the operating system's desktop.

		On systems with more than one monitor, `y` can be negative. If you save
		the value, perhaps to reposition a window at its previous location, you
		should always verify that the window is placed in a usable location when
		the position is restored. Changes in screen resolution or monitor
		arrangement can can result in a window being placed off screen. Use the
		`Screen` class to obtain information about the desktop geometry.

		Changing the `y` property of a window is equivalent to changing the
		location through the `bounds` property.

		On Linux, setting the `y` property is an asynchronous operation.

		To detect the completion of the position change, listen for the `move`
		event, which is dispatched on all platforms.

		Pixel values are rounded to the nearest integer when the y-coordinate of
		a window is changed.
	**/
	public var y(get, set):Float;

	@:noCompletion private function get_y():Float
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __flightWindow.y;
	}

	@:noCompletion private function set_y(value:Float):Float
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		return __window.y = Std.int(value);
		#else
		FlightApplication.setWindowPosition(cast __flightHost, __flightWindow, __flightWindow.x, Std.int(value));
		return __flightWindow.y;
		#end
	}

	/**
		The width of this window in pixels.

		The dimensions reported for a native window include any system window
		chrome that is displayed. The width of the usable display area inside a
		window is available from the `Stage.stageWidth` property.

		Changing the `width` property of a window is equivalent to changing the
		width through the `bounds` property.

		If the width specified is less than the minimum or greater than the
		maximum allowed width, then the window width is set to the closest
		legal size. The factors that determine the minimum and maximum width are the following:

		- The `minSize.x` and `maxSize.x` properties of the NativeWindow object
		- The minimum and maximum operating system limits, which are the values
		of `NativeWindow.systemMinSize.x` and `NativeWindow.systemMaxSize.x`.
		- The maximum width of a window in Adobe AIR, which is 4095 pixels (2880
		pixels in AIR 1.5 and earlier).

		On Linux, setting the `width` property is an asynchronous operation.

		To detect the completion of the width change, listen for the `resize`
		event, which is dispatched on all platforms.

		Pixel values are rounded to the nearest integer when the width of a window is changed.
	**/
	public var width(get, set):Float;

	@:noCompletion private function get_width():Float
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __flightWindow.width;
	}

	@:noCompletion private function set_width(value:Float):Float
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		return __window.width = Std.int(value);
		#else
		FlightApplication.setWindowSize(cast __flightHost, __flightWindow, Std.int(value), __flightWindow.height);
		return __flightWindow.width;
		#end
	}

	/**
		The height of this window in pixels.

		The dimensions of a window include any system window chrome that is
		displayed. The height of the usable display area inside a window is
		available from the `Stage.stageHeight` property.

		Changing the `height` property of a window is equivalent to changing the
		height through the `bounds` property.

		If the height specified is less than the minimum or greater than the
		maximum allowed height, then the window height is set to the closest
		legal size. The factors that determine the minimum and maximum height
		are the following:

		- The `minSize.y` and `maxSize.y` properties of the NativeWindow object
		- The minimum and maximum operating system limits, which are the values
		of `NativeWindow.systemMinSize.y` and `NativeWindow.systemMaxSize.y`.
		- The maximum height of a window in Adobe AIR, which is 4095 pixels
		(2880 pixels in AIR 1.5 and earlier).

		On Linux, setting the `height` property is an asynchronous operation.

		To detect the completion of the height change, listen for the `resize`
		event, which is dispatched on all platforms.

		Pixel values are rounded to the nearest integer when the height of a
		window is changed.
	**/
	public var height(get, set):Float;

	@:noCompletion private function get_height():Float
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __flightWindow.height;
	}

	@:noCompletion private function set_height(value:Float):Float
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		return __window.height = Std.int(value);
		#else
		FlightApplication.setWindowSize(cast __flightHost, __flightWindow, __flightWindow.width, Std.int(value));
		return __flightWindow.height;
		#end
	}

	/**
		The size and location of this window.

		The dimensions of a window include any system chrome. The dimensions of
		a window's stage are equal to the dimensions of the window, minus the
		size of any system chrome. Changing the width and height of the window
		will change the stage's `stageWidth` and `stageHeight`. The reverse also
		applies; changing the stage dimensions will change the window size.

		A `resize` event is dispatched whenever the width or height of this
		window changes. Likewise, a `move` event is dispatched whenever the
		origin (x,y) of this window changes. On Mac OS and Windows, setting the
		`bounds` property directly will not dispatch a `moving` or `resizing`
		event. However, on Linux the NativeWindow does dispatch a `moving` and
		`resizing` events when you set the `bounds` property.

		Setting the `bounds` property of a window is equivalent to setting its
		`x`, `y`, `width`, and `height` properties. Likewise, setting any of the
		individual dimensions is equivalent to setting the `bounds` property.
		When you set all the dimensions at the same time by using the `bounds`
		property, fewer events are dispatched.

		The order in which the individual dimensions are set is not guaranteed.
		On Linux window managers that do not allow windows to extend off the
		desktop area, a change to an individual property may be blocked even
		though the net affect of applying all the property changes would have
		resulted in a legal window.

		If the width or height specified is less than the minimum or greater
		than the maximum allowed width or height, then the window width or
		height is set to the closest legal size. The factors that determine the
		minimum and maximum width and height are the following:

		- The `minSize` and `maxSize` properties of the NativeWindow object
		- The minimum and maximum operating system limits, which are the values
		of `NativeWindow.systemMinSize` and `NativeWindow.systemMaxSize`.
		- The maximum width and height of a window in Adobe AIR, which are each
		4095 pixels. (In AIR 1.5 and earlier, the maximum width and height of a
		window is 2880 pixels each.)
		- The minimum width and height required by any displayed system chrome.

		Pixel values are rounded to the nearest integer when the position or
		dimensions of a window are changed.
	**/
	public var bounds(get, set):Rectangle;

	@:noCompletion private function get_bounds():Rectangle
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return new Rectangle(__flightWindow.x, __flightWindow.y, __flightWindow.width, __flightWindow.height);
	}

	@:noCompletion private function set_bounds(value:Rectangle):Rectangle
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		__window.move(Std.int(value.x), Std.int(value.y));
		__window.resize(Std.int(value.width), Std.int(value.height));
		return get_bounds();
		#else
		FlightApplication.setWindowPosition(cast __flightHost, __flightWindow, Std.int(value.x), Std.int(value.y));
		FlightApplication.setWindowSize(cast __flightHost, __flightWindow, Std.int(value.width), Std.int(value.height));
		return new Rectangle(__flightWindow.x, __flightWindow.y, __flightWindow.width, __flightWindow.height);
		#end
	}

	/**
		The window title.

		The title will appear in the system chrome for the window, if displayed,
		as well as in other system-dependent locations (such as the task bar).
	**/
	public var title(get, set):String;

	@:noCompletion private function get_title():String
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __flightWindow.title;
	}

	@:noCompletion private function set_title(value:String):String
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		return __window.title = value;
		#else
		FlightApplication.setWindowTitle(cast __flightHost, __flightWindow, value);
		return __flightWindow.title;
		#end
	}

	/**
		Specifies whether this window is visible.

		An invisible window is not displayed on the desktop, but all window
		properties and methods are valid.

		By default, `visible` is set to false. To display a window, set
		`visible` to `true` or call `NativeWindow.activate()`.

		If this window has an owner, the visible state of that owning window
		determines whether this window is displayed. If the owning window is not
		displayed, then any owned windows are not displayed, even if their
		`visible` properties are `true`.

		Note: On Mac OS X, setting `visible` to `false` on a minimized window
		will not remove the window icon from the dock. If a user subsequently
		clicks the dock icon, the window will return to the visible state and be
		displayed on the desktop.
	**/
	public var visible(get, set):Bool;

	@:noCompletion private function get_visible():Bool
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __flightWindow.visible;
	}

	@:noCompletion private function set_visible(value:Bool):Bool
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		return __window.visible = value;
		#else
		if (value) FlightApplication.showWindow(cast __flightHost, __flightWindow);
		else FlightApplication.hideWindow(cast __flightHost, __flightWindow);
		return __flightWindow.visible;
		#end
	}

	/**
		Reports the system chrome setting used to create this window.

		The values returned by `NativeWindow.systemChrome` will be one of the
		constants defined in the NativeWindowSystemChrome class.

		The system chrome setting cannot be changed after a window is created.
	**/
	public var systemChrome(get, never):NativeWindowSystemChrome;

	@:noCompletion private function get_systemChrome():NativeWindowSystemChrome
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __initOptions.systemChrome;
	}

	/**
		The display state of this window.
	**/
	public var displayState(get, never):NativeWindowDisplayState;

	@:noCompletion private function get_displayState():NativeWindowDisplayState
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		if (__flightWindow.minimized)
		{
			return MINIMIZED;
		}
		else if (__flightWindow.maximized)
		{
			return MAXIMIZED;
		}
		return NORMAL;
	}

	/**
		Indicates whether this window is the active application window.

		Use the `activate()` method to make a window active.
	**/
	public var active(get, never):Bool;

	@:noCompletion private function get_active():Bool
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __active;
	}

	/**
		Indicates whether this window has been closed.

		Accessing the following properties on a closed window will throw an
		illegal operation error:

		- `title`
		- `bounds`
		- `x`, `y`, `width`, `height`
		- `displayState`
		- `visible`

		Likewise, calling the following methods on a closed window will also
		throw an illegal operation error:

		- `minimize()`
		- `maximize()`
		- `restore()`
		- `startResize()`
		- `startMove()`
	**/
	public var closed(get, never):Bool;

	@:noCompletion private function get_closed():Bool
	{
		return __closed;
	}

	/**
		Reports the maximizable setting used to create this window.

		The `maximizable` setting cannot be changed after a window is created.

		**Note:** Some Linux window managers allow windows to be maximized by
		the user even when the `maximizable` property is set to `false`.
	**/
	public var maximizable(get, never):Bool;

	@:noCompletion private function get_maximizable():Bool
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __initOptions.maximizable;
	}

	/**
		Reports the minimizable setting used to create this window.

		The `minimizable` setting cannot be changed after a window is created.

		**Note:** Some Linux window managers allow windows to be minimizable by
		the user even when the `minimizable` property is set to `false`.
	**/
	public var minimizable(get, never):Bool;

	@:noCompletion private function get_minimizable():Bool
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __initOptions.minimizable;
	}

	/**
		The NativeWindow object that owns this window.

		Window ownership is established when a window is created and cannot be
		changed. To create a window that has an owner, set the owning
		NativeWindow object as the `owner` property of the
		NativeWindowInitOptions object used to create the owned window.

		**Note:** On Linux, some window managers do not display owned windows in
		front of the owning window when the owner is in fullscreen mode.
	**/
	public var owner(get, never):NativeWindow;

	@:noCompletion private function get_owner():NativeWindow
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __initOptions.owner;
	}

	/**
		Reports the window `renderMode` setting used to create this window.

		The value returned by `NativeWindow.renderMode` will be one of the
		constants defined in the NativeWindowRenderMode class.

		The `renderMode` setting cannot be changed after a window is created.
	**/
	public var renderMode(get, never):String;

	@:noCompletion private function get_renderMode():String
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __initOptions.renderMode;
	}

	/**
		Reports the resizable setting used to create this window.

		The `resizable` setting cannot be changed after a window is created.
	**/
	public var resizable(get, never):Bool;

	@:noCompletion private function get_resizable():Bool
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return __initOptions.resizable;
	}

	/**
		Reports the transparency setting used to create this window.

		The `transparent` property cannot be changed after a window is created
		 Transparency affects both the visual appearance and the mouse behavior
		 of the window. On Windows and Mac OS X, the window will not capture
		 mouse events when the `alpha` value of the pixel is below a certain
		 threshold, which varies between about `.06` and `.01` depending on th
		  operating system. On Linux, the window will capture mouse events above
		  completely transparent areas and therefore will prevent users from
		  accessing other windows and items on the desktop.

		**Note:** Window transparency cannot always be supported. If the user's
		operating system configuration is such that transparency is not
		available, the window will be created without transparency. Areas that
		would have been transparent are composited against black. Use the
		`NativeWindow.supportsTransparency` property to determine whether window
		transparency is supported.
	**/
	public var transparent(get, never):Bool;

	@:noCompletion private function get_transparent():Bool
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		return false;
	}

	/**
		The minimum size for this window.

		The size limit is specified as the coordinates of a Point object. The
		point `x` property corresponds to the window width, the `y` property to
		the window height.

		Setting `minSize`, will change the window bounds if the current bounds
		are smaller than the new minimum size.

		The `minSize` restriction is enforced for window resizing operations
		invoked both through Haxe code and through the operating system.

		Note: The width and height of any displayed system chrome may make it
		impossible to set a window as small as the specified minimum size.

		@see `NativeWindow.maxSize`
		@see `NativeWindow.width`
		@see `NativeWindow.height`
	**/
	#if openfl_flight_native_host public #else private #end var minSize(get, set):Point;

	@:noCompletion private function get_minSize():Point
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		final limit = __window.__sharedWindow.minimumSize;
		return limit == null ? new Point() : new Point(limit.width, limit.height);
		#else
		return new Point(__flightWindow.minWidth, __flightWindow.minHeight);
		#end
	}

	@:noCompletion private function set_minSize(value:Point):Point
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		__window.__sharedWindow.setSizeLimit(true, Std.int(value.x), Std.int(value.y));
		#else
		FlightApplication.setWindowMinimumSize(cast __flightHost, __flightWindow, Std.int(value.x), Std.int(value.y));
		#end
		return value;
	}

	/**
		The maximum size for this window.

		The size limit is specified as the coordinates of a Point object. The
		point `x` property corresponds to the window width, the `y` property to
		the window height.

		The `maxSize` restriction is enforced for window resizing operation
		invoked both through Haxe code and through the operating system.

		Setting `maxSize` will change the window bounds if the current bounds
		are larger than the new maximum size.

		If the width or height specified is greater than the maximum allowed
		width or height, then the window width is set to the closest legal size.
		The factors that determine the minimum and maximum width and height are
		the following:

		- The maximum operating system limit, which is the value
		`NativeWindow.systemMaxSize`.
		- The maximum width and height of a window in Adobe AIR, which is 4095
		pixels for each. (In AIR 1.5 and earlier, the maximum width and height
		of a window is 2880 pixels each.)

		Note: On some operating systems, such as Mac OS X, maximizing a window
		will only enlarge the window to the `maxSize` value even if the
		maximized window will be smaller than the operating system screen. The
		window will still be in the maximized display state.

		@see `NativeWindow.maxSize`
		@see `NativeWindow.width`
		@see `NativeWindow.height`
	**/
	#if openfl_flight_native_host public #else private #end var maxSize(get, set):Point;

	@:noCompletion private function get_maxSize():Point
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		final limit = __window.__sharedWindow.maximumSize;
		return limit == null ? new Point(-1, -1) : new Point(limit.width, limit.height);
		#else
		return new Point(__flightWindow.maxWidth, __flightWindow.maxHeight);
		#end
	}

	@:noCompletion private function set_maxSize(value:Point):Point
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		__window.__sharedWindow.setSizeLimit(false, Std.int(value.x), Std.int(value.y));
		#else
		FlightApplication.setWindowMaximumSize(cast __flightHost, __flightWindow, Std.int(value.x), Std.int(value.y));
		#end
		return value;
	}

	/**
		Activates this window.

		Activating a window will:

		- Make the window visible
		- Bring the window to the front
		- Give the window keyboard and mouse focus

		On Linux, `activate()` is an asynchronous operation.

		The NativeWindow object dispatches an `activate` event on all platforms.
	**/
	public function activate():Void
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		visible = true;
		#if openfl_flight_native_host
		__window.focus();
		#else
		FlightApplication.focusWindow(cast __flightHost, __flightWindow);
		#end
	}

	/**
		Closes this window.

		A `close` event is dispatched as soon as the close operation is
		complete. A `closing` event will not be dispatched. If cancellation of
		the close operation should be allowed, manually dispatch a `closing`
		event and check whether any registered listeners cancel the default
		behavior before calling the `close()` method.

		When a window is closed, any windows that it owns are also closed. The
		owned windows do not dispatch `closing` events.

		If display object instances that are currently in the window are not
		referenced elsewhere they will be garbage collected and destroyed,
		except on the initial application window created by AIR. To allow
		display objects on the initial window to be garbage collected, remove
		them from the window stage.

		After being closed, the NativeWindow object is still a valid reference,
		but accessing most properties and methods will throw an illegal
		operation error.

		Closed windows cannot be reopened. If the window is already closed, no
		action is taken and no events are dispatched.

		Note: to hide a window without closing it, set the window's `visible`
		property to `false`.
	**/
	public function close():Void
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		__skipClosingEvent = true;
		#if openfl_flight_native_host
		__window.close();
		#else
		FlightApplication.closeWindow(cast __flightHost, __flightWindow);
		#end
	}

	/**
		Minimizes this window.

		Calling `minimize()` dispatches a `displayStateChange` event, and, if
		applicable, a `move` and a `resize` event. Whereas system chrome will
		dispatch a `displayStateChanging` event that can be canceled when a
		minimize command is initiated by a user, calling `minimize()` directly
		does not. Your minimize logic may manually implement this behavior, if
		desired.

		The `minimize()` method executes asynchronously. To detect th
		completion of the state change, listen for the `displayStateChange`
		event, which is dispatched on all platforms. If the window is already
		minimized, no action is taken and no events are dispatched.

		Any windows owned by this window are hidden when it is minimized. The
		owned windows do not dispatch `displayStateChanging` or
		`displayStateChange` events.

		**Notes:**

		- On Windows, minimizing an invisible window (`visible == false`), will
		make the window visible.
		- Some Linux window managers do not allow utility windows to be
		minimized.
	**/
	public function minimize():Void
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		__window.minimized = true;
		#else
		if (__flightWindow.maximized) FlightApplication.restoreWindow(cast __flightHost, __flightWindow);
		FlightApplication.minimizeWindow(cast __flightHost, __flightWindow);
		#end
	}

	/**
		Maximizes this window.

		Calling `maximize()` method dispatches a `displayStateChange` event,
		and, if applicable, a `move` and a `resize` event. Whereas system chrome
		will dispatch a `displayStateChanging` event that can be canceled when a
		maximize command is initiated by a user, your maximize logic must
		manually implement this behavior, if desired.

		The `maximize()` method executes asynchronously. To detect the
		completion of the state change, listen for the `displayStateChange`
		event. If the window is already maximized, no action is taken and no
		events are dispatched.

		**OS behavior notes:**

		- On operating systems, such as Mac OS X, in which maximizing a window
		does not also prevent resizing, calling `maximize()` will zoom the
		window to fill the screen, but will not prevent subsequent resizing of
		the window. Resizing a zoomed window will also restore the display
		state.
		- On some operating systems, such as Mac OS X, as well as on some Linux
		window managers, maximizing a window will not expand the window beyond
		the width and height specified in the `maxSize` property. On others, the
		window will expand to fill the screen even if the screen is larger than
		the `maxSize`.
		- Some Linux window managers do not allow utility windows to be
		maximized.
	**/
	public function maximize():Void
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		__window.maximized = true;
		#else
		if (__flightWindow.minimized) FlightApplication.restoreWindow(cast __flightHost, __flightWindow);
		FlightApplication.maximizeWindow(cast __flightHost, __flightWindow);
		#end
	}

	/**
		Restores this window from either a minimized or a maximized state.

		Calling `restore()` dispatches a `displayStateChange` event, and, if
		applicable, a `move` and a `resize` event. Whereas system chrome will
		dispatch a `displayStateChanging` event that can be canceled when a
		restore command is initiated by a user, your restore logic must manually
		implement this behavior, if desired.

		If the window is already in the `NativeWindowDisplayState.NORMAL` state,
		no action is taken and no events are dispatched.

		To detect the completion of the state change, listen for the
		`displayStateChange` event, which is dispatched on all platforms.
	**/
	public function restore():Void
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		#if openfl_flight_native_host
		if (__window.minimized) __window.minimized = false;
		else if (__window.maximized) __window.maximized = false;
		#else
		FlightApplication.restoreWindow(cast __flightHost, __flightWindow);
		#end
	}

	/**
		Starts a system-controlled move of this window.

		When called from a `mouseDown` event, this method begins a mouse-driven
		move sequence that continues until a `mouseUp` event occurs. Returns
		`false` when the left mouse button is not down or a move is already in
		progress.
	**/
	public function startMove():Bool
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		// As OpenFL 9.6.0: the window follows the mouse until the left button is released
		if (__moveInProgress || !__mouseButtonDown) return false;
		#if openfl_flight_native_host
		__moveInProgress = true;
		__window.onMouseMove.add(__onStartMoveMouseMove);
		return true;
		#else
		return false;
		#end
	}

	/**
		Returns a list of the NativeWindow objects that are owned by this
		window.

		You cannot change ownership of NativeWindows by adding or removing
		objects from the returned vector. Window ownership cannot be changed
		after a window is created.
	**/
	public function listOwnedWindows():Vector<NativeWindow>
	{
		if (__closed)
		{
			throw new Error(ERROR_CLOSED, 3200);
		}
		// don't allow the original value to be edited externally
		return __ownedWindows.copy();
	}

	#if openfl_flight_native_host
	private function __desktopCanClose():Bool
	{
		if (__skipClosingEvent) return true;
		if (__dispatchingClosing) return false;
		__dispatchingClosing = true;
		try
		{
			final accepted = dispatchEvent(new Event(Event.CLOSING, false, true));
			__dispatchingClosing = false;
			return accepted;
		}
		catch (error:haxe.Exception)
		{
			__dispatchingClosing = false;
			throw error;
		}
	}
	#else
	@:noCompletion private static function __createWindowShell(width:Int, height:Int):Window
	{
		var shell:Dynamic = Type.createEmptyInstance(Window);
		shell.application = null;
		shell.context = null;
		shell.frameRate = 60;
		shell.fullscreen = false;
		shell.height = height;
		shell.scale = 1;
		shell.title = "";
		shell.visible = false;
		shell.width = width;
		shell.x = 0;
		shell.y = 0;
		shell.stage = new Stage(cast shell, 0xFFFFFF);
		return cast shell;
	}

	@:noCompletion private function __flight_onCloseRequest():Void
	{
		if (!__skipClosingEvent && !dispatchEvent(new Event(Event.CLOSING, false, true)))
		{
			FlightSignals.cancelSignal(__flightWindow.onCloseRequest);
		}
	}

	@:noCompletion private function __flight_onMove():Void
	{
		window_onMove(__flightWindow.x, __flightWindow.y);
	}

	@:noCompletion private function __flight_onResize():Void
	{
		window_onResize(__flightWindow.width, __flightWindow.height);
	}
	#end

	@:noCompletion private function window_onFocusIn():Void
	{
		if (__active)
		{
			return;
		}

		__active = true;
		NativeApplication.nativeApplication.__activeWindow = this;
		dispatchEvent(new Event(Event.ACTIVATE, false, false));
		// TODO: dispatch only when the previously focused window was from
		// a different application
		NativeApplication.nativeApplication.dispatchEvent(new Event(Event.ACTIVATE, false, false));
	}

	@:noCompletion private function window_onFocusOut():Void
	{
		if (!__active)
		{
			return;
		}

		__active = false;
		__mouseButtonDown = false;
		__stopStartMove();
		if (NativeApplication.nativeApplication.__activeWindow == this)
		{
			NativeApplication.nativeApplication.__activeWindow = null;
			// TODO: dispatch only when the next focused window isn't a part of
			// this application
			NativeApplication.nativeApplication.dispatchEvent(new Event(Event.DEACTIVATE, false, false));
		}
		dispatchEvent(new Event(Event.DEACTIVATE, false, false));
	}

	@:noCompletion private function window_onMove(x:Float, y:Float):Void
	{
		var beforeBounds = new Rectangle(__previousX, __previousY, __flightWindow.width, __flightWindow.height);
		var afterBounds = new Rectangle(__flightWindow.x, __flightWindow.y, __flightWindow.width, __flightWindow.height);
		__previousX = Std.int(__flightWindow.x);
		__previousY = Std.int(__flightWindow.y);
		dispatchEvent(new NativeWindowBoundsEvent(NativeWindowBoundsEvent.MOVE, false, false, beforeBounds, afterBounds));
	}

	@:noCompletion private function window_onResize(width:Float, height:Float):Void
	{
		var beforeBounds = new Rectangle(__flightWindow.x, __flightWindow.y, __previousWidth, __previousHeight);
		var afterBounds = new Rectangle(__flightWindow.x, __flightWindow.y, __flightWindow.width, __flightWindow.height);
		__previousWidth = Std.int(__flightWindow.width);
		__previousHeight = Std.int(__flightWindow.height);
		#if !openfl_flight_native_host
		__window.width = __previousWidth;
		__window.height = __previousHeight;
		__window.stage.__setLogicalSize(__previousWidth, __previousHeight);
		#end
		dispatchEvent(new NativeWindowBoundsEvent(NativeWindowBoundsEvent.RESIZE, false, false, beforeBounds, afterBounds));
	}

	@:noCompletion private function window_onMinimize():Void
	{
		var beforeDisplayState = __previousDisplayState;
		var afterDisplayState = NativeWindowDisplayState.MINIMIZED;
		__previousDisplayState = afterDisplayState;
		dispatchEvent(new NativeWindowDisplayStateEvent(NativeWindowDisplayStateEvent.DISPLAY_STATE_CHANGE, false, false, beforeDisplayState,
			afterDisplayState));
	}

	@:noCompletion private function window_onMaximize():Void
	{
		var beforeDisplayState = __previousDisplayState;
		var afterDisplayState = NativeWindowDisplayState.MAXIMIZED;
		__previousDisplayState = afterDisplayState;
		dispatchEvent(new NativeWindowDisplayStateEvent(NativeWindowDisplayStateEvent.DISPLAY_STATE_CHANGE, false, false, beforeDisplayState,
			afterDisplayState));
	}

	@:noCompletion private function window_onRestore():Void
	{
		var beforeDisplayState = __previousDisplayState;
		var afterDisplayState = NativeWindowDisplayState.NORMAL;
		__previousDisplayState = afterDisplayState;
		dispatchEvent(new NativeWindowDisplayStateEvent(NativeWindowDisplayStateEvent.DISPLAY_STATE_CHANGE, false, false, beforeDisplayState,
			afterDisplayState));
	}

	@:noCompletion private function window_onMouseDown(x:Float, y:Float, button:lime.ui.MouseButton):Void
	{
		if (button != lime.ui.MouseButton.LEFT) return;
		__mouseButtonDown = true;
		// the grab point inside the window
		__dragOffsetX = x;
		__dragOffsetY = y;
	}

	@:noCompletion private function window_onMouseUp(x:Float, y:Float, button:Int):Void
	{
		if (button != 0) return;
		__mouseButtonDown = false;
		__stopStartMove();
	}

	@:noCompletion private function __onStartMoveMouseMove(x:Float, y:Float):Void
	{
		if (!__moveInProgress || __closed || !__mouseButtonDown)
		{
			__stopStartMove();
			return;
		}
		var targetX = Std.int(__window.x + x - __dragOffsetX);
		var targetY = Std.int(__window.y + y - __dragOffsetY);
		if (targetX == __window.x && targetY == __window.y) return;
		var beforeBounds = new Rectangle(__window.x, __window.y, __window.width, __window.height);
		var afterBounds = new Rectangle(targetX, targetY, __window.width, __window.height);
		if (!dispatchEvent(new NativeWindowBoundsEvent(NativeWindowBoundsEvent.MOVING, false, true, beforeBounds, afterBounds)))
		{
			__stopStartMove();
			return;
		}
		__window.move(targetX, targetY);
	}

	@:noCompletion private function __stopStartMove():Void
	{
		if (!__moveInProgress) return;
		__moveInProgress = false;
		__window.onMouseMove.remove(__onStartMoveMouseMove);
	}

	@:noCompletion private function window_onClose():Void
	{
		__mouseButtonDown = false;
		__stopStartMove();
		// all child windows are closed when their owner is closed
		// the child windows do not dispatch Event.CLOSING
		while (__ownedWindows.length > 0)
		{
			var childWindow = __ownedWindows.pop();
			childWindow.close();
		}
		__closed = true;
		if (__initOptions.owner != null)
		{
			var index = __initOptions.owner.__ownedWindows.indexOf(this);
			if (index != -1)
			{
				__initOptions.owner.__ownedWindows.removeAt(index);
			}
		}
		var nativeApplication = NativeApplication.nativeApplication;
		var index = nativeApplication.__openedWindows.indexOf(this);
		if (index != -1)
		{
			nativeApplication.__openedWindows.splice(index, 1);
		}
		if (nativeApplication.__activeWindow == this) nativeApplication.__activeWindow = null;
		#if !openfl_flight_native_host
		FlightApplication.unregisterApplicationWindow(nativeApplication.__flightApplication, __flightWindow);
		FlightApplication.disposeApplicationWindow(__flightWindow);
		#end
		dispatchEvent(new Event(Event.CLOSE));
		#if !openfl_flight_native_host
		if (nativeApplication.autoExit && nativeApplication.__openedWindows.length == 0) nativeApplication.exit();
		#end
	}
}
#else
#if air
typedef NativeWindow = flash.display.NativeWindow;
#end
#end
