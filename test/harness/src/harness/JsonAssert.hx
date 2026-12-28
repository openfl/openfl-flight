package harness;

class JsonAssert {
	private static var differences:Array<String>;

	/**
		Compares a whole result and throws once with every differing path: the count, then one path per line, so
		a difference cannot hide another one later in the same scenario.
	**/
	public static function equals(expected:Dynamic, actual:Dynamic, path:String = "fixture", scenario:String = null):Void {
		final outer = differences;
		differences = [];
		try {
			compare(expected, actual, path, scenario);
		} catch (error:Dynamic) {
			// An exception from the comparison itself, not a difference
			differences = outer;
			throw error;
		}
		final found = differences;
		differences = outer;
		if (found.length == 1) throw found[0];
		if (found.length > 1) throw '${found.length} differing paths\n  ' + found.join("\n  ");
	}

	private static function compare(expected:Dynamic, actual:Dynamic, path:String, scenario:String):Void {
		if (TargetDifferences.permits(scenario, path, expected, actual)) return;
		if (EnvironmentDependent.permits(scenario, path)) return;

		if (expected == null || actual == null) {
			if (expected != actual) {
				if (StaticDefaults.permits(scenario, path, expected, actual)) return;
				fail(path, expected, actual);
			}

			return;
		}

		if (Std.isOfType(expected, Array)) {
			if (!Std.isOfType(actual, Array)) {
				fail(path, expected, actual);
				return;
			}

			var expectedArray:Array<Dynamic> = cast expected;
			var actualArray:Array<Dynamic> = cast actual;

			if (expectedArray.length != actualArray.length) {
				differences.push('$path: expected ${expectedArray.length} items, got ${actualArray.length}');
				return;
			}

			for (index in 0...expectedArray.length) {
				compare(expectedArray[index], actualArray[index], '$path[$index]', scenario);
			}

			return;
		}

		if (isString(expected)) {
			if (!isString(actual) || (expected : String) != (actual : String)) {
				fail(path, expected, actual);
			}

			return;
		}

		if (isBool(expected)) {
			if (!isBool(actual) || (expected : Bool) != (actual : Bool)) {
				fail(path, expected, actual);
			}

			return;
		}

		if (isNumber(expected)) {
			if (!isNumber(actual) || expected != actual) {
				fail(path, expected, actual);
			}

			return;
		}

		if (Type.typeof(expected) == TObject) {
			if (Type.typeof(actual) != TObject) {
				fail(path, expected, actual);
				return;
			}

			var expectedFields = Reflect.fields(expected);
			var actualFields = Reflect.fields(actual);
			expectedFields.sort(Reflect.compare);
			actualFields.sort(Reflect.compare);

			if (expectedFields.join(",") != actualFields.join(",")) {
				differences.push('$path: expected fields [${expectedFields.join(", ")}], got [${actualFields.join(", ")}]');
				return;
			}

			for (field in expectedFields) {
				compare(Reflect.field(expected, field), Reflect.field(actual, field), '$path.$field', scenario);
			}

			return;
		}

		if (Type.typeof(expected) != Type.typeof(actual) || expected != actual) {
			fail(path, expected, actual);
		}
	}

	private static function isString(value:Dynamic):Bool {
		return Std.isOfType(value, String);
	}

	private static function isNumber(value:Dynamic):Bool {
		return switch (Type.typeof(value)) {
			case TInt, TFloat: true;
			default: false;
		};
	}

	private static function isBool(value:Dynamic):Bool {
		return Std.isOfType(value, Bool);
	}

	private static function fail(path:String, expected:Dynamic, actual:Dynamic):Void {
		differences.push('$path: expected ${Std.string(expected)}, got ${Std.string(actual)}');
	}
}
