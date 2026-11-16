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

		return Json.parse(Host.readText(fixturePath));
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
