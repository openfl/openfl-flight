package lime._internal.flight;

#if openfl_flight_desktop_locale
// The flight.HostSdlServices wrapper types the folder kind as SdlServiceGamepadEventKind.
#if hl
import flight._hl._fn.HostSdlServices as SdlServices;
#else
import flight._cpp._fn.HostSdlServices as SdlServices;
#end

/**
	The preferred locale and standard user folders, read through Flight's SDL services without an
	event loop or window, so they are available before the first window exists.
**/
@:noCompletion
class NativeDesktopLocale
{
	public static function get():Null<String>
		return SdlServices.getSdlServicePreferredLocale(0);

	public static function getUserFolder(kind:Null<String>):Null<String>
	{
		// SDL_Folder order: home, desktop, documents.
		final folder = switch (kind)
		{
			case null: 0;
			case "Desktop": 1;
			case "Documents": 2;
			default: return null;
		}
		return SdlServices.getSdlServiceUserFolder(folder);
	}
}
#end
