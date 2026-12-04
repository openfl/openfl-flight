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

		final tools = Path.join([root, "tools"]);
		final compilerArgs = [
			"-cp", tools, "-cp", Path.join([tools, "platforms"]), "-cp", Path.join([root, "src"]),
			"-lib", "hxp", "-lib", "format", "-D", "lime=8.3.2", "--run", "CommandLineTools"
		];
		Sys.setCwd(caller);
		Sys.exit(Sys.command("haxe", compilerArgs.concat(args).concat([caller])));
	}
}
