package harness.scenarios;

import openfl.display.Window;

/** Supplies Stage dimensions for scenarios that do not create an OS window. */
class ScenarioWindow
{
	public static function create(width:Int, height:Int, scale:Float):Window
	{
		final window = Type.createEmptyInstance(Window);
		#if openfl_flight_native_host
		@:privateAccess window.__width = width;
		@:privateAccess window.__height = height;
		@:privateAccess window.__scale = scale;
		@:privateAccess window.__fullscreen = false;
		#elseif harness_capture
		Reflect.setField(window, "__width", width);
		Reflect.setField(window, "__height", height);
		Reflect.setField(window, "__scale", scale);
		Reflect.setField(window, "__fullscreen", false);
		#else
		final fields:Dynamic = window;
		fields.width = width;
		fields.height = height;
		fields.scale = scale;
		fields.fullscreen = false;
		#end
		return window;
	}
}
