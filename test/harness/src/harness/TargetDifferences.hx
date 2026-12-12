package harness;

/** Exact field differences observed with OpenFL 9.5.2 on the comparison target. */
class TargetDifferences {
	#if (harness_browser_esm || hl || cpp)
	private static var observations:Dynamic;

	private static function forTarget():Dynamic {
		if (observations == null) {
			final data = haxe.Json.parse(Host.readText("test/fixtures/target-differences/observations.json"));
			final target = #if harness_browser_esm "browser" #elseif hl "hl" #else "cpp" #end;
			observations = Reflect.field(data, target);
		}
		return observations;
	}

	private static function same(left:Dynamic, right:Dynamic):Bool {
		if (left == null || right == null) return left == null && right == null;
		if (Std.isOfType(left, Array)) {
			if (!Std.isOfType(right, Array)) return false;
			final a:Array<Dynamic> = cast left;
			final b:Array<Dynamic> = cast right;
			if (a.length != b.length) return false;
			for (i in 0...a.length) if (!same(a[i], b[i])) return false;
			return true;
		}
		if (Type.typeof(left) == TObject) {
			if (Type.typeof(right) != TObject) return false;
			final fields = Reflect.fields(left);
			if (fields.length != Reflect.fields(right).length) return false;
			for (field in fields) {
				if (!Reflect.hasField(right, field) || !same(Reflect.field(left, field), Reflect.field(right, field))) return false;
			}
			return true;
		}
		return Type.enumEq(Type.typeof(left), Type.typeof(right)) && left == right;
	}
	#end

	public static function permits(scenario:String, path:String, expected:Dynamic, actual:Dynamic):Bool {
		#if (harness_browser_esm || hl || cpp)
		if (scenario == null) return false;
		final paths = Reflect.field(forTarget(), scenario);
		if (paths == null) return false;
		final observation = Reflect.field(paths, path);
		return observation != null && same(observation.interp, expected) && same(observation.reference, actual);
		#else
		return false;
		#end
	}
}
