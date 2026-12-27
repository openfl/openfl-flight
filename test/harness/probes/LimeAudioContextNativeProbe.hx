import lime.media.AudioContext;
import lime.media.AudioManager;
import lime.media.openal.ALC;
import lime.media.openal.ALDevice;
import lime.system.CFFIPointer;
#if !harness_capture
import openfl.display.Application;
#end

class LimeAudioContextNativeProbe
{
	private static inline final MAJOR_VERSION = 0x1000;
	private static inline final MINOR_VERSION = 0x1001;
	private static inline final EFX_MAJOR_VERSION = 0x20001;
	private static inline final EFX_MINOR_VERSION = 0x20002;
	private static inline final MAX_AUXILIARY_SENDS = 0x20003;

	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#else
		final limeApp = new lime.app.Application();
		check(AudioManager.context.type == OPENAL && ALC.getCurrentContext() == null, "default context before the host opens");
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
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
		final buffer = alc.genBuffer();
		final source = alc.genSource();
		check(alc.isBuffer(buffer) && alc.isSource(source), "deprecated constructors create live handles");
		alc.deleteBuffer(buffer);
		alc.deleteSource(source);
		check(lime.media.openal.AL.getParameter(alc.VERSION) == null, "Lime generic parameter query");
		final unknownProc = "openflUnavailableProc";
		check(alc.getProcAddress(unknownProc) == 0 && lime.media.openal.AL.getProcAddress(unknownProc) == 0,
			"unknown OpenAL procedure address");
		#if !harness_capture
		check(alc.getProcAddress("alGetError") == 0, "Flight audio exposes no OpenAL procedure pointers");
		#end
		final device = alc.getContextsDevice(first);
		final pointer:CFFIPointer = device;
		check(pointer.get() > 0 && alc.getContextsDevice(first) == device, "stable device handle");
		checkDeviceDiscovery(device);
		check(alc.getIntegerv(ALC.FREQUENCY, 1, device)[0] > 0 && alc.getIntegerv(alc.SYNC, 1, device)[0] == 0, "device attributes");
		check(alc.getString(alc.VENDOR).length > 0 && alc.getIntegerv(alc.DISTANCE_MODEL)[0] == alc.INVERSE_DISTANCE_CLAMPED,
			"current context defaults");
		check(alc.getError(device) == alc.NO_ERROR && alc.getError() == alc.NO_ERROR, "valid queries");
		final listedName = ALC.getString(device, ALC.ALL_DEVICES_SPECIFIER);
		final other = ALC.openDevice(listedName);
		check(other != null && other != device, "opening a listed playback device by name");
		final second = ALC.createContext(other, [ALC.FREQUENCY, 44100,
			#if (harness_capture || openfl_flight_desktop_audio_aux_echo)
			MAX_AUXILIARY_SENDS, 1,
			#end
			0]);
		check(second != null && ALC.getContextsDevice(second) == other && ALC.getCurrentContext() == first, "context creation without changing current");
		#if (harness_capture || openfl_flight_desktop_audio_aux_echo)
		check(ALC.getIntegerv(other, MAX_AUXILIARY_SENDS, 1)[0] == 1
			&& readAttributes(other).get(MAX_AUXILIARY_SENDS) == 1, "negotiated auxiliary sends in the attribute list");
		#end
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

