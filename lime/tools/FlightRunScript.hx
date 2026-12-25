import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

class FlightRunScript
{
	static function main():Void
	{
		final root = Path.directory(Sys.programPath());
		final manifest = Json.parse(File.getContent(Path.join([root, "haxelib.json"])));
		final args = Sys.args();
		// Haxelib runs the launcher from its package directory and appends the caller's cwd.
		final caller = args.length > 0 && FileSystem.isDirectory(args[args.length - 1]) ? args.pop() : Sys.getCwd();
		if (args.length == 0 || args[0] == "help" || args[0] == "--help")
		{
			Sys.println('Lime ${manifest.version} tools for Flight\nUsage: lime <command> <target> [options]');
			return;
		}
		if (args[0] == "--version")
		{
			Sys.println(manifest.version);
			return;
		}

		// The tools compile against lime-flight's own sources (lime/src and flighthost's src, with CFFI off), the hxp and
		// format modules they use, carried in tools/support, and the CrossByte and emitter modules that serve lime test
		// html5, carried in tools/vendor, so no other haxelib is needed: Lime 8.4's release ships tools.n with the same
		// CrossByte built in. They are compiled once to Neko, as Lime ships its run.n, and rebuilt when a source or Haxe
		// changes. CrossByte's own classpaths come after Lime's, so Lime's haxe.Timer is the one compiled, as in Lime's.
		final tools = Path.join([root, "tools"]);
		final classPaths = [
			Path.join([root, "src"]), flighthostSource(root), tools, Path.join([tools, "platforms"]), Path.join([tools, "classpath"]),
			Path.join([tools, "support"]), Path.join([tools, "vendor", "crossbyte"]), Path.join([tools, "vendor", "emitter"])
		];
		// The defines -lib crossbyte and -lib emitter set, with the macro of CrossByte's extraParams.hxml that the Neko
		// tools use (StdOverrides only adds Java classpaths)
		final defines = ["lime=8.4.0-rc.1", "nocffi", "lime_flight_tools", "crossbyte=1.0.1", "emitter=2.0.0"];
		// lime rebuild tools (or lime rebuild lime tools) compiles the tools again, as Lime's runs its rebuild.hxml
		final rebuildTools = args[0] == "rebuild" && args.length >= 2 && args[args.length - 1] == "tools"
			&& (args.length == 2 || (args.length == 3 && args[1] == "lime"));
		if (rebuildTools) clearTools(root);
		final compiled = compiledTools(root, classPaths, defines);
		if (rebuildTools) return;
		Sys.putEnv("LIME_FLIGHT_ROOT", root);
		Sys.setCwd(caller);
		Sys.exit(Sys.command("neko", [compiled].concat(args).concat([caller])));
	}

	/** flighthost's src: the host/ library beside lime/ in openfl-flight, or the flighthost haxelib **/
	static function flighthostSource(root:String):String
	{
		final sibling = Path.join([root, "..", "host"]);
		final host = FileSystem.exists(Path.join([sibling, "haxelib.json"])) ? sibling : StringTools.trim(output("haxelib", ["libpath", "flighthost"]) ?? "");
		final source = Path.join([host, "src"]);
		if (host == "" || !FileSystem.exists(Path.join([source, "flighthost"])))
		{
			Sys.stderr().writeString("Cannot find flighthost: run haxelib dev flighthost <openfl-flight>/host.\n");
			Sys.exit(1);
		}
		return FileSystem.fullPath(source);
	}

	/**
		The tools compiled to Neko in lime/.cache/tools, keyed by every source file's path, size and modification time,
		the Haxe version and the defines; a missing or stale build is compiled first
	**/
	static function compiledTools(root:String, classPaths:Array<String>, defines:Array<String>):String
	{
		final key = new StringBuf();
		key.add(StringTools.trim(output("haxe", ["-version"]) ?? "") + "\n" + defines.join(" ") + "\n");
		for (classPath in classPaths)
		{
			final files = [];
			listSources(classPath, "", files);
			files.sort(Reflect.compare);
			key.add(classPath + "\n");
			for (file in files)
			{
				final stat = FileSystem.stat(Path.join([classPath, file]));
				key.add(file + " " + stat.size + " " + stat.mtime.getTime() + "\n");
			}
		}
		final directory = Path.join([root, ".cache", "tools"]);
		final compiled = Path.join([directory, haxe.crypto.Sha1.encode(key.toString()) + ".n"]);
		if (FileSystem.exists(compiled)) return compiled;
		createDirectory(directory);
		for (name in FileSystem.readDirectory(directory)) if (StringTools.endsWith(name, ".n")) FileSystem.deleteFile(Path.join([directory, name]));
		final arguments = [];
		for (classPath in classPaths) arguments.push('-cp\n' + classPath);
		for (define in defines) arguments.push('-D\n' + define);
		arguments.push("--macro\ncrossbyte._internal.macro.HostPlatform.define()");
		final building = compiled + ".building";
		final flat = [for (pair in arguments) for (part in pair.split("\n")) part];
		final result = Sys.command("haxe", flat.concat(["-main", "CommandLineTools", "-neko", building]));
		if (result != 0 || !FileSystem.exists(building))
		{
			Sys.stderr().writeString("Could not compile lime-flight's tools.\n");
			Sys.exit(result == 0 ? 1 : result);
		}
		FileSystem.rename(building, compiled);
		return compiled;
	}

	static function clearTools(root:String):Void
	{
		final directory = Path.join([root, ".cache", "tools"]);
		if (!FileSystem.exists(directory)) return;
		for (name in FileSystem.readDirectory(directory)) if (StringTools.endsWith(name, ".n")) FileSystem.deleteFile(Path.join([directory, name]));
	}

	static function listSources(directory:String, relative:String, files:Array<String>):Void
	{
		final path = relative == "" ? directory : Path.join([directory, relative]);
		for (name in FileSystem.readDirectory(path))
		{
			final child = relative == "" ? name : relative + "/" + name;
			if (FileSystem.isDirectory(Path.join([directory, child]))) listSources(directory, child, files);
			else if (StringTools.endsWith(name, ".hx")) files.push(child);
		}
	}

	static function createDirectory(directory:String):Void
	{
		if (FileSystem.exists(directory)) return;
		createDirectory(Path.directory(directory));
		FileSystem.createDirectory(directory);
	}

	static function output(command:String, arguments:Array<String>):Null<String>
	{
		try
		{
			final process = new sys.io.Process(command, arguments);
			final text = process.stdout.readAll().toString();
			final code = process.exitCode();
			process.close();
			return code == 0 ? text : null;
		}
		catch (_:Dynamic)
		{
			return null;
		}
	}
}
