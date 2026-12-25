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
			"-D", "lime=8.4.0-rc.1", "-D", "nocffi", "-D", "lime_flight_tools"
		];
		// As Lime 8.4's RunScript: CrossByte serves lime test html5 where it is installed and Haxe is 4.3 or later;
		// without it the tools say how to serve the output instead
		if (hasCrossByte())
		{
			compilerArgs.push("-lib");
			compilerArgs.push("crossbyte");
		}
		compilerArgs.push("--run");
		compilerArgs.push("CommandLineTools");
		Sys.putEnv("LIME_FLIGHT_ROOT", root);
		Sys.setCwd(caller);
		Sys.exit(Sys.command("haxe", compilerArgs.concat(args).concat([caller])));
	}

	static function hasCrossByte():Bool
	{
		if (output("haxelib", ["path", "crossbyte"]) == null) return false;
		final version = output("haxe", ["-version"]);
		final parts = version == null ? [] : StringTools.trim(version).split("-")[0].split(".").map(Std.parseInt);
		return parts.length >= 2 && (parts[0] > 4 || (parts[0] == 4 && parts[1] >= 3));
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
