package lime.system;

import lime._internal.flight.DisplayInfo;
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
	/**
		The path to the directory where this application keeps files that can be
		made again, such as downloads and decoded assets, which the system may
		clear when it needs the space.

		Like `applicationStorageDirectory`, it is named after the company and
		file name of the project, and is made if it does not exist:
		`%LOCALAPPDATA%\Company\File\` on Windows, `~/Library/Caches/Company/File/`
		on macOS, `$XDG_CACHE_HOME/Company/File/` (or `~/.cache/Company/File/`) on
		Linux, the application's `Library/Caches/Company/File/` on iOS, and the
		application's own cache directory on Android. In Adobe AIR, it is
		`File.cacheDirectory`.

		It is `null` where there is no such directory, as on HTML5.
	**/
	public static var cacheDirectory(get, never):String;
	public static var desktopDirectory(get, never):String;
	public static var deviceModel(get, never):String;
	public static var deviceVendor(get, never):String;
	public static var disableCFFI:Bool;
	public static var documentsDirectory(get, never):String;
	public static var endianness(get, never):Endian;
	public static var fontsDirectory(get, never):String;
	public static var numDisplays(get, never):Int;
	/**
		The memory of this process that belongs to it alone and is held in
		physical memory, in bytes. Unlike the garbage collector's figures, it
		counts native libraries, decoded images and sounds, and graphics
		drivers' memory in the process.

		Each system measures it its own way: the private working set on Windows,
		as Task Manager's Memory column shows it (or the private bytes, where
		Windows does not report that), the physical footprint on macOS and iOS,
		as Activity Monitor and Xcode show it, and the resident anonymous memory
		on Linux and Android. In Adobe AIR, it is `System.privateMemory`.

		It is `0` where the platform does not report it, as on HTML5.
	**/
	public static var privateMemory(get, never):Float;
	public static var platformLabel(get, never):String;
	public static var platformName(get, never):String;
	public static var platformVersion(get, never):String;
	public static var userDirectory(get, never):String;
	/**
		The time in milliseconds since the user last used the keyboard, the
		mouse, a touch screen or a game controller.

		On Windows and macOS, this is the system's own idle time, so input to
		any application counts, and on Linux under X11 (with libXss) too while
		`allowScreenTimeout` is `true`, as keeping the screen saver off resets
		X11's idle time. Elsewhere, as on Android, iOS, HTML5 and Wayland, only
		input to this application counts, from when it started. In Adobe AIR,
		it is `NativeApplication.timeSinceLastUserInput`.
	**/
	public static var userIdleTime(get, never):Float;

	// When the user last gave this application input, in __getTimer's milliseconds; -1 before any
	@:noCompletion private static var __lastUserInput:Float = -1;

	// When the application started, on the clock getTimer() counts from. haxe.Timer reads getTimer()'s clock, so this
	// one does not read haxe.Timer
	private static final started = #if sys Sys.time() #else haxe.Timer.stamp() #end;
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

	/**
		The space left for this user on the volume that holds `path`, in bytes,
		or `-1` when it cannot be found. `path` can be a folder or a file, and
		on Windows a file or folder that does not exist yet, whose nearest
		existing folder is asked about. Space kept for the system, which this
		user cannot use, is left out.

		Available on native targets.
	**/
	public static function getFreeSpace(path:String):Float
	{
		#if ((hl || cpp) && !macro)
		return lime._internal.flight.SystemFiles.freeSpace(path);
		#else
		return -1;
		#end
	}

	/**
		Whether the file or folder at `path` is hidden. On Windows, that is
		whether it has the hidden attribute. Elsewhere, it is whether its name
		starts with a dot, and on macOS and iOS also whether it has the hidden
		flag that `chflags hidden` sets. A path that does not exist is not
		hidden.

		Available on native targets.
	**/
	public static function isHidden(path:String):Bool
	{
		#if ((hl || cpp) && !macro)
		return lime._internal.flight.SystemFiles.isHidden(path);
		#else
		return false;
		#end
	}

	/**
		Whether `path` is a symbolic link, without following it. On Windows,
		junctions and other reparse points count too, as they do for AIR's
		`File.isSymbolicLink`. A path that does not exist is not a link.

		Available on native targets.
	**/
	public static function isSymbolicLink(path:String):Bool
	{
		#if ((hl || cpp) && !macro)
		return lime._internal.flight.SystemFiles.isSymbolicLink(path);
		#else
		return false;
		#end
	}

	/**
		Moves the file or folder at `path` to the system's trash, from where
		the user can restore it, and returns whether it went there. It does not
		delete what cannot go to the trash, as on a drive without one.

		Windows uses the Recycle Bin, macOS the Trash, and Linux GIO's trash,
		or else the freedesktop.org trash in the user's home, for files on the
		same drive. Other targets return `false`.

		It can take a moment for large folders; `moveToTrashAsync` does it on
		a background thread.
	**/
	public static function moveToTrash(path:String):Bool
	{
		#if ((hl || cpp) && !macro)
		return lime._internal.flight.SystemFiles.moveToTrash(path);
		#else
		return false;
		#end
	}

	/**
		Moves the file or folder at `path` to the system's trash on a
		background thread, as `moveToTrash` does, and completes with whether it
		went there.
	**/
	public static function moveToTrashAsync(path:String):lime.app.Future<Bool>
	{
		return new lime.app.Future<Bool>(function() return moveToTrash(path), true);
	}

	@:noCompletion private static function __getTimer():Float
	{
		// The timer behind getTimer(), as a Float that keeps counting past 2^31 ms
		#if (js && html5)
		return js.Browser.window.performance.now();
		#else
		return __clock();
		#end
	}

	// Input from the user to this application, for userIdleTime where the system does not report its own
	@:noCompletion private static function __noteUserInput():Void
	{
		__lastUserInput = __getTimer();
	}

	private static function get_cacheDirectory():String
	{
		#if sys
		// With a separator at the end, as Lime's directories have
		final path = lime._internal.flight.SystemPaths.cacheDirectory(lime.app.Application.current?.meta);
		return path == null ? null : haxe.io.Path.addTrailingSlash(path);
		#else
		return null;
		#end
	}

	private static function get_privateMemory():Float
	{
		#if ((hl || cpp) && !macro)
		final memory = lime._internal.flight.SystemFiles.privateMemory();
		return memory > 0 ? memory : 0;
		#else
		return 0;
		#end
	}

	private static function get_userIdleTime():Float
	{
		var idleTime = -1.0;
		#if ((hl || cpp) && !macro && linux)
		// While the screen saver is kept off, X11's idle time is reset every 30 seconds, so only this
		// application's input counts then
		if (allowScreenTimeout) idleTime = lime._internal.flight.SystemFiles.x11IdleTime();
		#end
		if (idleTime < 0)
		{
			idleTime = __getTimer() - (__lastUserInput < 0 ? 0 : __lastUserInput);
		}
		return idleTime > 0 ? idleTime : 0;
	}

	// Milliseconds since the application started, the clock of getTimer(), __getTimer() and Lime's haxe.Timer
	@:noCompletion private static inline function __clock():Float
	{
		return (#if sys Sys.time() #else haxe.Timer.stamp() #end - started) * 1000;
	}

	public static function getTimer():Int
	{
		#if (js && html5)
		return Std.int(js.Browser.window.performance.now());
		#else
		return Std.int(__clock());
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
		final mode:lime._internal.flight.DisplayInfo.DisplayModeInfo = {
			width: screen.width,
			height: screen.height,
			refreshRate: 60,
			pixelFormat: cast PixelFormat.ARGB32
		};
		final bounds:lime._internal.flight.DisplayInfo.DisplayBounds = {x: 0, y: 0, width: mode.width, height: mode.height};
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
		#elseif (openfl_flight_native_host && (hl || cpp) && !macro)
		if (id < 0 || Application.current == null) return null;
		final displays = lime._internal.flight.DesktopInput.current?.window?.operations.displays;
		return makeDisplay(displays == null ? lime._internal.flight.FlightDesktopWindowGeometry.systemDisplay(id) : displays.get(id));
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
		#if (openfl_flight_native_host && (hl || cpp) && !macro)
		if (Application.current == null) return 0;
		final displays = lime._internal.flight.DesktopInput.current?.window?.operations.displays;
		return displays == null ? lime._internal.flight.FlightDesktopWindowGeometry.systemDisplayCount() : displays.count();
		#else
		return 1;
		#end
	}

	public static function openFile(path:String):Void
	{
		if (path != null)
		{
			#if (windows && openfl_flight_native_host && (hl || cpp))
			// Through the shell (SDL_OpenURL's ShellExecute), as stock's lime_system_open_file does, without the
			// console window cmd shows for a moment
			lime._internal.flight.FlightDesktopWindowGeometry.openURL(path);
			#elseif (sys && windows)
			Sys.command("start", ["", path]);
			#elseif mac
			Sys.command("/usr/bin/open", [path]);
			#elseif linux
			// Started apart, as xdg-open with no desktop runs the handler in the foreground, and openFile() waited
			// until the browser or viewer it started was closed (#2632). The path is the shell's argument, not
			// part of its command
			Sys.command("/bin/sh", ["-c", '/usr/bin/xdg-open "$$1" >/dev/null 2>&1 &', "sh", path]);
			#elseif (js && html5)
			js.Browser.window.open(path, "_blank");
			#end
		}
	}

	public static function openURL(url:String, target:String = "_blank"):Void
	{
		if (url != null)
		{
			#if desktop
			// Only web and mail URLs: a path, a file: URL or another scheme handed on from outside the application
			// could start a program, as openFile() would (#2629)
			if (!~/^(https?|mailto):/i.match(url)) return;
			openFile(url);
			#elseif (js && html5)
			js.Browser.window.open(url, target);
			#end
		}
	}

	private static function get_allowScreenTimeout():Bool
	{
		#if (openfl_flight_native_host && (hl || cpp) && !macro)
		Application.current?.__retainScreenTimeoutVideo();
		return lime._internal.flight.DesktopScreenTimeout.getAllowed();
		#else
		return true;
		#end
	}

	private static function set_allowScreenTimeout(value:Bool):Bool
	{
		#if (openfl_flight_native_host && (hl || cpp) && !macro)
		Application.current?.__retainScreenTimeoutVideo();
		lime._internal.flight.DesktopScreenTimeout.setAllowed(value);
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
		return #if (sys && !(android || ios || tvos)) lime._internal.flight.SystemIdentity.deviceModel() #else null #end;

	private static function get_deviceVendor():String
		return #if (ios || tvos) "Apple" #elseif (sys && !android) lime._internal.flight.SystemIdentity.deviceVendor() #else null #end;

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
		return lime._internal.flight.SystemIdentity.platformLabel();
		#else
		final name = platformName;
		final version = platformVersion;
		return name != null && version != null ? name + " " + version : name;
		#end
	}

	private static function get_platformName():String
	{
		return #if android "Android" #elseif ios "iOS" #elseif tvos "tvOS" #elseif air "AIR" #elseif flash "Flash Player"
			#elseif nodejs "Node.js" #elseif js "HTML5" #elseif sys lime._internal.flight.SystemIdentity.platformName() #else null #end;
	}

	private static function get_platformVersion():String
		return #if flash flash.system.Capabilities.version #elseif (sys && !(android || ios || tvos)) lime._internal.flight.SystemIdentity.platformVersion()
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
					case APPLICATION_STORAGE: lime._internal.flight.SystemPaths.applicationStorageDirectory(Application.current?.meta);
					case DESKTOP: lime._internal.flight.SystemPaths.specialDirectory("Desktop");
					case DOCUMENTS: lime._internal.flight.SystemPaths.specialDirectory("Documents");
					case FONTS: lime._internal.flight.SystemPaths.fontsDirectory();
					case USER: lime._internal.flight.SystemPaths.specialDirectory();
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
		final directory = Path.directory(Sys.programPath());
		// As SDL_GetBasePath, which stock Lime reports: an application bundle's resources directory on macOS
		if (Sys.systemName() == "Mac" && StringTools.endsWith(Path.removeTrailingSlashes(directory), ".app/Contents/MacOS"))
			return Path.join([Path.directory(Path.removeTrailingSlashes(directory)), "Resources"]);
		return directory;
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
