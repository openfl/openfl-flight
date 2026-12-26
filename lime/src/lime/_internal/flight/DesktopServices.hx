package lime._internal.flight;

#if (openfl_flight_native_host && (hl || cpp))
import flight.SdlServiceHost;
#if openfl_flight_desktop_dialog
import lime._internal.flight.DesktopFileDialog.DesktopFileDialogFilter;
import lime._internal.flight.DesktopFileDialog.DesktopFileDialogMode;
#end

/** Process-wide SDL services shared by the windows of either desktop facade. **/
@:noCompletion
class DesktopServices
{
	private static var current:DesktopServices;
	public final handle:SdlServiceHost;
	private var users = 0;
	private var started = false;
	#if openfl_flight_desktop_dialog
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
	#end
	#if openfl_flight_desktop_audio
	private var audio:AudioDevice;
	#end
	#if openfl_flight_desktop_gamepad
	private var gamepads:DesktopGamepadInput;
	#end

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

	public function isOpen():Bool
	{
		return current == this && users > 0;
	}

	public function start():Void
	{
		if (started) return;
		started = true;
		#if openfl_flight_desktop_gamepad
		gamepads = DesktopGamepadInput.attach(handle);
		#end
		#if openfl_flight_desktop_audio
		audio = AudioDevice.attach(handle);
		#end
		NativeWorkerLoop.openDesktopLoop();
		#if openfl_flight_desktop_text
		ClipboardText.attachDesktop(handle);
		#end
		#if openfl_flight_desktop_gamepad
		if (gamepads != null) gamepads.pump();
		#end
	}

	public function pump(?beforeAudio:Void->Void):Void
	{
		if (users <= 0) return;
		if (!flight.HostSdlServices.pumpSdlServiceHost(handle)) throw new haxe.Exception("The SDL service pump failed.");
		NativeWorkerLoop.pumpDesktopLoop();
		if (users <= 0) return;
		#if openfl_flight_desktop_clipboard_watch
		ClipboardText.pumpDesktop();
		if (users <= 0) return;
		#end
		if (beforeAudio != null) beforeAudio();
		#if openfl_flight_desktop_audio
		if (audio != null) audio.pump();
		#end
		#if openfl_flight_desktop_gamepad
		if (gamepads != null) gamepads.pump();
		#end
		#if openfl_flight_desktop_dialog
		for (dialog in dialogs.copy())
		{
			if (dialog.poll()) dialogs.remove(dialog);
		}
		#end
	}

	public function release():Void
	{
		if (--users > 0) return;
		users = -1;
		#if openfl_flight_desktop_dialog
		for (dialog in dialogs) dialog.close();
		dialogs.resize(0);
		#end
		var failure:haxe.Exception = null;
		#if openfl_flight_desktop_audio
		try
		{
			if (audio != null) audio.close();
		}
		catch (error:haxe.Exception) failure = error;
		audio = null;
		#end
		#if openfl_flight_desktop_gamepad
		try
		{
			if (gamepads != null) gamepads.close();
		}
		catch (error:haxe.Exception)
		{
			if (failure == null) failure = error;
		}
		gamepads = null;
		#end
		#if openfl_flight_desktop_text
		ClipboardText.detachDesktop(handle);
		#end
		if (!flight.HostSdlServices.destroySdlServiceHost(handle) && failure == null)
			failure = new haxe.Exception("Flight could not release the desktop services.");
		if (started) NativeWorkerLoop.closeDesktopLoop();
		current = null;
		if (failure != null) throw failure;
	}
}
#end
