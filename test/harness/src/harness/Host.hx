package harness;

#if !(js && harness_node_esm)
import sys.FileSystem;
import sys.io.File;
#end

/** Harness fixture I/O and reporting, separate from OpenFL's Flight host services. */
class Host {
	public static function println(value:String):Void {
		#if (js && harness_node_esm)
		NodeProcess.stdout.write(value + "\n");
		#else
		Sys.println(value);
		#end
	}

	public static function exit(code:Int):Void {
		#if (js && harness_node_esm)
		NodeProcess.exit(code);
		#else
		Sys.exit(code);
		#end
	}

	public static function exists(path:String):Bool {
		#if (js && harness_node_esm)
		return NodeFs.existsSync(path);
		#else
		return FileSystem.exists(path);
		#end
	}

	public static function readText(path:String):String {
		#if (js && harness_node_esm)
		return NodeFs.readFileSync(path, "utf8");
		#else
		return File.getContent(path);
		#end
	}

	public static function writeText(path:String, content:String):Void {
		#if (js && harness_node_esm)
		NodeFs.writeFileSync(path, content);
		#else
		File.saveContent(path, content);
		#end
	}

	public static function createDirectory(path:String):Void {
		#if (js && harness_node_esm)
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
