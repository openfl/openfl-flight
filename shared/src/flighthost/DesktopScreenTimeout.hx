package flighthost;

#if (openfl_flight_desktop_screen_timeout && (hl || cpp))
/** Uses the SDL video subsystem linked into the Flight desktop host. **/
@:noCompletion
#if cpp
@:include("openfl_desktop_display.h")
#end
extern class DesktopScreenTimeout
{
	#if hl @:hlNative("flight", "openfl_desktop_display_retain_video") #else @:native("openfl_desktop_display_retain_video") #end
	static function retainVideo():Bool;

	#if hl @:hlNative("flight", "openfl_desktop_display_release_video") #else @:native("openfl_desktop_display_release_video") #end
	static function releaseVideo():Void;

	#if hl @:hlNative("flight", "openfl_desktop_display_get_screen_timeout") #else @:native("openfl_desktop_display_get_screen_timeout") #end
	static function getAllowed():Bool;

	#if hl @:hlNative("flight", "openfl_desktop_display_set_screen_timeout") #else @:native("openfl_desktop_display_set_screen_timeout") #end
	static function setAllowed(allowed:Bool):Void;
}
#end
