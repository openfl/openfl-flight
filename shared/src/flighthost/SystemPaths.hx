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
		#if openfl_flight_desktop_user_folders
		if (platform == "Windows" || platform == "Mac")
		{
			final folder = NativeDesktopLocale.getUserFolder(kind);
			if (folder != null) return folder;
		}
		#end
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

	public static function fontsDirectory():String
	{
		#if android
		return "/system/fonts/";
		#elseif (ios || tvos)
		return "/System/Library/Fonts/";
		#else
		return switch (Sys.systemName())
		{
			case "Windows":
				final root = Sys.getEnv("WINDIR") ?? Sys.getEnv("SystemRoot");
				root == null ? null : Path.removeTrailingSlashes(root) + "\\Fonts\\";
			case "Mac": "/Library/Fonts/";
			case "Linux", "BSD": "/usr/share/fonts/truetype/";
			default: null;
		};
		#end
	}
}
#end
