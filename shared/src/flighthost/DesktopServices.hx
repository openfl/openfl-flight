package flighthost;

#if (openfl_flight_native_host && (hl || cpp))
import flight.SdlServiceHost;

/** Process-wide SDL services shared by the windows of either desktop facade. **/
@:noCompletion
class DesktopServices
{
	private static var current:DesktopServices;
	public final handle:SdlServiceHost;
	private var users = 0;
	private var started = false;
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

	private function new(storageRoot:String, preferencesNamespace:String)
	{
		handle = flight.HostSdlServices.createSdlServiceHost(storageRoot, preferencesNamespace);
		if (handle == null) throw new haxe.Exception("Flight could not create the SDL service host.");
	}

	public function start():Void
	{
		if (started) return;
		started = true;
		#if openfl_flight_desktop_gamepad
		gamepads = DesktopGamepadInput.attach();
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
		if (beforeAudio != null) beforeAudio();
		#if openfl_flight_desktop_audio
		if (audio != null) audio.pump();
		#end
		#if openfl_flight_desktop_gamepad
		if (gamepads != null) gamepads.pump();
		#end
	}

	public function release():Void
	{
		if (--users > 0) return;
		users = -1;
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
		if (!flight.HostSdlServices.destroySdlServiceHost(handle) && failure == null)
			failure = new haxe.Exception("Flight could not release the desktop services.");
		#if openfl_flight_desktop_text
		ClipboardText.detachDesktop(handle);
		#end
		if (started) NativeWorkerLoop.closeDesktopLoop();
		current = null;
		if (failure != null) throw failure;
	}
}
#end
