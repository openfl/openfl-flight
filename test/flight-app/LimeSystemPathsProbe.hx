import lime.system.System;

class LimeSystemPathsProbe
{
	static function main():Void
	{
		#if sys
		if (Sys.systemName() == "Linux" && System.fontsDirectory != "/usr/share/fonts/truetype/")
			throw "Lime reports a different Linux fonts directory.";
		final log = Sys.getEnv("LIME_SYSTEM_OPEN_LOG");
		if (log != null)
		{
			final file = haxe.io.Path.join([Sys.getCwd(), "document with spaces.txt"]);
			final url = "https://example.invalid/a?x=1&y=2";
			System.openFile(file);
			waitForOpener(log, file + "\n");
			System.openURL(url);
			waitForOpener(log, file + "\n" + url + "\n");
		}
		Sys.println("PASS Lime system directory and file and URL opening");
		#elseif (js && html5)
		final calls:Array<String> = [];
		final browser = js.Browser.window;
		final original = browser.open;
		untyped browser.open = (url:String, target:String) -> {
			calls.push(url + " " + target);
			return null;
		};
		System.openFile(null);
		System.openFile("asset.txt");
		System.openURL("asset.txt", "_self");
		untyped browser.open = original;
		if (System.fontsDirectory != null || calls.join(",") != "asset.txt _blank,asset.txt _self")
			throw "Lime did not preserve the browser URL or target.";
		untyped console.log("PASS Lime system browser file and URL opening");
		#end
	}

	#if sys
	private static function waitForOpener(log:String, expected:String):Void
	{
		final deadline = Sys.time() + 2;
		while (!sys.FileSystem.exists(log) || sys.io.File.getContent(log) != expected)
		{
			if (Sys.time() > deadline) throw "The desktop opener did not receive the original path or URL.";
			Sys.sleep(0.01);
		}
	}
	#end
}
