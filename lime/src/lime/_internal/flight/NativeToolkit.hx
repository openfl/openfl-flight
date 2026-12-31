package lime._internal.flight;

#if macro
import haxe.crypto.Sha256;
import haxe.io.Path;
import haxe.macro.Context;
import haxe.macro.Expr.Position;
import sys.FileSystem;
import sys.io.File;
import sys.io.Process;

using StringTools;

private typedef ToolkitGroup =
{
	final id:String;
	final flags:Array<String>;
	final files:Array<String>;
}

/**
	The vendored third-party libraries (native/thirdparty) for HashLink bindings. It reads the same toolkit.xml that
	hxcpp includes for C++, with Lime's file lists, and builds the groups a binding links into one static archive.

	The archive is a product cache, not required: it is kept in a per-user directory (Lime's config value
	FLIGHT_NATIVE_CACHE, -D flight_native_cache, or the OS cache directory), keyed by the libraries, their pins,
	their file lists and configuration, the compiler and the target, and a missing or unreadable cache compiles from
	source.
**/
class NativeToolkit
{
	/**
		The archive holding `libraries` for HashLink on this machine, building it when the cache does not have it, and
		the platform libraries it links with
	**/
	public static function archive(root:String, libraries:Array<String>, position:Position):{path:String, linkFlags:Array<String>}
	{
		final toolkit = Path.join([root, "native", "thirdparty"]);
		final variables = platformVariables();
		for (library in libraries) variables.set("FLIGHTHOST_TOOLKIT_" + library.toUpperCase(), "1");
		variables.set("NATIVE_TOOLKIT_PATH", toolkit);
		final compiler = Sys.getEnv("CC") ?? "cc";
		final key = cacheKey(toolkit, libraries, variables, compiler);
		final directory = Path.join([cacheDirectory(), key]);
		final archivePath = Path.join([directory, "libflighthost_toolkit.a"]);
		final linkFlags:Array<String> = [];
		final groups = linkedGroups(toolkit, variables, linkFlags);
		// C++ sources need the C++ runtime where the binding is linked as C
		if (Lambda.exists(groups, group -> Lambda.exists(group.files, file -> ["cpp", "cc", "cxx"].contains(Path.extension(file).toLowerCase()))))
		{
			switch (Sys.systemName())
			{
				case "Windows":
				case "Mac": linkFlags.push("-lc++");
				default: linkFlags.push("-lstdc++");
			}
		}
		if (FileSystem.exists(archivePath)) return {path: archivePath, linkFlags: linkFlags};

		if (groups.length == 0) Context.fatalError('No toolkit groups for ${libraries.join(", ")}.', position);
		final work = directory + ".building-" + Std.random(0x7FFFFFFF);
		FileSystem.createDirectory(work);
		final objects = compileGroups(groups, work, compiler, position);
		final temporary = Path.join([work, "libflighthost_toolkit.a"]);
		if (Sys.command("ar", ["rcs", temporary].concat(objects)) != 0)
			Context.fatalError('The ${libraries.join(", ")} archive could not be made.', position);
		// Another build may have made it meanwhile; either copy is the same
		if (!FileSystem.exists(directory)) FileSystem.createDirectory(directory);
		final staged = archivePath + ".partial-" + Std.random(0x7FFFFFFF);
		File.copy(temporary, staged);
		FileSystem.rename(staged, archivePath);
		removeTree(work);
		return {path: archivePath, linkFlags: linkFlags};
	}

