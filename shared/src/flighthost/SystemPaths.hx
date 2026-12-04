package flighthost;

#if sys
import haxe.io.Path;

/** Filesystem paths used by the Flight desktop facades. **/
@:noCompletion
class SystemPaths
{
	public static function specialDirectory(?kind:String):String
	{
		final platform = Sys.systemName();
		final home = Sys.getEnv(platform == "Windows" ? "USERPROFILE" : "HOME") ?? Sys.getCwd();
		if (kind == null) return home;
		if (kind == "appData")
		{
			return switch (platform)
			{
				case "Windows": Sys.getEnv("APPDATA") ?? home;
				case "Mac": Path.join([home, "Library", "Application Support"]);
				default: Sys.getEnv("XDG_DATA_HOME") ?? Path.join([home, ".local", "share"]);
			};
		}
		return Path.join([home, kind]);
	}

	public static function applicationStorageDirectory(?metadata:Map<String, String>):String
	{
		final company = metadata?.get("company") ?? "MyCompany";
		final application = metadata?.get("file") ?? "MyApplication";
		final directory = Path.join([specialDirectory("appData"), company, application]);
		sys.FileSystem.createDirectory(directory);
		return directory;
	}
}
#end
