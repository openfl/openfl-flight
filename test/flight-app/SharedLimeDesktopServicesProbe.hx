import lime._internal.flight.AudioDevice;
import lime.app.Application;
import lime.system.Clipboard;

class SharedLimeDesktopServicesProbe
{
	static function main():Void
	{
		final limeApp = new Application();
		final owned = limeApp.createWindow({title: "Lime services owner", width: 120, height: 80, hidden: true});
		final originalDevice = AudioDevice.desktop;
		if (originalDevice == null) throw "Lime did not open the shared desktop services.";
		final openflApp = new openfl.display.Application();
		final coupled = openflApp.createWindow(cast {title: "OpenFL services borrower", width: 120, height: 80, visible: false,
			storageRoot: Sys.args()[0]});
		if (limeApp.windows.length + openflApp.windows.length != 2 || AudioDevice.desktop != originalDevice)
			throw "Opening the OpenFL window replaced the shared Lime audio service.";
		owned.close();
		if (limeApp.windows.length + openflApp.windows.length != 1 || AudioDevice.desktop != originalDevice)
			throw "Closing the Lime-owned window released services still used by OpenFL.";
		Clipboard.text = "shared desktop services";
		if (Clipboard.text != "shared desktop services") throw "Desktop clipboard stopped after the primary closed.";
		coupled.close();
		if (limeApp.windows.length + openflApp.windows.length != 0 || AudioDevice.desktop != null)
			throw "Services stayed alive after both facades closed their windows.";
		Sys.println("PASS one desktop service owner across standalone and coupled windows");
	}
}
