package openfl.utils._internal;

/** Collects the values emitted as trailing arguments by JavaScript callers. **/
@:noCompletion
class JsRestArguments
{
	public static macro function collect(first:haxe.macro.Expr):haxe.macro.Expr
	{
		return macro js.Syntax.code("Array.prototype.slice.call(arguments, {0})", $first);
	}
}
