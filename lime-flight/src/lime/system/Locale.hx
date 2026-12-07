package lime.system;

abstract Locale(String) from String to String
{
	@:isVar public static var currentLocale(get, set):Locale;
	public static var systemLocale(get, never):Locale;
	private static var __systemLocale:Locale;

	public var language(get, never):String;
	public var region(get, never):String;

	public function new(value:String)
	{
		this = value;
	}

	@:noCompletion @:op(A == B) private static function equals(a:Locale, b:Locale):Bool
	{
		return a.language?.toLowerCase() == b.language?.toLowerCase()
			&& a.region?.toLowerCase() == b.region?.toLowerCase();
	}

	private static function initialize():Void
	{
		if (__systemLocale != null) return;
		final locale:String = #if flash
		flash.system.Capabilities.language;
		#elseif (js && html5 && flight_esm)
		flight.esm.App.getAppLocale(flight.esm.HostWeb.webHostAppLocale);
		#elseif (js && html5)
		js.Browser.navigator.language;
		#elseif (linux && sys && !android)
		// Lime exposes the platform locale string, including its encoding suffix.
		Sys.getEnv("LANG") ?? Sys.getEnv("LC_ALL") ?? Sys.getEnv("LC_CTYPE") ?? "C";
		#elseif (windows && openfl_flight_desktop_locale)
		final preferred = flighthost.NativeDesktopLocale.get();
		preferred == null ? null : StringTools.replace(preferred, "-", "_");
		#else
		null;
		#end
		__systemLocale = locale ?? "en-US";
		currentLocale = __systemLocale;
	}

	@:noCompletion private function get_language():String
	{
		if (this == null) return null;
		final underscore = this.indexOf("_");
		final dash = this.indexOf("-");
		final separator = underscore < 0 || (dash >= 0 && dash < underscore) ? dash : underscore;
		return separator < 0 ? this : this.substring(0, separator);
	}

	@:noCompletion private function get_region():String
	{
		if (this == null) return null;
		final underscore = this.indexOf("_");
		final separator = underscore >= 0 ? underscore : this.indexOf("-");
		if (separator < 0) return null;
		final dot = this.indexOf(".");
		return this.substring(separator + 1, dot >= 0 ? dot : this.length);
	}

	private static function get_currentLocale():Locale
	{
		initialize();
		return currentLocale;
	}

	private static function set_currentLocale(value:Locale):Locale
	{
		initialize();
		return currentLocale = value;
	}

	private static function get_systemLocale():Locale
	{
		initialize();
		return __systemLocale;
	}
}
