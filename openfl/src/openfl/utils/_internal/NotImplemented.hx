package openfl.utils._internal;

import haxe.PosInfos;

/**
	The one-time "is not implemented" warning behind `openfl.Lib.notImplemented`, kept free of
	`openfl.display` so that `openfl.utils.Object` (and with it `openfl.events`) can warn without
	pulling the display list, and Lime, into code that uses no display.
**/
@:noCompletion
class NotImplemented
{
	private static var __sentWarnings:Map<String, Bool> = new Map();

	public static function warn(?posInfo:PosInfos):Void
	{
		var api = posInfo.className + "." + posInfo.methodName;

		if (!__sentWarnings.exists(api))
		{
			__sentWarnings.set(api, true);

			trace("[openfl-flight] " + posInfo.methodName + " is not implemented");
		}
	}
}
