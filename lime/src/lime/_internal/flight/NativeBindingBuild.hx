package lime._internal.flight;

#if macro
import haxe.crypto.Sha256;
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;
import sys.io.File;

class NativeBindingBuild
{
	/**
		Toolkit libraries hxcpp links from the cached archive HashLink uses (lime._internal.flight.NativeToolkit) rather than
		building from their file lists: hxcpp 4.3.2, the pinned toolchain, appends `-std=c++11` after a group's own
		flags and predates Lime's `cxx_standard`, so it cannot compile OpenAL Soft's C++20 sources.
	**/
	private static final ARCHIVED_FOR_CPP = ["openal"];

	/**
		`toolkit` names vendored third-party libraries (native/thirdparty) the binding links: hxcpp builds them from
		their file lists for C++, and HashLink links them from a cached static archive (lime._internal.flight.NativeToolkit).
		`sourceDirectories` add C (`.c`) and C++ (`.cpp`) sources; an `include` directory beside `module`.c is on the
		include path of both. C++ sources are compiled as hxcpp compiles C++, and with the C++ library for HashLink.
	**/
	/** lime-flight's root: the lime/ directory this file is in (src/lime/_internal/flight) **/
	public static function limeRoot():String
	{
		final source = Context.resolvePath("lime/_internal/flight/NativeBindingBuild.hx");
		return FileSystem.absolutePath(Path.join([Path.directory(source), "..", "..", "..", ".."]));
	}

	// The library a source file belongs to: the nearest directory above it with a haxelib.json
	static function libraryRoot(file:String):String
	{
		var directory = Path.directory(FileSystem.absolutePath(file));
		while (!FileSystem.exists(Path.join([directory, "haxelib.json"])))
		{
			final parent = Path.directory(directory);
			if (parent == directory || parent == "") Context.fatalError('No haxelib.json above $file', Context.currentPos());
			directory = parent;
		}
		return directory;
	}

