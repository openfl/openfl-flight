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
	public static macro function requireReference(limeVersion:String = "8.3.2"):ExprOf<String> {
		final position = Context.currentPos();
		final repo = repositoryRoot();
		requireLime(repo, limeVersion, position);
		final resolved = requireLibrary(repo, "openfl", "9.5.2", "openfl/Lib.hx", position);
		return macro $v{resolved};
	}

	public static macro function requireLimeReference(version:String = "8.3.2"):ExprOf<String> {
		final resolved = requireLime(repositoryRoot(), version, Context.currentPos());
		return macro $v{resolved};
	}

	#if macro
	private static function repositoryRoot():String {
		final harness = Path.directory(canonical(Context.resolvePath("harness/CaptureProvenance.hx")));
		return canonical(Path.join([harness, "../../../.."]));
	}

	private static function requireLime(repo:String, version:String, position:Position):String {
		if (version != "8.3.2" && version != "8.4.0-rc.1") {
			Context.fatalError('Lime fixture capture version is not pinned: ${version}', position);
		}
		final hasLimeFlight = Context.defined("lime_flight") || Context.getClassPath().exists(directory ->
			FileSystem.exists(Path.join([directory, "lime", "_internal", "macros", "FlightDefines.hx"])));
		if (hasLimeFlight) {
			Context.fatalError('Reference fixture capture requires the original Lime ${version} release.', position);
		}
		return requireLibrary(repo, "lime", version, "lime/system/System.hx", position);
	}

	private static function requireLibrary(repo:String, library:String, version:String, entry:String, position:Position):String {
		final resolved = canonical(Context.resolvePath(entry));
		Sys.println('${library} capture source: ${resolved}');
		if (StringTools.startsWith(resolved, repo + "/")) {
			Context.fatalError('Fixture capture requires ${library} ${version} outside this checkout. Check the haxelib dev registration.', position);
		}

		var classRoot = resolved;
		for (_ in entry.split("/")) classRoot = Path.directory(classRoot);
		final roots = [classRoot, Path.directory(classRoot)];
		final root = roots.find(candidate -> FileSystem.exists(Path.join([candidate, "haxelib.json"])));
		if (root == null) Context.fatalError('The resolved ${library} capture source has no haxelib.json.', position);
		final manifest:Dynamic = Json.parse(File.getContent(Path.join([root, "haxelib.json"])));
		final classPath:String = manifest.classPath ?? "";
		if (manifest.name != library || manifest.version != version || canonical(Path.join([root, classPath])) != classRoot) {
			Context.fatalError('The resolved capture source must be the class path of ${library} ${version}.', position);
		}

		final expectedPath = Path.join([repo, 'test/harness/${library}-${version}-source.sha256']);
		final actual = sourceDigest(Path.join([classRoot, library]));
		Sys.println('${library} capture source SHA-256: ${actual}');
		if (actual != StringTools.trim(File.getContent(expectedPath))) {
			Context.fatalError('${library} ${version} capture source hash did not match: ${actual}', position);
		}
		return resolved;
	}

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
