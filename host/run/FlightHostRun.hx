import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import sys.io.Process;

/**
	haxelib run flighthost: rebuilds Flight's desktop package for projects that build without lime, as
	lime rebuild linux does for lime projects. Compiled to run.n by run/run.hxml.
**/
class FlightHostRun
{
	static function main():Void
	{
		final root = Path.directory(Sys.programPath());
		final manifest = Json.parse(File.getContent(Path.join([root, "haxelib.json"])));
		final args = Sys.args();
		// Haxelib runs the script from the library's directory and appends the caller's directory.
		if (args.length > 0 && FileSystem.isDirectory(args[args.length - 1])) args.pop();
		final command = args.length > 0 ? args[0] : "help";
		switch (command)
		{
			case "rebuild":
				final options = args.slice(1);
				for (option in options)
				{
					if (!["hl", "-hl", "hashlink", "linux"].contains(option))
					{
						Sys.stderr().writeString('Unknown rebuild option "$option". Usage: haxelib run flighthost rebuild [hl]\n');
						Sys.exit(1);
					}
				}
				Sys.exit(rebuild(root, options.contains("hl") || options.contains("-hl") || options.contains("hashlink")));
			case "--version":
				Sys.println(manifest.version);
			case "help", "--help", "-help":
				Sys.println('flighthost ${manifest.version}');
				Sys.println("Usage: haxelib run flighthost rebuild [hl]");
				Sys.println("  rebuild     Build Flight's desktop package again from the registered flight-hx clone");
				Sys.println("  rebuild hl  The same, with the HashLink adapter (flight.hdll)");
			default:
				Sys.stderr().writeString('Unknown command "$command". Usage: haxelib run flighthost rebuild [hl]\n');
				Sys.exit(1);
		}
	}

	static function rebuild(root:String, hashLink:Bool):Int
	{
		final flight = libraryPath("flight");
		if (flight == null)
		{
			Sys.stderr().writeString("Register the flight-hx clone with haxelib dev flight <flight-hx clone>.\n");
			return 1;
		}
		final arguments = [Path.join([root, "scripts", "flight-native.mjs"]), "--rebuild", "--flight", flight];
		if (hashLink) arguments.push("--hashlink");
		return Sys.command("node", arguments);
	}

	static function libraryPath(name:String):Null<String>
	{
		try
		{
			final process = new Process("haxelib", ["libpath", name]);
			final path = StringTools.trim(process.stdout.readAll().toString());
			final code = process.exitCode();
			process.close();
			if (code != 0 || path == "") return null;
			return FileSystem.exists(Path.join([path, "haxelib.json"])) ? path : Path.directory(path);
		}
		catch (_:Dynamic)
		{
			return null;
		}
	}
}
