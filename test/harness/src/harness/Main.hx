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
		var blocked = 0;

		var scenarios = Scenarios.all();
		var requested = Host.requestedScenarios();
		#if harness_browser_esm
		if (requested == ":list") {
			for (scenario in scenarios) Host.println('SCENARIO ${scenario.name}');
			Host.exit(0);
			return;
		}
		#end
		if (requested != null) {
			var names = requested.split(",");
			scenarios = scenarios.filter(scenario -> names.indexOf(scenario.name) >= 0);
			if (scenarios.length != names.length) {
				Host.println('Unknown or duplicate compiled scenario selection: $requested');
				Host.exit(1);
				return;
			}
		}

		for (scenario in scenarios) {
			if (scenario.blockedReason != null) {
				blocked++;
				Host.println('BLOCKED ${scenario.name}: ${scenario.blockedReason}');
				continue;
			}

			var actual:Dynamic = null;
			try {
				var expected = FixtureStore.read(scenario.name);
				actual = scenario.run();
				JsonAssert.equals(expected, actual, "fixture", scenario.name);
				EnvironmentDependent.verify(scenario.name, expected, actual);
				Host.println('PASS ${scenario.name}');
			} catch (error:Dynamic) {
				failures++;
				Host.println('FAIL ${scenario.name}: ${Std.string(error)}');
				// Where the failure is an exception rather than a fixture difference, where it was thrown
				#if harness_stack
				#if js
				if (error != null && untyped error.stack != null) Host.println('STACK ${scenario.name} ' + untyped error.stack);
				#end
				Host.println('STACK ${scenario.name} ' + haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
				#end
				// Lists every differing path when a fixture change, such as a Flash divergence, touches many fields.
				#if harness_dump_actual
				if (actual != null) Host.println('ACTUAL ${scenario.name} ${haxe.Json.stringify(actual)}');
				#end
			}
		}

		if (failures > 0 || blocked > 0) {
			Host.println('${scenarios.length - failures - blocked} passed, $failures failed, $blocked blocked');
			Host.exit(1);
			return;
		}

		Host.println('All ${scenarios.length} scenario(s) passed');
		#if harness_browser_esm
		Host.exit(0);
		#end
	}
}