	public static function link(subdirectory:String, module:String, ?flightDefine:String, ?sourceDirectories:Array<String>,
			?toolkit:Array<String>):Array<Field>
	{
		// lime-flight's root (lime/): the vendored libraries (native/thirdparty) and HashLink (native/hashlink)
		final root = limeRoot();
		// The binding's own sources are relative to the library of the class that declares it: lime's (lime/native) or
		// openfl's (openfl/native)
		final directory = FileSystem.absolutePath(Path.join([libraryRoot(Context.getPosInfos(Context.getLocalClass().get().pos).file), subdirectory]));
		final sources = [for (sub in sourceDirectories ?? []) for (file in FileSystem.readDirectory(Path.join([directory, sub])))
			if (Path.extension(file) == "c") Path.join([directory, sub, file])];
		sources.sort(Reflect.compare);
		final cppSources = [for (sub in sourceDirectories ?? []) for (file in FileSystem.readDirectory(Path.join([directory, sub])))
			if (Path.extension(file) == "cpp") Path.join([directory, sub, file])];
		cppSources.sort(Reflect.compare);
		final includeDirectory = Path.join([directory, "include"]);
		final includes = FileSystem.exists(includeDirectory) && FileSystem.isDirectory(includeDirectory) ? [includeDirectory] : [];
		if (Context.defined("cpp"))
		{
			final escaped = StringTools.htmlEscape(directory, true);
			final headers = [for (file in FileSystem.readDirectory(directory)) if (Path.extension(file) == "h") file];
			headers.sort(Reflect.compare);
			final dependencies = headers.map(file -> '<depend name="$escaped/${StringTools.htmlEscape(file, true)}" />').join("");
			var feature = flightDefine == null ? "" : '<compilerflag value="-D$flightDefine" />';
			for (include in includes)
				feature += '<compilerflag value="-I${StringTools.htmlEscape(include, true)}" />';
			if (toolkit != null)
				for (include in NativeToolkit.includeDirectories(root, toolkit))
					feature += '<compilerflag value="-I${StringTools.htmlEscape(include, true)}" />';
			var xml = '<files id="haxe"><compilerflag value="-I$escaped" />$feature<file name="$escaped/$module.c">$dependencies</file></files>'
				+ '<target id="haxe"><lib name="-ldl" if="linux" /></target>';
			if (sources.length > 0)
			{
				final group = module + "_sources";
				final files = sources.map(file -> '<file name="${StringTools.htmlEscape(file, true)}" />').join("");
				xml += '<files id="$group"><compilerflag value="-I$escaped" />'
					+ '<compilerflag name="-x" value="c" unless="windows" />'
					+ '$files</files><target id="haxe"><files id="$group" /></target>';
			}
			if (cppSources.length > 0)
			{
				// Compiled into the application, so a CFFI primitive registers itself statically (STATIC_LINK)
				final group = module + "_cpp_sources";
				final files = cppSources.map(file -> '<file name="${StringTools.htmlEscape(file, true)}" />').join("");
				final includeFlags = includes.map(include -> '<compilerflag value="-I${StringTools.htmlEscape(include, true)}" />').join("");
				xml += '<files id="$group"><compilerflag value="-I$escaped" />$includeFlags<compilerflag value="-I$${HXCPP}/include" />'
					+ '<compilerflag value="-DSTATIC_LINK" />$files</files><target id="haxe"><files id="$group" /></target>';
			}
			// Libraries hxcpp cannot compile itself are linked from the archive HashLink uses
			final built = toolkit == null ? [] : toolkit.filter(library -> !ARCHIVED_FOR_CPP.contains(library));
			final archived = toolkit == null ? [] : toolkit.filter(library -> ARCHIVED_FOR_CPP.contains(library));
			if (built.length > 0)
			{
				final toolkitPath = StringTools.htmlEscape(FileSystem.absolutePath(Path.join([root, "native", "thirdparty"])), true);
				xml += '<set name="NATIVE_TOOLKIT_PATH" value="$toolkitPath" />';
				for (library in built) xml += '<set name="FLIGHTHOST_TOOLKIT_${library.toUpperCase()}" value="1" />';
				xml += '<include name="$toolkitPath/toolkit.xml" />';
			}
			if (archived.length > 0)
			{
				final archive = NativeToolkit.archive(root, archived, Context.currentPos());
				xml += '<target id="haxe"><lib name="${StringTools.htmlEscape(archive.path, true)}" />'
					+ archive.linkFlags.map(flag -> '<lib name="${StringTools.htmlEscape(flag, true)}" />').join("") + '</target>';
			}
			Context.getLocalClass().get().meta.add(":buildXml", [macro $v{xml}], Context.currentPos());
		}
		else
		{
			final position = Context.currentPos();
			Context.onAfterGenerate(() -> buildHashLink(directory, module, flightDefine, sources.concat(cppSources), position, root, toolkit,
				includes));
		}
		return Context.getBuildFields();
	}