	/**
		The directories a binding includes the headers of `libraries` from: each library's own and its configuration
		in custom/, as Lime's lists give them. libpng's headers include zlib's.
	**/
	public static function includeDirectories(root:String, libraries:Array<String>):Array<String>
	{
		final toolkit = FileSystem.absolutePath(Path.join([root, "native", "thirdparty"]));
		final directories:Array<String> = [];
		function add(relative:String):Void
		{
			final path = Path.join([toolkit, relative]);
			if (FileSystem.exists(path) && !directories.contains(path)) directories.push(path);
		}
		for (library in libraries)
		{
			switch (library)
			{
				case "zlib":
					add("custom/zlib-ng");
					add("zlib-ng");
				case "png":
					add("custom/png");
					add("png");
					add("custom/zlib-ng");
					add("zlib-ng");
				case "jpeg":
					add("custom/jpeg");
					add("jpeg");
				case "lzma":
					add("lzma/src");
				case "curl":
					add("curl/include");
				case "ipc":
					add("native-ipc/include");
				case "openal":
					add("openal/include");
				case "freetype":
					add("custom/freetype/include");
					add("freetype/include");
				case "harfbuzz":
					add("harfbuzz/src");
				case "pixman":
					add("custom/pixman/pixman");
					add("pixman/pixman");
				case "cairo":
					// Cairo's configuration for this platform, as cairo-files.xml picks it
					add("custom/cairo/src");
					add("custom/cairo/configs/" + switch (Sys.systemName())
					{
						case "Windows": "windows";
						case "Mac": "mac";
						case "Linux": "linux";
						default: "default";
					});
					add("cairo/src");
				default:
					add("custom/" + library);
					add(library);
			}
		}
		return directories;
	}

	/**
		Lime's config value FLIGHT_NATIVE_CACHE (lime config FLIGHT_NATIVE_CACHE
		<dir>), -D flight_native_cache, or lime-flight/native in the user's cache directory
	**/
	public static function cacheDirectory():String
	{
		final configured = LimeConfig.setting("flight_native_cache", "FLIGHT_NATIVE_CACHE");
		final base = if (configured != null && configured != "") configured else
		{
			final home = Sys.getEnv("HOME") ?? Sys.getEnv("USERPROFILE") ?? ".";
			final userCache = switch (Sys.systemName())
			{
				case "Windows": Sys.getEnv("LOCALAPPDATA") ?? Path.join([home, "AppData", "Local"]);
				case "Mac": Path.join([home, "Library", "Caches"]);
				default: Sys.getEnv("XDG_CACHE_HOME") ?? Path.join([home, ".cache"]);
			}
			Path.join([userCache, "lime-flight", "native"]);
		}
		createTree(base);
		return base;
	}

	private static function platformVariables():Map<String, String>
	{
		final variables = new Map<String, String>();
		switch (Sys.systemName())
		{
			case "Windows": variables.set("windows", "1");
			case "Mac": variables.set("mac", "1"); variables.set("macos", "1");
			default: variables.set("linux", "1");
		}
		final machine = commandOutput(Sys.getEnv("CC") ?? "cc", ["-dumpmachine"]);
		if (machine.startsWith("aarch64") || machine.startsWith("arm64")) variables.set("HXCPP_ARM64", "1");
		else variables.set("HXCPP_M64", "1");
		return variables;
	}

	private static function cacheKey(toolkit:String, libraries:Array<String>, variables:Map<String, String>, compiler:String):String
	{
		final parts = ["flighthost-toolkit-1", "hashlink", libraries.join(","), commandOutput(compiler, ["--version"]).split("\n")[0],
			commandOutput(Sys.getEnv("CXX") ?? "c++", ["--version"]).split("\n")[0], File.getContent(Path.join([toolkit, "pins.json"]))];
		final names = [for (name in variables.keys()) name];
		names.sort(Reflect.compare);
		for (name in names) if (name != "NATIVE_TOOLKIT_PATH") parts.push(name + "=" + variables.get(name));
		// The lists and configuration headers; the sources themselves are fixed by their pins
		final configuration = [for (file in FileSystem.readDirectory(toolkit)) if (file.endsWith(".xml")) Path.join([toolkit, file])];
		collect(Path.join([toolkit, "custom"]), configuration);
		collect(Path.join([toolkit, "lime"]), configuration);
		configuration.sort(Reflect.compare);
		for (file in configuration) parts.push(file.substr(toolkit.length) + ":" + FileDigest.sha256(file));
		return Sha256.encode(parts.join("\n")).substr(0, 24);
	}

