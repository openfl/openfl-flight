package openfl.utils._internal;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;

class NativeBindingBuild
{
	public static function link(subdirectory:String, module:String, ?flightDefine:String):Array<Field>
	{
		final source = Context.resolvePath("openfl/utils/_internal/NativeBindingBuild.hx");
		final root = Path.directory(Path.directory(Path.directory(Path.directory(Path.directory(source)))));
		final directory = FileSystem.absolutePath(Path.join([root, "native", subdirectory]));
		if (Context.defined("cpp"))
		{
			final escaped = StringTools.htmlEscape(directory, true);
			final xml = '<files id="haxe"><compilerflag value="-I$escaped" /><file name="$escaped/$module.c" /></files>'
				+ '<target id="haxe"><lib name="-ldl" if="linux" /></target>';
			Context.getLocalClass().get().meta.add(":buildXml", [macro $v{xml}], Context.currentPos());
		}
		else
		{
			final position = Context.currentPos();
			Context.onAfterGenerate(() -> buildHashLink(directory, module, flightDefine, position));
		}
		return Context.getBuildFields();
	}

	private static function buildHashLink(directory:String, module:String, flightDefine:String, position:Position):Void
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
		final output = Path.join([Path.directory(Compiler.getOutput()), module + ".hdll"]);
		final mac = Sys.systemName() == "Mac";
		final arguments = [mac ? "-dynamiclib" : "-shared", "-DOPENFL_HASHLINK", "-I" + include,
			Path.join([directory, module + ".c"]), "-o", output];
		if (Sys.systemName() != "Windows") arguments.push("-fPIC");
		if (Sys.systemName() == "Linux") arguments.push("-ldl");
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
		if (Sys.command(Sys.getEnv("CC") ?? "cc", arguments) != 0)
			Context.fatalError('The HashLink library $module could not be compiled.', position);
	}
}
#end
