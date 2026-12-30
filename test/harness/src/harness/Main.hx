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
		// A browser capture (test/harness/capture-html5.mjs) waits for an asynchronous scenario's callback
		var scenarios = Scenarios.all();
		var index = 0;
		function next():Void {
			while (index < scenarios.length) {
				var scenario = scenarios[index++];
				if (scenario.runAsync != null) {
					scenario.runAsync(function(actual:Dynamic):Void {
						FixtureStore.write(scenario.name, actual);
						Host.println('CAPTURED ${scenario.name}');
						next();
					}, function(error:Dynamic):Void {
						Host.println('FAIL ${scenario.name}: ${Std.string(error)}');
						Host.exit(1);
					});
					return;
				}
				FixtureStore.write(scenario.name, scenario.run());
				Host.println('CAPTURED ${scenario.name}');
			}
			#if harness_browser_esm
			Host.exit(0);
			#end
		}
		next();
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

		// One scenario at a time; an asynchronous one continues the loop from its callback
		var index = 0;
		function next():Void {
			while (index < scenarios.length) {
				var scenario = scenarios[index++];
				if (scenario.blockedReason != null) {
					blocked++;
					Host.println('BLOCKED ${scenario.name}: ${scenario.blockedReason}');
					continue;
				}
				var expected:Dynamic = null;
				try {
					expected = FixtureStore.read(scenario.name);
					if (scenario.runAsync != null) {
						var settled = false;
						scenario.runAsync(function(actual:Dynamic):Void {
							if (settled) return;
							settled = true;
							try {
								check(scenario, expected, actual);
							} catch (error:Dynamic) {
								failures++;
								report(scenario, error, actual);
							}
							next();
						}, function(error:Dynamic):Void {
							if (settled) return;
							settled = true;
							failures++;
							report(scenario, error, null);
							next();
						});
						return;
					}
					check(scenario, expected, scenario.run());
				} catch (error:Dynamic) {
					failures++;
					report(scenario, error, null);
				}
			}
			finish(scenarios.length, failures, blocked);
		}
		next();
	}

	private static function check(scenario:Scenario, expected:Dynamic, actual:Dynamic):Void {
		try {
			JsonAssert.equals(expected, actual, "fixture", scenario.name);
			EnvironmentDependent.verify(scenario.name, expected, actual);
		} catch (error:Dynamic) {
			report(scenario, error, actual);
			throw new CheckFailed();
		}
		Host.println('PASS ${scenario.name}');
	}

	private static function report(scenario:Scenario, error:Dynamic, actual:Dynamic):Void {
		if (Std.isOfType(error, CheckFailed)) return;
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

	private static function finish(count:Int, failures:Int, blocked:Int):Void {
		if (failures > 0 || blocked > 0) {
			Host.println('${count - failures - blocked} passed, $failures failed, $blocked blocked');
			Host.exit(1);
			return;
		}

		Host.println('All ${count} scenario(s) passed');
		#if harness_browser_esm
		Host.exit(0);
		#end
	}
}

/** A fixture difference already reported by check **/
private class CheckFailed {
	public function new() {}
}
