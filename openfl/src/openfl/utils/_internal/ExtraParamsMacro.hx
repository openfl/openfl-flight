package openfl.utils._internal;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.io.Path;
import sys.FileSystem;

@SuppressWarnings("checkstyle:FieldDocComment")
class ExtraParamsMacro
{
	public static function include():Void
	{
		restoreLegacyFlightVersion();
		configureFlightWeb();
		if (Context.defined("hl") || Context.defined("cpp")) includeSharedHost();
		// HashLink's fmt library, which stock Lime ships beside its bundled HashLink
		if (Context.defined("hl")) lime._internal.flight.HashLinkFormat.configure();
		#if (flight >= "0.6.0")
		#if (html5 && flight_esm)
		if (Context.defined("openfl_flight_web"))
		{
			Compiler.define("openfl", "9.5.2");
			Compiler.define("js-enums-as-arrays");
			// openfl._internal.Html5EsmConsumer configures the generator (lime._internal.flight.FlightEsmGenerator).
		}
		#end
		if (Context.defined("desktop") && (Context.defined("hl") || Context.defined("cpp")))
			configureFlightDesktop();
		#end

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

	static function isLimeFlight():Bool
	{
		try
		{
			Context.resolvePath("lime/_internal/macros/FlightDefines.hx");
			return true;
		}
		catch (_:Dynamic)
		{
			return false;
		}
	}

	/** Selects the Flight web host for the standard library, app and npm builds. **/
	public static function configureFlightWeb():Void
	{
		#if (flight >= "0.6.0")
		if (!Context.defined("html5") || !Context.defined("flight_esm")) return;
		// openfl depends on lime, so lime is defined here, but lime-flight's own defines may not be set yet when this
		// runs: haxelib reads openfl's parameters before lime's. Ask the class path instead; real Lime has no Flight host.
		if (Context.defined("lime") && !Context.defined("lime-flight") && !isLimeFlight())
		{
			Context.fatalError("Flight ESM HTML5 needs lime-flight as its lime haxelib, not stock Lime. See the haxelib build in README.md.",
				Context.currentPos());
		}
		includeSharedHost();
		Compiler.define("openfl_flight_web");
		#end
	}

	/**
		Defines openfl-flight's desktop build: OpenFL's version, and every desktop capability the extracted Flight
		package provides through the one detector, `lime._internal.flight.DesktopDefines`. The haxelib (`include()`) and
		`lime/tools/flight/build-flight-app.mjs` both call it.
	**/
	public static function configureFlightDesktop():Void
	{
		Compiler.define("openfl", "9.5.2");
		FlixelBitmapTextMacro.configure();
		lime._internal.flight.DesktopDefines.configure();
	}

	public static function configureFlightDesktopStage3D(root:String):Void
	{
		lime._internal.flight.DesktopDefines.configureStage3D(root);
	}

	private static function includeSharedHost():Void
	{
		// openfl depends on lime, as stock OpenFL does: lime-flight holds the host layer (lime._internal.flight)
		for (directory in Context.getClassPath())
			if (FileSystem.exists(Path.join([directory, "lime", "_internal", "flight", "NativeBindingBuild.hx"]))) return;
		Context.fatalError("openfl-flight needs lime-flight, its lime dependency: haxelib dev lime <checkout>/lime", Context.currentPos());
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
