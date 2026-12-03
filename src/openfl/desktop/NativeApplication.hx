package openfl.desktop;

#if (!flash && sys && (!flash_doc_gen || air_doc_gen))
#if !openfl_flight_native_host
import flight.App as FlightApp;
import flight.Application as FlightApplication;
import flight.Power as FlightPower;
import flight.Signals as FlightSignals;
import flight.types.App as FlightAppData;
import flight.types.Application as FlightApplicationData;
import flight.types.Host as FlightHost;
#end
import openfl.display.Application;
import openfl.display.NativeWindow;
import openfl.Lib;
import openfl.errors.ArgumentError;
import openfl.events.Event;
import openfl.events.EventDispatcher;

/**
	The NativeApplication class represents this OpenFL application.

	The NativeApplication class provides application information,
	application-wide functions, and dispatches application-level events.

	The NativeApplication object is a singleton object, created automatically
	at startup. Get the NativeApplication instance of an application with the
	static property `NativeApplication.nativeApplication`.
**/
@:access(openfl.display.Application)
class NativeApplication extends EventDispatcher
{
	@:noCompletion private static var __nativeApplication:NativeApplication;

	/**
		The singleton instance of the `NativeApplication` object.
	**/
	public static var nativeApplication(get, never):NativeApplication;

	@:noCompletion private static function get_nativeApplication():NativeApplication
	{
		if (__nativeApplication == null)
		{
			__nativeApplication = new NativeApplication();
		}

		return __nativeApplication;
	}

	/**
		Indicates whether `setAsDefaultApplication()`,
		`removeAsDefaultApplication()`, and `isSetAsDefaultApplication()` are
		supported on the current platform.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		If `true`, then the above methods will work as documented. If `false`,
		then `setAsDefaultApplication()` and `removeDefaultApplication()` do
		nothing and `isSetAsDefaultApplication()` returns `false`.

		@see `NativeApplication.setAsDefaultApplication()`
		@see `NativeApplication.removeAsDefaultApplication()`
		@see `NativeApplication.isSetAsDefaultApplication()`
	**/
	public static var supportsDefaultApplication(get, never):Bool;

	@:noCompletion private static function get_supportsDefaultApplication():Bool
	{
		return false;
	}

	/**
		Indicates whether OpenFL supports dock-style application icons on the
		current operating system.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		If `true`, the `NativeApplication.icon` property is of type `DockIcon`.

		The Mac OS X user interface provides an application "dock" containing
		icons for applications that are running or are frequently used.

		Be sure to use the `NativeApplication.supportsDockIcon` property to
		determine whether the operating system supports application dock icons.
		Using other means (such as `Capabilities.os`) to determine support can
		lead to programming errors (if some possible target operating systems
		are not considered).
	**/
	public static var supportsDockIcon(get, never):Bool;

	@:noCompletion private static function get_supportsDockIcon():Bool
	{
		return false;
	}

	/**
		Specifies whether the current operating system supports a global
		application menu bar.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		When `true`, the `NativeApplication.menu` property can be used to
		define (or access) a native application menu.

		Be sure to use the `NativeApplication.supportsMenu` property to
		determine whether the operating system supports the application menu
		bar. Using other means (such as `Capabilities.os`) to determine support
		can lead to programming errors (if some possible target operating
		systems are not considered).
	**/
	public static var supportsMenu(get, never):Bool;

	@:noCompletion private static function get_supportsMenu():Bool
	{
		return false;
	}

	/**
		Indicates whether `startAtLogin` is supported on the current platform.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		If `true`, then `startAtLogin` works as documented. If `false`, then
		`startAtLogin` has no effect.

		@see `NativeApplication.startAtLogin`
	**/
	public static var supportsStartAtLogin(get, never):Bool;

	@:noCompletion private static function get_supportsStartAtLogin():Bool
	{
		return false;
	}

