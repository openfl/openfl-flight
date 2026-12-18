package openfl._internal;

#if macro
import haxe.macro.Context;

/**
	Configures the Flight ESM generator for haxelib consumers. It runs as its own init macro after
	`ExtraParamsMacro.include()`, because the generator lives under `shared/src`, which that macro
	adds to the class path. Typing it any earlier fails to find the generator.
**/
@:noCompletion
class Html5EsmConsumer
{
	public static function configure():Void
	{
		#if (html5 && flight_esm && flight >= "0.6.0")
		if (Context.defined("openfl_flight_web")) Html5Esm.configureConsumer();
		#end
	}
}
#end
