package lime._internal.flight;

#if (openfl_flight_native_host && (hl || cpp))
import flight.SdlServiceHost;
import lime._internal.flight.DesktopFileDialog.DesktopFileDialogFilter;
import lime._internal.flight.DesktopFileDialog.DesktopFileDialogMode;

/** Process-wide SDL services shared by the windows of either desktop facade. **/
@:noCompletion
class DesktopServices
{
	private static var current:DesktopServices;
	public final handle:SdlServiceHost;
	private var users = 0;
	private var started = false;
	private final dialogs:Array<DesktopFileDialog> = [];

	public static function showFileDialog(mode:DesktopFileDialogMode, multiple:Bool, filters:Array<DesktopFileDialogFilter>,
		completed:(Array<String>, String)->Void, title:String, startPath:String):Bool
	{
		final services = current;
		if (services == null || services.users <= 0) return false;
		final dialog = DesktopFileDialog.open(services.handle, mode, multiple, null, filters, completed, title, startPath);
		if (dialog == null) return false;
		services.dialogs.push(dialog);
		return true;
	}
	private var audio:AudioDevice;
	private var gamepads:DesktopGamepadInput;

	public static function acquire(storageRoot:String, preferencesNamespace:String):DesktopServices
	{
		if (current == null) current = new DesktopServices(storageRoot, preferencesNamespace);
		if (current.users < 0) throw new haxe.Exception("The desktop services are closing.");
		current.users++;
		return current;
	}

	public static function getPreferences():flight.HostPreferencesCapability
	{
		if (current == null || current.users <= 0) return null;
		return cast flight.HostSdlServices.getSdlServiceHostPreferences(current.handle);
	}

	private function new(storageRoot:String, preferencesNamespace:String)
	{
		handle = flight.HostSdlServices.createSdlServiceHost(storageRoot, preferencesNamespace);
		if (handle == null) throw new haxe.Exception("Flight could not create the SDL service host.");
	}

	public function isStarted():Bool
	{
		return started && isOpen();
	}

	public function isOpen():Bool
	{
		return current == this && users > 0;
	}

	public function start():Void
	{
		if (started) return;
		started = true;
		gamepads = DesktopGamepadInput.attach(handle);
		audio = AudioDevice.attach(handle);
		NativeWorkerLoop.openDesktopLoop();
		ClipboardText.attachDesktop(handle);
		if (gamepads != null) gamepads.pump();
	}

	public function pump(?beforeAudio:Void->Void):Void
	{
		if (users <= 0) return;
		if (!flight.HostSdlServices.pumpSdlServiceHost(handle)) throw new haxe.Exception("The SDL service pump failed.");
		NativeWorkerLoop.pumpDesktopLoop();
		if (users <= 0) return;
		ClipboardText.pumpDesktop();
		if (users <= 0) return;
		if (beforeAudio != null) beforeAudio();
		if (audio != null) audio.pump();
		if (gamepads != null) gamepads.pump();
		for (dialog in dialogs.copy())
		{
			if (dialog.poll()) dialogs.remove(dialog);
		}
	}

	public function release():Void
	{
		if (--users > 0) return;
		users = -1;
		for (dialog in dialogs) dialog.close();
		dialogs.resize(0);
		var failure:haxe.Exception = null;
		try
		{
			if (audio != null) audio.close();
		}
		catch (error:haxe.Exception) failure = error;
		audio = null;
		try
		{
			if (gamepads != null) gamepads.close();
		}
		catch (error:haxe.Exception)
		{
			if (failure == null) failure = error;
		}
		gamepads = null;
		ClipboardText.detachDesktop(handle);
		if (!flight.HostSdlServices.destroySdlServiceHost(handle) && failure == null)
			failure = new haxe.Exception("Flight could not release the desktop services.");
		if (started) NativeWorkerLoop.closeDesktopLoop();
		current = null;
		if (failure != null) throw failure;
	}
}
#end
