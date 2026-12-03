package openfl.net._internal;

/** The bundled Public Suffix List uses ASCII DNS labels. **/
@:noCompletion
class PublicSuffixList
{
	#if !macro
	private static final rules = readRules();

	public static function isPublicSuffix(domain:String):Bool
	{
		final dot = domain.indexOf(".");
		var suffix = domain;
		while (true)
		{
			if (rules.exists("!" + suffix)) return false;
			final separator = suffix.indexOf(".");
			if (separator == -1) break;
			suffix = suffix.substr(separator + 1);
		}
		if (rules.exists(domain)) return true;
		return dot == -1 || rules.exists("*" + domain.substr(dot));
	}

	private static function readRules():Map<String, Bool>
	{
		final rules:Map<String, Bool> = new Map();
		final text:String = bundledRules();
		for (line in text.split("\n"))
		{
			final rule = StringTools.trim(line);
			if (rule != "" && !StringTools.startsWith(rule, "//")) rules.set(rule, true);
		}
		return rules;
	}
	#end

	private static macro function bundledRules():haxe.macro.Expr.ExprOf<String>
	{
		final path = haxe.macro.Context.resolvePath("openfl/net/_internal/public_suffix_list.dat");
		final resource = "openfl.net.public_suffix_list";
		haxe.macro.Context.registerModuleDependency(haxe.macro.Context.getLocalModule(), path);
		haxe.macro.Context.addResource(resource, sys.io.File.getBytes(path));
		return macro haxe.Resource.getString($v{resource});
	}
}
