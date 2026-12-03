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
		configureFlightWeb();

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

	/** Selects the Flight web host for the standard library, app and npm builds. **/
	public static function configureFlightWeb():Void
	{
		#if (flight >= "0.6.0")
		if (!Context.defined("html5") || !Context.defined("flight_esm")) return;
		if (Context.defined("lime"))
		{
			Context.fatalError("Flight ESM HTML5 uses the Lime-free OpenFL web host. Build with scripts/build-flight-app.mjs or use the legacy Flight package with Lime.",
				Context.currentPos());
		}
		Compiler.define("openfl_flight_web");
		#end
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
