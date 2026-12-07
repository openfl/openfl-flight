package lime._internal.macros;

class AssetCacheMacro
{
	public static macro function version():haxe.macro.Expr.ExprOf<Int>
	{
		final version = haxe.macro.Context.definedValue("lime-assets-version");
		return macro $v{version == null ? Std.int(Math.random() * 1000000) : Std.parseInt(version)};
	}
}
