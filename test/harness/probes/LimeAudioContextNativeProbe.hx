import lime.media.AudioContext;
import lime.media.AudioManager;
import lime.media.openal.ALC;
import lime.system.CFFIPointer;
#if !harness_capture
import openfl.display.Application;
#end

class LimeAudioContextNativeProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final limeApp = new lime.app.Application();
		check(AudioManager.context.type == OPENAL && ALC.getCurrentContext() == null, "default context before the host opens");
		final app = new Application();
		final window = app.createWindow({width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		check(limeApp.window != null && ALC.getCurrentContext() != null, "initializing audio as the host opens");
		AudioManager.shutdown();
		#end
		final custom = new AudioContext(CUSTOM);
		custom.custom = "custom audio";
		AudioManager.init(custom);
		AudioManager.init();
		AudioManager.suspend();
		AudioManager.resume();
		check(AudioManager.context == custom && custom.custom == "custom audio" && ALC.getCurrentContext() == null, "custom context");
		AudioManager.shutdown();
		AudioManager.init();
		final context = AudioManager.context;
		check(context.type == OPENAL, "default context type");
		final alc = context.openal;
		final first = alc.getCurrentContext();
		check(first != null, "manager opened a current context");
		final device = alc.getContextsDevice(first);
		final pointer:CFFIPointer = device;
		check(pointer.get() > 0 && alc.getContextsDevice(first) == device, "stable device handle");
		check(alc.getString(alc.DEVICE_SPECIFIER, device).length > 0, "device name");
		check(alc.getIntegerv(ALC.FREQUENCY, 1, device)[0] > 0 && alc.getIntegerv(alc.SYNC, 1, device)[0] == 0, "device attributes");
		check(alc.getString(alc.VENDOR).length > 0 && alc.getIntegerv(alc.DISTANCE_MODEL)[0] == alc.INVERSE_DISTANCE_CLAMPED,
			"current context defaults");
		check(alc.getError(device) == alc.NO_ERROR && alc.getError() == alc.NO_ERROR, "valid queries");
		final other = ALC.openDevice();
		check(other != null && other != device, "separate device handles");
		final second = ALC.createContext(other, [ALC.FREQUENCY, 44100, 0]);
		check(second != null && ALC.getContextsDevice(second) == other && ALC.getCurrentContext() == first, "context creation without changing current");
		check(ALC.makeContextCurrent(second) && ALC.getCurrentContext() == second, "making the second context current");
		ALC.suspendContext(second);
		ALC.pauseDevice(other);
		ALC.resumeDevice(other);
		ALC.processContext(second);
		check(ALC.getCurrentContext() == second && ALC.getError(other) == ALC.NO_ERROR, "suspending a current context and device");
		check(ALC.makeContextCurrent(first), "returning to the primary context");
		ALC.destroyContext(second);
		check(ALC.closeDevice(other), "closing the second device");
		AudioManager.suspend();
		AudioManager.resume();
		check(alc.getCurrentContext() == first, "resuming the manager's current context");
		AudioManager.shutdown();
		check(AudioManager.context == null && ALC.getCurrentContext() == null, "manager released the context");
		AudioManager.init();
		check(ALC.getCurrentContext() != null, "reinitializing the manager");
		#if harness_capture
		AudioManager.shutdown();
		#else
		window.close();
		check(AudioManager.context == null && ALC.getCurrentContext() == null, "releasing the manager when the last host closes");
		#end
		Sys.println("PASS Lime native audio manager and ALC lifecycle");
	}

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Lime native audio context failed while checking $detail.';
	}
}
