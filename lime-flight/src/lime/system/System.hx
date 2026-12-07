package lime.system;

import haxe.io.Path;
import lime.app.Application;
import lime.utils.ArrayBuffer;
import lime.utils.UInt8Array;
import lime.utils.UInt16Array;

class System
{
	public static var applicationDirectory(get, never):String;
	public static var applicationStorageDirectory(get, never):String;
	public static var desktopDirectory(get, never):String;
	public static var documentsDirectory(get, never):String;
	public static var endianness(get, never):Endian;
	public static var fontsDirectory(get, never):String;
	public static var userDirectory(get, never):String;

	private static final started = haxe.Timer.stamp();
	private static var nativeEndianness:Endian;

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

	public static function getTimer():Int
	{
		#if (js && html5)
		return Std.int(js.Browser.window.performance.now());
		#else
		return Std.int((haxe.Timer.stamp() - started) * 1000);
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

	private static function get_applicationDirectory():String
		return #if sys Path.addTrailingSlash(Path.directory(Sys.programPath())) #else null #end;

	private static function get_applicationStorageDirectory():String
		return #if sys Path.addTrailingSlash(flighthost.SystemPaths.applicationStorageDirectory(Application.current?.meta)) #else null #end;

	private static function get_desktopDirectory():String
		return #if sys Path.addTrailingSlash(flighthost.SystemPaths.specialDirectory("Desktop")) #else null #end;

	private static function get_documentsDirectory():String
		return #if sys Path.addTrailingSlash(flighthost.SystemPaths.specialDirectory("Documents")) #else null #end;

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
		return #if sys flighthost.SystemPaths.fontsDirectory() #else null #end;

	private static function get_userDirectory():String
		return #if sys Path.addTrailingSlash(flighthost.SystemPaths.specialDirectory()) #else null #end;
}
