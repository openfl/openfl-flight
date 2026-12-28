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
		// As Lime without OpenAL Soft (lime_openal), which names and chooses no device
		return false;
	}

	@:noCompletion private static function get_currentOutputDevice():AudioOutputDevice
	{
		return null;
	}

	@:noCompletion private static function get_outputDevices():Array<AudioOutputDevice>
	{
		return [];
	}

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
		final current = alc.createContext(device);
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
}
