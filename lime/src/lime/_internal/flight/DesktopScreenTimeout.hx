package lime._internal.flight;

#if (openfl_flight_desktop_screen_timeout && (hl || cpp))
import flight.SdlServiceHost;

/**
	Lime's screen timeout setting, held as display keep-awake on the shared SDL service host.
	Like Lime's SDL video, a newly opened host disables the screen timeout until the
	application allows it. Without a live host the timeout reports allowed.
**/
@:noCompletion
class DesktopScreenTimeout
{
	private static var services:DesktopServices;

	public static function attach(host:DesktopServices):Void
	{
		if (services == host && host.isOpen()) return;
		services = host;
		DesktopScreenTimeoutAbi.set(host.handle, false);
	}

	public static function getAllowed():Bool
	{
		return services == null || !services.isOpen() || DesktopScreenTimeoutAbi.get(services.handle);
	}

	public static function setAllowed(allowed:Bool):Void
	{
		if (services != null && services.isOpen()) DesktopScreenTimeoutAbi.set(services.handle, allowed);
	}
}

#if cpp
@:include("openfl_desktop_display.h")
#end
private extern class DesktopScreenTimeoutAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_display_get_screen_timeout") #else @:native("openfl_desktop_display_get_screen_timeout") #end
	static function get(host:SdlServiceHost):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_display_set_screen_timeout") #else @:native("openfl_desktop_display_set_screen_timeout") #end
	static function set(host:SdlServiceHost, allowed:Bool):Bool;
}
#end
