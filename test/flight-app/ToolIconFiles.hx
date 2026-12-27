import lime.tools.Icon;
import lime.tools.IconHelper;

/**
	Lime's icon files made by IconHelper as lime-flight's tools make them (Neko, no native library, compiled with the
	tools' classpaths and defines), for the targets the machine cannot update: lime-flight builds a desktop target
	only on that desktop (check-default-icon.sh).
	`<icon> <ApplicationMain.ico> <icon.icns>`
**/
class ToolIconFiles
{
	static function main():Void
	{
		final args = Sys.args();
		final icons = [new Icon(args[0])];
		if (!IconHelper.createWindowsIcon(icons, args[1])) throw "No Windows icon";
		if (!IconHelper.createMacIcon(icons, args[2])) throw "No macOS icon";
	}
}
