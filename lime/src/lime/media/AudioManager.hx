package lime.media;

import lime.app.Event;
#if openfl_flight_native_host
import lime._internal.flight.AudioDevice;
import lime.media.openal.ALC;
import lime.media.openal._internal.Listener;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime._internal.backend.native.NativeCFFI)
class AudioManager
{
	public static var context:AudioContext;
	private static var defaultDevicePending = false;

	/**
		The audio output device that sound plays through, or `null` when no
		output is open or the platform does not name it. Native targets report
		it; HTML5 and Flash do not.
	**/
	public static var currentOutputDevice(get, never):AudioOutputDevice;

	/**
		Dispatched when the device that sound plays through changes: when the
		system's default output changes and Lime follows it, when the device in
		use is lost and sound moves to another, when a lost device that was
		chosen returns, and after `setOutputDevice()` moves the sound.
	**/
	public static var onOutputDeviceChange(default, null) = new Event<Void->Void>();

	/**
		Dispatched when audio output devices are added or removed, or another
		becomes the system's default. Native targets with OpenAL Soft report
		this where its backend tells it of these changes, as WASAPI, Core Audio,
		PulseAudio and PipeWire do.
	**/
	public static var onOutputDevicesChange(default, null) = new Event<Void->Void>();

	/**
		The audio output devices of the system. Native targets list them, and
		HTML5 and Flash give an empty array.
	**/
	public static var outputDevices(get, never):Array<AudioOutputDevice>;

	/**
		How the application's sound plays beside other applications' audio, and
		whether the Ring/Silent switch silences it, on iOS. It changes nothing on
		other platforms.

		In the default mode, `SOLO_AMBIENT`, opening the audio output stops
		other applications' audio, and the output opens as the application
		starts. To keep the user's music playing from the start, set the mode
		with the `lime-audio-playback-mode` define, which applies it before the
		output opens: `<haxedef name="lime-audio-playback-mode" value="ambient" />`
		(or `media`). An `AudioInput` with echo cancellation, noise suppression or
		automatic gain uses the voice chat category while it records, and puts
		this mode back when it stops.
	**/
	public static var playbackMode(get, set):AudioPlaybackMode;

	private static var __playbackMode:AudioPlaybackMode = #if (lime_audio_playback_mode == "ambient") AudioPlaybackMode.AMBIENT #elseif (lime_audio_playback_mode == "media") AudioPlaybackMode.MEDIA #else AudioPlaybackMode.SOLO_AMBIENT #end;

	/**
		Chooses the audio output device that sound plays through, or with
		`null`, follows the system's default output, as it does at first.
		A chosen device that is lost leaves sound on the default output until
		it returns. Returns whether sound now plays through the device asked
		for. Native targets can choose; HTML5 and Flash return `false`.
	**/
	public static function setOutputDevice(device:AudioOutputDevice):Bool
	{
		#if openfl_flight_native_host
		// As stock with OpenAL Soft: the device in use, or the default for null, is kept as it is, with no change
		// reported. Flight's output is the system's default device, the one OpenAL lists, so a device that is not
		// there leaves the sound on the default and is not chosen
		if (context == null || context.type != OPENAL) return false;
		final name = device != null ? device.id : null;
		if (outputDeviceName() == null) playbackListener();
		final current = outputDeviceName();
		return current != null && (name == null || current == name);
		#else
		return false;
		#end
	}

	@:noCompletion private static function get_currentOutputDevice():AudioOutputDevice
	{
		#if openfl_flight_native_host
		// As stock: the device of the context sound plays through, named as OpenAL names it
		final name = outputDeviceName();
		return name == null ? null : new AudioOutputDevice(name, name, name == defaultOutputDeviceName());
		#else
		return null;
		#end
	}

