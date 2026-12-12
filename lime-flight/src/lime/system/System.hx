package lime.system;

import flighthost.DisplayInfo;
import haxe.io.Path;
import lime.app.Application;
import lime.graphics.PixelFormat;
import lime.math.Rectangle;
import lime.utils.ArrayBuffer;
import lime.utils.UInt8Array;
import lime.utils.UInt16Array;

@:access(lime.system.Display)
@:access(lime.system.DisplayMode)
class System
{
	/**
		Determines if the screen saver is allowed to start or not.
	**/
	public static var allowScreenTimeout(get, set):Bool;

	public static var applicationDirectory(get, never):String;
	public static var applicationStorageDirectory(get, never):String;
	public static var desktopDirectory(get, never):String;
	public static var deviceModel(get, never):String;
	public static var deviceVendor(get, never):String;
	public static var disableCFFI:Bool;
	public static var documentsDirectory(get, never):String;
	public static var endianness(get, never):Endian;
	public static var fontsDirectory(get, never):String;
	public static var numDisplays(get, never):Int;
	public static var platformLabel(get, never):String;
	public static var platformName(get, never):String;
	public static var platformVersion(get, never):String;
	public static var userDirectory(get, never):String;

	private static final started = haxe.Timer.stamp();
	private static var nativeEndianness:Endian;
	private static final applicationEntryPoints = new Map<String, Dynamic->Void>();
	#if sys
	private static final directories = new Map<SystemDirectory, String>();
	#if target.threaded
	private static final directoryLock = new sys.thread.Mutex();
	#end
	#end

	#if (js && html5)
	@:keep @:expose("lime.embed")
	public static function embed(projectName:String, element:Dynamic, width:Null<Int> = null, height:Null<Int> = null, config:Dynamic = null):Void
	{
		final start = applicationEntryPoints.get(projectName);
		if (start == null) return;

		final target:js.html.Element = if (element is String) js.Browser.document.getElementById(cast element)
			else if (element == null) js.Browser.document.createDivElement()
			else cast element;
		if (target == null)
		{
			js.Browser.console.log("[lime.embed] ERROR: Cannot find target element: " + element);
			return;
		}
		if (config == null) config = {};
		if (Reflect.hasField(config, "background") && (config.background is String))
		{
			var background = StringTools.replace(config.background, "#", "");
			if (background.indexOf("0x") == -1) background = "0x" + background;
			config.background = Std.parseInt(background);
		}
		config.element = target;
		config.width = width ?? 0;
		config.height = height ?? 0;
		start(config);
	}
	#end

	@:noCompletion private static function __registerEntryPoint(projectName:String, entryPoint:Dynamic->Void):Void
	{
		applicationEntryPoints.set(projectName, entryPoint);
	}

	public static function exit(code:Int):Void
	{
		#if ((sys || (js && html5)) && !macro)
		final application = Application.current;
		function complete():Void
		{
			#if sys
			Sys.exit(code);
			#else
			application?.window?.close();
			#end
		}
		if (application == null) complete(); else application.__exit(code, complete);
		#end
	}

	#if (!lime_doc_gen || lime_cffi)
	public static inline function load(library:String, method:String, args:Int = 0, lazy:Bool = false):Dynamic
	{
		#if !macro
		return CFFI.load(library, method, args, lazy);
		#else
		return null;
		#end
	}
	#end

	public static function getTimer():Int
	{
		#if (js && html5)
		return Std.int(js.Browser.window.performance.now());
		#else
		return Std.int((haxe.Timer.stamp() - started) * 1000);
		#end
	}

