package lime._internal.flight;

#if sys
import haxe.io.Path;

/** Filesystem paths used by the Flight desktop facades. **/
@:noCompletion
class SystemPaths
{
	public static function specialDirectory(?kind:String):String
	{
		final platform = Sys.systemName();
		#if openfl_flight_desktop_locale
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
		if (platform == "Linux" && (kind == "Desktop" || kind == "Documents"))
		{
			final named = xdgUserDirectory(kind == "Desktop" ? "DESKTOP" : "DOCUMENTS", home);
			if (named != null) return named;
		}
		return Path.join([home, kind]);
	}

	/**
		A folder the XDG desktop names in the user's language, as Lime 8.4 reads it: the last line such as
		`XDG_DESKTOP_DIR="$HOME/Bureau"` in `$XDG_CONFIG_HOME/user-dirs.dirs` (when that is absolute) or
		`~/.config/user-dirs.dirs`. A value is `"$HOME/..."` or an absolute path, in closing quotes, with `\` escaping
		a character, and loses its trailing slashes. Null where no line names it, or where the name is not UTF-8.
	**/
	private static function xdgUserDirectory(name:String, home:String):String
	{
		final configHome = Sys.getEnv("XDG_CONFIG_HOME");
		final file = configHome != null && StringTools.startsWith(configHome, "/") ? configHome + "/user-dirs.dirs" : home + "/.config/user-dirs.dirs";
		final bytes = try sys.io.File.getBytes(file) catch (_:Dynamic) null;
		if (bytes == null) return null;
		final key = haxe.io.Bytes.ofString("XDG_" + name + "_DIR");
		final homeBytes = haxe.io.Bytes.ofString(home);
		final quote = '"'.code, slash = "/".code, backslash = "\\".code;
		var found:haxe.io.Bytes = null;
		var start = 0;
		while (start < bytes.length)
		{
			var end = start;
			while (end < bytes.length && bytes.get(end) != "\n".code) end++;
			final lineStart = start, lineEnd = end;
			start = end + 1;
			inline function skipBlanks(i:Int):Int
			{
				while (i < lineEnd && (bytes.get(i) == " ".code || bytes.get(i) == "\t".code)) i++;
				return i;
			}
			function matches(i:Int, text:String):Bool
			{
				if (i + text.length > lineEnd) return false;
				for (k in 0...text.length) if (bytes.get(i + k) != StringTools.fastCodeAt(text, k)) return false;
				return true;
			}
			var i = skipBlanks(lineStart);
			if (i + key.length > lineEnd || bytes.sub(i, key.length).compare(key) != 0) continue;
			i = skipBlanks(i + key.length);
			if (i >= lineEnd || bytes.get(i) != "=".code) continue;
			i = skipBlanks(i + 1);
			if (i >= lineEnd || bytes.get(i) != quote) continue;
			i++;
			final value = new haxe.io.BytesBuffer();
			if (matches(i, "$HOME/") || matches(i, "$HOME\""))
			{
				value.add(homeBytes);
				i += 5;
			}
			else if (i >= lineEnd || bytes.get(i) != slash) continue;
			while (i < lineEnd && bytes.get(i) != quote)
			{
				if (bytes.get(i) == backslash && i + 1 < lineEnd) i++;
				value.addByte(bytes.get(i++));
			}
			if (i == lineEnd) continue;
			var result = value.getBytes();
			var length = result.length;
			while (length > 1 && result.get(length - 1) == slash) length--;
			// The last line wins, as it does when the shell reads the file
			found = result.sub(0, length);
		}
		if (found == null) return null;
		// A name that isn't UTF-8 is not read, as Lime 8.4 keeps the English default then (#2624)
		return UnicodeString.validate(found, UTF8) ? found.getString(0, found.length, UTF8) : null;
	}

	public static function applicationStorageDirectory(?metadata:Map<String, String>):String
	{
		final company = metadata?.get("company") ?? "MyCompany";
		final application = metadata?.get("file") ?? "MyApplication";
		final directory = Path.join([specialDirectory("appData"), company, application]);
		sys.FileSystem.createDirectory(directory);
		return directory;
	}

	/**
		The directory for files the application can make again, named after its company and file name and made if it
		does not exist, as Lime 8.4's cache directory: `%LOCALAPPDATA%` on Windows, `~/Library/Caches` on macOS, and
		`$XDG_CACHE_HOME` (when it is an absolute path) or `~/.cache` on Linux. Null where there is none.
	**/
	public static function cacheDirectory(?metadata:Map<String, String>, ?company:String, ?file:String):String
	{
		company ??= metadata?.get("company") ?? "MyCompany";
		file ??= metadata?.get("file") ?? "MyApplication";
		final base = switch (Sys.systemName())
		{
			case "Windows": Sys.getEnv("LOCALAPPDATA");
			case "Mac":
				final home = Sys.getEnv("HOME");
				home == null ? null : Path.join([home, "Library", "Caches"]);
			default:
				final cacheHome = Sys.getEnv("XDG_CACHE_HOME");
				final home = Sys.getEnv("HOME");
				cacheHome != null && StringTools.startsWith(cacheHome, "/") ? cacheHome : home == null ? null : Path.join([home, ".cache"]);
		}
		if (base == null || base == "") return null;
		final directory = Path.join([base, company, file]);
		try sys.FileSystem.createDirectory(directory) catch (_:haxe.Exception) return null;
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
