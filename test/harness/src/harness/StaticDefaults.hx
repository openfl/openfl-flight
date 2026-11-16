package harness;

/** Reviewed, exact-path differences when null crosses a non-nullable primitive boundary. */
class StaticDefaults {
	#if (harness_compare && (cpp || hl))
	private static var entries:Array<StaticDefaultEntry>;

	private static function load():Array<StaticDefaultEntry> {
		if (entries != null) return entries;
		var parsed:Array<StaticDefaultEntry> = haxe.Json.parse(sys.io.File.getContent("test/harness/static-defaults.json"));
		var keys = new Map<String, Bool>();
		for (entry in parsed) {
			if (entry.scenario == null || entry.path == null || entry.member == null || entry.source == null
				|| entry.scenario.indexOf("*") >= 0 || entry.path.indexOf("*") >= 0
				|| !StringTools.startsWith(entry.path, "fixture.")
				|| !validCitation(entry.source)
				|| (entry.declarationSource != null && !validCitation(entry.declarationSource))
				|| (entry.type != "Bool" && entry.type != "Int" && entry.type != "Float")) {
				throw "Invalid static-default entry: " + haxe.Json.stringify(entry);
			}
			var key = entry.scenario + ":" + entry.path;
			if (keys.exists(key)) throw "Duplicate static-default entry: " + key;
			keys.set(key, true);
		}
		entries = parsed;
		return entries;
	}

	private static function validCitation(source:String):Bool {
		return ~/^https:\/\/github.com\/openfl\/openfl\/blob\/9\.5\.2\/src\/.+\.hx#L[1-9][0-9]*(-L[1-9][0-9]*)?$/.match(source);
	}
	#end

	public static function permits(scenario:String, path:String, expected:Dynamic, actual:Dynamic):Bool {
		#if (harness_compare && (cpp || hl))
		if (expected != null || actual == null || scenario == null) return false;
		for (entry in load()) {
			if (entry.scenario != scenario || entry.path != path) continue;
			return switch (entry.type) {
				case "Bool": Type.typeof(actual) == TBool && actual == false;
				case "Int": Type.typeof(actual) == TInt && actual == 0;
				case "Float": (Type.typeof(actual) == TInt || Type.typeof(actual) == TFloat) && actual == 0;
				default: false;
			};
		}
		#end
		return false;
	}
}

private typedef StaticDefaultEntry = {
	var scenario:String;
	var path:String;
	var type:String;
	var member:String;
	var source:String;
	@:optional var declarationSource:String;
};
