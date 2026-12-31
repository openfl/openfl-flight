package lime._internal.flight;

#if macro
import haxe.Json;
import haxe.crypto.Sha256;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

/**
	SHA-256 of a file's contents for the native caches' keys, remembered by the file's path, size and modification
	time in the native cache (file-digests.json), so a build hashes only files that changed. Haxe's macro interpreter
	hashes about a megabyte a second, and the toolkit's file lists and configuration headers alone are two megabytes,
	so hashing them on every build cost a HashLink compile about 16 s. A file with the same size and time keeps its
	digest; any other change, or a missing or unreadable record, hashes it again.
**/
class FileDigest
{
	private static inline var RECORD = "file-digests.json";

	// Kept between compiles by a compile server, and checked against each file's size and time on every call
	private static var records:Map<String, String>;

	public static function sha256(file:String):String
	{
		load();
		final path = FileSystem.absolutePath(file);
		final stat = FileSystem.stat(path);
		final stamp = stat.size + ":" + stat.mtime.getTime();
		final record = records.get(path);
		if (record != null && record.substr(0, record.lastIndexOf(":")) == stamp) return record.substr(record.lastIndexOf(":") + 1);
		final digest = Sha256.make(File.getBytes(path)).toHex();
		records.set(path, stamp + ":" + digest);
		save();
		return digest;
	}

	private static function load():Void
	{
		if (records != null) return;
		records = new Map();
		try
		{
			final saved:haxe.DynamicAccess<String> = Json.parse(File.getContent(Path.join([NativeToolkit.cacheDirectory(), RECORD])));
			for (path => record in saved) records.set(path, record);
		}
		catch (e:Dynamic) {}
	}

	private static function save():Void
	{
		final saved:haxe.DynamicAccess<String> = {};
		for (path => record in records) if (FileSystem.exists(path)) saved.set(path, record);
		final file = Path.join([NativeToolkit.cacheDirectory(), RECORD]);
		final staged = file + ".partial-" + Std.random(0x7FFFFFFF);
		try
		{
			File.saveContent(staged, Json.stringify(saved));
			// Windows renames only onto a free name; another build's record is as good as this one
			if (Sys.systemName() == "Windows" && FileSystem.exists(file)) FileSystem.deleteFile(file);
			FileSystem.rename(staged, file);
		}
		catch (e:Dynamic)
		{
			try FileSystem.deleteFile(staged) catch (e:Dynamic) {}
		}
	}
}
#end
