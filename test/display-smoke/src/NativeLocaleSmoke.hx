import openfl.globalization.LocaleID;
import openfl.system.Capabilities;

class NativeLocaleSmoke
{
	static function main():Void
	{
		final args = Sys.args();
		if (args.length != 3) throw "Supply the expected language, region, and Capabilities.language value.";
		if (Capabilities.language != args[2]) throw 'Unexpected capability language ${Capabilities.language}';
		if (new LocaleID(LocaleID.DEFAULT).getLanguage() != LocaleID.DEFAULT) throw "The public default-locale sentinel changed.";
		final locale = new LocaleID(@:privateAccess LocaleID.normalizeRequestedLocaleIDName(LocaleID.DEFAULT));
		if (locale.getLanguage() != args[0] || locale.getRegion() != args[1])
			throw 'Unexpected native locale ${locale.name}';
		Sys.println('PASS native preferred locale ${locale.name}');
	}
}
