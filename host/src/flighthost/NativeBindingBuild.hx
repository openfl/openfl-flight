package flighthost;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;

class NativeBindingBuild
{
	/**
		`toolkit` names vendored third-party libraries (native/thirdparty) the binding links: hxcpp builds them from
		their file lists for C++, and HashLink links them from a cached static archive (flighthost.NativeToolkit).
	**/
	public static function link(subdirectory:String, module:String, ?flightDefine:String, ?sourceDirectories:Array<String>,
			?toolkit:Array<String>):Array<Field>
	{
		final source = Context.resolvePath("flighthost/NativeBindingBuild.hx");
		// The flighthost library root: native binding sources live in its native/ directory.
		final root = Path.directory(Path.directory(Path.directory(source)));
		final directory = FileSystem.absolutePath(Path.join([root, subdirectory]));
		final sources = [for (sub in sourceDirectories ?? []) for (file in FileSystem.readDirectory(Path.join([directory, sub])))
			if (Path.extension(file) == "c") Path.join([directory, sub, file])];
		sources.sort(Reflect.compare);
		if (Context.defined("cpp"))
		{
			final escaped = StringTools.htmlEscape(directory, true);
			final headers = [for (file in FileSystem.readDirectory(directory)) if (Path.extension(file) == "h") file];
			headers.sort(Reflect.compare);
			final dependencies = headers.map(file -> '<depend name="$escaped/${StringTools.htmlEscape(file, true)}" />').join("");
			var feature = flightDefine == null ? "" : '<compilerflag value="-D$flightDefine" />';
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
			if (toolkit != null && toolkit.length > 0)
			{
				final toolkitPath = StringTools.htmlEscape(FileSystem.absolutePath(Path.join([root, "native", "thirdparty"])), true);
				xml += '<set name="NATIVE_TOOLKIT_PATH" value="$toolkitPath" />';
				for (library in toolkit) xml += '<set name="FLIGHTHOST_TOOLKIT_${library.toUpperCase()}" value="1" />';
				xml += '<include name="$toolkitPath/toolkit.xml" />';
			}
			Context.getLocalClass().get().meta.add(":buildXml", [macro $v{xml}], Context.currentPos());
		}
		else
		{
			final position = Context.currentPos();
			Context.onAfterGenerate(() -> buildHashLink(directory, module, flightDefine, sources, position, root, toolkit));
		}
		return Context.getBuildFields();
	}

	/**
		Compiles `module`.hdll for HashLink from `directory`/`module`.c and `sources`, linking `toolkit`. `includes` and
		`flags` add to the compiler's arguments, and `output` replaces the default, beside the compiled application.
	**/
	@:allow(flighthost.HashLinkFormat)
	private static function buildHashLink(directory:String, module:String, flightDefine:String, sources:Array<String>, position:Position,
			root:String, toolkit:Array<String>, ?includes:Array<String>, ?flags:Array<String>, ?output:String):Void
	{
		final customInclude = Sys.getEnv("HASHLINK_INCLUDE");
		final runtime = Sys.getEnv("FLIGHT_HL_RUNTIME");
		final candidates = [customInclude, "/usr/local/include", "/usr/include"];
		if (runtime != null)
		{
			final runtimeDirectory = Path.directory(runtime);
			candidates.push(Path.join([runtimeDirectory, "src"]));
			candidates.push(Path.join([Path.directory(runtimeDirectory), "include"]));
		}
		final include = Lambda.find(candidates, path -> path != null && FileSystem.exists(Path.join([path, "hl.h"])));
		if (include == null) Context.fatalError('Set HASHLINK_INCLUDE to the directory containing hl.h to compile $module.', position);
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
		if (Sys.command(Sys.getEnv("CC") ?? "cc", arguments) != 0)
			Context.fatalError('The HashLink library $module could not be compiled.', position);
	}
}
#end