	/**
		Specifies whether OpenFL supports system tray icons on the current
		operating system.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		If true, the `NativeApplication.icon` property is of type
		`SystemTrayIcon`.

		The Windows user interface provides the "system tray" region of the task
		bar, officially called the Notification Area, in which application icons
		can be displayed. No default icon is shown. You must set the bitmaps
		array of the icon object to display an icon.

		Be sure to use the `NativeApplication.supportsSystemTrayIcon` property
		to determine whether the operating system supports system tray icons.
		Using other means (such as `Capabilities.os`) to determine support can
		lead to programming errors (if some possible target operating systems
		are not considered).
	**/
	public static var supportsSystemTrayIcon(get, never):Bool;

	@:noCompletion private static function get_supportsSystemTrayIcon():Bool
	{
		return false;
	}

	#if openfljs
	@:noCompletion private static function __init__()
	{
		untyped global.Object.defineProperty(NativeApplication, "nativeApplication", {
			get: function()
			{
				return NativeApplication.get_nativeApplication();
			}
		});
	}
	#end

	@:noCompletion private var __activeWindow:NativeWindow;
	#if !openfl_flight_native_host
	@:noCompletion private var __flightApp:FlightAppData;
	@:noCompletion private var __flightApplication:FlightApplicationData;
	@:noCompletion private var __flightHost:FlightHost;
	#end
	@:noCompletion private var __idleThreshold:Int = 300;
	@:noCompletion private var __systemIdleMode:SystemIdleMode = SystemIdleMode.NORMAL;

	/**
		The active application window.

		If the active desktop window does not belong to this application, or
		there is no active window, `activeWindow` is `null`.

		This property is not supported on platforms that do not support the
		NativeWindow class.
	**/
	public var activeWindow(get, never):NativeWindow;

	@:noCompletion private function get_activeWindow():NativeWindow
	{
		return __activeWindow;
	}

	/**
		The application descriptor for this application. Flight does not expose
		the AIR application descriptor, so this value is `null` on OpenFL targets.
	**/
	public var applicationDescriptor(get, never):Xml;

	@:noCompletion private function get_applicationDescriptor():Xml
	{
		return null;
	}

	/**
		The application ID of this application.

		The value of this ID is set in the application descriptor file.
	**/
	public var applicationID(get, never):String;

	@:noCompletion private function get_applicationID():String
	{
		var application = Lib.application;
		if (application == null) return null;
		var meta:Dynamic = Reflect.field(application, "meta");
		if (meta == null) return null;
		var getter = Reflect.field(meta, "get");
		return getter == null ? Reflect.field(meta, "packageName") : Reflect.callMethod(meta, getter, ["packageName"]);
	}

	/**
		Specifies whether the application should automatically terminate when
		all windows have been closed.

		When `autoExit` is `true`, which is the default, the application
		terminates when all windows are closed. Both `exiting` and `exit` events
		are dispatched. When `autoExit` is `false`, you must call
		`NativeApplication.nativeApplication.exit()` to terminate the
		application.

		This property is not supported on platforms that do not support the
		`NativeWindow` class.
	**/
	public var autoExit:Bool = true;

	/**
		The application icon.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		Use `NativeApplication.supportsDockIcon` and
		`NativeApplication.supportsSystemTrayIcon` to determine the icon class.
		The type will be one of the subclasses of InteractiveIcon. On macOS,
		`NativeApplication.icon` is an object of type DockIcon. On Windows,
		`NativeApplication.icon` is an object of type SystemTrayIcon. When an
		application icon is not supported, `NativeApplication.supportsDockIcon`
		and `NativeApplication.supportsSystemTrayIcon` are both `false` and the
		`icon` property is `null`.

		The `icon` object is automatically created, but it is not initialized
		with image data. On some operating systems, such as macOS, a default
		image is supplied. On others, such as Windows, the icon is not displayed
		unless image data is assigned to it. To assign an icon image, set the
		`icon.bitmaps` property with an array containing at least one BitmapData
		object. If more than one BitmapData object is included in the array,
		then the operating system chooses the image that is closest in size to
		the icon's display dimensions, scaling the image if necessary.
	**/
	public var icon(default, never):InteractiveIcon = null;

	/**
		The number of seconds without user input before the application is idle.
	**/
	public var idleThreshold(get, set):Int;

	@:noCompletion private function get_idleThreshold():Int
	{
		return __idleThreshold;
	}

