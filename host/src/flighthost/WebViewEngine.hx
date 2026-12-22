package flighthost;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
import sys.FileSystem;
import sys.io.File;

/**
	Puts StageWebView's Linux engine, stagewebview-gtk.so, beside the compiled application when web views are compiled
	in, as Lime 8.4's include.xml ships it. The client opens it from beside the binary that holds it as the first view is
	asked for (native/thirdparty/stagewebview/include/stagewebview/Engine.h), so an application without WebKitGTK still
	starts. The engine is the pinned release's prebuilt library (native/thirdparty/pins.json).
**/
class WebViewEngine
{
	public static inline final LIBRARY = "stagewebview-gtk.so";

	public static function place():Array<Field>
	{
		if (Sys.systemName() == "Linux" && !Context.defined("android") && (Context.defined("hl") || Context.defined("cpp")))
		{
			final source = Context.resolvePath("flighthost/WebViewEngine.hx");
			final root = Path.directory(Path.directory(Path.directory(source)));
			final machine = new sys.io.Process("uname", ["-m"]);
			final architecture = StringTools.trim(machine.stdout.readAll().toString());
			machine.close();
			final folder = architecture == "aarch64" || architecture == "arm64" ? "LinuxArm64" : "Linux64";
			final engine = Path.join([root, "native", "thirdparty", "stagewebview", "ndll", folder, LIBRARY]);
			Context.onAfterGenerate(() -> {
				// hxcpp's output is a folder, HashLink's a file in one
				final output = Compiler.getOutput();
				final directory = Context.defined("cpp") ? output : Path.directory(output);
				if (directory != "" && !FileSystem.exists(directory)) FileSystem.createDirectory(directory);
				File.copy(engine, Path.join([directory, LIBRARY]));
			});
		}
		return Context.getBuildFields();
	}
}
#end
