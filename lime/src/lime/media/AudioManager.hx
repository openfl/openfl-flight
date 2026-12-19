package lime.media;

#if openfl_flight_desktop_audio
import flighthost.AudioDevice;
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

	#if openfl_flight_desktop_audio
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
		#if (!lime_doc_gen && openfl_flight_desktop_audio)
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
		final managed = context;
		ALC.playbackListener().closing.subscribe(_ -> {
			if (context == managed) defaultDevicePending = true;
		});
		defaultDevicePending = false;
		#end
	}

	#if (lime >= "8.4.0-rc.1")
	// Whether output is paused, as while the application's window is deactivated
	@:noCompletion public static var __suspended(default, null):Bool = false;
	#end

	public static function resume():Void
	{
		#if (lime >= "8.4.0-rc.1")
		__suspended = false;
		#end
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
	}

	public static function suspend():Void
	{
		#if (lime >= "8.4.0-rc.1")
		__suspended = true;
		#end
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