	@:noCompletion private function set_idleThreshold(value:Int):Int
	{
		if (value < 5 || value > 86400) throw new ArgumentError("idleThreshold must be between 5 and 86400 seconds");
		return __idleThreshold = value;
	}

	/**
		The application menu. Flight has no OpenFL NativeMenu adapter yet.
	**/
	public var menu:Dynamic = null;

	/**
		In Adobe AIR, when targeting iOS, this property indicates if the
		application was compiled AOT or if code is using the slower interpreter
		without JIT. On all other platforms and operating systems, this
		property returns `false`.
	**/
	public var isCompiledAOT(get, never):Bool;

	@:noCompletion private function get_isCompiledAOT():Bool
	{
		return false;
	}

	@:noCompletion private var __openedWindows:Array<NativeWindow> = [];

	/**
		An array containing all the open native windows of this application.

		This property is not supported on platforms that do not support the
		NativeWindow class.
	**/
	public var openedWindows(get, never):Array<NativeWindow>;

	@:noCompletion private function get_openedWindows():Array<NativeWindow>
	{
		// don't allow the original value to be edited externally
		return __openedWindows.copy();
	}

	/**
		The publisher ID for this application. Flight does not expose AIR
		publisher metadata, so this value is `null` on OpenFL targets.
	**/
	public var publisherID(get, never):String;

	@:noCompletion private function get_publisherID():String
	{
		return null;
	}

	/**
		The patch level of the runtime hosting this application.
	**/
	public var runtimePatchLevel(get, never):UInt;

	@:noCompletion private function get_runtimePatchLevel():UInt
	{
		return 0;
	}

	/**
		The version number of the runtime hosting this application.
	**/
	public var runtimeVersion(get, never):String;

	@:noCompletion private function get_runtimeVersion():String
	{
		return null;
	}

	/**
		Specifies whether this application is automatically launched whenever
		the current user logs in.

		You can test for support at run time using the
		`NativeApplication.supportsStartAtLogin` property.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		_Adobe AIR profile support:_ This feature is supported on all desktop
		operating systems, but is not supported on mobile devices or AIR for
		TV devices. See
		[AIR Profile Support](http://help.adobe.com/en_US/air/build/WS144092a96ffef7cc16ddeea2126bb46b82f-8000.html)
		for more information regarding API support across multiple profiles.

		The `startAtLogin` property reflects the status of the
		operating-system-defined mechanism for designating that an application
		should start automatically when a user logs in. The user can change the
		status manually by using the operating system user interface. This
		property reflects the current status, whether the status was last
		changed by the application or by the operating system.

		@see `NativeApplication.supportsStartAtLogin`
	**/
	public var startAtLogin:Bool = false;

	/**
		Controls whether the host system may enter its normal idle mode.
	**/
	public var systemIdleMode(get, set):SystemIdleMode;

	@:noCompletion private function get_systemIdleMode():SystemIdleMode
	{
		return __systemIdleMode;
	}

	@:noCompletion private function set_systemIdleMode(value:SystemIdleMode):SystemIdleMode
	{
		if (value != SystemIdleMode.KEEP_AWAKE && value != SystemIdleMode.NORMAL)
		{
			throw new ArgumentError("Invalid systemIdleMode");
		}
		#if !openfl_flight_native_host
		if (__hasFlightPowerHost())
		{
			if (value == SystemIdleMode.KEEP_AWAKE) FlightPower.acquirePowerKeepAwake(cast __flightHost, "PreventDisplaySleep");
			else FlightPower.releasePowerKeepAwake(cast __flightHost);
		}
		#end
		return __systemIdleMode = value;
	}

	private function new()
	{
		super();
		#if !openfl_flight_native_host
		__flightHost = Application.__getFlightHost(cast Application.current);
		__flightApp = FlightApp.createApp();
		FlightSignals.connectSignal(__flightApp.onActivate, function():Void dispatchEvent(new Event(Event.ACTIVATE)));
		FlightSignals.connectSignal(__flightApp.onAllWindowsClosed, function():Void
		{
			if (autoExit) exit();
		});
		FlightSignals.connectSignal(__flightApp.onQuitRequest, function():Void
		{
			if (!dispatchEvent(new Event(Event.EXITING, false, true))) FlightSignals.cancelSignal(__flightApp.onQuitRequest);
		});
		__flightApplication = FlightApplication.createApplication();
		FlightApplication.enableApplicationLifecycleSignals(__flightApplication);
		#end
	}

