import haxe.io.Path;
import lime.system.System;

class LimeSystemDirectoryProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#end
		#if sys
		final args = Sys.args();
		final executableDirectory = Path.addTrailingSlash(args[0]);
		final storageRoot = Sys.getEnv("XDG_DATA_HOME");
		final storage = Path.addTrailingSlash(Path.join([storageRoot, "MyCompany", "MyApplication"]));
		final user = Path.addTrailingSlash(Sys.getEnv("HOME"));
		if (System.applicationDirectory != executableDirectory || System.applicationStorageDirectory != storage
			|| System.desktopDirectory != user + "Desktop/" || System.documentsDirectory != user + "Documents/"
			|| System.fontsDirectory != "/usr/share/fonts/truetype/" || System.userDirectory != user
			|| !sys.FileSystem.isDirectory(storage))
			throw "Lime returned an unexpected Linux system directory.";
		Sys.putEnv("XDG_DATA_HOME", args[1]);
		if (System.applicationStorageDirectory != storage)
			throw "Changing the environment altered the resolved application storage directory.";
		Sys.println("PASS Lime Linux system directories and application storage caching");
		#elseif js
		if (System.applicationDirectory != null || System.applicationStorageDirectory != null || System.desktopDirectory != null
			|| System.documentsDirectory != null || System.fontsDirectory != null || System.userDirectory != null)
			throw "The browser exposed a filesystem directory.";
		js.Browser.document.body.dataset.flightApp = "pass";
		#end
	}
}
