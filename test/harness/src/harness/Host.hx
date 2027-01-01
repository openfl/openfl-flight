package harness;

#if (macro || !(harness_browser_esm || (js && harness_node_esm)))
import sys.FileSystem;
import sys.io.File;
#end

/** Harness fixture I/O and reporting, separate from OpenFL's Flight host services. */
class Host {
	#if (harness_browser_esm && !macro)
	private static final browserFiles:Map<String, String> = loadBrowserFiles();

	private static function loadBrowserFiles():Map<String, String> {
		var source = js.Browser.document.getElementById("harness-fixtures").textContent;
		var files = haxe.Json.parse(source);
		var result = new Map<String, String>();
		for (name in Reflect.fields(files)) result.set(name, Reflect.field(files, name));
		return result;
	}
	#end

	public static function requestedScenarios():Null<String> {
		#if (harness_browser_esm && !macro)
		return new js.html.URLSearchParams(js.Browser.location.search).get("scenario");
		#elseif sys
		final args = Sys.args();
		return args[0] == "--scenario" ? (args[1] ?? "") : null;
		#else
		return null;
		#end
	}

	public static function println(value:String):Void {
		#if (harness_browser_esm && !macro)
		js.Browser.document.getElementById("harness-log").textContent += value + "\n";
		#elseif (js && harness_node_esm)
		NodeProcess.stdout.write(value + "\n");
		#else
		Sys.println(value);
		#end
	}

	public static function exit(code:Int):Void {
		#if (harness_browser_esm && !macro)
		js.Browser.document.getElementById("harness-log").setAttribute("data-exit", Std.string(code));
		#elseif (js && harness_node_esm)
		NodeProcess.exit(code);
		#else
		Sys.exit(code);
		#end
	}

	public static function exists(path:String):Bool {
		#if (harness_browser_esm && !macro)
		return browserFiles.exists(path);
		#elseif (js && harness_node_esm)
		return NodeFs.existsSync(path);
		#else
		return FileSystem.exists(path);
		#end
	}

	public static function readText(path:String):String {
		#if (harness_browser_esm && !macro)
		return browserFiles.get(path);
		#elseif (js && harness_node_esm)
		return NodeFs.readFileSync(path, "utf8");
		#else
		return File.getContent(path);
		#end
	}

	public static function writeText(path:String, content:String):Void {
		#if (harness_browser_esm && harness_capture && !macro)
		// A capture in the browser hands each fixture to its runner (test/harness/capture-html5.mjs) through the log
		println('FIXTURE $path ' + haxe.Json.stringify(content));
		#elseif (harness_browser_esm && !macro)
		throw "Browser fixture runner only supports comparison";
		#elseif (js && harness_node_esm)
		NodeFs.writeFileSync(path, content);
		#else
		File.saveContent(path, content);
		#end
	}

	public static function createDirectory(path:String):Void {
		#if (harness_browser_esm && harness_capture && !macro)
		// The runner writes the files
		#elseif (harness_browser_esm && !macro)
		throw "Browser fixture runner only supports comparison";
		#elseif (js && harness_node_esm)
		NodeFs.mkdirSync(path);
		#else
		FileSystem.createDirectory(path);
		#end
	}
}

#if (js && harness_node_esm)
// Whole-module imports are supported by Flight's scoped ESM generator.
@:jsRequire("node:fs")
private extern class NodeFs {
	static function existsSync(path:String):Bool;
	static function readFileSync(path:String, encoding:String):String;
	static function writeFileSync(path:String, content:String):Void;
	static function mkdirSync(path:String):Void;
}

@:jsRequire("node:process")
private extern class NodeProcess {
	static var stdout(default, null):{function write(content:String):Bool;};
	static function exit(code:Int):Void;
}
#end
