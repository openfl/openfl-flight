import lime.system.Locale;
import lime.system.System;

class LimeLocaleSystemProbe
{
	static function main():Void
	{
		final platform = Locale.systemLocale;
		final expected = #if html5 js.Browser.navigator.language #else Sys.args()[0] #end;
		if ((platform : String) != expected || (Locale.currentLocale : String) != expected)
			throw 'Expected platform locale $expected, got $platform';
		final mixed = new Locale("zh-Hant_TW.UTF-8");
		if (mixed.language != "zh" || mixed.region != "TW") throw "The locale lost its language or region.";
		if (!(new Locale("fr_CA.UTF-8") == new Locale("FR-ca"))) throw "Locale equality depended on case or separator.";
		if (new Locale("pt") == new Locale("pt-BR") || new Locale("es-419").region != "419")
			throw "Locale equality lost the region distinction.";
		Locale.currentLocale = "es-419";
		if ((Locale.currentLocale : String) != "es-419" || (Locale.systemLocale : String) != expected)
			throw "Changing the current locale changed the system locale.";
		Locale.currentLocale = null;
		if ((Locale.currentLocale : String) != null) throw "An explicit null locale was replaced.";
		Locale.currentLocale = platform;
		if (System.endianness != LITTLE_ENDIAN) throw "Expected the little-endian test host.";
		#if html5
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime locale and system byte order");
		#end
	}
}
