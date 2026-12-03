package openfl.display3D._internal;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;

class NativeStage3DGLBuild
{
	public static function link():Array<Field>
	{
		final source = Context.resolvePath("openfl/display3D/_internal/NativeStage3DGL.hx");
		final root = Path.directory(Path.directory(Path.directory(Path.directory(Path.directory(source)))));
		final directory = FileSystem.absolutePath(Path.join([root, "native", "stage3d"]));
		if (Context.defined("cpp"))
		{
			final escaped = StringTools.htmlEscape(directory, true);
			final xml = '<files id="haxe"><compilerflag value="-I$escaped" /><file name="$escaped/openfl_stage3d.c" /></files>'
				+ '<target id="haxe"><lib name="-ldl" if="linux" /></target>';
			Context.getLocalClass().get().meta.add(":buildXml", [macro $v{xml}], Context.currentPos());
		}
		else
		{
			final position = Context.currentPos();
			Context.onAfterGenerate(() -> buildHashLink(directory, position));
		}
		return Context.getBuildFields();
	}

	private static function buildHashLink(directory:String, position:Position):Void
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
		if (include == null) Context.fatalError("Set HASHLINK_INCLUDE to the directory containing hl.h to compile native Stage3D.", position);
		final output = Path.join([Path.directory(Compiler.getOutput()), "openfl_stage3d.hdll"]);
		final mac = Sys.systemName() == "Mac";
		final arguments = [mac ? "-dynamiclib" : "-shared", "-DOPENFL_HASHLINK", "-I" + include,
			Path.join([directory, "openfl_stage3d.c"]), "-o", output];
		if (Sys.systemName() != "Windows") arguments.push("-fPIC");
		if (Sys.systemName() == "Linux") arguments.push("-ldl");
		if (Sys.command(Sys.getEnv("CC") ?? "cc", arguments) != 0)
			Context.fatalError("The native Stage3D HashLink library could not be compiled.", position);
	}
}
#end
