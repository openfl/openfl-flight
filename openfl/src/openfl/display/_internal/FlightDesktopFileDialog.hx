package openfl.display._internal;

#if openfl_flight_desktop_dialog
import lime._internal.flight.DesktopFileDialog;
import lime._internal.flight.DesktopFileDialog.DesktopFileDialogMode;
import openfl.net.FileFilter;

typedef FlightDesktopFileDialogMode = DesktopFileDialogMode;

@:access(openfl.display._internal.FlightDesktopHost)
@:noCompletion
class FlightDesktopFileDialog
{
	public static function show(mode:FlightDesktopFileDialogMode, multiple:Bool, defaultName:String, filters:Array<FileFilter>,
		completed:(Array<String>, String)->Void, title:String = null, startPath:String = null):Bool
	{
		final desktop = FlightDesktopHost.current;
		if (desktop == null) return false;
		final extensions = filters == null ? null : [for (filter in filters) if (filter != null)
			{description: filter.description, extension: filter.extension}];
		final dialog = DesktopFileDialog.open(desktop.services.handle, mode, multiple, defaultName, extensions, completed, title, startPath);
		if (dialog == null) return false;
		desktop.dialogs.push(dialog);
		return true;
	}
}
#end
