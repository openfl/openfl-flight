import haxe.macro.Expr;

/**
	Replaces the vendored tools tests' `LimeRepo`, which takes Lime's folder from where
	`lime/tools/HXProject.hx` is on the class path. For lime-flight that is `lime/`, whose `templates`
	folder holds only Lime's default icon (lime-flight's platform writes its own few templates). `check-tools.sh` builds a folder of
	lime-flight's files with stock Lime 8.4's templates beside them, and names it here.
**/
class LimeRepo
{
	public static macro function path():Expr
	{
		var root = Sys.getEnv("LIME_TOOLS_TESTS_ROOT");
		if (root == null || root == "") haxe.macro.Context.error("Set LIME_TOOLS_TESTS_ROOT; check-tools.sh does", haxe.macro.Context.currentPos());
		return macro $v{root};
	}
}