	public static function getDisplay(id:Int):Display
	{
		#if (js && html5)
		if (id != 0) return null;
		final browser = js.Browser.window;
		final screen = browser.screen;
		final orientation:Orientation = switch (screen.orientation?.type)
		{
			case LANDSCAPE_PRIMARY: LANDSCAPE;
			case LANDSCAPE_SECONDARY: LANDSCAPE_FLIPPED;
			case PORTRAIT_PRIMARY: PORTRAIT;
			case PORTRAIT_SECONDARY: PORTRAIT_FLIPPED;
			default: UNKNOWN;
		};
		final mode:flighthost.DisplayInfo.DisplayModeInfo = {
			width: screen.width,
			height: screen.height,
			refreshRate: 60,
			pixelFormat: cast PixelFormat.ARGB32
		};
		final bounds:flighthost.DisplayInfo.DisplayBounds = {x: 0, y: 0, width: mode.width, height: mode.height};
		return makeDisplay({
			id: 0,
			name: "Generic Display",
			dpi: 96 * browser.devicePixelRatio,
			orientation: cast orientation,
			bounds: bounds,
			safeArea: bounds,
			currentMode: mode,
			supportedModes: [mode]
		});
		#elseif (openfl_flight_desktop_display_modes && (hl || cpp) && !macro)
		if (id < 0 || Application.current == null) return null;
		final displays = flighthost.DesktopInput.current?.window?.operations.displays;
		return makeDisplay(displays == null ? flighthost.FlightDesktopWindowGeometry.systemDisplay(id) : displays.get(id));
		#else
		return null;
		#end
	}

	private static function makeDisplay(info:DisplayInfo):Display
	{
		if (info == null) return null;
		final display = new Display();
		display.id = info.id;
		display.name = info.name;
		display.dpi = info.dpi;
		display.orientation = cast info.orientation;
		final bounds = info.bounds;
		final safeArea = info.safeArea;
		display.bounds = new Rectangle(bounds.x, bounds.y, bounds.width, bounds.height);
		display.safeArea = new Rectangle(safeArea.x, safeArea.y, safeArea.width, safeArea.height);
		final current = info.currentMode;
		display.supportedModes = [
			for (mode in info.supportedModes)
				new DisplayMode(mode.width, mode.height, mode.refreshRate, cast mode.pixelFormat)
		];
		display.currentMode = Lambda.find(display.supportedModes, mode ->
			mode.width == current.width && mode.height == current.height && mode.refreshRate == current.refreshRate
			&& (cast mode.pixelFormat:Int) == current.pixelFormat);
		if (display.currentMode == null)
			display.currentMode = new DisplayMode(current.width, current.height, current.refreshRate, cast current.pixelFormat);
		return display;
	}

	private static function get_numDisplays():Int
	{
		#if (openfl_flight_desktop_display_modes && (hl || cpp) && !macro)
		if (Application.current == null) return 0;
		final displays = flighthost.DesktopInput.current?.window?.operations.displays;
		return displays == null ? flighthost.FlightDesktopWindowGeometry.systemDisplayCount() : displays.count();
		#else
		return 1;
		#end
	}

	public static function openFile(path:String):Void
	{
		openURL(path);
	}

	public static function openURL(url:String, target:String = "_blank"):Void
	{
		if (url == null) return;
		#if (js && html5)
		js.Browser.window.open(url, target);
		#elseif (openfl_flight_desktop_window && (hl || cpp))
		flighthost.FlightDesktopWindowGeometry.openURL(url);
		#elseif (sys && linux)
		Sys.command("/usr/bin/xdg-open", [url]);
		#elseif (sys && mac)
		Sys.command("/usr/bin/open", [url]);
		#elseif (sys && windows)
		Sys.command("start", ["", url]);
		#end
	}

	private static function get_allowScreenTimeout():Bool
	{
		#if (openfl_flight_desktop_screen_timeout && (hl || cpp) && !macro)
		Application.current?.__retainScreenTimeoutVideo();
		return flighthost.DesktopScreenTimeout.getAllowed();
		#else
		return true;
		#end
	}

	private static function set_allowScreenTimeout(value:Bool):Bool
	{
		#if (openfl_flight_desktop_screen_timeout && (hl || cpp) && !macro)
		Application.current?.__retainScreenTimeoutVideo();
		flighthost.DesktopScreenTimeout.setAllowed(value);
		return value;
		#else
		return true;
		#end
	}

