package openfl.utils._internal;

import openfl.display.MovieClip;

/** Internal access to the root display object used by `openfl.Lib.current`. **/
@:noCompletion
@:access(openfl.Lib)
class Lib
{
	#if flash
	public static var current:MovieClip = cast flash.Lib.current;
	#else
	public static var current(get, set):MovieClip;

	private static inline function get_current():MovieClip
	{
		return openfl.Lib.__current;
	}

	private static inline function set_current(value:MovieClip):MovieClip
	{
		return openfl.Lib.__current = value;
	}
	#end
}
