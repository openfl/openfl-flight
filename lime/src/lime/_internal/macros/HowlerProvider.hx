package lime._internal.macros;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr.Field;

class HowlerProvider
{
	private static var included = false;

	public static function include():Array<Field>
	{
		final source = Context.resolvePath("lime/media/howlerjs/Howl.hx");
		final script = Path.join([Path.directory(source), "howler.min.js"]);
		Context.registerModuleDependency(Context.getLocalModule(), script);
		if (!included)
		{
			included = true;
			Compiler.includeFile(script, Top);
			Context.onAfterGenerate(() -> included = false);
		}
		return Context.getBuildFields();
	}
}
#end