	private static function get_applicationDirectory():String
		return getDirectory(APPLICATION);

	private static function get_applicationStorageDirectory():String
		return getDirectory(APPLICATION_STORAGE);

	private static function get_desktopDirectory():String
		return getDirectory(DESKTOP);

	private static function get_deviceModel():String
		return #if (sys && !(android || ios || tvos)) flighthost.SystemIdentity.deviceModel() #else null #end;

	private static function get_deviceVendor():String
		return #if (ios || tvos) "Apple" #elseif (sys && !android) flighthost.SystemIdentity.deviceVendor() #else null #end;

	private static function get_documentsDirectory():String
		return getDirectory(DOCUMENTS);

	private static function get_endianness():Endian
	{
		if (nativeEndianness == null)
		{
			#if (ps3 || wiiu || flash)
			nativeEndianness = BIG_ENDIAN;
			#else
			final buffer = new ArrayBuffer(2);
			final bytes = new UInt8Array(buffer);
			bytes[0] = 0xAA;
			bytes[1] = 0xBB;
			final words = new UInt16Array(buffer);
			nativeEndianness = words[0] == 0xAABB ? BIG_ENDIAN : LITTLE_ENDIAN;
			#end
		}
		return nativeEndianness;
	}

	private static function get_fontsDirectory():String
		return getDirectory(FONTS);

	private static function get_platformLabel():String
	{
		#if (sys && !(android || ios || tvos))
		return flighthost.SystemIdentity.platformLabel();
		#else
		final name = platformName;
		final version = platformVersion;
		return name != null && version != null ? name + " " + version : name;
		#end
	}

	private static function get_platformName():String
	{
		return #if android "Android" #elseif ios "iOS" #elseif tvos "tvOS" #elseif air "AIR" #elseif flash "Flash Player"
			#elseif nodejs "Node.js" #elseif js "HTML5" #elseif sys flighthost.SystemIdentity.platformName() #else null #end;
	}

	private static function get_platformVersion():String
		return #if flash flash.system.Capabilities.version #elseif (sys && !(android || ios || tvos)) flighthost.SystemIdentity.platformVersion()
			#else null #end;

	private static function get_userDirectory():String
		return getDirectory(USER);

	private static function getDirectory(directory:SystemDirectory):String
	{
		#if sys
		#if target.threaded
		directoryLock.acquire();
		#end
		if (!directories.exists(directory))
		{
			final path = try
			{
				switch (directory)
				{
					case APPLICATION: applicationBasePath();
					case APPLICATION_STORAGE: flighthost.SystemPaths.applicationStorageDirectory(Application.current?.meta);
					case DESKTOP: flighthost.SystemPaths.specialDirectory("Desktop");
					case DOCUMENTS: flighthost.SystemPaths.specialDirectory("Documents");
					case FONTS: flighthost.SystemPaths.fontsDirectory();
					case USER: flighthost.SystemPaths.specialDirectory();
					default: null;
				}
			}
			catch (_:haxe.Exception) null;
			directories.set(directory, path == null || path == "" ? path : Path.addTrailingSlash(path));
		}
		final path = directories.get(directory);
		#if target.threaded
		directoryLock.release();
		#end
		return path;
		#else
		return null;
		#end
	}

	#if sys
	private static function applicationBasePath():String
	{
		#if hl
		if (Sys.systemName() == "Linux")
		{
			// SDL reports the running executable's location, including for HashLink bytecode.
			final executable = try sys.FileSystem.fullPath("/proc/self/exe") catch (_:haxe.Exception) null;
			if (executable != null) return Path.directory(executable);
		}
		#end
		return Path.directory(Sys.programPath());
	}
	#end
}

#if (haxe_ver >= 4.0) private enum #else @:enum private #end abstract SystemDirectory(Int) from Int to Int from UInt to UInt
{
	var APPLICATION = 0;
	var APPLICATION_STORAGE = 1;
	var DESKTOP = 2;
	var DOCUMENTS = 3;
	var FONTS = 4;
	var USER = 5;
}