	private static function checkDeviceDiscovery(device:ALDevice):Void
	{
		for (param in [ALC.DEVICE_SPECIFIER, ALC.DEFAULT_DEVICE_SPECIFIER, ALC.ALL_DEVICES_SPECIFIER, ALC.DEFAULT_ALL_DEVICES_SPECIFIER])
		{
			final name = ALC.getString(device, param);
			check(name != null && name.length > 0, "discovering a playback device name");
		}
		final extensions = ALC.getString(device, ALC.EXTENSIONS).split(" ");
		check(extensions.contains("ALC_ENUMERATE_ALL_EXT") && extensions.contains("ALC_ENUMERATION_EXT"), "playback enumeration extensions");
		check(extensions.contains("ALC_EXT_EFX") == #if (harness_capture || openfl_flight_desktop_audio_aux_echo) true #else false #end,
			"device EFX capability");
		check(extensions.contains("ALC_SOFT_pause_device") == #if (harness_capture || openfl_flight_desktop_audio_suspend) true #else false #end,
			"device pause capability");
		final attributes = readAttributes(device);
		check(attributes.get(MAJOR_VERSION) == 1 && attributes.get(MINOR_VERSION) == 1, "ALC version in the attribute list");
		#if (harness_capture || openfl_flight_desktop_audio_aux_echo)
		check(attributes.get(EFX_MAJOR_VERSION) == 1 && attributes.get(EFX_MINOR_VERSION) == 0
			&& attributes.get(MAX_AUXILIARY_SENDS) == 2, "EFX version and default send count");
		#end
		for (param in [MAJOR_VERSION, MINOR_VERSION, ALC.FREQUENCY, ALC.REFRESH, ALC.SYNC, ALC.MONO_SOURCES, ALC.STEREO_SOURCES
			#if (harness_capture || openfl_flight_desktop_audio_aux_echo)
			, EFX_MAJOR_VERSION, EFX_MINOR_VERSION, MAX_AUXILIARY_SENDS
			#end
		])
		{
			check(ALC.getIntegerv(device, param, 1)[0] == attributes.get(param), "scalar and bulk attributes agree");
		}
		ALC.getIntegerv(device, ALC.ALL_ATTRIBUTES, 2);
		check(ALC.getError(device) == ALC.INVALID_VALUE && ALC.getError(device) == ALC.NO_ERROR, "undersized attribute array error");
		ALC.getIntegerv(device, MAJOR_VERSION, 0);
		check(ALC.getError(device) == ALC.INVALID_VALUE, "version query error belongs to its device");
		check(ALC.getString(device, ALC.INVALID_ENUM) == "Invalid Enum" && ALC.getError(device) == ALC.NO_ERROR, "error enum string");
		#if !harness_capture
		// Lime's HashLink binding requires a device wrapper for native queries.
		final global = ALC.getString(null, ALC.EXTENSIONS).split(" ");
		check(global.contains("ALC_ENUMERATE_ALL_EXT") && global.contains("ALC_ENUMERATION_EXT")
			&& !global.contains("ALC_EXT_EFX") && !global.contains("ALC_SOFT_pause_device"), "global enumeration capabilities");
		check(ALC.getString(null, ALC.DEFAULT_ALL_DEVICES_SPECIFIER) == ALC.getString(device, ALC.ALL_DEVICES_SPECIFIER)
			&& ALC.getIntegerv(null, MAJOR_VERSION, 1)[0] == 1 && ALC.getIntegerv(null, MINOR_VERSION, 1)[0] == 1, "global name and version queries");
		check(ALC.getIntegerv(null, ALC.ALL_ATTRIBUTES, 2).length == 0 && ALC.getError(null) == ALC.INVALID_DEVICE, "attributes require a device");
		check(ALC.openDevice("Missing test playback device") == null && ALC.getError(null) == ALC.INVALID_VALUE, "rejecting an unknown playback device name");
		#end
	}

	private static function readAttributes(device:ALDevice):Map<Int, Int>
	{
		final count = ALC.getIntegerv(device, ALC.ATTRIBUTES_SIZE, 1)[0];
		final values = ALC.getIntegerv(device, ALC.ALL_ATTRIBUTES, count);
		check(count == values.length && count % 2 == 1 && values[count - 1] == 0, "terminated device attribute list");
		return [for (index in 0...Std.int(count / 2)) values[2 * index] => values[2 * index + 1]];
	}

	private static function check(condition:Bool, detail:String):Void
	{
		if (!condition) throw 'Lime native audio context failed while checking $detail.';
	}
}
