import lime.system.System;

class LimeSystemPathsProbe
{
	static function main():Void
	{
		#if sys
		if (Sys.systemName() == "Linux" && System.fontsDirectory != "/usr/share/fonts/truetype/")
			throw "Lime reports a different Linux fonts directory.";
		if (Sys.systemName() == "Linux")
		{
			if (System.deviceModel != readText("/sys/devices/virtual/dmi/id/sys_vendor")
				|| System.deviceVendor != readText("/sys/devices/virtual/dmi/id/product_name"))
				throw "Lime changed the Linux device identity field mapping.";
			if (Sys.getEnv("LIME_SYSTEM_LSB_FIXTURE") == "1"
				&& (System.platformName != "Flight Test" || System.platformLabel != "Flight Test 1.2" || System.platformVersion != "1.2"))
				throw "Lime did not return the distributor identity.";
			if (Sys.getEnv("LIME_SYSTEM_OS_RELEASE_FIXTURE") == "1"
				&& (System.platformName == null || System.platformLabel == null || System.platformVersion == null))
				throw "Lime did not read the available os-release fields.";
		}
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
		if (System.platformName != "HTML5" || System.platformLabel != "HTML5" || System.platformVersion != null)
			throw "Lime did not return the expected HTML5 platform identity.";
		untyped console.log("PASS Lime system browser file and URL opening");
		#end
	}

	#if sys
	private static function readText(path:String):String
	{
		try
		{
			final value = StringTools.trim(sys.io.File.getContent(path));
			return value == "" ? null : value;
		}
		catch (_:haxe.Exception) return null;
	}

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