	@:noCompletion private static function get_outputDevices():Array<AudioOutputDevice>
	{
		#if openfl_flight_native_host
		// As stock: the devices OpenAL lists, with the default marked, and none where there is no output, as OpenAL
		// Soft lists none with no backend that can play
		if (AudioDevice.desktop == null || !AudioDevice.desktop.isPlayable()) return [];
		final defaultName = defaultOutputDeviceName();
		final devices = [];
		var hasDefault = false;
		final names = ALC.isExtensionPresent(null, "ALC_ENUMERATE_ALL_EXT") ? ALC.getStringList(null, ALC.ALL_DEVICES_SPECIFIER) : null;
		for (name in (names == null || names.length == 0 ? ALC.getStringList(null, ALC.DEVICE_SPECIFIER) : names))
		{
			if (name == null || name.length == 0) continue;
			final isDefault = name == defaultName;
			hasDefault = hasDefault || isDefault;
			devices.push(new AudioOutputDevice(name, name, isDefault));
		}
		if (!hasDefault && defaultName != null && defaultName.length > 0) devices.unshift(new AudioOutputDevice(defaultName, defaultName, true));
		return devices;
		#else
		return [];
		#end
	}

	#if openfl_flight_native_host
	private static function outputDeviceName():String
	{
		if (context == null || context.type != OPENAL) return null;
		final current = ALC.getCurrentContext();
		final device = current == null ? null : ALC.getContextsDevice(current);
		if (device == null) return null;
		final name = ALC.getString(device, ALC.ALL_DEVICES_SPECIFIER);
		return name == null || name.length == 0 ? ALC.getString(device, ALC.DEVICE_SPECIFIER) : name;
	}

	private static function defaultOutputDeviceName():String
	{
		final name = ALC.getString(null, ALC.DEFAULT_ALL_DEVICES_SPECIFIER);
		return name == null || name.length == 0 ? ALC.getString(null, ALC.DEFAULT_DEVICE_SPECIFIER) : name;
	}
	#end

	@:noCompletion private static function get_playbackMode():AudioPlaybackMode
	{
		return __playbackMode;
	}

	@:noCompletion private static function set_playbackMode(value:AudioPlaybackMode):AudioPlaybackMode
	{
		// Only iOS has these categories, so elsewhere the mode is only kept, as Lime keeps it
		return __playbackMode = value == null ? AudioPlaybackMode.SOLO_AMBIENT : value;
	}

	#if openfl_flight_native_host
	@:allow(lime.media.AudioSource)
	private static function playbackListener():Listener
	{
		final existing = ALC.playbackListener();
		if (existing != null || AudioDevice.desktop == null) return existing;
		if (context == null) init();
		else openDefaultDevice();
		return ALC.playbackListener();
	}
	#end

	public static function init(context:AudioContext = null)
	{
		if (AudioManager.context != null) return;

		AudioManager.context = context ?? AudioContext.shared();
		defaultDevicePending = context == null && AudioManager.context.type == OPENAL;
		openDefaultDevice();
	}

	@:allow(lime.app.Application)
	private static function openDefaultDevice():Void
	{
		#if (!lime_doc_gen && openfl_flight_native_host)
		if (!defaultDevicePending || context == null || context.type != OPENAL || AudioDevice.desktop == null) return;
		final alc = context.openal;
		final device = alc.openDevice();
		if (device == null) return;
		#if (lime_openalsoft && sys)
		contextAttributes = getContextAttributes(device);
		final current = alc.createContext(device, contextAttributes);
		#else
		final current = alc.createContext(device);
		#end
		if (current == null || !alc.makeContextCurrent(current))
		{
			alc.closeDevice(device);
			return;
		}
		alc.processContext(current);
		// As stock: sources are placed for panning, not distance, and the model belongs to the context, so it is set
		// once here, and an application's own choice after stays
		alc.distanceModel(alc.NONE);
		final managed = context;
		ALC.playbackListener().closing.subscribe(_ -> {
			if (context == managed) defaultDevicePending = true;
		});
		defaultDevicePending = false;
		#end
	}

	// Whether output is paused, as while the application's window is deactivated
	@:noCompletion public static var __suspended(default, null):Bool = false;

	public static function resume():Void
	{
		__suspended = false;
		#if !lime_doc_gen
		if (context != null && context.type == OPENAL)
		{
			var alc = context.openal;
			var currentContext = alc.getCurrentContext();

			if (currentContext != null)
			{
				var device = alc.getContextsDevice(currentContext);
				alc.resumeDevice(device);
				alc.processContext(currentContext);
			}
		}
		#end
	}