	/**
		Activates this application and, when supplied, the requested window.
	**/
	public function activate(window:NativeWindow = null):Void
	{
		#if openfl_flight_native_host
		if (window == null && Application.current != null && Application.current.window != null) Application.current.window.focus();
		#else
		if (__hasFlightAppFocusHost()) FlightApp.focusApp(cast __flightHost);
		#end
		if (window != null) window.activate();
	}

	/** Invokes the focused object's delete command when supported. **/
	public function clear():Bool return false;

	/** Invokes the focused object's copy command when supported. **/
	public function copy():Bool return false;

	/** Invokes the focused object's cut command when supported. **/
	public function cut():Bool return false;

	/**
		Terminates this application.

		The call to the `exit()` method will return; the shutdown sequence does
		not begin until the currently executing code (such as a current event
		handler) has completed. Pending asynchronous operations are canceled and
		may or may not complete.

		Note that an `exiting` event is not dispatched. If an `exiting` event is
		required by application logic, call
		`NativeApplication.nativeApplication.dispatchEvent()`, passing in an
		`Event` object of type `exiting`. For any open windows, `NativeWindow`
		objects do dispatch `closing` and `close` events. Calling the
		`preventDefault()` method of `closing` event object prevents the
		application from exiting.

		**Note:** This method is not supported on the iOS operating system.
	**/
	public function exit(code:Int = 0):Void
	{
		#if lime
		lime.system.System.exit(code);
		#elseif openfl_flight_native_host
		if (Application.current != null) Application.current.__requestDesktopExit(code);
		#else
		if (__hasFlightAppQuitHost()) FlightApp.quitApp(cast __flightHost);
		#end
	}

	@:noCompletion private static inline function __hasFlightAppFocusHost():Bool
	{
		#if ((js && html5) || (lime && sys && !clay))
		return true;
		#else
		return false;
		#end
	}

	@:noCompletion private static inline function __hasFlightAppQuitHost():Bool
	{
		#if ((js && html5) || (clay && sys) || (lime && sys))
		return true;
		#else
		return false;
		#end
	}

	@:noCompletion private static inline function __hasFlightPowerHost():Bool
	{
		#if (js && html5)
		return true;
		#else
		return false;
		#end
	}

	/**
		Returns the path of the default application for an extension.
	**/
	public function getDefaultApplication(extension:String):String
	{
		return null;
	}

	/**
		Specifies whether this application is currently the default application
		for opening files with the specified extension.

		You can test for support at run time using the
		`NativeApplication.supportsDefaultApplication` property.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		_Adobe AIR profile support:_ This feature is supported on all desktop
		operating systems, but is not supported on mobile devices or AIR for TV
		devices. See
		[AIR Profile Support](http://help.adobe.com/en_US/air/build/WS144092a96ffef7cc16ddeea2126bb46b82f-8000.html)
		for more information regarding API support across multiple profiles.
	**/
	public function isSetAsDefaultApplication(extension:String):Bool
	{
		return false;
	}

	/** Invokes the focused object's paste command when supported. **/
	public function paste():Bool return false;

	/**
		Removes this application as the default for opening files with the
		specified extension.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		**Note:** This method can only be used with file types listed in the
		fileTypes statement in the application descriptor.
	**/
	public function removeAsDefaultApplication(extension:String):Void {}

	/**
		Sets this application as the default application for opening files with
		the specified extension.

		_OpenFL target support:_ Not currently supported, except when targeting AIR.

		**Note:** This method can only be used with file types declared in the
		fileTypes statement in the application descriptor.
	**/
	public function setAsDefaultApplication(extension:String):Void {}

	/** Invokes the focused object's select-all command when supported. **/
	public function selectAll():Bool return false;
}
#else
#if air
typedef NativeApplication = flash.desktop.NativeApplication;
#end
#end
