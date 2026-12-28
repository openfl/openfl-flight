package harness.tests;

import harness.JsonAssert;
import harness.StaticDefaults;

class StaticDefaultsTest {
	private static var checks:Int = 0;

	public static function main():Void {
		var entries:Array<Dynamic> = haxe.Json.parse(sys.io.File.getContent("test/harness/static-defaults.json"));
		#if (cpp || hl)
		var enabled = true;
		#else
		var enabled = false;
		#end
		for (entry in entries) {
			var value:Dynamic = entry.type == "Bool" ? false : 0;
			check(StaticDefaults.permits(entry.scenario, entry.path, null, value) == enabled, "listed default");
			check(!StaticDefaults.permits(entry.scenario + "-other", entry.path, null, value), "different scenario");
			check(!StaticDefaults.permits(entry.scenario, entry.path + ".other", null, value), "different path");
			check(!StaticDefaults.permits(entry.scenario, entry.path, 1, value), "non-null fixture");
			check(!StaticDefaults.permits(entry.scenario, entry.path, null, null), "not an override for actual null");
			check(!StaticDefaults.permits(entry.scenario, entry.path, null, "0"), "wrong value type");
			check(!StaticDefaults.permits(entry.scenario, entry.path, null, 1), "nonzero value");
			check(!StaticDefaults.permits(entry.scenario, entry.path, null, true), "true value");
		}
		var expected:Dynamic = {agal: {verbose: null}};
		var actual:Dynamic = {agal: {verbose: false}};
		check(succeeds(function() JsonAssert.equals(expected, actual, "fixture", "utils/surface")) == enabled, "nested comparator context");
		check(!succeeds(function() JsonAssert.equals(expected, actual)), "context required");
		check(!succeeds(function() JsonAssert.equals(expected, {agal: {verbose: 0}}, "fixture", "utils/surface")), "Bool cannot become number");
		check(!succeeds(function() JsonAssert.equals({window: {initial: {frameRate: null}}},
			{window: {initial: {frameRate: false}}}, "fixture", "display/screen-window")), "number cannot become Bool");
		check(!succeeds(function() JsonAssert.equals(expected, {agal: {}}, "fixture", "utils/surface")), "missing field");
		check(!succeeds(function() JsonAssert.equals(expected, {agal: {verbose: true}}, "fixture", "utils/surface")), "nondefault still fails");
		check(!succeeds(function() JsonAssert.equals({agal: {verbose: true}}, actual, "fixture", "utils/surface")), "non-null fixture still fails");
		check(!succeeds(function() JsonAssert.equals([null], [false], "fixture", "utils/surface")), "unlisted array item");
		check(!StaticDefaults.permits("utils/dictionary", "fixture.objectKeys.getKey2", null, 0), "Dictionary reference null stays null");
		check(!StaticDefaults.permits("utils/dictionary", "fixture.basicUsage.getMissing", null, false), "Dictionary Int cannot become Bool");
		check(!StaticDefaults.permits("utils/dictionary", "fixture.basicUsage.getA", null, 0), "Dictionary existing value path is not listed");
		// Every differing path is reported, not only the first
		var report = "";
		try JsonAssert.equals({a: 1, b: [2, 3], c: {d: "x"}}, {a: 9, b: [2, 4], c: {d: "y"}}) catch (error:Dynamic) report = Std.string(error);
		check(StringTools.startsWith(report, "3 differing paths\n"), "all differences counted");
		for (path in ["fixture.a:", "fixture.b[1]:", "fixture.c.d:"]) check(report.indexOf("\n  " + path) >= 0, 'difference at $path listed');
		Sys.println('PASS static-default policy ($checks checks; enabled=$enabled)');
	}

	private static function succeeds(run:Void->Void):Bool {
		try { run(); return true; } catch (_:Dynamic) { return false; }
	}

	private static function check(condition:Bool, message:String):Void {
		checks++;
		if (!condition) throw "Static-default policy failed: " + message;
	}
}
