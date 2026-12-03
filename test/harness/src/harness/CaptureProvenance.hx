package harness;

#if macro
import haxe.Json;
import haxe.crypto.Sha256;
import haxe.io.Path;
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;
import sys.io.File;

using Lambda;
#end

class CaptureProvenance {
	public static macro function requireReference():ExprOf<String> {
		final position = Context.currentPos();
		final resolved = canonical(Context.resolvePath("openfl/Lib.hx"));
		Sys.println('OpenFL capture source: ${resolved}');
		final harness = Path.directory(canonical(Context.resolvePath("harness/CaptureProvenance.hx")));
		final repo = canonical(Path.join([harness, "../../../.."]));
		if (StringTools.startsWith(resolved, repo + "/")) {
			Context.fatalError("Fixture capture requires OpenFL 9.5.2 outside this checkout. Check the haxelib dev registration.", position);
		}

		final classRoot = Path.directory(Path.directory(resolved));
		final roots = [classRoot, Path.directory(classRoot)];
		final root = roots.find(candidate -> FileSystem.exists(Path.join([candidate, "haxelib.json"])));
		if (root == null) Context.fatalError("The resolved OpenFL capture source has no haxelib.json.", position);
		final manifest:Dynamic = Json.parse(File.getContent(Path.join([root, "haxelib.json"])));
		final classPath:String = manifest.classPath ?? "";
		if (manifest.name != "openfl" || manifest.version != "9.5.2" || canonical(Path.join([root, classPath])) != classRoot) {
			Context.fatalError("The resolved capture source must be the class path of OpenFL 9.5.2.", position);
		}

		final expectedPath = Path.join([repo, "test/harness/openfl-9.5.2-source.sha256"]);
		final actual = sourceDigest(Path.join([classRoot, "openfl"]));
		Sys.println('OpenFL capture source SHA-256: ${actual}');
		if (FileSystem.exists(expectedPath) && actual != StringTools.trim(File.getContent(expectedPath))) {
			Context.fatalError('OpenFL 9.5.2 capture source hash did not match: ${actual}', position);
		}
		return macro $v{resolved};
	}

	#if macro
	private static function canonical(path:String):String {
		return StringTools.replace(FileSystem.fullPath(path), "\\", "/");
	}

	private static function sourceDigest(root:String):String {
		final files:Array<String> = [];
		function collect(directory:String, relative:String):Void {
			for (name in FileSystem.readDirectory(directory)) {
				final full = Path.join([directory, name]);
				final key = relative == "" ? name : relative + "/" + name;
				if (FileSystem.isDirectory(full)) collect(full, key); else files.push(key);
			}
		}
		collect(root, "");
		files.sort(Reflect.compare);
		final manifest = [for (file in files) file + "\x00" + Sha256.make(File.getBytes(Path.join([root, file]))).toHex()];
		return Sha256.encode(manifest.join("\n"));
	}
	#end
}
