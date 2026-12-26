import haxe.io.Path;
import lime._internal.flight.NativeDesktopLocale;
import openfl.display.Application;
import openfl.filesystem.File;

class NativeUserFoldersProbe
{
	static function main():Void
	{
		final root = Sys.args()[0];
		final app = new Application();
		app.meta.set("company", "UserFolderProbe");
		app.meta.set("file", "MetadataStorage");
		final desktop = Path.join([root, "desktop redirect"]);
		final documents = Path.join([root, "documents rédirigés"]);
		final home = Sys.getEnv("HOME");
		for (pair in [
			{actual: NativeDesktopLocale.getUserFolder("Desktop"), expected: desktop},
			{actual: NativeDesktopLocale.getUserFolder("Documents"), expected: documents},
			{actual: NativeDesktopLocale.getUserFolder(null), expected: home},
			{actual: File.desktopDirectory.nativePath, expected: Path.join([home, "Desktop"])},
			{actual: lime.system.System.desktopDirectory, expected: Path.join([home, "Desktop"])},
			{actual: File.documentsDirectory.nativePath, expected: Path.join([home, "Documents"])},
			{actual: lime.system.System.documentsDirectory, expected: Path.join([home, "Documents"])},
			{actual: File.userDirectory.nativePath, expected: home},
			{actual: File.applicationStorageDirectory.nativePath, expected: Path.join([root, "data", "UserFolderProbe", "MetadataStorage"])}
		])
			if (pair.actual == null || Path.removeTrailingSlashes(pair.actual) != pair.expected)
				throw 'Expected ${pair.expected}, got ${pair.actual}.';
		if (!File.applicationStorageDirectory.isDirectory) throw "The metadata storage directory was not created.";
		Sys.println("PASS native folder binding, redirected Unicode path, guarded Linux directories, and application storage");
	}
}