	public static function shutdown():Void
	{
		#if !lime_doc_gen
		if (context != null && context.type == OPENAL)
		{
			var alc = context.openal;
			var currentContext = alc.getCurrentContext();

			if (currentContext != null)
			{
				var device = alc.getContextsDevice(currentContext);
				alc.makeContextCurrent(null);
				alc.destroyContext(currentContext);

				if (device != null)
				{
					alc.closeDevice(device);
				}
			}
		}
		#end

		context = null;
		defaultDevicePending = false;
		#if (openfl_flight_native_host && lime_openalsoft && sys)
		contextAttributes = null;
		#end
		// The output init() opens next plays (Lime 8.4.0)
		__suspended = false;
	}

	public static function suspend():Void
	{
		__suspended = true;
		#if !lime_doc_gen
		if (context != null && context.type == OPENAL)
		{
			var alc = context.openal;
			var currentContext = alc.getCurrentContext();

			if (currentContext != null)
			{
				alc.suspendContext(currentContext);
				var device = alc.getContextsDevice(currentContext);

				if (device != null)
				{
					alc.pauseDevice(device);
				}
			}
		}
		#end
	}

	#if (openfl_flight_native_host && lime_openalsoft && sys)
	private static inline var ALC_HRTF_SOFT:Int = 0x1992;

	// The attributes Lime's own context was made with, as stock 8.4.0 keeps them
	private static var contextAttributes:Array<Int>;

	// As stock 8.4.0: OpenAL Soft turns HRTF on for headphones by itself, so Lime's own context asks it not to. The
	// attributes of a context override OpenAL Soft's configuration files, so where one of them chooses HRTF, it is left
	// to them
	private static function getContextAttributes(device:lime.media.openal.ALDevice):Array<Int>
	{
		if (ALC.isExtensionPresent(device, "ALC_SOFT_HRTF") && !openALSoftConfigSetsHRTF())
		{
			return [ALC_HRTF_SOFT, ALC.FALSE, 0];
		}

		return null;
	}

	// Carried from stock 8.4.0: whether a configuration file OpenAL Soft reads, from where OpenAL Soft 1.25 looks for
	// them (ReadALConfig() in alc/alconfig.cpp), sets `hrtf` or `stereo-encoding`
	private static function openALSoftConfigSetsHRTF():Bool
	{
		var files = [];

		function add(directory:String, name:String):Void
		{
			if (directory != null && directory != "") files.push(haxe.io.Path.join([directory, name]));
		}

		var programDirectory = null;

		try
		{
			programDirectory = haxe.io.Path.directory(Sys.programPath());
		}
		catch (e:Dynamic) {}

		#if windows
		add(Sys.getEnv("APPDATA"), "alsoft.ini");
		add(programDirectory, "alsoft.ini");
		#else
		add("/etc/openal", "alsoft.conf");

		var configDirectories = Sys.getEnv("XDG_CONFIG_DIRS");

		for (directory in (configDirectories != null ? configDirectories : "/etc/xdg").split(":"))
		{
			add(directory, "alsoft.conf");
		}

		#if mac
		add(programDirectory, "../Resources/.alsoftrc");
		#end

		var home = Sys.getEnv("HOME");
		add(home, ".alsoftrc");

		var configHome = Sys.getEnv("XDG_CONFIG_HOME");
		if (configHome != null) add(configHome, "alsoft.conf");
		else add(home, ".config/alsoft.conf");

		add(programDirectory, "alsoft.conf");
		#end

		var path = Sys.getEnv("ALSOFT_CONF");
		if (path != null && path != "") files.push(path);

		// In any section, from the start of a line, with a value before any comment
		var option = ~/^(hrtf|stereo-encoding)[ \t]*=[ \t]*[^ \t\r\n#]/m;

		for (file in files)
		{
			try
			{
				if (sys.FileSystem.exists(file) && !sys.FileSystem.isDirectory(file) && option.match(sys.io.File.getContent(file)))
				{
					return true;
				}
			}
			catch (e:Dynamic) {}
		}

		return false;
	}
	#end
}
