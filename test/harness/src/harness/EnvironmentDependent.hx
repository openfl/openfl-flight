package harness;

/**
	Fixture keys whose values depend on the machine, such as text measured with an installed font.
	Any value passes for a listed key, and the scenario's structural rules must hold instead.
**/
class EnvironmentDependent {
	#if (harness_browser_esm || ((hl || cpp) && !harness_capture))
	private static var entries:Dynamic;

	private static function entry(scenario:String):Dynamic {
		if (scenario == null) return null;
		if (entries == null) {
			final data = haxe.Json.parse(Host.readText("test/fixtures/target-differences/environment-dependent.json"));
			entries = Reflect.field(data, #if harness_browser_esm "browser" #elseif hl "hl" #else "cpp" #end);
			if (entries == null) entries = {};
		}
		return Reflect.field(entries, scenario);
	}
	#end

	public static function permits(scenario:String, path:String):Bool {
		#if (harness_browser_esm || ((hl || cpp) && !harness_capture))
		final found = entry(scenario);
		if (found == null) return false;
		final keys:Array<String> = found.keys;
		for (key in keys) {
			if (path == key || StringTools.startsWith(path, key + ".") || StringTools.startsWith(path, key + "[")) return true;
		}
		#end
		return false;
	}

	/**
		Stock OpenFL names the platform in `manufacturer`, `os` and `version` only when the build defines it, as
		Lime's tools do (`OpenFL Linux`, the kernel's name and release, `LNX`) and a plain hxml build does not
		(`OpenFL`, empty, `OFL`).
	**/
	private static function capabilities(actual:Dynamic):Void {
		final values:Dynamic = Reflect.field(actual, "capabilities");
		final manufacturer:String = Reflect.field(values, "manufacturer");
		final os:String = Reflect.field(values, "os");
		if (manufacturer == null || !StringTools.startsWith(manufacturer, "OpenFL")) throw 'capabilities.manufacturer "$manufacturer" does not name OpenFL';
		if (os == null) throw "capabilities.os is null";
		if ((manufacturer == "OpenFL") != (os == "")) throw 'capabilities.manufacturer "$manufacturer" and os "$os" disagree on naming the platform';
		// The platform prefix as the manufacturer names it, and Flash Player's 32,0,0,0 (agents/flight-gaps.md,
		// Flash Player compatibility version)
		final version:String = Reflect.field(values, "version");
		if (version == null || !StringTools.endsWith(version, " 32,0,0,0")) throw 'capabilities.version "$version" is not Flash Player 32,0,0,0';
		if ((manufacturer == "OpenFL") != StringTools.startsWith(version, "OFL ")) throw 'capabilities.version "$version" and manufacturer "$manufacturer" disagree on naming the platform';
	}

	/** Throws when a structural rule for a scenario with environment-dependent keys does not hold. **/
	public static function verify(scenario:String, expected:Dynamic, actual:Dynamic):Void {
		#if (harness_browser_esm || ((hl || cpp) && !harness_capture))
		if (entry(scenario) == null) return;
		switch (scenario) {
			case "text/text-field":
				TextFlashRules.textField(expected, actual);
			case "text/text-field-behavior":
				TextFlashRules.textFieldBehavior(expected, actual);
			case "system/capabilities":
				capabilities(actual);
			default:
				throw 'environment-dependent keys for $scenario have no structural rules';
		}
		#end
	}
}
