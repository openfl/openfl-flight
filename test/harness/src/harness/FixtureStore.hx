package harness;

import haxe.Json;
import haxe.io.Path;

class FixtureStore {
	private static final ROOT = "test/fixtures";

	public static function read(name:String):Dynamic {
		var fixturePath = path(name);

		if (!Host.exists(fixturePath)) {
			throw 'Fixture not found: $fixturePath (run capture mode first)';
		}

		var fixture:Dynamic = Json.parse(Host.readText(fixturePath));
		#if harness_browser_esm
		var browserPath = path(name + ".browser");
		if (Host.exists(browserPath)) {
			var browser:Dynamic = Json.parse(Host.readText(browserPath));
			for (field in Reflect.fields(browser)) Reflect.setField(fixture, field, Reflect.field(browser, field));
		}
		#end
		return fixture;
	}

	public static function write(name:String, value:Dynamic):Void {
		var fixturePath = path(name);
		ensureDirectory(Path.directory(fixturePath));
		Host.writeText(fixturePath, Json.stringify(value, null, "  ") + "\n");
	}

	private static function path(name:String):String {
		return Path.join([ROOT, name + ".json"]);
	}

	private static function ensureDirectory(directory:String):Void {
		if (directory == "" || Host.exists(directory)) {
			return;
		}

		ensureDirectory(Path.directory(directory));
		Host.createDirectory(directory);
	}
}
