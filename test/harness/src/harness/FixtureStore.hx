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
		#if (harness_browser_esm || openfl_flight_native_host)
		var profile = #if harness_browser_esm "browser" #else "native" #end;
		var profilePath = path(name + "." + profile);
		if (Host.exists(profilePath)) {
			var observed:Dynamic = Json.parse(Host.readText(profilePath));
			for (field in Reflect.fields(observed)) Reflect.setField(fixture, field, Reflect.field(observed, field));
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
		#if ((openfl_flight_native_host && openfl_flight_desktop_screens) || harness_native_screen_capture)
		if (name == "display/screen-window") name += ".native";
		#end
		#if (openfl_flight_native_host || harness_native_transform_capture)
		if (name == "geom/transform") name += ".native";
		#end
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
