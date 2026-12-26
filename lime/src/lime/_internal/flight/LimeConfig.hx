package lime._internal.flight;

#if macro
import haxe.io.Path;
import haxe.macro.Context;
import sys.FileSystem;
import sys.io.File;

/**
	Build settings read as Lime's tools read theirs: a -D define first, then a value in Lime's config
	(`lime config NAME value`, kept in LIME_CONFIG or ~/.lime/config.xml), so a setting made for stock Lime, such
	as HL_PATH, applies here too and no build reads an environment variable of its own.
**/
class LimeConfig
{
	static var values:Null<Map<String, String>>;

	/** The -D `define` value, else Lime's config value `name`, else null **/
	public static function setting(define:String, name:String):Null<String>
	{
		// Lime's config value first, as HL_PATH is read, then the define
		final value = get(name);
		if (value != null && value != "") return value;
		final defined = Context.definedValue(define);
		return defined == null || defined == "" || defined == "1" ? null : defined;
	}

	/** Lime's config value `name` (a `<set name=... value=.../>`), or null **/
	public static function get(name:String):Null<String>
	{
		if (values == null) values = read();
		return values.get(name);
	}

	static function read():Map<String, String>
	{
		final result = new Map<String, String>();
		final path = configPath();
		if (path == null || !FileSystem.exists(path)) return result;
		try
		{
			collect(Xml.parse(File.getContent(path)), result);
		}
		catch (_:Dynamic) {}
		return result;
	}

	static function collect(node:Xml, result:Map<String, String>):Void
	{
		for (child in node.elements())
		{
			if (child.nodeName == "set" && child.exists("name") && child.exists("value")) result.set(child.get("name"), child.get("value"));
			collect(child, result);
		}
	}

	// As Lime's ConfigHelper: LIME_CONFIG, else .lime/config.xml in the home directory
	static function configPath():Null<String>
	{
		final configured = Sys.getEnv("LIME_CONFIG");
		if (configured != null && configured != "") return configured;
		final home = Sys.getEnv("HOME") ?? Sys.getEnv("USERPROFILE");
		return home == null ? null : Path.join([home, ".lime", "config.xml"]);
	}
}
#end
