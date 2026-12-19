package harness;

/**
	Fixture keys whose values depend on the machine, such as text measured with an installed font.
	Any value passes for a listed key, and the scenario's structural rules must hold instead.
**/
class EnvironmentDependent {
	#if harness_browser_esm
	private static var entries:Dynamic;

	private static function entry(scenario:String):Dynamic {
		if (scenario == null) return null;
		if (entries == null) {
			final data = haxe.Json.parse(Host.readText("test/fixtures/target-differences/environment-dependent.json"));
			entries = Reflect.field(data, "browser");
		}
		return Reflect.field(entries, scenario);
	}
	#end

	public static function permits(scenario:String, path:String):Bool {
		#if harness_browser_esm
		final found = entry(scenario);
		if (found == null) return false;
		final keys:Array<String> = found.keys;
		for (key in keys) {
			if (path == key || StringTools.startsWith(path, key + ".") || StringTools.startsWith(path, key + "[")) return true;
		}
		#end
		return false;
	}

	/** Throws when a structural rule for a scenario with environment-dependent keys does not hold. **/
	public static function verify(scenario:String, expected:Dynamic, actual:Dynamic):Void {
		#if harness_browser_esm
		if (entry(scenario) == null) return;
		switch (scenario) {
			case "text/text-field":
				TextFlashRules.textField(expected, actual);
			case "text/text-field-behavior":
				TextFlashRules.textFieldBehavior(expected, actual);
			default:
				throw 'environment-dependent keys for $scenario have no structural rules';
		}
		#end
	}
}
