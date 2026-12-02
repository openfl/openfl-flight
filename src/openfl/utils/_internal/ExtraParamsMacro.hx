package openfl.utils._internal;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.io.Path;

@SuppressWarnings("checkstyle:FieldDocComment")
class ExtraParamsMacro
{
	public static function include():Void
	{
		restoreLegacyFlightVersion();

		if (!Context.defined("tools"))
		{
			if (Context.defined("display"))
			{
				includeExterns();
			}

			if (!Context.defined("flash"))
			{
				Compiler.allowPackage("flash");
				Compiler.define("swf-version", "22.0");
			}

			#if debug
			if (!Context.defined("openfl-enable-handle-error"))
			{
				Compiler.define("openfl-disable-handle-error");
			}
			#end
		}
	}

	private static function restoreLegacyFlightVersion():Void
	{
		// Lime can append Flight's legacy presence define after the haxelib
		// version, which makes bare "1" select newer binding branches.
		if (Context.definedValue("flight") != "1") return;

		var legacySource:String;
		try
		{
			legacySource = Context.resolvePath("flight/_internal/_LibraryPaths.hx");
		}
		catch (_:Dynamic)
		{
			return;
		}

		var classPath = Path.directory(Path.directory(Path.directory(legacySource)));
		var metadata = Path.join([Path.directory(classPath), "haxelib.json"]);
		if (!sys.FileSystem.exists(metadata))
			metadata = Path.join([classPath, "haxelib.json"]);
		if (!sys.FileSystem.exists(metadata)) return;

		var version:Dynamic = haxe.Json.parse(sys.io.File.getContent(metadata)).version;
		if (Std.isOfType(version, String)) Compiler.define("flight", version);
	}

	public static function includeExterns():Void
	{
		var childPath = Context.resolvePath("openfl/external");

		var parts = StringTools.replace(childPath, "\\", "/").split("/");
		parts.pop();
		parts.pop();
		parts.pop();

		var externsPath = parts.join("/") + "/lib/flash-externs/src";

		Compiler.addClassPath(externsPath);
	}
}
#end
