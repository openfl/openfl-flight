package harness;

class Main {
	public static function main():Void {
		#if harness_capture
		Host.println("OpenFL capture reference: " + CaptureProvenance.requireReference());
		capture();
		#elseif harness_compare
		compare();
		#else
		throw "Compile with either harness_capture or harness_compare";
		#end
	}

	private static function capture():Void {
		for (scenario in Scenarios.all()) {
			FixtureStore.write(scenario.name, scenario.run());
			Host.println('CAPTURED ${scenario.name}');
		}
	}

	private static function compare():Void {
		var failures = 0;

		var scenarios = Scenarios.all();
		#if sys
		var args = Sys.args();
		if (args[0] == "--scenario") {
			scenarios = scenarios.filter(scenario -> scenario.name == args[1]);
			if (scenarios.length == 0) {
				Host.println('Unknown compiled scenario: ${args[1]}');
				Host.exit(2);
				return;
			}
		}
		#end

		for (scenario in scenarios) {
			try {
				var expected = FixtureStore.read(scenario.name);
				var actual = scenario.run();
				JsonAssert.equals(expected, actual, "fixture", scenario.name);
				Host.println('PASS ${scenario.name}');
			} catch (error:Dynamic) {
				failures++;
				Host.println('FAIL ${scenario.name}: ${Std.string(error)}');
			}
		}

		if (failures > 0) {
			Host.println('$failures scenario(s) failed');
			Host.exit(1);
			return;
		}

		Host.println('All ${scenarios.length} scenario(s) passed');
		#if harness_browser_esm
		Host.exit(0);
		#end
	}
}
