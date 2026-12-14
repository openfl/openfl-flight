package opensuite;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.io.Path;
import sys.FileSystem;

class SuiteMacro
{
	public static function configure(openfl:String, lime:String, utest:String):Void
	{
		checkLibrary(lime, "lime/app/Application.hx");
		configureCases(openfl, utest);
	}

	public static function configureCases(openfl:String, utest:String):Void
	{
		checkLibrary(openfl, "openfl/Lib.hx");
		checkLibrary(utest, "utest/Runner.hx");
		Compiler.addGlobalMetadata("utest.Runner", "@:build(opensuite.SuiteMacro.observeRunner())", false, true, false);
	}

	private static function checkLibrary(classPath:String, entry:String):Void
	{
		final expected = FileSystem.fullPath(Path.join([classPath, entry]));
		final resolved = FileSystem.fullPath(Context.resolvePath(entry));
		if (resolved != expected) Context.fatalError('$entry resolved to $resolved, expected $expected', Context.currentPos());
		Sys.println('OPENFL_SUITE_SOURCE $resolved');
	}

	public static macro function observeRunner():Array<Field>
	{
		final fields = Context.getBuildFields();
		for (field in fields)
			if (field.name == "new")
				switch (field.kind)
				{
					case FFun(constructor):
						final original = constructor.expr;
						constructor.expr = macro { $e{original}; opensuite.SuiteReport.observe(this); };
						return fields;
					default:
				}
		Context.fatalError("utest.Runner has no observable constructor", Context.currentPos());
		return fields;
	}
}
#end
