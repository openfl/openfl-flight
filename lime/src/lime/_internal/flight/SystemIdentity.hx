package lime._internal.flight;

#if sys
/** Platform identity as reported by the desktop operating system. **/
@:noCompletion
class SystemIdentity
{
	private static final values = new Map<String, String>();
	private static var linuxRelease:Map<String, String>;
	#if target.threaded
	private static final lock = new sys.thread.Mutex();
	#end

	public static function platformName():String
	{
		return switch (Sys.systemName())
		{
			case "Linux": cached("platformName", () -> query("lsb_release", ["-is"]) ?? releaseValue("NAME"));
			case "Mac": "macOS";
			case "Windows": "Windows";
			default: null;
		};
	}

	public static function platformVersion():String
	{
		return cached("platformVersion", () -> switch (Sys.systemName())
		{
			case "Linux": query("lsb_release", ["-rs"]) ?? releaseValue("VERSION_ID");
			case "Mac": query("sw_vers", ["-productVersion"]);
			case "Windows": windowsValue("Win32_OperatingSystem", "Version");
			default: null;
		});
	}

	public static function platformLabel():String
	{
		final label = cached("platformLabel", () -> switch (Sys.systemName())
		{
			case "Linux": query("lsb_release", ["-ds"]) ?? releaseValue("PRETTY_NAME");
			case "Windows": windowsValue("Win32_OperatingSystem", "Caption");
			default: null;
		});
		if (label != null) return label;
		final name = platformName();
		final version = platformVersion();
		return name != null && version != null ? name + " " + version : name;
	}

	public static function deviceModel():String
	{
		return cached("deviceModel", () -> switch (Sys.systemName())
		{
			case "Linux": readText("/sys/devices/virtual/dmi/id/sys_vendor");
			case "Mac": query("sysctl", ["-n", "hw.model"]);
			case "Windows": windowsValue("Win32_ComputerSystemProduct", "Version");
			default: null;
		});
	}

	public static function deviceVendor():String
	{
		return cached("deviceVendor", () -> switch (Sys.systemName())
		{
			case "Linux": readText("/sys/devices/virtual/dmi/id/product_name");
			case "Mac": "Apple";
			case "Windows": windowsValue("Win32_ComputerSystemProduct", "Vendor");
			default: null;
		});
	}

	private static function cached(property:String, read:Void->String):String
	{
		#if target.threaded
		lock.acquire();
		var value:String;
		try
		{
			if (!values.exists(property)) values.set(property, read());
			value = values.get(property);
		}
		catch (error:Dynamic)
		{
			lock.release();
			throw error;
		}
		lock.release();
		return value;
		#else
		if (!values.exists(property)) values.set(property, read());
		return values.get(property);
		#end
	}

	private static function windowsValue(className:String, property:String):String
	{
		return query("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", '(Get-CimInstance -ClassName $className).$property']);
	}

	private static function query(command:String, args:Array<String>):String
	{
		var process:sys.io.Process = null;
		var value:String = null;
		try
		{
			process = new sys.io.Process(command, args);
			final line = StringTools.trim(process.stdout.readLine());
			if (process.exitCode() == 0 && line != "") value = line;
		}
		catch (_:haxe.Exception) {}
		if (process != null) process.close();
		return value;
	}

	private static function readText(path:String):String
	{
		try
		{
			final value = StringTools.trim(sys.io.File.getContent(path));
			return value == "" ? null : value;
		}
		catch (_:haxe.Exception) return null;
	}

	private static function releaseValue(key:String):String
	{
		if (linuxRelease == null)
		{
			linuxRelease = [];
			final contents = readText("/etc/os-release") ?? readText("/usr/lib/os-release");
			if (contents != null)
			{
				for (line in contents.split("\n"))
				{
					final separator = line.indexOf("=");
					if (separator <= 0) continue;
					final name = line.substring(0, separator);
					var value = StringTools.trim(line.substr(separator + 1));
					final quote = value.charAt(0);
					if (value.length >= 2 && (quote == '"' || quote == "'") && StringTools.endsWith(value, quote))
					{
						value = value.substring(1, value.length - 1);
						if (quote == '"') value = ~/\\(["\\$`])/g.replace(value, "$1");
					}
					if (value != "") linuxRelease.set(name, value);
				}
			}
		}
		return linuxRelease.get(key);
	}
}
#end