	private static function linkedGroups(toolkit:String, variables:Map<String, String>, linkFlags:Array<String>):Array<ToolkitGroup>
	{
		final groups = new Map<String, ToolkitGroup>();
		final linked:Array<String> = [];
		readFile(Path.join([toolkit, "toolkit.xml"]), variables, groups, linked, null, linkFlags);
		return [for (id in linked) if (groups.exists(id)) groups.get(id)];
	}

	// An include inside a files group adds to that group, as hxcpp's does
	private static function readFile(path:String, variables:Map<String, String>, groups:Map<String, ToolkitGroup>, linked:Array<String>,
			group:ToolkitGroup, linkFlags:Array<String>):Void
	{
		final previous = variables.get("this_dir");
		variables.set("this_dir", Path.directory(path));
		readChildren(Xml.parse(File.getContent(path)).firstElement(), variables, groups, linked, group, linkFlags);
		if (previous == null) variables.remove("this_dir") else variables.set("this_dir", previous);
	}

	private static function readChildren(parent:Xml, variables:Map<String, String>, groups:Map<String, ToolkitGroup>, linked:Array<String>,
			group:ToolkitGroup, linkFlags:Array<String>):Void
	{
		for (element in parent.elements())
		{
			if (!applies(element, variables)) continue;
			switch (element.nodeName)
			{
				case "set":
					variables.set(element.get("name"), substitute(element.get("value"), variables));
				case "unset":
					variables.remove(element.get("name"));
				case "include":
					readFile(substitute(element.get("name"), variables), variables, groups, linked, group, linkFlags);
				case "section":
					readChildren(element, variables, groups, linked, group, linkFlags);
				case "files" if (group == null && element.get("id") != null && element.elements().hasNext()):
					final id = element.get("id");
					if (!groups.exists(id)) groups.set(id, {id: id, flags: [], files: []});
					readChildren(element, variables, groups, linked, groups.get(id), linkFlags);
				case "target":
					for (entry in element.elements())
					{
						if (!applies(entry, variables)) continue;
						switch (entry.nodeName)
						{
							case "files": linked.push(entry.get("id"));
							case "vflag": linkFlags.push(substitute(entry.get("name"), variables)); linkFlags.push(substitute(entry.get("value"), variables));
							case "lib": linkFlags.push(substitute(entry.get("name"), variables));
							default:
						}
					}
				case "compilerflag" if (group != null):
					if (element.get("name") != null) group.flags.push(substitute(element.get("name"), variables));
					group.flags.push(substitute(element.get("value"), variables));
				case "file" if (group != null):
					group.files.push(substitute(element.get("name"), variables));
				default:
					// depend, cache and tag only steer hxcpp's own rebuilds and caching
			}
		}
	}

	/** hxcpp's conditions: `if` holds when any `||` alternative has every space-separated name defined **/
	private static function applies(element:Xml, variables:Map<String, String>):Bool
	{
		final when = element.get("if");
		final unless = element.get("unless");
		return (when == null || holds(when, variables)) && (unless == null || !holds(unless, variables));
	}

	private static function holds(condition:String, variables:Map<String, String>):Bool
	{
		for (alternative in condition.split("||"))
		{
			final names = [for (name in ~/\s+/g.split(alternative.trim())) if (name != "") name];
			if (names.length > 0 && Lambda.foreach(names, name -> variables.exists(name))) return true;
		}
		return false;
	}

	private static function substitute(value:String, variables:Map<String, String>):String
	{
		return ~/\$\{([A-Za-z0-9_]+)\}/g.map(value, match -> variables.get(match.matched(1)) ?? "");
	}

