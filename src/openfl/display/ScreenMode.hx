package openfl.display;

#if (!flash && sys && (!flash_doc_gen || air_doc_gen))
/**
	The ScreenMode object provides information about the width, height and refresh rate of a Screen.
**/
class ScreenMode
{
	/**
		The screen height of the ScreenMode in pixels.
	**/
	public var height(get, null):Int;

	/**
		The screen refresh rate of the ScreenMode in hertz.
	**/
	public var refreshRate(get, null):Int;

	/**
		The screen width of the ScreenMode in pixels.
	 */
	public var width(get, null):Int;

	private function get_height():Int
	{
		return __height;
	}

	private function get_refreshRate():Int
	{
		return __refreshRate;
	}

	private function get_width():Int
	{
		return __width;
	}

	@:noCompletion private final __width:Int;
	@:noCompletion private final __height:Int;
	@:noCompletion private final __refreshRate:Int;

	private function new(width:Int, height:Int, refreshRate:Int)
	{
		__width = width;
		__height = height;
		__refreshRate = refreshRate;
	}
}
#else
#if air
typedef ScreenMode = flash.display.ScreenMode;
#end
#end