	/**
		Compiles `module`.hdll for HashLink from `directory`/`module`.c and `sources`, linking `toolkit`. `includes` and
		`flags` add to the compiler's arguments, and `output` replaces the default, beside the compiled application.
	**/
	@:allow(lime._internal.flight.HashLinkFormat)
	private static function buildHashLink(directory:String, module:String, flightDefine:String, sources:Array<String>, position:Position,
			root:String, toolkit:Array<String>, ?includes:Array<String>, ?flags:Array<String>, ?output:String):Void
	{
		// HashLink's headers from the source the runtime is built from (native/hashlink), as stock Lime compiles its
		// libraries against its hashlink submodule
		final include = FileSystem.absolutePath(Path.join([root, "native", "hashlink", "src"]));
		if (!FileSystem.exists(Path.join([include, "hl.h"]))) Context.fatalError('HashLink\'s headers are missing from $include.', position);
		output ??= Path.join([Path.directory(Compiler.getOutput()), module + ".hdll"]);
		final mac = Sys.systemName() == "Mac";
		final arguments = [mac ? "-dynamiclib" : "-shared", "-DOPENFL_HASHLINK", "-I" + include, "-I" + directory,
			Path.join([directory, module + ".c"]), "-o", output];
		if (Sys.systemName() != "Windows") arguments.push("-fPIC");
		for (path in includes ?? []) arguments.push("-I" + path);
		for (flag in flags ?? []) arguments.push(flag);
		if (Sys.systemName() == "Linux") arguments.push("-ldl");
		if (sources.length > 0)
		{
			for (source in sources) arguments.push(source);
			if (Sys.systemName() != "Windows") arguments.push("-fvisibility=hidden");
			if (Sys.systemName() == "Linux") arguments.push("-lm");
		}
		if (flightDefine != null)
		{
			final root = Context.definedValue("flight_native_root");
			final platform = Context.definedValue("flight_native_platform");
			if (root == null || platform == null) Context.fatalError("The Flight native package is required.", position);
			arguments.push("-D" + flightDefine);
			arguments.push("-I" + Path.join([root, "native", "include"]));
			if (Sys.systemName() == "Windows")
			{
				arguments.push(Path.join([root, "native", "lib", platform, "flight_ffi.dll.lib"]));
			}
			else
			{
				arguments.push("-L" + Path.join([root, "native", "bin", platform]));
				arguments.push("-lflight_ffi");
				arguments.push(mac ? "-Wl,-rpath,@loader_path" : '-Wl,-rpath,$$ORIGIN');
			}
		}
		if (toolkit != null && toolkit.length > 0)
		{
			for (include in NativeToolkit.includeDirectories(root, toolkit)) arguments.push("-I" + include);
			final archive = NativeToolkit.archive(root, toolkit, position);
			arguments.push(archive.path);
			for (flag in archive.linkFlags) arguments.push(flag);
			if (Sys.systemName() != "Windows") arguments.push("-lpthread");
		}
		// C++ sources need the C++ library, after everything that uses it
		if (Lambda.exists(sources, source -> Path.extension(source) == "cpp") && Sys.systemName() != "Windows")
			arguments.push(mac ? "-lc++" : "-lstdc++");
		// The library is cached by the compiler, its arguments, and the sources and headers it reads, so an unchanged
		// binding is not compiled again on every build
		final parts = ["flighthost-hdll-1", NativeToolkit.compilerIdentity()].concat(arguments.map(argument -> argument == output ? "<output>" : argument));
		final inputs = [Path.join([include, "hl.h"])].concat(sources);
		for (folder in [directory].concat(includes ?? []))
			if (FileSystem.exists(folder) && FileSystem.isDirectory(folder))
				for (name in FileSystem.readDirectory(folder))
					if (["c", "h"].contains(Path.extension(name))) inputs.push(Path.join([folder, name]));
		for (input in inputs) parts.push(input + ":" + FileDigest.sha256(input));
		final cached = Path.join([NativeToolkit.cacheDirectory(), "hdll-" + Sha256.encode(parts.join("\n")).substr(0, 24), module + ".hdll"]);
		if (!FileSystem.exists(cached))
		{
			if (!FileSystem.exists(Path.directory(cached))) FileSystem.createDirectory(Path.directory(cached));
			final staged = cached + ".partial-" + Std.random(0x7FFFFFFF);
			arguments[arguments.indexOf(output)] = staged;
			if (Sys.command(Sys.getEnv("CC") ?? "cc", arguments) != 0)
			{
				try FileSystem.deleteFile(staged) catch (e:Dynamic) {}
				Context.fatalError('The HashLink library $module could not be compiled.', position);
			}
			// Another build may have made it meanwhile; either copy is the same
			if (Sys.systemName() == "Windows" && FileSystem.exists(cached)) FileSystem.deleteFile(staged) else FileSystem.rename(staged, cached);
		}
		final outputFolder = Path.directory(output);
		if (outputFolder != "" && !FileSystem.exists(outputFolder)) FileSystem.createDirectory(outputFolder);
		File.copy(cached, output);
	}
}
#end