	private static function compileGroups(groups:Array<ToolkitGroup>, work:String, compiler:String, position:Position):Array<String>
	{
		final jobs = [];
		var index = 0;
		for (group in groups)
		{
			for (file in group.files)
			{
				final object = Path.join([work, (index++) + "-" + Path.withoutDirectory(Path.withoutExtension(file)) + ".o"]);
				final cpp = ["cpp", "cc", "cxx"].contains(Path.extension(file).toLowerCase());
				final program = cpp ? (Sys.getEnv("CXX") ?? "c++") : compiler;
				final arguments = ["-c", "-O2", "-fPIC", "-fvisibility=hidden"].concat(cpp ? ["-std=c++11"] : []).concat(group.flags).concat([file, "-o", object]);
				jobs.push({program: program, arguments: arguments, object: object, file: file});
			}
		}
		// Lime's config value FLIGHT_NATIVE_JOBS or -D flight_native_jobs, else one per processor
		final limit = Std.parseInt(LimeConfig.setting("flight_native_jobs", "FLIGHT_NATIVE_JOBS") ?? "") ?? processorCount();
		// Up to `limit` compilers run at once. The macro interpreter has no threads and can only wait for a process
		// to end, so the oldest is waited for, its errors read first so that a full pipe cannot stall it
		final running = new List<{process:Process, file:String}>();
		var next = 0;
		var failed:String = null;
		while (next < jobs.length || !running.isEmpty())
		{
			while (running.length < limit && next < jobs.length && failed == null)
			{
				final job = jobs[next++];
				running.add({process: new Process(job.program, job.arguments), file: job.file});
			}
			if (running.isEmpty()) break;
			final oldest = running.pop();
			final errors = oldest.process.stderr.readAll().toString();
			if (oldest.process.exitCode(true) != 0 && failed == null) failed = oldest.file + ":\n" + errors;
			oldest.process.close();
		}
		if (failed != null) Context.fatalError('A vendored library did not compile: $failed', position);
		return [for (job in jobs) job.object];
	}

	private static function processorCount():Int
	{
		final count = Std.parseInt(commandOutput(Sys.systemName() == "Mac" ? "sysctl" : "nproc", Sys.systemName() == "Mac" ? ["-n", "hw.ncpu"] : []));
		return count == null || count < 1 ? 4 : count;
	}

	/** The C compiler and its version, for the keys of what it builds **/
	public static function compilerIdentity():String
	{
		final compiler = Sys.getEnv("CC") ?? "cc";
		return compiler + " " + commandOutput(compiler, ["--version"]).split("\n")[0];
	}

	// The compiler's version and target, asked once per Haxe process rather than for each library's key
	private static final commandOutputs = new Map<String, String>();

	private static function commandOutput(program:String, arguments:Array<String>):String
	{
		final command = [program].concat(arguments).join("\n");
		if (commandOutputs.exists(command)) return commandOutputs.get(command);
		final output = try
		{
			final process = new Process(program, arguments);
			final output = process.stdout.readAll().toString().trim();
			process.close();
			output;
		}
		catch (_:Dynamic) "";
		commandOutputs.set(command, output);
		return output;
	}

	private static function collect(directory:String, files:Array<String>):Void
	{
		if (!FileSystem.exists(directory)) return;
		for (name in FileSystem.readDirectory(directory))
		{
			final path = Path.join([directory, name]);
			if (FileSystem.isDirectory(path)) collect(path, files) else files.push(path);
		}
	}

	private static function createTree(directory:String):Void
	{
		if (directory == "" || FileSystem.exists(directory)) return;
		createTree(Path.directory(directory));
		FileSystem.createDirectory(directory);
	}

	private static function removeTree(directory:String):Void
	{
		if (!FileSystem.exists(directory)) return;
		for (name in FileSystem.readDirectory(directory))
		{
			final path = Path.join([directory, name]);
			if (FileSystem.isDirectory(path)) removeTree(path) else FileSystem.deleteFile(path);
		}
		FileSystem.deleteDirectory(directory);
	}
}
#end
