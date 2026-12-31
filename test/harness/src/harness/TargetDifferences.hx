package harness;

/** Exact target differences and documented Flash compatibility expectations. */
class TargetDifferences {
	#if (harness_browser_esm || eval || hl || cpp)
	private static var observations:Dynamic;
	private static var flashDivergences:Dynamic;

	private static function forTarget(filename:String):Dynamic {
		final data = haxe.Json.parse(Host.readText('test/fixtures/target-differences/$filename.json'));
		final target = #if harness_browser_esm "browser" #elseif eval "eval" #elseif hl "hl" #else "cpp" #end;
		return Reflect.field(data, target);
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
		#if (harness_browser_esm || eval || hl || cpp)
		if (scenario == null) return false;
		if (flashDivergences == null) flashDivergences = forTarget("flash-divergences");
		final flash = Reflect.field(Reflect.field(flashDivergences, scenario), path);
		if (flash != null) return same(flash.interp, expected) && same(flash.expected, actual);
		if (observations == null) observations = forTarget("observations");
		final observation = Reflect.field(Reflect.field(observations, scenario), path);
		if (observation == null) return false;
		// A record with a toolchain holds only for builds on it: libhxcpp prints a NaN as "NaN" where hxcpp 4.3.2 gave "nan"
		final toolchain:String = observation.toolchain;
		if (toolchain != null && toolchain != #if libhxcpp "libhxcpp" #elseif cpp "hxcpp" #else null #end) return false;
		return same(observation.interp, expected) && same(observation.reference, actual);
		#else
		return false;
		#end
	}
}
