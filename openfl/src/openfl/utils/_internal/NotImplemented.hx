package openfl.utils._internal;

import haxe.PosInfos;

/**
	The one-time "is not implemented" warning behind `openfl.Lib.notImplemented`, kept free of
	`openfl.display` so that `openfl.utils.Object` (and with it `openfl.events`) can warn without
	pulling the display list, and Lime, into code that uses no display.

	With Lime on the classpath it warns through `lime.utils.Log.warn`, as stock OpenFL 9.6.0's
	`Lib.notImplemented` does, so the text follows Lime's WARNING format and `Log.level`. Without
	Lime it prints the same text under the same gating: Lime's default level (INFO, or NONE with
	`no_traces`) lets warnings through.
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

			#if lime
			lime.utils.Log.warn(posInfo.methodName + " is not implemented", posInfo);
			#elseif !no_traces
			var message = "[" + posInfo.className + "] WARNING: " + posInfo.methodName + " is not implemented";
			#if sys
			Sys.println(message);
			#elseif js
			js.Syntax.code("console").warn(message);
			#else
			trace(message);
			#end
			#end
		}
	}
}
