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

		final support = Sys.getEnv("LIME_TOOLS_SUPPORT");
		if (support == null || !FileSystem.exists(Path.join([support, "lime", "system", "CFFI.hx"])))
		{
			Sys.stderr().writeString("Set LIME_TOOLS_SUPPORT to the pinned Lime 8.3.2 src directory for the CLI's build-time helpers.\n");
			Sys.exit(1);
		}
		final tools = Path.join([root, "tools"]);
		final compilerArgs = [
			"-cp", FileSystem.fullPath(support), "-cp", tools, "-cp", Path.join([tools, "platforms"]),
			"-cp", Path.join([tools, "classpath"]), "-lib", "hxp:1.3.1", "-lib", "format:3.8.0",
			"-D", "lime=8.3.2", "-D", "nocffi", "-D", "lime_flight_tools", "--run", "CommandLineTools"
		];
		Sys.putEnv("LIME_FLIGHT_ROOT", root);
		Sys.setCwd(caller);
		Sys.exit(Sys.command("haxe", compilerArgs.concat(args).concat([caller])));
	}
}
