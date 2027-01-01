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

	/**
		Stock Lime centers a window opened without a position on its display, so where it opens depends on the
		screen's size.
	**/
	private static function nativeWindow(actual:Dynamic):Void {
		#if (hl || cpp)
		final initial:Dynamic = Reflect.field(Reflect.field(actual, "window"), "initial");
		final bounds = lime.system.System.getDisplay(0).bounds;
		final x:Float = Reflect.field(initial, "x"), y:Float = Reflect.field(initial, "y");
		final width:Float = Reflect.field(initial, "width"), height:Float = Reflect.field(initial, "height");
		final centerX = bounds.x + Std.int((bounds.width - width) / 2), centerY = bounds.y + Std.int((bounds.height - height) / 2);
		if (Math.abs(x - centerX) > 1 || Math.abs(y - centerY) > 1)
			throw 'window.initial at $x, $y is not centered on the primary display (expected $centerX, $centerY)';
		#end
	}

	/**
		OpenFL 9.6.0 reports NativeApplication.runtimeVersion as the number in Capabilities.version, with dots, so it
		follows the Flash Player version openfl-flight reports there.
	**/
	private static function nativeApplication(actual:Dynamic):Void {
		#if (hl || cpp)
		final runtimeVersion:String = Reflect.field(Reflect.field(actual, "defaults"), "runtimeVersion");
		final version = openfl.system.Capabilities.version;
		final expected = StringTools.replace(version.substr(version.indexOf(" ") + 1), ",", ".");
		if (runtimeVersion != expected) throw 'runtimeVersion "$runtimeVersion" is not Capabilities.version "$version" as a dotted number';
		#end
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
			case "text/unmapped":
				TextFlashRules.textUnmapped(actual);
			case "system/capabilities":
				capabilities(actual);
			case "desktop/native-window":
				nativeWindow(actual);
			case "desktop/native-application":
				nativeApplication(actual);
			default:
				throw 'environment-dependent keys for $scenario have no structural rules';
		}
		#end
	}
}
