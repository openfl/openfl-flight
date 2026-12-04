package lime.system;

import haxe.io.Path;

class System
{
	public static var applicationDirectory(get, never):String;
	public static var applicationStorageDirectory(get, never):String;
	public static var desktopDirectory(get, never):String;
	public static var documentsDirectory(get, never):String;
	public static var userDirectory(get, never):String;

	private static final started = haxe.Timer.stamp();

	public static function getTimer():Int
	{
		#if (js && html5)
		return Std.int(js.Browser.window.performance.now());
		#else
		return Std.int((haxe.Timer.stamp() - started) * 1000);
		#end
	}

	private static function get_applicationDirectory():String
		return #if sys Path.addTrailingSlash(Path.directory(Sys.programPath())) #else null #end;

	private static function get_applicationStorageDirectory():String
		return #if sys Path.addTrailingSlash(flighthost.SystemPaths.applicationStorageDirectory(lime.app.Application.current?.meta)) #else null #end;

	private static function get_desktopDirectory():String
		return #if sys Path.addTrailingSlash(flighthost.SystemPaths.specialDirectory("Desktop")) #else null #end;

	private static function get_documentsDirectory():String
		return #if sys Path.addTrailingSlash(flighthost.SystemPaths.specialDirectory("Documents")) #else null #end;

	private static function get_userDirectory():String
		return #if sys Path.addTrailingSlash(flighthost.SystemPaths.specialDirectory()) #else null #end;
}
